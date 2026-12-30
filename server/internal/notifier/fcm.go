package notifier

import (
	"bytes"
	"context"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"net/http"
	"time"

	"golang.org/x/oauth2"
	"golang.org/x/oauth2/google"

	"github.com/coltonsweeney/localevents/server/internal/store"
)

// FCMSender sends notifications to Android phones through Firebase Cloud
// Messaging.
type FCMSender struct {
	url    string
	client *http.Client
}

// NewFCMSender takes the contents of a Firebase service account's JSON key.
func NewFCMSender(serviceAccount string) (*FCMSender, error) {
	var account struct {
		ProjectID string `json:"project_id"`
	}
	if err := json.Unmarshal([]byte(serviceAccount), &account); err != nil {
		// Not the parser's own message, which can quote the key.
		return nil, errors.New("FCM_SERVICE_ACCOUNT is not valid JSON")
	}
	conf, err := google.JWTConfigFromJSON([]byte(serviceAccount), "https://www.googleapis.com/auth/firebase.messaging")
	if err != nil {
		return nil, fmt.Errorf("FCM_SERVICE_ACCOUNT: %w", err)
	}
	if block, _ := pem.Decode(conf.PrivateKey); block == nil || account.ProjectID == "" {
		return nil, errors.New("FCM_SERVICE_ACCOUNT must include project_id and private_key")
	}
	// The client signs in to Google when needed, and reuses that until it
	// expires. The context only carries the client used for signing in.
	ctx := context.WithValue(context.Background(), oauth2.HTTPClient, &http.Client{Timeout: 15 * time.Second})
	client := conf.Client(ctx)
	client.Timeout = 15 * time.Second
	return &FCMSender{
		url:    "https://fcm.googleapis.com/v1/projects/" + account.ProjectID + "/messages:send",
		client: client,
	}, nil
}

func (s *FCMSender) Send(ctx context.Context, device store.DeviceToken, msg PushMessage) error {
	payload, err := json.Marshal(map[string]any{
		"message": map[string]any{
			"token":        device.Token,
			"notification": map[string]string{"title": msg.Title, "body": msg.Body},
			"data":         map[string]string{"open": msg.Open},
			"android": map[string]any{
				// Shown right away even if the phone is asleep, as on iPhones.
				"priority": "HIGH",
				// A phone that's off for longer than a day misses it.
				"ttl": "86400s",
				// The app must create a channel with this ID.
				"notification": map[string]string{"channel_id": "weekly_digest"},
			},
		},
	})
	if err != nil {
		return err
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, s.url, bytes.NewReader(payload))
	if err != nil {
		return err
	}
	req.Header.Set("Content-Type", "application/json")

	resp, err := s.client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode == http.StatusOK {
		return nil
	}
	var body struct {
		Error struct {
			Status  string `json:"status"`
			Message string `json:"message"`
			Details []struct {
				ErrorCode string `json:"errorCode"`
			} `json:"details"`
		} `json:"error"`
	}
	json.NewDecoder(resp.Body).Decode(&body)
	// Only this code means the app is gone. A bare 404 can also be a wrong
	// project, which must not delete everyone's tokens.
	for _, detail := range body.Error.Details {
		if detail.ErrorCode == "UNREGISTERED" {
			return ErrDeadToken
		}
	}
	return fmt.Errorf("fcm: %d %s: %s", resp.StatusCode, body.Error.Status, body.Error.Message)
}
