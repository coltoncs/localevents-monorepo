package notifier

import (
	"bytes"
	"context"
	"crypto/ecdsa"
	"crypto/rand"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"net/http"
	"strings"
	"sync"
	"time"

	"github.com/jackc/pgx/v5/pgtype"

	"github.com/coltonsweeney/localevents/server/internal/store"
)

const (
	apnsProduction = "https://api.push.apple.com"
	apnsSandbox    = "https://api.sandbox.push.apple.com"
)

// ErrDeadToken means the app was removed from the phone, or the token was
// never valid. It should be deleted.
var ErrDeadToken = errors.New("device token is no longer valid")

// The values of device_tokens.platform.
const (
	PlatformIOS     = "ios"
	PlatformAndroid = "android"
)

// PushSender delivers to one platform's phones. Send returns ErrDeadToken for
// a token that should be deleted.
type PushSender interface {
	Send(ctx context.Context, device store.DeviceToken, msg PushMessage) error
}

// APNsSender sends notifications to iPhones through Apple's push service.
type APNsSender struct {
	key                       *ecdsa.PrivateKey
	keyID, teamID, topic      string
	productionURL, sandboxURL string
	client                    *http.Client

	mu        sync.Mutex
	jwt       string
	jwtIssued time.Time
}

// parseP8 reads the contents of Apple's .p8 key file, forgiving what copying
// does to it: line breaks lost or written as \n, and text around the key, such
// as the % that zsh prints after a file with no final line break.
func parseP8(text string) (*ecdsa.PrivateKey, error) {
	_, text, begins := strings.Cut(text, "-----BEGIN PRIVATE KEY-----")
	body, _, ends := strings.Cut(text, "-----END PRIVATE KEY-----")
	if !begins || !ends {
		return nil, errors.New("APNS_KEY must include its BEGIN and END PRIVATE KEY lines")
	}
	body = strings.Join(strings.Fields(strings.NewReplacer(`\r`, "", `\n`, "").Replace(body)), "")
	der, err := base64.StdEncoding.DecodeString(body)
	if err != nil {
		return nil, fmt.Errorf("APNS_KEY: %w", err)
	}
	parsed, err := x509.ParsePKCS8PrivateKey(der)
	if err != nil {
		return nil, fmt.Errorf("APNS_KEY: %w", err)
	}
	key, ok := parsed.(*ecdsa.PrivateKey)
	if !ok || key.Curve.Params().BitSize != 256 {
		return nil, errors.New("APNS_KEY is not a P-256 key")
	}
	return key, nil
}

func NewAPNsSender(key, keyID, teamID, topic string) (*APNsSender, error) {
	if keyID == "" || teamID == "" {
		return nil, errors.New("APNS_KEY_ID and APNS_TEAM_ID are required")
	}
	ecKey, err := parseP8(key)
	if err != nil {
		return nil, err
	}
	return &APNsSender{
		key: ecKey, keyID: keyID, teamID: teamID, topic: topic,
		productionURL: apnsProduction, sandboxURL: apnsSandbox,
		// Go's client uses HTTP/2, which Apple requires, over TLS by default.
		client: &http.Client{Timeout: 15 * time.Second},
	}, nil
}

// PushMessage is what appears on the phone. Open tells the app which screen
// to show when it's tapped.
type PushMessage struct {
	Title, Body, Open string
}

func (s *APNsSender) Send(ctx context.Context, device store.DeviceToken, msg PushMessage) error {
	jwt, err := s.authToken(time.Now())
	if err != nil {
		return err
	}
	payload, err := json.Marshal(map[string]any{
		"aps": map[string]any{
			"alert": map[string]string{"title": msg.Title, "body": msg.Body},
			"sound": "default",
		},
		"open": msg.Open,
	})
	if err != nil {
		return err
	}
	base := s.productionURL
	if device.Sandbox {
		base = s.sandboxURL
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, base+"/3/device/"+device.Token, bytes.NewReader(payload))
	if err != nil {
		return err
	}
	req.Header.Set("authorization", "bearer "+jwt)
	req.Header.Set("apns-topic", s.topic)
	req.Header.Set("apns-push-type", "alert")
	// A phone that's off for longer than a day misses it.
	req.Header.Set("apns-expiration", fmt.Sprint(time.Now().Add(24*time.Hour).Unix()))

	resp, err := s.client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode == http.StatusOK {
		return nil
	}
	var apiErr struct {
		Reason string `json:"reason"`
	}
	json.NewDecoder(resp.Body).Decode(&apiErr)
	if resp.StatusCode == http.StatusGone || apiErr.Reason == "BadDeviceToken" {
		return ErrDeadToken
	}
	return fmt.Errorf("apns: %d %s", resp.StatusCode, apiErr.Reason)
}

