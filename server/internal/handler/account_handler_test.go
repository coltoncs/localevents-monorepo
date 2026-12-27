package handler_test

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strconv"
	"strings"
	"testing"
	"time"

	"github.com/clerk/clerk-sdk-go/v2"
	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"

	"github.com/coltonsweeney/localevents/server/internal/account"
	"github.com/coltonsweeney/localevents/server/internal/handler"
	"github.com/coltonsweeney/localevents/server/internal/store"
	"github.com/coltonsweeney/localevents/server/internal/testutil"
)

const testWebhookSecret = "whsec_MfKQ9r8GKYqrTwjUPD8ILPZIo2LaLaSw"

// fakeImages stands in for R2.
type fakeImages struct {
	deleted []string
	err     error
}

func (f *fakeImages) PublicURL() string { return "https://img.test" }

func (f *fakeImages) DeletePrefix(_ context.Context, prefix string) error {
	f.deleted = append(f.deleted, prefix)
	return f.err
}

// stubClerk points the Clerk SDK at a local server that answers every request
// with the given status, and returns the requests it received.
func stubClerk(t *testing.T, status int) *[]string {
	t.Helper()
	var calls []string
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		calls = append(calls, r.Method+" "+r.URL.Path)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(status)
		if status >= 400 {
			fmt.Fprint(w, `{"errors":[{"code":"stub","message":"stub"}]}`)
			return
		}
		fmt.Fprint(w, `{"id":"stub","object":"user","deleted":true}`)
	}))
	prev := clerk.GetBackend()
	clerk.SetBackend(clerk.NewBackend(&clerk.BackendConfig{
		HTTPClient: srv.Client(),
		URL:        clerk.String(srv.URL),
		Key:        clerk.String("sk_test_stub"),
	}))
	t.Cleanup(func() {
		clerk.SetBackend(prev)
		srv.Close()
	})
	return &calls
}

func newAccountRouter(q *store.Queries, images account.ImageStore, secret string) http.Handler {
	r := chi.NewRouter()
	h := handler.NewAccountHandler(account.NewDeleter(q, images), secret)
	r.Delete("/api/me", h.DeleteMe)
	r.Post("/api/webhooks/clerk", h.ClerkWebhook)
	r.Get("/api/me", handler.NewUserHandler(q).GetMe)
	return r
}

func deleteMe(r http.Handler, clerkID string) *httptest.ResponseRecorder {
	req := httptest.NewRequest(http.MethodDelete, "/api/me", nil)
	if clerkID != "" {
		req = testutil.WithClerkID(req, clerkID)
	}
	rr := httptest.NewRecorder()
	r.ServeHTTP(rr, req)
	return rr
}

func assertUserGone(t *testing.T, q *store.Queries, clerkID string) {
	t.Helper()
	if _, err := q.GetUserByClerkID(context.Background(), clerkID); !errors.Is(err, pgx.ErrNoRows) {
		t.Fatalf("expected user %s to be deleted, got err=%v", clerkID, err)
	}
}

func TestDeleteMe_RequiresAuth(t *testing.T) {
	_, q := testutil.NewTx(t)
	calls := stubClerk(t, http.StatusOK)
	if rr := deleteMe(newAccountRouter(q, &fakeImages{}, ""), ""); rr.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401, got %d", rr.Code)
	}
	if len(*calls) != 0 {
		t.Fatalf("Clerk should not be called, got %v", *calls)
	}
}

