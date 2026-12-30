package notifier

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"math/big"
	"net/http"
	"net/http/httptest"
	"path"
	"strings"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgtype"

	"github.com/coltonsweeney/localevents/server/internal/store"
	"github.com/coltonsweeney/localevents/server/internal/testutil"
)

// fakeAPNs answers like Apple and records which tokens it was sent. Tokens
// starting with "dead" are unregistered, and with "busy" are refused.
func fakeAPNs(t *testing.T) (*APNsSender, *[]string, *[]map[string]any) {
	t.Helper()
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	der, err := x509.MarshalPKCS8PrivateKey(key)
	if err != nil {
		t.Fatal(err)
	}
	p8 := string(pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: der}))

	var tokens []string
	var payloads []map[string]any
	srv := httptest.NewUnstartedServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.ProtoMajor != 2 {
			t.Errorf("sent over %s, Apple requires HTTP/2", r.Proto)
		}
		if r.Header.Get("apns-topic") != "com.919events.app" || r.Header.Get("apns-push-type") != "alert" {
			t.Errorf("wrong headers: %v", r.Header)
		}
		parts := strings.Split(strings.TrimPrefix(r.Header.Get("authorization"), "bearer "), ".")
		sum := sha256.Sum256([]byte(parts[0] + "." + parts[1]))
		sig, _ := base64.RawURLEncoding.DecodeString(parts[2])
		if len(sig) != 64 || !ecdsa.Verify(&key.PublicKey, sum[:], new(big.Int).SetBytes(sig[:32]), new(big.Int).SetBytes(sig[32:])) {
			t.Error("bad signature")
		}
		token := path.Base(r.URL.Path)
		tokens = append(tokens, token)
		var payload map[string]any
		json.NewDecoder(r.Body).Decode(&payload)
		payloads = append(payloads, payload)
		switch {
		case strings.HasPrefix(token, "dead"):
			w.WriteHeader(http.StatusGone)
			w.Write([]byte(`{"reason":"Unregistered"}`))
		case strings.HasPrefix(token, "busy"):
			w.WriteHeader(http.StatusTooManyRequests)
			w.Write([]byte(`{"reason":"TooManyRequests"}`))
		}
	}))
	srv.EnableHTTP2 = true
	srv.StartTLS()
	t.Cleanup(srv.Close)

	sender, err := NewAPNsSender(p8, "KEY1", "TEAM1", "com.919events.app")
	if err != nil {
		t.Fatal(err)
	}
	sender.client, sender.productionURL, sender.sandboxURL = srv.Client(), srv.URL, srv.URL
	return sender, &tokens, &payloads
}

func TestPushKeyFormats(t *testing.T) {
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	der, err := x509.MarshalPKCS8PrivateKey(key)
	if err != nil {
		t.Fatal(err)
	}
	p8 := string(pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: der}))
	for name, text := range map[string]string{
		"file":             p8,
		"no final newline": strings.TrimSpace(p8),
		"zsh percent":      strings.TrimSpace(p8) + "%",
		"quoted":           `"` + strings.TrimSpace(p8) + `"`,
		"windows newlines": strings.ReplaceAll(p8, "\n", "\r\n"),
		"escaped newlines": strings.ReplaceAll(p8, "\n", `\n`),
		"spaces":           strings.ReplaceAll(p8, "\n", " "),
		"one line":         strings.ReplaceAll(p8, "\n", ""),
	} {
		if got, err := parseP8(text); err != nil || !got.Equal(key) {
			t.Errorf("%s: %v", name, err)
		}
	}
}

func TestNewAPNsSenderRejectsBadKeys(t *testing.T) {
	for _, key := range []string{"", "nonsense", "-----BEGIN PRIVATE KEY-----\nAAAA\n-----END PRIVATE KEY-----"} {
		if _, err := NewAPNsSender(key, "KEY1", "TEAM1", "topic"); err == nil {
			t.Errorf("accepted %q", key)
		}
	}
}

func TestPushTokenIsReused(t *testing.T) {
	sender, _, _ := fakeAPNs(t)
	now := time.Now()
	first, _ := sender.authToken(now)
	again, _ := sender.authToken(now.Add(39 * time.Minute))
	later, _ := sender.authToken(now.Add(41 * time.Minute))
	if first != again || first == later {
		t.Error("the token should last 40 minutes")
	}
}

