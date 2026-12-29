package handler_test

import (
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/coltonsweeney/localevents/server/internal/handler"
	"github.com/coltonsweeney/localevents/server/internal/store"
	"github.com/coltonsweeney/localevents/server/internal/testutil"
)

// Image IDs aren't secret, so knowing one must not be enough to delete the file.
// With no storage configured, reaching it would panic.
func TestDeleteImage_OnlyByItsOwner(t *testing.T) {
	ctx, q := testutil.NewTx(t)
	owner, other := testutil.CreateUser(t, q, ""), testutil.CreateUser(t, q, "")
	image, err := q.CreateImage(ctx, store.CreateImageParams{
		UserID: owner.ID, R2Key: "users/a/b.jpg", Url: "https://img.test/b.jpg", Filename: "b.jpg", ContentType: "image/jpeg",
	})
	if err != nil {
		t.Fatal(err)
	}
	r := chi.NewRouter()
	r.Delete("/api/images/{id}", handler.NewImageHandler(q, nil).Delete)
	req := httptest.NewRequest(http.MethodDelete, "/api/images/"+uuid.UUID(image.ID.Bytes).String(), nil)
	rr := httptest.NewRecorder()
	r.ServeHTTP(rr, testutil.WithClerkID(req, other.ClerkID))
	if rr.Code != http.StatusNotFound {
		t.Errorf("got %d, want 404", rr.Code)
	}
	if _, err := q.GetImage(ctx, image.ID); err != nil {
		t.Error("the image is gone")
	}
}