func TestDeleteMe_RemovesPersonalDataAndKeepsPublicEvents(t *testing.T) {
	ctx, q := testutil.NewTx(t)
	calls := stubClerk(t, http.StatusOK)
	images := &fakeImages{}

	user := testutil.CreateUser(t, q, "")
	other := testutil.CreateUser(t, q, "")
	mine := testutil.CreateEvent(t, q, testutil.EventOpts{SubmittedBy: user.ID})
	theirs := testutil.CreateEvent(t, q, testutil.EventOpts{SubmittedBy: other.ID})

	must := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}

	setImage := func(e store.Event, owner string) {
		t.Helper()
		_, err := q.UpdateEvent(ctx, store.UpdateEventParams{
			ID: e.ID, Title: e.Title, Latitude: e.Latitude, Longitude: e.Longitude,
			StartTime: e.StartTime, Categories: e.Categories,
			ImageUrl: pgtype.Text{String: "https://img.test/users/" + owner + "/a.png", Valid: true},
		})
		must(err)
	}
	setImage(mine, user.ClerkID)
	setImage(theirs, other.ClerkID)

	_, err := q.FeatureEvent(ctx, store.FeatureEventParams{ID: mine.ID, FeaturedBy: user.ID})
	must(err)
	_, err = q.SaveEvent(ctx, store.SaveEventParams{UserID: user.ID, EventID: theirs.ID})
	must(err)
	_, err = q.CreateAuthorApplication(ctx, store.CreateAuthorApplicationParams{
		ClerkID: user.ClerkID, FullName: "A", Email: "a@example.com", Bio: "b", Experience: "c",
	})
	must(err)
	suggestion, err := q.CreateEditSuggestion(ctx, store.CreateEditSuggestionParams{
		TargetType: "event", TargetID: theirs.ID, SubmittedBy: user.ID, Action: "edit", ProposedChanges: []byte(`{}`),
	})
	must(err)

	rr := deleteMe(newAccountRouter(q, images, ""), user.ClerkID)
	if rr.Code != http.StatusNoContent {
		t.Fatalf("expected 204, got %d body=%s", rr.Code, rr.Body.String())
	}

	assertUserGone(t, q, user.ClerkID)
	if _, err := q.GetAuthorApplicationByClerkID(ctx, user.ClerkID); !errors.Is(err, pgx.ErrNoRows) {
		t.Fatalf("author application should be deleted, err=%v", err)
	}
	if n, err := q.GetEventSaveCount(ctx, theirs.ID); err != nil || n != 0 {
		t.Fatalf("saves should be deleted, got %d err=%v", n, err)
	}
	got, err := q.GetEvent(ctx, mine.ID)
	must(err)
	if got.SubmittedBy.Valid || got.FeaturedBy.Valid || got.ImageUrl.Valid {
		t.Fatalf("event should stay with no link to the user, got %+v", got)
	}
	s, err := q.GetEditSuggestion(ctx, suggestion.ID)
	must(err)
	if s.SubmittedBy.Valid {
		t.Fatal("suggestion should be anonymised")
	}
	if len(images.deleted) != 1 || images.deleted[0] != "users/"+user.ClerkID+"/" {
		t.Fatalf("unexpected image prefixes: %v", images.deleted)
	}
	if len(*calls) != 1 || (*calls)[0] != "DELETE /users/"+user.ClerkID {
		t.Fatalf("unexpected Clerk calls: %v", *calls)
	}

	// Nobody else is touched.
	if _, err := q.GetUserByClerkID(ctx, other.ClerkID); err != nil {
		t.Fatalf("other user: %v", err)
	}
	got, err = q.GetEvent(ctx, theirs.ID)
	must(err)
	if got.SubmittedBy != other.ID || !got.ImageUrl.Valid {
		t.Fatalf("other user's event changed: %+v", got)
	}
}

func TestDeleteMe_SucceedsWithoutImageStorage(t *testing.T) {
	_, q := testutil.NewTx(t)
	stubClerk(t, http.StatusOK)
	user := testutil.CreateUser(t, q, "")
	if rr := deleteMe(newAccountRouter(q, nil, ""), user.ClerkID); rr.Code != http.StatusNoContent {
		t.Fatalf("expected 204, got %d", rr.Code)
	}
	assertUserGone(t, q, user.ClerkID)
}

// A retry after a partial failure finds the Clerk user already gone.
func TestDeleteMe_ClerkUserAlreadyGone(t *testing.T) {
	_, q := testutil.NewTx(t)
	stubClerk(t, http.StatusNotFound)
	if rr := deleteMe(newAccountRouter(q, &fakeImages{}, ""), "user_gone"); rr.Code != http.StatusNoContent {
		t.Fatalf("expected 204, got %d", rr.Code)
	}
}

