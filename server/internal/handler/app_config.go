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
	response appConfigResponse
}

// NewAppConfigHandler falls back to 0.0.0 (every version allowed) if the
// setting isn't x.y.z, so that a typo can't lock people out of the app.
func NewAppConfigHandler(iosMinVersion, androidMinVersion string) *AppConfigHandler {
	return &AppConfigHandler{response: appConfigResponse{
		IOS:     appPlatformConfig{MinVersion: checkedVersion("IOS_MIN_VERSION", iosMinVersion)},
		Android: appPlatformConfig{MinVersion: checkedVersion("ANDROID_MIN_VERSION", androidMinVersion)},
	}}
}

func checkedVersion(setting, version string) string {
	if !appVersionRegex.MatchString(version) {
		log.Printf("%s %q is not x.y.z; allowing every app version", setting, version)
		return "0.0.0"
	}
	return version
}

type appPlatformConfig struct {
	MinVersion string `json:"min_version"`
}

type appConfigResponse struct {
	IOS     appPlatformConfig `json:"ios"`
	Android appPlatformConfig `json:"android"`
}

func (h *AppConfigHandler) Get(w http.ResponseWriter, r *http.Request) {
	writeJSON(w, h.response)
}
