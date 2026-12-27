// Package account removes a person's data when their account is deleted.
package account

import (
	"context"
	"errors"
	"fmt"
	"net/http"

	"github.com/clerk/clerk-sdk-go/v2"

	"github.com/coltonsweeney/localevents/server/internal/store"
)

// ImageStore is the part of R2 that holds user uploads.
type ImageStore interface {
	PublicURL() string
	DeletePrefix(ctx context.Context, prefix string) error
}

type Deleter struct {
	queries *store.Queries
	images  ImageStore // nil when R2 isn't configured
}

func NewDeleter(q *store.Queries, images ImageStore) *Deleter {
	return &Deleter{queries: q, images: images}
}

// DeleteData removes everything we hold about a user except their Clerk
// account. Events they posted stay up, without their name or uploaded images.
//
// Every step is safe to repeat and the user row goes last, so after an error
// the caller can simply try again. Deleting an unknown user is not an error.
func (d *Deleter) DeleteData(ctx context.Context, clerkID string) error {
	if clerkID == "" {
		return errors.New("empty clerk ID")
	}
	if d.images != nil {
		// Matches the keys minted by ImageHandler.Presign. Deleting by prefix
		// also catches uploads that were never confirmed.
		prefix := fmt.Sprintf("users/%s/", clerkID)
		if err := d.images.DeletePrefix(ctx, prefix); err != nil {
			return fmt.Errorf("delete images: %w", err)
		}
		if err := d.queries.ClearEventImagesByURLPrefix(ctx, d.images.PublicURL()+"/"+prefix); err != nil {
			return fmt.Errorf("clear event images: %w", err)
		}
	}
	if err := d.queries.DeleteAuthorApplicationsByClerkID(ctx, clerkID); err != nil {
		return fmt.Errorf("delete author applications: %w", err)
	}
	if err := d.queries.DeleteUserByClerkID(ctx, clerkID); err != nil {
		return fmt.Errorf("delete user: %w", err)
	}
	return nil
}

// IsClerkNotFound reports whether a Clerk API error means the user is gone.
func IsClerkNotFound(err error) bool {
	var apiErr *clerk.APIErrorResponse
	return errors.As(err, &apiErr) && apiErr.HTTPStatusCode == http.StatusNotFound
}
