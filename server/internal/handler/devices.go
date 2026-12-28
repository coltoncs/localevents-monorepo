package handler

import (
	"encoding/json"
	"net/http"
	"regexp"
	"strings"

	"github.com/go-chi/chi/v5"

	"github.com/coltonsweeney/localevents/server/internal/middleware"
	"github.com/coltonsweeney/localevents/server/internal/store"
)

type DeviceHandler struct {
	queries *store.Queries
}

func NewDeviceHandler(q *store.Queries) *DeviceHandler {
	return &DeviceHandler{queries: q}
}

// Apple's tokens are hex, 64 digits today but documented as variable.
var deviceTokenRegex = regexp.MustCompile(`^[0-9a-f]{64,200}$`)

// Register links an iPhone to the signed-in user so it can receive pushes.
// The app calls it on every launch.
func (h *DeviceHandler) Register(w http.ResponseWriter, r *http.Request) {
	user, ok := h.user(w, r)
	if !ok {
		return
	}
	var req struct {
		Token   string `json:"token"`
		Sandbox bool   `json:"sandbox"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1<<10)).Decode(&req); err != nil {
		http.Error(w, `{"error":"invalid request body"}`, http.StatusBadRequest)
		return
	}
	token := strings.ToLower(req.Token)
	if !deviceTokenRegex.MatchString(token) {
		http.Error(w, `{"error":"invalid device token"}`, http.StatusBadRequest)
		return
	}
	if err := h.queries.SaveDeviceToken(r.Context(), store.SaveDeviceTokenParams{
		Token: token, UserID: user.ID, Sandbox: req.Sandbox,
	}); err != nil {
		http.Error(w, `{"error":"failed to register device"}`, http.StatusInternalServerError)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

// Remove unlinks an iPhone, when its owner signs out.
func (h *DeviceHandler) Remove(w http.ResponseWriter, r *http.Request) {
	user, ok := h.user(w, r)
	if !ok {
		return
	}
	if err := h.queries.DeleteUserDeviceToken(r.Context(), store.DeleteUserDeviceTokenParams{
		Token: strings.ToLower(chi.URLParam(r, "token")), UserID: user.ID,
	}); err != nil {
		http.Error(w, `{"error":"failed to remove device"}`, http.StatusInternalServerError)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

func (h *DeviceHandler) user(w http.ResponseWriter, r *http.Request) (store.User, bool) {
	clerkID := middleware.GetClerkUserID(r.Context())
	if clerkID == "" {
		http.Error(w, `{"error":"unauthorized"}`, http.StatusUnauthorized)
		return store.User{}, false
	}
	user, err := h.queries.GetUserByClerkID(r.Context(), clerkID)
	if err != nil {
		http.Error(w, `{"error":"user not found"}`, http.StatusNotFound)
		return store.User{}, false
	}
	return user, true
}
