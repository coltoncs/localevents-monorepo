package notifier

import (
	"net/http"
	"net/http/httptest"
	"sync"
	"sync/atomic"
	"testing"
	"time"
)

// testSender points an EmailSender at srv with its own pacer, so tests don't
// share (or wait on) the process-wide Resend pacer.
func testSender(srv *httptest.Server, interval time.Duration) *EmailSender {
	return &EmailSender{
		apiKey:      "test",
		from:        "test@919events.com",
		client:      srv.Client(),
		endpoint:    srv.URL,
		pacer:       &pacer{interval: interval},
		maxAttempts: resendMaxAttempts,
		retryBase:   5 * time.Millisecond,
	}
}

func TestSendPacesConcurrentCalls(t *testing.T) {
	var mu sync.Mutex
	var starts []time.Time
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		starts = append(starts, time.Now())
		mu.Unlock()
		w.WriteHeader(http.StatusOK)
	}))
	defer srv.Close()

	const interval = 40 * time.Millisecond
	s := testSender(srv, interval)

	var wg sync.WaitGroup
	for i := 0; i < 5; i++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			if err := s.Send("a@example.com", "hi", "<p>hi</p>"); err != nil {
				t.Errorf("Send: %v", err)
			}
		}()
	}
	wg.Wait()

	if len(starts) != 5 {
		t.Fatalf("got %d requests, want 5", len(starts))
	}
	// Five slots spaced by interval span at least 4 intervals (minus jitter).
	if span := starts[len(starts)-1].Sub(starts[0]); span < 4*interval-10*time.Millisecond {
		t.Errorf("requests spanned %v, want >= ~%v", span, 4*interval)
	}
}

func TestSendRetries429ThenSucceeds(t *testing.T) {
	var calls atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if calls.Add(1) <= 2 {
			w.WriteHeader(http.StatusTooManyRequests)
			w.Write([]byte(`{"name":"rate_limit_exceeded"}`))
			return
		}
		w.WriteHeader(http.StatusOK)
	}))
	defer srv.Close()

	if err := testSender(srv, time.Millisecond).Send("a@example.com", "hi", "<p>hi</p>"); err != nil {
		t.Fatalf("Send: %v", err)
	}
	if got := calls.Load(); got != 3 {
		t.Errorf("got %d calls, want 3", got)
	}
}

func TestSendGivesUpAfterMaxAttempts(t *testing.T) {
	var calls atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		calls.Add(1)
		w.WriteHeader(http.StatusTooManyRequests)
	}))
	defer srv.Close()

	err := testSender(srv, time.Millisecond).Send("a@example.com", "hi", "<p>hi</p>")
	if err == nil {
		t.Fatal("Send succeeded, want error")
	}
	if got := calls.Load(); got != resendMaxAttempts {
		t.Errorf("got %d calls, want %d", got, resendMaxAttempts)
	}
}

func TestSendDoesNotRetryOtherErrors(t *testing.T) {
	var calls atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		calls.Add(1)
		w.WriteHeader(http.StatusUnprocessableEntity)
	}))
	defer srv.Close()

	if err := testSender(srv, time.Millisecond).Send("bad", "hi", "<p>hi</p>"); err == nil {
		t.Fatal("Send succeeded, want error")
	}
	if got := calls.Load(); got != 1 {
		t.Errorf("got %d calls, want 1", got)
	}
}

func TestRetryDelay(t *testing.T) {
	h := http.Header{}
	if got := retryDelay(h, 1, time.Second); got != time.Second {
		t.Errorf("no header, attempt 1: got %v, want 1s", got)
	}
	if got := retryDelay(h, 3, time.Second); got != 4*time.Second {
		t.Errorf("no header, attempt 3: got %v, want 4s", got)
	}
	h.Set("Retry-After", "2")
	if got := retryDelay(h, 3, time.Second); got != 2*time.Second {
		t.Errorf("Retry-After 2: got %v, want 2s", got)
	}
	h.Set("Retry-After", "3600")
	if got := retryDelay(h, 1, time.Second); got != resendMaxRetryWait {
		t.Errorf("Retry-After 3600: got %v, want cap %v", got, resendMaxRetryWait)
	}
}
