package notifier

import (
	"context"
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"encoding/json"
	"encoding/pem"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgtype"

	"github.com/coltonsweeney/localevents/server/internal/store"
	"github.com/coltonsweeney/localevents/server/internal/testutil"
)

// fakeFCM answers like Google and records the messages it was sent.
func fakeFCM(t *testing.T) (sender *FCMSender, messages *[]map[string]any, signIns *int) {
	t.Helper()
	key, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatal(err)
	}
	der, err := x509.MarshalPKCS8PrivateKey(key)
	if err != nil {
		t.Fatal(err)
	}
	messages, signIns = &[]map[string]any{}, new(int)
	mux := http.NewServeMux()
	mux.HandleFunc("POST /token", func(w http.ResponseWriter, r *http.Request) {
		*signIns++
		w.Header().Set("Content-Type", "application/json")
		w.Write([]byte(`{"access_token":"access1","token_type":"Bearer","expires_in":3600}`))
	})
	mux.HandleFunc("POST /send", func(w http.ResponseWriter, r *http.Request) {
		if got := r.Header.Get("Authorization"); got != "Bearer access1" {
			t.Errorf("authorization: %q", got)
		}
		var body struct {
			Message map[string]any `json:"message"`
		}
		json.NewDecoder(r.Body).Decode(&body)
		*messages = append(*messages, body.Message)
		token, _ := body.Message["token"].(string)
		switch {
		case strings.HasPrefix(token, "dead"):
			w.WriteHeader(http.StatusNotFound)
			w.Write([]byte(`{"error":{"code":404,"message":"Requested entity was not found.","status":"NOT_FOUND",
				"details":[{"@type":"type.googleapis.com/google.firebase.fcm.v1.FcmError","errorCode":"UNREGISTERED"}]}}`))
		case strings.HasPrefix(token, "lost"):
			w.WriteHeader(http.StatusNotFound)
			w.Write([]byte(`{"error":{"code":404,"message":"No such project.","status":"NOT_FOUND"}}`))
		default:
			w.Write([]byte(`{"name":"projects/p1/messages/1"}`))
		}
	})
	srv := httptest.NewServer(mux)
	t.Cleanup(srv.Close)

	account, err := json.Marshal(map[string]string{
		"type": "service_account", "project_id": "p1", "client_email": "push@p1.test", "token_uri": srv.URL + "/token",
		"private_key": string(pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: der})),
	})
	if err != nil {
		t.Fatal(err)
	}
	sender, err = NewFCMSender(string(account))
	if err != nil {
		t.Fatal(err)
	}
	if sender.url != "https://fcm.googleapis.com/v1/projects/p1/messages:send" {
		t.Errorf("url: %s", sender.url)
	}
	sender.url = srv.URL + "/send"
	return sender, messages, signIns
}

func TestNewFCMSenderRejectsBadAccounts(t *testing.T) {
	for _, account := range []string{
		"", "nonsense", `{}`,
		`{"type":"service_account","client_email":"a","private_key":"-----BEGIN PRIVATE KEY-----\nAAAA\n-----END PRIVATE KEY-----"}`,
		`{"type":"service_account","client_email":"a","project_id":"p1","private_key":"nonsense"}`,
	} {
		if _, err := NewFCMSender(account); err == nil {
			t.Errorf("accepted %q", account)
		}
	}
}

func TestFCMSend(t *testing.T) {
	sender, messages, signIns := fakeFCM(t)
	send := func(token string) error {
		return sender.Send(context.Background(), store.DeviceToken{Token: token, Platform: PlatformAndroid},
			PushMessage{Title: "Hi", Body: "There", Open: "week"})
	}
	if err := send("good"); err != nil {
		t.Fatal(err)
	}
	got := (*messages)[0]
	shown, data := got["notification"].(map[string]any), got["data"].(map[string]any)
	if got["token"] != "good" || shown["title"] != "Hi" || shown["body"] != "There" || data["open"] != "week" {
		t.Errorf("message: %v", got)
	}
	if err := send("dead"); err != ErrDeadToken {
		t.Errorf("removed app: %v", err)
	}
	if err := send("lost"); err == nil || err == ErrDeadToken {
		t.Errorf("a wrong project must be an error that keeps the token, got %v", err)
	}
	if *signIns != 1 {
		t.Errorf("signed in %d times, want once", *signIns)
	}
}

// Each phone's push goes to its own platform's service, and phones whose
// service isn't set up are left alone rather than sent to the wrong one.
func TestPushDigestByPlatform(t *testing.T) {
	ctx, q := testutil.NewTx(t)
	must := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}
	apns, appleTokens, _ := fakeAPNs(t)
	fcm, googleMessages, _ := fakeFCM(t)

	subscribe := func(name string, devices map[string]string) store.User {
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
			PushEnabled: pgtype.Bool{Bool: true, Valid: true},
		})
		must(err)
		for token, platform := range devices {
			must(q.SaveDeviceToken(ctx, store.SaveDeviceTokenParams{Token: token, UserID: user.ID, Platform: platform}))
		}
		return user
	}
	android := subscribe("push_android", map[string]string{"google1": PlatformAndroid, "dead_google": PlatformAndroid})
	both := subscribe("push_both", map[string]string{"google2": PlatformAndroid, "apple2": PlatformIOS})

	start := time.Date(2099, 6, 12, 0, 0, 0, 0, time.UTC)
	_, err := q.CreateEvent(ctx, store.CreateEventParams{
		Source: "user", Title: "Show", Latitude: 35.9, Longitude: -78.8,
		StartTime: pgtype.Timestamptz{Time: start.Add(20 * time.Hour), Valid: true},
	})
	must(err)

	// Only Apple is set up.
	r := &Runner{Queries: q, Push: map[string]PushSender{PlatformIOS: apns}}
	r.sendPushDigests(ctx, start, start.AddDate(0, 0, 7))
	if len(*appleTokens) != 1 || (*appleTokens)[0] != "apple2" {
		t.Errorf("Apple was sent %v", *appleTokens)
	}
	devices, err := q.ListDeviceTokens(ctx, android.ID)
	must(err)
	if len(devices) != 2 {
		t.Errorf("Android tokens were deleted: %v", devices)
	}
	if r.recentlySent(ctx, android.ID, "push") {
		t.Error("logged a push that was never sent")
	}
	result, err := r.SendTestPush(ctx, both.ID)
	must(err)
	if result.Devices != 2 || result.Sent != 1 || len(result.Errors) != 1 || result.Errors[0] != "android push is not configured" {
		t.Errorf("test push: %+v", result)
	}

	// With both, the Android subscriber gets theirs.
	*appleTokens = nil
	r.Push[PlatformAndroid] = fcm
	r.sendPushDigests(ctx, start, start.AddDate(0, 0, 7))
	if len(*appleTokens) != 0 || len(*googleMessages) != 2 {
		t.Errorf("sent %v to Apple, %v to Google", *appleTokens, *googleMessages)
	}
	devices, err = q.ListDeviceTokens(ctx, android.ID)
	must(err)
	if len(devices) != 1 || devices[0].Token != "google1" {
		t.Errorf("dead token kept: %v", devices)
	}
}