func TestDeleteMe_ClerkFailureIsReported(t *testing.T) {
	_, q := testutil.NewTx(t)
	stubClerk(t, http.StatusInternalServerError)
	user := testutil.CreateUser(t, q, "")
	if rr := deleteMe(newAccountRouter(q, &fakeImages{}, ""), user.ClerkID); rr.Code != http.StatusBadGateway {
		t.Fatalf("expected 502, got %d", rr.Code)
	}
}

// The sign-in must survive an image failure so the user can retry.
func TestDeleteMe_ImageFailureKeepsAccount(t *testing.T) {
	ctx, q := testutil.NewTx(t)
	calls := stubClerk(t, http.StatusOK)
	user := testutil.CreateUser(t, q, "")
	rr := deleteMe(newAccountRouter(q, &fakeImages{err: errors.New("r2 down")}, ""), user.ClerkID)
	if rr.Code != http.StatusInternalServerError {
		t.Fatalf("expected 500, got %d", rr.Code)
	}
	if _, err := q.GetUserByClerkID(ctx, user.ClerkID); err != nil {
		t.Fatalf("user row should remain: %v", err)
	}
	if len(*calls) != 0 {
		t.Fatalf("Clerk user should not be deleted yet: %v", *calls)
	}
}

// Session tokens outlive a deleted account briefly; an open tab must not
// recreate the row.
func TestGetMe_DoesNotRecreateDeletedUser(t *testing.T) {
	_, q := testutil.NewTx(t)
	stubClerk(t, http.StatusNotFound)
	req := testutil.WithClerkID(httptest.NewRequest(http.MethodGet, "/api/me", nil), "user_deleted")
	rr := httptest.NewRecorder()
	newAccountRouter(q, nil, "").ServeHTTP(rr, req)
	if rr.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401, got %d", rr.Code)
	}
	assertUserGone(t, q, "user_deleted")
}

// A Clerk outage must not lock people out.
func TestGetMe_ToleratesClerkOutage(t *testing.T) {
	_, q := testutil.NewTx(t)
	stubClerk(t, http.StatusInternalServerError)
	user := testutil.CreateUser(t, q, "")
	req := testutil.WithClerkID(httptest.NewRequest(http.MethodGet, "/api/me", nil), user.ClerkID)
	rr := httptest.NewRecorder()
	newAccountRouter(q, nil, "").ServeHTTP(rr, req)
	if rr.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", rr.Code)
	}
}

func signWebhook(id string, ts time.Time, body string) (string, string) {
	key, _ := base64.StdEncoding.DecodeString(strings.TrimPrefix(testWebhookSecret, "whsec_"))
	stamp := strconv.FormatInt(ts.Unix(), 10)
	mac := hmac.New(sha256.New, key)
	mac.Write([]byte(id + "." + stamp + "." + body))
	return stamp, "v1," + base64.StdEncoding.EncodeToString(mac.Sum(nil))
}

func postWebhook(r http.Handler, ts time.Time, signedBody, sentBody string) *httptest.ResponseRecorder {
	stamp, sig := signWebhook("msg_1", ts, signedBody)
	req := httptest.NewRequest(http.MethodPost, "/api/webhooks/clerk", strings.NewReader(sentBody))
	req.Header.Set("svix-id", "msg_1")
	req.Header.Set("svix-timestamp", stamp)
	// Svix sends several signatures while a secret is being rotated.
	req.Header.Set("svix-signature", "v1,bm90LWl0 "+sig)
	rr := httptest.NewRecorder()
	r.ServeHTTP(rr, req)
	return rr
}

