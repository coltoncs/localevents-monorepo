package notifier

import (
	"bytes"
	"encoding/json"
	"fmt"
	"net/http"
	"strconv"
	"sync"
	"time"

	"github.com/coltonsweeney/localevents/server/internal/metrics"
)

const (
	resendEndpoint = "https://api.resend.com/emails"

	// Resend rate-limits per account (10 requests/second at the time of
	// writing), not per sender. Pace a little under that so a burst from the
	// digest, planner and admin alerts together never trips it.
	resendInterval = time.Second / 8

	// Attempts per email, including the first. Only 429s are retried.
	resendMaxAttempts = 4

	// Used when a 429 carries no usable retry-after header; doubles per retry.
	resendRetryBase = time.Second

	// Upper bound on any single retry wait, so a bad header can't stall a run.
	resendMaxRetryWait = 30 * time.Second
)

// pacer spaces out request start times. Each caller reserves the next free
// slot under the lock and then sleeps until it, so concurrent callers queue up
// instead of firing together.
type pacer struct {
	mu       sync.Mutex
	interval time.Duration
	next     time.Time
}

func (p *pacer) wait() {
	p.mu.Lock()
	now := time.Now()
	slot := p.next
	if slot.Before(now) {
		slot = now
	}
	p.next = slot.Add(p.interval)
	p.mu.Unlock()
	time.Sleep(time.Until(slot))
}

// pause holds back every caller for at least d. Used after a 429, since the
// limit is account-wide and other senders would hit it too.
func (p *pacer) pause(d time.Duration) {
	p.mu.Lock()
	if until := time.Now().Add(d); until.After(p.next) {
		p.next = until
	}
	p.mu.Unlock()
}

// resendPacer is shared by every EmailSender in the process because they all
// use the same Resend API key.
var resendPacer = &pacer{interval: resendInterval}

type EmailSender struct {
	apiKey string
	from   string
	client *http.Client

	endpoint    string
	pacer       *pacer
	maxAttempts int
	retryBase   time.Duration
}

func NewEmailSender(apiKey, from string) *EmailSender {
	return &EmailSender{
		apiKey:      apiKey,
		from:        from,
		client:      metrics.NewInstrumentedClient("resend", 30*time.Second),
		endpoint:    resendEndpoint,
		pacer:       resendPacer,
		maxAttempts: resendMaxAttempts,
		retryBase:   resendRetryBase,
	}
}

type resendPayload struct {
	From    string   `json:"from"`
	To      []string `json:"to"`
	Subject string   `json:"subject"`
	HTML    string   `json:"html"`
}

// Send delivers one email through Resend. Calls are paced across all senders
// to stay under the account rate limit, and a 429 is retried after the wait
// Resend asks for. Other errors are returned immediately.
func (s *EmailSender) Send(to, subject, html string) error {
	body, err := json.Marshal(resendPayload{
		From:    s.from,
		To:      []string{to},
		Subject: subject,
		HTML:    html,
	})
	if err != nil {
		return fmt.Errorf("marshal email payload: %w", err)
	}

	var lastErr error
	for attempt := 1; attempt <= s.maxAttempts; attempt++ {
		s.pacer.wait()

		status, header, respBody, err := s.post(body)
		if err != nil {
			return err
		}
		if status < 400 {
			return nil
		}

		lastErr = fmt.Errorf("resend API error (%d): %s", status, respBody)
		if status != http.StatusTooManyRequests || attempt == s.maxAttempts {
			break
		}

		wait := retryDelay(header, attempt, s.retryBase)
		s.pacer.pause(wait)
	}
	return lastErr
}

func (s *EmailSender) post(body []byte) (int, http.Header, string, error) {
	req, err := http.NewRequest("POST", s.endpoint, bytes.NewReader(body))
	if err != nil {
		return 0, nil, "", fmt.Errorf("create email request: %w", err)
	}
	req.Header.Set("Authorization", "Bearer "+s.apiKey)
	req.Header.Set("Content-Type", "application/json")

	resp, err := s.client.Do(req)
	if err != nil {
		return 0, nil, "", fmt.Errorf("send email: %w", err)
	}
	defer resp.Body.Close()

	var respBody bytes.Buffer
	if resp.StatusCode >= 400 {
		respBody.ReadFrom(resp.Body)
	}
	return resp.StatusCode, resp.Header, respBody.String(), nil
}

// retryDelay picks how long to wait after a 429: Resend's retry-after header
// (whole seconds) when present, otherwise exponential backoff from base.
// Capped at resendMaxRetryWait.
func retryDelay(h http.Header, attempt int, base time.Duration) time.Duration {
	wait := base << (attempt - 1)
	if secs, err := strconv.Atoi(h.Get("Retry-After")); err == nil && secs >= 0 {
		wait = time.Duration(secs) * time.Second
	}
	if wait > resendMaxRetryWait {
		wait = resendMaxRetryWait
	}
	return wait
}
