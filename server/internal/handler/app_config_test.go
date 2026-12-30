package handler_test

import (
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/coltonsweeney/localevents/server/internal/handler"
)

func TestAppConfig_MinVersion(t *testing.T) {
	for setting, want := range map[string]string{
		"1.4.0":  "1.4.0",
		"1.10.2": "1.10.2",
		"":       "0.0.0",
		"1.4":    "0.0.0",
		"v1.4.0": "0.0.0",
		"latest": "0.0.0",
	} {
		rr := httptest.NewRecorder()
		handler.NewAppConfigHandler(setting, "2.0.0").Get(rr, httptest.NewRequest("GET", "/api/app-config", nil))
		if got := strings.TrimSpace(rr.Body.String()); got != `{"ios":{"min_version":"`+want+`"},"android":{"min_version":"2.0.0"}}` {
			t.Errorf("setting %q: got %s", setting, got)
		}
		rr = httptest.NewRecorder()
		handler.NewAppConfigHandler("2.0.0", setting).Get(rr, httptest.NewRequest("GET", "/api/app-config", nil))
		if got := strings.TrimSpace(rr.Body.String()); got != `{"ios":{"min_version":"2.0.0"},"android":{"min_version":"`+want+`"}}` {
			t.Errorf("Android setting %q: got %s", setting, got)
		}
	}
}
