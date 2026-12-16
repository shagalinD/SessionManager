package middleware

import (
	"net/http"
	"net/http/httptest"
	"testing"
	"time"
)

func TestIPRateLimitMiddlewareLimitsRequestsPerIP(t *testing.T) {
	limiter, err := NewIPRateLimitMiddleware(1, time.Minute, []string{"172.18.0.2/32"})
	if err != nil {
		t.Fatal(err)
	}

	handler := limiter.Limit(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusOK)
	}))

	// The peer is the trusted Nginx container; the client address arrives in
	// X-Real-IP.
	doRequest := func(remoteAddr, realIP string) *httptest.ResponseRecorder {
		req := httptest.NewRequest(http.MethodGet, "/", nil)
		req.RemoteAddr = remoteAddr
		req.Header.Set("X-Real-IP", realIP)
		recorder := httptest.NewRecorder()
		handler.ServeHTTP(recorder, req)
		return recorder
	}

	if got := doRequest("172.18.0.2:1234", "198.51.100.10").Code; got != http.StatusOK {
		t.Fatalf("first request status = %d, want %d", got, http.StatusOK)
	}
	if got := doRequest("172.18.0.2:5678", "198.51.100.10").Code; got != http.StatusTooManyRequests {
		t.Fatalf("second request from the same client status = %d, want %d", got, http.StatusTooManyRequests)
	}
	if got := doRequest("172.18.0.2:1234", "198.51.100.11").Code; got != http.StatusOK {
		t.Fatalf("request from a different client status = %d, want %d", got, http.StatusOK)
	}
}

func TestIPRateLimitMiddlewareIgnoresForwardingFromUntrustedPeer(t *testing.T) {
	limiter, err := NewIPRateLimitMiddleware(1, time.Minute, []string{"172.18.0.2/32"})
	if err != nil {
		t.Fatal(err)
	}

	handler := limiter.Limit(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusOK)
	}))

	doRequest := func(remoteAddr, realIP string) *httptest.ResponseRecorder {
		req := httptest.NewRequest(http.MethodGet, "/", nil)
		req.RemoteAddr = remoteAddr
		req.Header.Set("X-Real-IP", realIP)
		recorder := httptest.NewRecorder()
		handler.ServeHTTP(recorder, req)
		return recorder
	}

	// A direct public peer cannot rotate buckets by forging X-Real-IP.
	if got := doRequest("203.0.113.5:1234", "198.51.100.10").Code; got != http.StatusOK {
		t.Fatalf("first direct request status = %d, want %d", got, http.StatusOK)
	}
	if got := doRequest("203.0.113.5:5678", "198.51.100.11").Code; got != http.StatusTooManyRequests {
		t.Fatalf("second direct request status = %d, want %d", got, http.StatusTooManyRequests)
	}

	// Another container on the private network is not automatically trusted.
	if got := doRequest("172.18.0.3:1234", "198.51.100.20").Code; got != http.StatusOK {
		t.Fatalf("first request from another private peer status = %d, want %d", got, http.StatusOK)
	}
	if got := doRequest("172.18.0.3:5678", "198.51.100.21").Code; got != http.StatusTooManyRequests {
		t.Fatalf("second request from another private peer status = %d, want %d", got, http.StatusTooManyRequests)
	}
}

func TestIPRateLimitMiddlewareRefillsTokens(t *testing.T) {
	limiter, err := NewIPRateLimitMiddleware(1, 20*time.Millisecond, nil)
	if err != nil {
		t.Fatal(err)
	}

	handler := limiter.Limit(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusOK)
	}))
	doRequest := func() *httptest.ResponseRecorder {
		req := httptest.NewRequest(http.MethodGet, "/", nil)
		req.RemoteAddr = "192.0.2.1:1234"
		recorder := httptest.NewRecorder()
		handler.ServeHTTP(recorder, req)
		return recorder
	}

	doRequest()
	if got := doRequest(); got.Code != http.StatusTooManyRequests || got.Header().Get("Retry-After") == "" {
		t.Fatalf("limited response = status %d, Retry-After %q; want 429 and Retry-After", got.Code, got.Header().Get("Retry-After"))
	}

	time.Sleep(25 * time.Millisecond)
	if got := doRequest(); got.Code != http.StatusOK {
		t.Fatalf("request after refill status = %d, want %d", got.Code, http.StatusOK)
	}
}

func TestNewIPRateLimitMiddlewareValidatesConfiguration(t *testing.T) {
	if _, err := NewIPRateLimitMiddleware(0, time.Minute, nil); err == nil {
		t.Fatal("expected error for non-positive request limit")
	}
	if _, err := NewIPRateLimitMiddleware(1, 0, nil); err == nil {
		t.Fatal("expected error for non-positive window")
	}
	if _, err := NewIPRateLimitMiddleware(1, time.Minute, []string{"not-an-ip"}); err == nil {
		t.Fatal("expected error for invalid trusted proxy CIDR")
	}
}