// authToken returns a signed token, reused for 40 minutes: Apple rejects ones
// older than an hour, and also new ones more often than every 20 minutes.
func (s *APNsSender) authToken(now time.Time) (string, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.jwt != "" && now.Sub(s.jwtIssued) < 40*time.Minute {
		return s.jwt, nil
	}
	b64 := base64.RawURLEncoding.EncodeToString
	header := fmt.Sprintf(`{"alg":"ES256","kid":%q}`, s.keyID)
	claims := fmt.Sprintf(`{"iss":%q,"iat":%d}`, s.teamID, now.Unix())
	unsigned := b64([]byte(header)) + "." + b64([]byte(claims))
	sum := sha256.Sum256([]byte(unsigned))
	r, sv, err := ecdsa.Sign(rand.Reader, s.key, sum[:])
	if err != nil {
		return "", err
	}
	// JWTs use the two numbers side by side, 32 bytes each.
	sig := make([]byte, 64)
	r.FillBytes(sig[:32])
	sv.FillBytes(sig[32:])
	s.jwt, s.jwtIssued = unsigned+"."+b64(sig), now
	return s.jwt, nil
}

func (r *Runner) sendPushDigests(ctx context.Context, startDate, endDate time.Time) {
	subscribers, err := r.Queries.ListPushSubscribers(ctx)
	if err != nil {
		log.Printf("Digest: failed to list push subscribers: %v", err)
		return
	}

	log.Printf("Digest: found %d push subscribers", len(subscribers))

	for _, sub := range subscribers {
		if r.recentlySent(ctx, sub.ID, "push") {
			continue
		}
		user := uuidToString(sub.ID)

		radiusMiles := int32(10)
		if sub.DefaultRadiusMiles.Valid {
			radiusMiles = sub.DefaultRadiusMiles.Int32
		}
		events, err := r.Queries.ListUpcomingEventsForDigest(ctx, store.ListUpcomingEventsForDigestParams{
			Lng:          sub.DefaultLongitude.Float64,
			Lat:          sub.DefaultLatitude.Float64,
			RadiusMeters: float64(radiusMiles) * 1609.34,
			StartDate:    pgtype.Timestamptz{Time: startDate, Valid: true},
			EndDate:      pgtype.Timestamptz{Time: endDate, Valid: true},
			MaxEvents:    digestLimitDetailed,
		})
		if err != nil {
			log.Printf("Digest: failed to query events for user %s: %v", user, err)
			continue
		}
		if len(events) == 0 {
			continue
		}
		events = sortByPreferredCategories(events, r.resolvePreferredCategories(ctx, sub.ID, sub.PreferredCategories))

		devices, err := r.Queries.ListDeviceTokens(ctx, sub.ID)
		if err != nil {
			log.Printf("Digest: failed to list devices for user %s: %v", user, err)
			continue
		}
		sent := 0
		var lastErr error
		for _, device := range devices {
			sender, ok := r.Push[device.Platform]
			if !ok {
				continue // Its push service isn't set up.
			}
			err := sender.Send(ctx, device, digestPush(events))
			switch {
			case err == nil:
				sent++
			case errors.Is(err, ErrDeadToken):
				if err := r.Queries.DeleteDeviceToken(ctx, device.Token); err != nil {
					log.Printf("Digest: failed to delete a dead device token for user %s: %v", user, err)
				}
			default:
				lastErr = err
				log.Printf("Digest: push failed for user %s: %v", user, err)
			}
		}
		if sent == 0 && lastErr == nil {
			continue // No phone could be tried, or every token was dead.
		}

		entry := store.CreateNotificationLogParams{
			UserID: sub.ID, Channel: "push", EventCount: int32(len(events)), Status: "sent",
		}
		if sent == 0 {
			entry.Status = "failed"
			entry.ErrorMessage = pgtype.Text{String: lastErr.Error(), Valid: true}
		}
		if err := r.Queries.CreateNotificationLog(ctx, entry); err != nil {
			log.Printf("Digest: failed to log push for user %s: %v", user, err)
		}
	}
}

// PushTestResult counts what happened on each of the person's phones.
type PushTestResult struct {
	Devices int      `json:"devices"`
	Sent    int      `json:"sent"`
	Errors  []string `json:"errors"`
}

// SendTestPush sends a notification to one person's phones only. It isn't
// logged, so they still get their weekly one.
func (r *Runner) SendTestPush(ctx context.Context, userID pgtype.UUID) (PushTestResult, error) {
	result := PushTestResult{Errors: []string{}}
	devices, err := r.Queries.ListDeviceTokens(ctx, userID)
	if err != nil {
		return result, err
	}
	result.Devices = len(devices)
	msg := PushMessage{Title: "Test from 919events", Body: "Tap to see this week's events near you.", Open: "week"}
	for _, device := range devices {
		sender, ok := r.Push[device.Platform]
		if !ok {
			result.Errors = append(result.Errors, device.Platform+" push is not configured")
			continue
		}
		if err := sender.Send(ctx, device, msg); err != nil {
			result.Errors = append(result.Errors, err.Error())
		} else {
			result.Sent++
		}
	}
	return result, nil
}

func digestPush(events []store.Event) PushMessage {
	count := fmt.Sprint(len(events))
	if len(events) >= int(digestLimitDetailed) {
		count += "+"
	}
	msg := PushMessage{Title: count + " events near you this week", Open: "week"}
	if len(events) == 1 {
		msg.Title = "1 event near you this week"
	}

	// The same show on several nights would otherwise fill the message.
	var names []string
	seen := map[string]bool{}
	for _, e := range events {
		if !seen[e.Title] && len(names) < 3 {
			seen[e.Title] = true
			names = append(names, e.Title)
		}
	}
	msg.Body = strings.Join(names, " · ")
	return msg
}
