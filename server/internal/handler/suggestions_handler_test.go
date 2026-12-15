package handler_test

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/coltonsweeney/localevents/server/internal/handler"
	"github.com/coltonsweeney/localevents/server/internal/store"
	"github.com/coltonsweeney/localevents/server/internal/testutil"
)

func newSuggestionRouter(q *store.Queries) http.Handler {
	r := chi.NewRouter()
	h := handler.NewSuggestionHandler(q, nil)
	r.Post("/api/suggestions", h.Create)
	return r
}

func TestSuggestionsCreate_RejectsUnknownTargetType(t *testing.T) {
	_, q := testutil.NewTx(t)
	r := newSuggestionRouter(q)

	user := testutil.CreateUser(t, q, "")
	body, _ := json.Marshal(map[string]any{
		"target_type":      "thingamajig",
		"target_id":        uuid.New().String(),
		"proposed_changes": map[string]any{"title": "x"},
	})
	req := testutil.WithClerkID(
		httptest.NewRequest(http.MethodPost, "/api/suggestions", bytes.NewReader(body)),
		user.ClerkID,
	)
	rr := httptest.NewRecorder()
	r.ServeHTTP(rr, req)

	if rr.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d body=%s", rr.Code, rr.Body.String())
	}
}

// Places were removed from the product, so place targets and delete actions
// (which only ever applied to places) must no longer be accepted.
func TestSuggestionsCreate_RejectsRemovedPlaceSuggestions(t *testing.T) {
	_, q := testutil.NewTx(t)
	r := newSuggestionRouter(q)
	user := testutil.CreateUser(t, q, "")
	event := testutil.CreateEvent(t, q, testutil.EventOpts{})

	cases := map[string]map[string]any{
		"place edit": {
			"target_type":      "place",
			"target_id":        uuid.New().String(),
			"proposed_changes": map[string]any{"name": "x"},
		},
		"place create": {
			"target_type":      "place",
			"action":           "create",
			"proposed_changes": map[string]any{"name": "x", "is_food": true, "latitude": 35.7, "longitude": -78.6},
		},
		"delete action": {
			"target_type":      "event",
			"target_id":        uuid.UUID(event.ID.Bytes).String(),
			"action":           "delete",
			"reason":           "gone",
			"proposed_changes": map[string]any{},
		},
	}
	for name, payload := range cases {
		t.Run(name, func(t *testing.T) {
			body, _ := json.Marshal(payload)
			req := testutil.WithClerkID(
				httptest.NewRequest(http.MethodPost, "/api/suggestions", bytes.NewReader(body)),
				user.ClerkID,
			)
			rr := httptest.NewRecorder()
			r.ServeHTTP(rr, req)

			if rr.Code != http.StatusBadRequest {
				t.Fatalf("expected 400, got %d body=%s", rr.Code, rr.Body.String())
			}
		})
	}
}

func TestSuggestionsCreate_EditEvent(t *testing.T) {
	_, q := testutil.NewTx(t)
	r := newSuggestionRouter(q)

	user := testutil.CreateUser(t, q, "")
	event := testutil.CreateEvent(t, q, testutil.EventOpts{Title: "Original"})

	body, _ := json.Marshal(map[string]any{
		"target_type":      "event",
		"target_id":        uuid.UUID(event.ID.Bytes).String(),
		"proposed_changes": map[string]any{"title": "Better Title"},
	})
	req := testutil.WithClerkID(
		httptest.NewRequest(http.MethodPost, "/api/suggestions", bytes.NewReader(body)),
		user.ClerkID,
	)
	rr := httptest.NewRecorder()
	r.ServeHTTP(rr, req)

	if rr.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d body=%s", rr.Code, rr.Body.String())
	}
}

func TestSuggestionsCreate_RejectsUnknownField(t *testing.T) {
	_, q := testutil.NewTx(t)
	r := newSuggestionRouter(q)

	user := testutil.CreateUser(t, q, "")
	event := testutil.CreateEvent(t, q, testutil.EventOpts{})

	body, _ := json.Marshal(map[string]any{
		"target_type":      "event",
		"target_id":        uuid.UUID(event.ID.Bytes).String(),
		"proposed_changes": map[string]any{"made_up_field": "x"},
	})
	req := testutil.WithClerkID(
		httptest.NewRequest(http.MethodPost, "/api/suggestions", bytes.NewReader(body)),
		user.ClerkID,
	)
	rr := httptest.NewRecorder()
	r.ServeHTTP(rr, req)

	if rr.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d body=%s", rr.Code, rr.Body.String())
	}
}