func TestPushDigest(t *testing.T) {
	ctx, q := testutil.NewTx(t)
	sender, tokens, payloads := fakeAPNs(t)
	must := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}

	subscribe := func(name string, push bool, devices ...string) store.User {
		user := testutil.CreateUser(t, q, name)
		_, err := q.UpdateUserSettings(ctx, store.UpdateUserSettingsParams{
			ID:                 user.ID,
			DefaultLatitude:    pgtype.Float8{Float64: 35.9, Valid: true},
			DefaultLongitude:   pgtype.Float8{Float64: -78.8, Valid: true},
			DefaultRadiusMiles: pgtype.Int4{Int32: 25, Valid: true},
		})
		must(err)
		_, err = q.UpsertNotificationPreferences(ctx, store.UpsertNotificationPreferencesParams{
			UserID: user.ID, PreferredCategories: []string{}, DigestFormat: "daily", EmailStyle: "detailed",
			PushEnabled: pgtype.Bool{Bool: push, Valid: true},
		})
		must(err)
		for _, token := range devices {
			must(q.SaveDeviceToken(ctx, store.SaveDeviceTokenParams{Token: token, UserID: user.ID, Platform: PlatformIOS}))
		}
		return user
	}
	ann := subscribe("push_ann", true, "good1", "dead1")
	bob := subscribe("push_bob", true, "busy1")
	subscribe("push_off", false, "off1")
	subscribe("push_no_phone", true)

	start := time.Date(2099, 6, 12, 0, 0, 0, 0, time.UTC)
	for range 2 {
		_, err := q.CreateEvent(ctx, store.CreateEventParams{
			Source: "user", Title: "Same Show", Latitude: 35.9, Longitude: -78.8,
			StartTime: pgtype.Timestamptz{Time: start.Add(20 * time.Hour), Valid: true},
		})
		must(err)
	}

	r := &Runner{Queries: q, Push: map[string]PushSender{PlatformIOS: sender}}
	r.sendPushDigests(ctx, start, start.AddDate(0, 0, 7))

	if len(*tokens) != 3 || strings.Contains(strings.Join(*tokens, " "), "off1") {
		t.Fatalf("sent to %v", *tokens)
	}
	alert := (*payloads)[0]["aps"].(map[string]any)["alert"].(map[string]any)
	if alert["title"] != "2 events near you this week" || alert["body"] != "Same Show" || (*payloads)[0]["open"] != "week" {
		t.Errorf("payload: %v", (*payloads)[0])
	}
	devices, err := q.ListDeviceTokens(ctx, ann.ID)
	must(err)
	if len(devices) != 1 || devices[0].Token != "good1" {
		t.Errorf("dead token kept: %v", devices)
	}

	// Ann got hers, so only Bob's is tried again.
	*tokens = nil
	r.sendPushDigests(ctx, start, start.AddDate(0, 0, 7))
	if len(*tokens) != 1 || (*tokens)[0] != "busy1" {
		t.Errorf("second run sent to %v", *tokens)
	}

	// Signing in as someone else on a phone moves its token.
	must(q.SaveDeviceToken(ctx, store.SaveDeviceTokenParams{Token: "good1", UserID: bob.ID, Platform: PlatformIOS}))
	devices, err = q.ListDeviceTokens(ctx, ann.ID)
	must(err)
	if len(devices) != 0 {
		t.Errorf("token still belongs to ann: %v", devices)
	}
}

func TestSendTestPush(t *testing.T) {
	ctx, q := testutil.NewTx(t)
	sender, tokens, payloads := fakeAPNs(t)
	me, other := testutil.CreateUser(t, q, "push_me"), testutil.CreateUser(t, q, "push_other")
	for token, user := range map[string]store.User{"good1": me, "busy1": me, "good2": other} {
		if err := q.SaveDeviceToken(ctx, store.SaveDeviceTokenParams{Token: token, UserID: user.ID, Platform: PlatformIOS}); err != nil {
			t.Fatal(err)
		}
	}

	r := &Runner{Queries: q, Push: map[string]PushSender{PlatformIOS: sender}}
	got, err := r.SendTestPush(ctx, me.ID)
	if err != nil || got.Devices != 2 || got.Sent != 1 || len(got.Errors) != 1 || !strings.Contains(got.Errors[0], "TooManyRequests") {
		t.Errorf("result: %+v, %v", got, err)
	}
	if strings.Contains(strings.Join(*tokens, " "), "good2") {
		t.Errorf("sent to someone else's phone: %v", *tokens)
	}
	if (*payloads)[0]["open"] != "week" {
		t.Errorf("payload: %v", (*payloads)[0])
	}
	if r.recentlySent(ctx, me.ID, "push") {
		t.Error("the test would hold back the weekly push")
	}
}
