package handler

import (
	"encoding/json"
	"errors"
	"log"
	"net/http"
	"strings"

	"github.com/clerk/clerk-sdk-go/v2"
	clerkuser "github.com/clerk/clerk-sdk-go/v2/user"
	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgtype"

	"github.com/coltonsweeney/localevents/server/internal/account"
	"github.com/coltonsweeney/localevents/server/internal/middleware"
	"github.com/coltonsweeney/localevents/server/internal/store"
)

type UserHandler struct {
	queries *store.Queries
}

func NewUserHandler(q *store.Queries) *UserHandler {
	return &UserHandler{queries: q}
}

// meResponse adds the role, which only Clerk stores, so that the iOS app knows
// whether to offer posting events. It's just for display: every request that
// needs a role checks it again.
type meResponse struct {
	store.User
	Role middleware.Role
}

func (h *UserHandler) GetMe(w http.ResponseWriter, r *http.Request) {
	clerkID := middleware.GetClerkUserID(r.Context())
	if clerkID == "" {
		http.Error(w, `{"error":"unauthorized"}`, http.StatusUnauthorized)
		return
	}

	// Fetch the latest email and display name from Clerk so edits made in the
	// Clerk profile UI are reflected in our denormalized columns on next load.
	var email pgtype.Text
	var username pgtype.Text
	role := middleware.RoleUser
	cu, err := clerkuser.Get(r.Context(), clerkID)
	if account.IsClerkNotFound(err) {
		// The account was deleted but this session token hasn't expired yet.
		// Stop here, or the upsert below would bring the row back.
		http.Error(w, `{"error":"unauthorized"}`, http.StatusUnauthorized)
		return
	}
	if err == nil {
		role = middleware.RoleOf(cu)
		if cu.PrimaryEmailAddressID != nil {
			for _, ea := range cu.EmailAddresses {
				if ea.ID == *cu.PrimaryEmailAddressID {
					email = pgtype.Text{String: ea.EmailAddress, Valid: true}
					break
				}
			}
		}
		if name := clerkDisplayName(cu); name != "" {
			username = pgtype.Text{String: name, Valid: true}
		}
	}

	user, err := h.queries.UpsertUser(r.Context(), store.UpsertUserParams{
		ClerkID:  clerkID,
		Email:    email,
		Username: username,
	})
	if err != nil {
		http.Error(w, `{"error":"failed to get user"}`, http.StatusInternalServerError)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(meResponse{User: user, Role: role})
}

// clerkDisplayName derives a display name from a Clerk user, preferring the
// username, then falling back to the full name. Returns "" if neither is set.
func clerkDisplayName(cu *clerk.User) string {
	if cu == nil {
		return ""
	}
	if cu.Username != nil && strings.TrimSpace(*cu.Username) != "" {
		return strings.TrimSpace(*cu.Username)
	}
	var parts []string
	if cu.FirstName != nil && strings.TrimSpace(*cu.FirstName) != "" {
		parts = append(parts, strings.TrimSpace(*cu.FirstName))
	}
	if cu.LastName != nil && strings.TrimSpace(*cu.LastName) != "" {
		parts = append(parts, strings.TrimSpace(*cu.LastName))
	}
	return strings.Join(parts, " ")
}

type updateSettingsRequest struct {
	DefaultLatitude    *float64 `json:"default_latitude"`
	DefaultLongitude   *float64 `json:"default_longitude"`
	DefaultRadiusMiles *int32   `json:"default_radius_miles"`
}

func (h *UserHandler) UpdateMe(w http.ResponseWriter, r *http.Request) {
	clerkID := middleware.GetClerkUserID(r.Context())
	if clerkID == "" {
		http.Error(w, `{"error":"unauthorized"}`, http.StatusUnauthorized)
		return
	}

	var req updateSettingsRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		http.Error(w, `{"error":"invalid request body"}`, http.StatusBadRequest)
		return
	}

	user, err := h.queries.GetUserByClerkID(r.Context(), clerkID)
	if err != nil {
		http.Error(w, `{"error":"user not found"}`, http.StatusNotFound)
		return
	}

	var lat pgtype.Float8
	if req.DefaultLatitude != nil {
		lat = pgtype.Float8{Float64: *req.DefaultLatitude, Valid: true}
	}
	var lng pgtype.Float8
	if req.DefaultLongitude != nil {
		lng = pgtype.Float8{Float64: *req.DefaultLongitude, Valid: true}
	}
	var radius pgtype.Int4
	if req.DefaultRadiusMiles != nil {
		radius = pgtype.Int4{Int32: *req.DefaultRadiusMiles, Valid: true}
	}

	updated, err := h.queries.UpdateUserSettings(r.Context(), store.UpdateUserSettingsParams{
		ID:                 user.ID,
		DefaultLatitude:    lat,
		DefaultLongitude:   lng,
		DefaultRadiusMiles: radius,
	})
	if err != nil {
		http.Error(w, `{"error":"failed to update settings"}`, http.StatusInternalServerError)
		return
	}

	// The settings are saved, so a failed lookup only means a plain user.
	role, _ := middleware.GetUserRole(r.Context(), clerkID)

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(meResponse{User: updated, Role: role})
}

