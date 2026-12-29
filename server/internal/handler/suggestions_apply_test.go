package handler

import (
	"net/http/httptest"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgtype"

	"github.com/coltonsweeney/localevents/server/internal/store"
	"github.com/coltonsweeney/localevents/server/internal/testutil"
)

func TestApplyEventChanges_Venue(t *testing.T) {
	ctx, q := testutil.NewTx(t)
	h := NewSuggestionHandler(q, nil)
	text := func(s string) pgtype.Text { return pgtype.Text{String: s, Valid: true} }

	venue, err := q.CreateVenue(ctx, store.CreateVenueParams{Name: "Old Hall", Latitude: 35.9, Longitude: -78.8})
	if err != nil {
		t.Fatal(err)
	}
	event, err := q.CreateEvent(ctx, store.CreateEventParams{
		Source: "user", Title: "Show", Genre: []string{"Rock"}, VenueName: text("Old Hall"), VenueID: venue.ID, Latitude: 35.9, Longitude: -78.8,
		StartTime: pgtype.Timestamptz{Time: time.Now().Add(time.Hour), Valid: true},
	})
	if err != nil {
		t.Fatal(err)
	}
	apply := func(changes map[string]any) store.Event {
		t.Helper()
		if err := h.applyEventChanges(httptest.NewRequest("POST", "/", nil), event.ID, changes); err != nil {
			t.Fatal(err)
		}
		updated, err := q.GetEvent(ctx, event.ID)
		if err != nil {
			t.Fatal(err)
		}
		return updated
	}

	// A corrected name keeps the venue's page.
	if got := apply(map[string]any{"venue_name": "The Old Hall"}); got.VenueID != venue.ID {
		t.Error("a corrected name changed the venue")
	}

	moved := apply(map[string]any{"venue_name": "New Hall", "address": "2 Main St", "latitude": 35.8, "longitude": -78.7})
	if moved.VenueID == venue.ID || !moved.VenueID.Valid {
		t.Fatal("the event still links to the old venue")
	}
	newVenue, err := q.GetVenue(ctx, moved.VenueID)
	if err != nil || newVenue.Name != "New Hall" {
		t.Errorf("linked to %q, %v", newVenue.Name, err)
	}
	if moved.Title != "Show" {
		t.Errorf("title changed to %q", moved.Title)
	}
	if len(moved.Genre) != 1 || moved.Genre[0] != "Rock" {
		t.Errorf("genre changed to %v", moved.Genre)
	}
}

func TestNumericFromFloat(t *testing.T) {
	for price, cents := range map[float64]int64{19.99: 1999, 25: 2500, 0.29: 29} {
		if got := numericFromFloat(&price); got.Int.Int64() != cents || got.Exp != -2 {
			t.Errorf("%v became %v cents", price, got.Int)
		}
	}
}