func TestClerkWebhook(t *testing.T) {
	deleted := func(id string) string {
		return fmt.Sprintf(`{"type":"user.deleted","data":{"id":%q,"deleted":true}}`, id)
	}
	now := time.Now()

	tests := []struct {
		name     string
		secret   string
		ts       time.Time
		signed   func(id string) string // defaults to body
		body     func(id string) string
		images   *fakeImages
		wantCode int
		wantGone bool
	}{
		{name: "deletes user", secret: testWebhookSecret, ts: now, body: deleted, wantCode: 204, wantGone: true},
		{name: "ignores other events", secret: testWebhookSecret, ts: now, wantCode: 204,
			body: func(id string) string { return fmt.Sprintf(`{"type":"user.updated","data":{"id":%q}}`, id) }},
		{name: "rejects tampered body", secret: testWebhookSecret, ts: now, body: deleted, wantCode: 401,
			signed: func(string) string { return deleted("someone_else") }},
		{name: "rejects replayed old message", secret: testWebhookSecret, ts: now.Add(-10 * time.Minute), body: deleted, wantCode: 401},
		{name: "rejects future message", secret: testWebhookSecret, ts: now.Add(10 * time.Minute), body: deleted, wantCode: 401},
		{name: "rejects missing id", secret: testWebhookSecret, ts: now, wantCode: 400,
			body: func(string) string { return deleted("") }},
		{name: "disabled without secret", secret: "", ts: now, body: deleted, wantCode: 503},
		{name: "disabled with unusable secret", secret: "whsec_", ts: now, body: deleted, wantCode: 503},
		{name: "failure asks for retry", secret: testWebhookSecret, ts: now, body: deleted, wantCode: 500,
			images: &fakeImages{err: errors.New("r2 down")}},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			ctx, q := testutil.NewTx(t)
			user := testutil.CreateUser(t, q, "")
			images := tc.images
			if images == nil {
				images = &fakeImages{}
			}
			signed := tc.body
			if tc.signed != nil {
				signed = tc.signed
			}
			rr := postWebhook(newAccountRouter(q, images, tc.secret), tc.ts, signed(user.ClerkID), tc.body(user.ClerkID))
			if rr.Code != tc.wantCode {
				t.Fatalf("expected %d, got %d body=%s", tc.wantCode, rr.Code, rr.Body.String())
			}
			_, err := q.GetUserByClerkID(ctx, user.ClerkID)
			if gone := errors.Is(err, pgx.ErrNoRows); gone != tc.wantGone {
				t.Fatalf("user gone=%v, want %v", gone, tc.wantGone)
			}
		})
	}
}

func TestSaveEvent_RepeatReturnsSameSave(t *testing.T) {
	ctx, q := testutil.NewTx(t)
	r := newUserRouter(q)
	user := testutil.CreateUser(t, q, "")
	event := testutil.CreateEvent(t, q, testutil.EventOpts{})

	var bodies []string
	for range 2 {
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, testutil.WithClerkID(
			httptest.NewRequest(http.MethodPost, "/api/me/saved/"+uuid.UUID(event.ID.Bytes).String(), nil), user.ClerkID))
		if rr.Code != http.StatusCreated {
			t.Fatalf("expected 201, got %d body=%s", rr.Code, rr.Body.String())
		}
		bodies = append(bodies, rr.Body.String())
	}
	if bodies[0] != bodies[1] {
		t.Fatalf("repeat save returned a different row: %v", bodies)
	}
	if n, err := q.GetEventSaveCount(ctx, event.ID); err != nil || n != 1 {
		t.Fatalf("expected 1 save, got %d err=%v", n, err)
	}
}

func TestSaveEvent_MissingEventIs404(t *testing.T) {
	_, q := testutil.NewTx(t)
	user := testutil.CreateUser(t, q, "")
	rr := httptest.NewRecorder()
	newUserRouter(q).ServeHTTP(rr, testutil.WithClerkID(
		httptest.NewRequest(http.MethodPost, "/api/me/saved/"+uuid.NewString(), nil), user.ClerkID))
	if rr.Code != http.StatusNotFound {
		t.Fatalf("expected 404, got %d", rr.Code)
	}
}
