package handler

import (
	"log"
	"net/http"
	"regexp"
)

var appVersionRegex = regexp.MustCompile(`^\d+\.\d+\.\d+$`)

// AppConfigHandler tells installed apps which versions still work, so one that
// is too old for the API can ask to be updated instead of failing oddly.
type AppConfigHandler struct {
	iosMinVersion string
}

// NewAppConfigHandler falls back to 0.0.0 (every version allowed) if the
// setting isn't x.y.z, so that a typo can't lock people out of the app.
func NewAppConfigHandler(iosMinVersion string) *AppConfigHandler {
	if !appVersionRegex.MatchString(iosMinVersion) {
		log.Printf("IOS_MIN_VERSION %q is not x.y.z; allowing every app version", iosMinVersion)
		iosMinVersion = "0.0.0"
	}
	return &AppConfigHandler{iosMinVersion: iosMinVersion}
}

type appPlatformConfig struct {
	MinVersion string `json:"min_version"`
}

type appConfigResponse struct {
	IOS appPlatformConfig `json:"ios"`
}

func (h *AppConfigHandler) Get(w http.ResponseWriter, r *http.Request) {
	writeJSON(w, appConfigResponse{IOS: appPlatformConfig{MinVersion: h.iosMinVersion}})
}
