package handler

import (
	"encoding/json"
	"errors"
	"io"
	"log"
	"net/http"
	"time"

	clerkuser "github.com/clerk/clerk-sdk-go/v2/user"

	"github.com/coltonsweeney/localevents/server/internal/account"
	"github.com/coltonsweeney/localevents/server/internal/middleware"
)

type AccountHandler struct {
	deleter       *account.Deleter
	webhookSecret string
}

func NewAccountHandler(d *account.Deleter, webhookSecret string) *AccountHandler {
	return &AccountHandler{deleter: d, webhookSecret: webhookSecret}
}

// DeleteMe permanently deletes the signed-in user's data and Clerk account.
// The Clerk account goes last so that, if anything fails, the user can still
// sign in and try again.
func (h *AccountHandler) DeleteMe(w http.ResponseWriter, r *http.Request) {
	clerkID := middleware.GetClerkUserID(r.Context())
	if clerkID == "" {
		http.Error(w, `{"error":"unauthorized"}`, http.StatusUnauthorized)
		return
	}

	if err := h.deleter.DeleteData(r.Context(), clerkID); err != nil {
		log.Printf("delete account %s: %v", clerkID, err)
		http.Error(w, `{"error":"failed to delete account"}`, http.StatusInternalServerError)
		return
	}
	if _, err := clerkuser.Delete(r.Context(), clerkID); err != nil && !account.IsClerkNotFound(err) {
		log.Printf("delete account %s: clerk: %v", clerkID, err)
		http.Error(w, `{"error":"failed to delete account"}`, http.StatusBadGateway)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

// ClerkWebhook deletes our data when an account is deleted through Clerk
// itself (the web profile UI or the Clerk dashboard). A 5xx makes Clerk retry.
func (h *AccountHandler) ClerkWebhook(w http.ResponseWriter, r *http.Request) {
	body, err := io.ReadAll(http.MaxBytesReader(w, r.Body, 1<<20))
	if err != nil {
		http.Error(w, `{"error":"invalid request body"}`, http.StatusBadRequest)
		return
	}
	if err := account.VerifyWebhook(h.webhookSecret, r.Header, body, time.Now()); err != nil {
		if errors.Is(err, account.ErrWebhookSecret) {
			http.Error(w, `{"error":"webhook not configured"}`, http.StatusServiceUnavailable)
			return
		}
		http.Error(w, `{"error":"invalid signature"}`, http.StatusUnauthorized)
		return
	}

	var event struct {
		Type string `json:"type"`
		Data struct {
			ID string `json:"id"`
		} `json:"data"`
	}
	if err := json.Unmarshal(body, &event); err != nil {
		http.Error(w, `{"error":"invalid request body"}`, http.StatusBadRequest)
		return
	}
	if event.Type != "user.deleted" {
		w.WriteHeader(http.StatusNoContent)
		return
	}
	if event.Data.ID == "" {
		http.Error(w, `{"error":"missing user id"}`, http.StatusBadRequest)
		return
	}
	if err := h.deleter.DeleteData(r.Context(), event.Data.ID); err != nil {
		log.Printf("clerk webhook: delete %s: %v", event.Data.ID, err)
		http.Error(w, `{"error":"failed to delete user data"}`, http.StatusInternalServerError)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}