func (h *UserHandler) ListMyEvents(w http.ResponseWriter, r *http.Request) {
	clerkID := middleware.GetClerkUserID(r.Context())
	if clerkID == "" {
		http.Error(w, `{"error":"unauthorized"}`, http.StatusUnauthorized)
		return
	}

	user, err := h.queries.GetUserByClerkID(r.Context(), clerkID)
	if err != nil {
		http.Error(w, `{"error":"user not found"}`, http.StatusNotFound)
		return
	}

	events, err := h.queries.ListEventsBySubmitter(r.Context(), user.ID)
	if err != nil {
		http.Error(w, `{"error":"failed to list events"}`, http.StatusInternalServerError)
		return
	}

	if events == nil {
		events = []store.Event{}
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(events)
}

func (h *UserHandler) ListSaved(w http.ResponseWriter, r *http.Request) {
	clerkID := middleware.GetClerkUserID(r.Context())
	if clerkID == "" {
		http.Error(w, `{"error":"unauthorized"}`, http.StatusUnauthorized)
		return
	}

	user, err := h.queries.GetUserByClerkID(r.Context(), clerkID)
	if err != nil {
		http.Error(w, `{"error":"user not found"}`, http.StatusNotFound)
		return
	}

	events, err := h.queries.ListSavedEvents(r.Context(), user.ID)
	if err != nil {
		http.Error(w, `{"error":"failed to list saved events"}`, http.StatusInternalServerError)
		return
	}

	if events == nil {
		events = []store.Event{}
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(events)
}

func (h *UserHandler) SaveEvent(w http.ResponseWriter, r *http.Request) {
	clerkID := middleware.GetClerkUserID(r.Context())
	if clerkID == "" {
		http.Error(w, `{"error":"unauthorized"}`, http.StatusUnauthorized)
		return
	}

	eventIDStr := chi.URLParam(r, "eventId")
	eventID, err := uuid.Parse(eventIDStr)
	if err != nil {
		http.Error(w, `{"error":"invalid event id"}`, http.StatusBadRequest)
		return
	}

	user, err := h.queries.GetUserByClerkID(r.Context(), clerkID)
	if err != nil {
		http.Error(w, `{"error":"user not found"}`, http.StatusNotFound)
		return
	}

	saved, err := h.queries.SaveEvent(r.Context(), store.SaveEventParams{
		UserID:  user.ID,
		EventID: pgtype.UUID{Bytes: eventID, Valid: true},
	})
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == "23503" {
		// Past events are deleted, so a stale page or app can ask for one.
		http.Error(w, `{"error":"event not found"}`, http.StatusNotFound)
		return
	}
	if err != nil {
		http.Error(w, `{"error":"failed to save event"}`, http.StatusInternalServerError)
		return
	}

	// Flag the user's preference vector for nightly recompute. Best-effort,
	// but log failures so silent drift between saved_events and the recs
	// pipeline is visible.
	if err := h.queries.EnsureUserPreferences(r.Context(), user.ID); err != nil {
		log.Printf("save event: ensure user preferences %s: %v", user.ID.Bytes, err)
	}
	if err := h.queries.MarkUserPreferencesStale(r.Context(), user.ID); err != nil {
		log.Printf("save event: mark user preferences stale %s: %v", user.ID.Bytes, err)
	}

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
	json.NewEncoder(w).Encode(saved)
}

func (h *UserHandler) UnsaveEvent(w http.ResponseWriter, r *http.Request) {
	clerkID := middleware.GetClerkUserID(r.Context())
	if clerkID == "" {
		http.Error(w, `{"error":"unauthorized"}`, http.StatusUnauthorized)
		return
	}

	eventIDStr := chi.URLParam(r, "eventId")
	eventID, err := uuid.Parse(eventIDStr)
	if err != nil {
		http.Error(w, `{"error":"invalid event id"}`, http.StatusBadRequest)
		return
	}

	user, err := h.queries.GetUserByClerkID(r.Context(), clerkID)
	if err != nil {
		http.Error(w, `{"error":"user not found"}`, http.StatusNotFound)
		return
	}

	if err := h.queries.UnsaveEvent(r.Context(), store.UnsaveEventParams{
		UserID:  user.ID,
		EventID: pgtype.UUID{Bytes: eventID, Valid: true},
	}); err != nil {
		http.Error(w, `{"error":"failed to unsave event"}`, http.StatusInternalServerError)
		return
	}

	if err := h.queries.EnsureUserPreferences(r.Context(), user.ID); err != nil {
		log.Printf("unsave event: ensure user preferences %s: %v", user.ID.Bytes, err)
	}
	if err := h.queries.MarkUserPreferencesStale(r.Context(), user.ID); err != nil {
		log.Printf("unsave event: mark user preferences stale %s: %v", user.ID.Bytes, err)
	}

	w.WriteHeader(http.StatusNoContent)
}
