package handler

import (
	"context"
	"encoding/json"
	"net/http"

	"github.com/coltonsweeney/localevents/server/internal/middleware"
	"github.com/coltonsweeney/localevents/server/internal/notifier"
	"github.com/coltonsweeney/localevents/server/internal/store"
)

type DigestHandler struct {
	runner  *notifier.Runner
	queries *store.Queries
}

func NewDigestHandler(runner *notifier.Runner, q *store.Queries) *DigestHandler {
	return &DigestHandler{runner: runner, queries: q}
}

func (h *DigestHandler) Trigger(w http.ResponseWriter, r *http.Request) {
	if h.runner == nil {
		http.Error(w, `{"error":"digest not configured"}`, http.StatusServiceUnavailable)
		return
	}

	go h.runner.Run(context.Background())

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]string{"status": "digest triggered"})
}

// TestPush sends a notification to the signed-in admin's own phones.
func (h *DigestHandler) TestPush(w http.ResponseWriter, r *http.Request) {
	if h.runner == nil || len(h.runner.Push) == 0 {
		http.Error(w, `{"error":"push is not configured"}`, http.StatusServiceUnavailable)
		return
	}
	user, err := h.queries.GetUserByClerkID(r.Context(), middleware.GetClerkUserID(r.Context()))
	if err != nil {
		http.Error(w, `{"error":"user not found"}`, http.StatusNotFound)
		return
	}
	result, err := h.runner.SendTestPush(r.Context(), user.ID)
	if err != nil {
		http.Error(w, `{"error":"failed to list devices"}`, http.StatusInternalServerError)
		return
	}
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(result)
}
