package handler

import (
	"encoding/json"
	"net/http"
	"net/url"
	"regexp"
	"strings"

	"github.com/go-chi/chi/v5"

	"github.com/coltonsweeney/localevents/server/internal/middleware"
	"github.com/coltonsweeney/localevents/server/internal/notifier"
	"github.com/coltonsweeney/localevents/server/internal/store"
)

type DeviceHandler struct {
	queries *store.Queries
}

func NewDeviceHandler(q *store.Queries) *DeviceHandler {
	return &DeviceHandler{queries: q}
}

var (
	// Apple's tokens are hex, 64 digits today but documented as variable.
	appleTokenRegex = regexp.MustCompile(`^[0-9a-f]{64,200}$`)
	// Google doesn't document its tokens' format. Today they're about 150 of
	// these characters, and unlike Apple's, case matters.
	googleTokenRegex = regexp.MustCompile(`^[A-Za-z0-9_:.-]{20,1000}$`)
)

// Register links a phone to the signed-in user so it can receive pushes.
// The app calls it on every launch.
func (h *DeviceHandler) Register(w http.ResponseWriter, r *http.Request) {
	user, ok := h.user(w, r)
	if !ok {
		return
	}
	var req struct {
		Token string `json:"token"`
		// Left out by iPhone apps from before there was an Android one.
		Platform string `json:"platform"`
		// Only Apple has a separate server for development builds.
		Sandbox bool `json:"sandbox"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4<<10)).Decode(&req); err != nil {
		http.Error(w, `{"error":"invalid request body"}`, http.StatusBadRequest)
		return
	}
	token, valid := req.Token, false
	switch req.Platform {
	case "", notifier.PlatformIOS:
		req.Platform = notifier.PlatformIOS
		token = strings.ToLower(token)
		valid = appleTokenRegex.MatchString(token)
	case notifier.PlatformAndroid:
		req.Sandbox = false
		valid = googleTokenRegex.MatchString(token)
	default:
		http.Error(w, `{"error":"invalid platform"}`, http.StatusBadRequest)
		return
	}
	if !valid {
		http.Error(w, `{"error":"invalid device token"}`, http.StatusBadRequest)
		return
	}
	if err := h.queries.SaveDeviceToken(r.Context(), store.SaveDeviceTokenParams{
		Token: token, UserID: user.ID, Sandbox: req.Sandbox, Platform: req.Platform,
	}); err != nil {
		http.Error(w, `{"error":"failed to register device"}`, http.StatusInternalServerError)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

// Remove unlinks a phone, when its owner signs out.
func (h *DeviceHandler) Remove(w http.ResponseWriter, r *http.Request) {
	user, ok := h.user(w, r)
	if !ok {
		return
	}
	// Google's tokens contain a colon, which arrives escaped from some clients.
	token, err := url.PathUnescape(chi.URLParam(r, "token"))
	if err != nil {
		http.Error(w, `{"error":"invalid device token"}`, http.StatusBadRequest)
		return
	}
	// Only Apple's are stored in lowercase, and Google's are never plain hex.
	if lower := strings.ToLower(token); appleTokenRegex.MatchString(lower) {
		token = lower
	}
	if err := h.queries.DeleteUserDeviceToken(r.Context(), store.DeleteUserDeviceTokenParams{
		Token: token, UserID: user.ID,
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
