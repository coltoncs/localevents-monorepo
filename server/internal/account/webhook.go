package account

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"errors"
	"net/http"
	"strconv"
	"strings"
	"time"
)

var (
	ErrWebhookSecret    = errors.New("webhook secret missing or malformed")
	ErrWebhookSignature = errors.New("invalid webhook signature")
)

// Limits how long a captured request could be replayed.
const webhookTolerance = 5 * time.Minute

// VerifyWebhook checks the Svix signature Clerk puts on its webhooks: an
// HMAC-SHA256 over "id.timestamp.body", keyed by the base64 part of the
// "whsec_..." secret. The header may list several space-separated signatures.
func VerifyWebhook(secret string, h http.Header, body []byte, now time.Time) error {
	key, err := base64.StdEncoding.DecodeString(strings.TrimPrefix(secret, "whsec_"))
	if err != nil || len(key) == 0 {
		return ErrWebhookSecret
	}

	id, stamp := h.Get("svix-id"), h.Get("svix-timestamp")
	secs, err := strconv.ParseInt(stamp, 10, 64)
	if id == "" || err != nil || now.Sub(time.Unix(secs, 0)).Abs() > webhookTolerance {
		return ErrWebhookSignature
	}

	mac := hmac.New(sha256.New, key)
	mac.Write([]byte(id + "." + stamp + "."))
	mac.Write(body)
	want := mac.Sum(nil)

	for _, entry := range strings.Fields(h.Get("svix-signature")) {
		encoded, ok := strings.CutPrefix(entry, "v1,")
		if !ok {
			continue
		}
		if got, err := base64.StdEncoding.DecodeString(encoded); err == nil && hmac.Equal(got, want) {
			return nil
		}
	}
	return ErrWebhookSignature
}
