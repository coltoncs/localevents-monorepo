package handler_test

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/go-chi/chi/v5"

	"github.com/coltonsweeney/localevents/server/internal/handler"
	"github.com/coltonsweeney/localevents/server/internal/testutil"
)

func TestDevices(t *testing.T) {
	ctx, q := testutil.NewTx(t)
	user := testutil.CreateUser(t, q, "")
	h := handler.NewDeviceHandler(q)
	r := chi.NewRouter()
	r.Post("/devices", h.Register)
	r.Delete("/devices/{token}", h.Remove)
	call := func(method, path, body string) int {
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, testutil.WithClerkID(httptest.NewRequest(method, path, strings.NewReader(body)), user.ClerkID))
		return rr.Code
	}

	apple := strings.Repeat("ab", 32)
	google := "fGh1_Jk:APA91b" + strings.Repeat("Xy-9", 32)
	for _, c := range []struct {
		name, body, token, platform string
		sandbox                     bool
		removeAs                    string
	}{
		{"iPhone app without a platform", `{"token":"` + strings.ToUpper(apple) + `","sandbox":true}`, apple, "ios", true, strings.ToUpper(apple)},
		{"iPhone", `{"token":"` + apple + `","platform":"ios"}`, apple, "ios", false, apple},
		{"Android", `{"token":"` + google + `","platform":"android","sandbox":true}`, google, "android", false, google},
		{"Android, removed with an escaped colon", `{"token":"` + google + `","platform":"android"}`, google, "android", false,
			strings.ReplaceAll(google, ":", "%3A")},
	} {
		if code := call("POST", "/devices", c.body); code != http.StatusNoContent {
			t.Errorf("%s: register got %d", c.name, code)
			continue
		}
		devices, err := q.ListDeviceTokens(ctx, user.ID)
		if err != nil {
			t.Fatal(err)
		}
		if len(devices) != 1 || devices[0].Token != c.token || devices[0].Platform != c.platform || devices[0].Sandbox != c.sandbox {
			t.Errorf("%s: stored %+v", c.name, devices)
		}
		call("DELETE", "/devices/"+c.removeAs, "")
		if devices, _ = q.ListDeviceTokens(ctx, user.ID); len(devices) != 0 {
			t.Fatalf("%s: not removed: %+v", c.name, devices)
		}
	}

	for _, body := range []string{
		`{"token":"` + google + `"}`,
		`{"token":"` + google + `","platform":"ios"}`,
		`{"token":"` + google + `","platform":"windows"}`,
		`{"token":"has spaces in the middle of it","platform":"android"}`,
		`{"token":"","platform":"android"}`,
	} {
		if code := call("POST", "/devices", body); code != http.StatusBadRequest {
			t.Errorf("%s: got %d, want 400", body, code)
		}
	}
}
