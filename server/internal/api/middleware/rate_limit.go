package middleware

import (
	"encoding/json"
	"errors"
	"math"
	"net"
	"net/http"
	"strconv"
	"strings"
	"sync"
	"time"
)

type rateLimitBucket struct {
	tokens     float64
	lastRefill time.Time
	lastSeen   time.Time
}

type IPRateLimitMiddleware struct {
	mu                sync.Mutex
	buckets           map[string]*rateLimitBucket
	requestsPerWindow int
	window            time.Duration
	lastCleanup       time.Time
}

func NewIPRateLimitMiddleware(requestsPerWindow int, window time.Duration) (*IPRateLimitMiddleware, error) {
	if requestsPerWindow < 1 {
		return nil, errors.New("requests per window must be positive")
	}
	if window <= 0 {
		return nil, errors.New("rate limit window must be positive")
	}

	return &IPRateLimitMiddleware{
		buckets:           make(map[string]*rateLimitBucket),
		requestsPerWindow: requestsPerWindow,
		window:            window,
	}, nil
}

func (m *IPRateLimitMiddleware) Limit(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		allowed, retryAfter := m.allow(clientIP(r), time.Now())
		if !allowed {
			w.Header().Set("Content-Type", "application/json")
			w.Header().Set("Retry-After", strconv.Itoa(retryAfter))
			w.WriteHeader(http.StatusTooManyRequests)
			_ = json.NewEncoder(w).Encode(errorResponse{Error: "rate limit exceeded"})
			return
		}

		next.ServeHTTP(w, r)
	})
}

func (m *IPRateLimitMiddleware) allow(ip string, now time.Time) (bool, int) {
	m.mu.Lock()
	defer m.mu.Unlock()

	if now.Sub(m.lastCleanup) >= m.window {
		for clientIP, bucket := range m.buckets {
			if now.Sub(bucket.lastSeen) >= m.window {
				delete(m.buckets, clientIP)
			}
		}
		m.lastCleanup = now
	}

	bucket, ok := m.buckets[ip]
	if !ok {
		bucket = &rateLimitBucket{
			tokens:     float64(m.requestsPerWindow),
			lastRefill: now,
			lastSeen:   now,
		}
		m.buckets[ip] = bucket
	} else {
		refillRate := float64(m.requestsPerWindow) / m.window.Seconds()
		bucket.tokens = math.Min(float64(m.requestsPerWindow), bucket.tokens+now.Sub(bucket.lastRefill).Seconds()*refillRate)
		bucket.lastRefill = now
		bucket.lastSeen = now
	}

	if bucket.tokens >= 1 {
		bucket.tokens--
		return true, 0
	}

	refillRate := float64(m.requestsPerWindow) / m.window.Seconds()
	return false, int(math.Ceil((1 - bucket.tokens) / refillRate))
}

func clientIP(r *http.Request) string {
	host, _, err := net.SplitHostPort(r.RemoteAddr)
	if err != nil {
		host = strings.Trim(r.RemoteAddr, "[]")
	}
	return host
}
