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
	trustedProxies    []*net.IPNet
}

func NewIPRateLimitMiddleware(requestsPerWindow int, window time.Duration, trustedProxyCIDRs []string) (*IPRateLimitMiddleware, error) {
	if requestsPerWindow < 1 {
		return nil, errors.New("requests per window must be positive")
	}
	if window <= 0 {
		return nil, errors.New("rate limit window must be positive")
	}

	trustedProxies := make([]*net.IPNet, 0, len(trustedProxyCIDRs))
	for _, entry := range trustedProxyCIDRs {
		entry = strings.TrimSpace(entry)
		if entry == "" {
			return nil, errors.New("trusted proxy CIDR must not be empty")
		}

		if ip := net.ParseIP(entry); ip != nil {
			bits := 128
			if ip.To4() != nil {
				bits = 32
			}
			entry = entry + "/" + strconv.Itoa(bits)
		}

		_, cidr, err := net.ParseCIDR(entry)
		if err != nil {
			return nil, errors.New("invalid trusted proxy CIDR " + entry + ": " + err.Error())
		}
		trustedProxies = append(trustedProxies, cidr)
	}

	return &IPRateLimitMiddleware{
		buckets:           make(map[string]*rateLimitBucket),
		requestsPerWindow: requestsPerWindow,
		window:            window,
		trustedProxies:    trustedProxies,
	}, nil
}

func (m *IPRateLimitMiddleware) Limit(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		allowed, retryAfter := m.allow(m.clientIP(r), time.Now())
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

// clientIP returns the address used to key the rate-limit bucket. The Go
// server is published only through Nginx, so forwarding headers are trusted
// exclusively when the direct peer matches a configured proxy address.
// Nginx overwrites X-Real-IP with $remote_addr, which prevents a client from
// choosing its own bucket by forging the header.
func (m *IPRateLimitMiddleware) clientIP(r *http.Request) string {
	peer := remoteHost(r.RemoteAddr)
	if !m.isTrustedProxy(peer) {
		return peer
	}

	if realIP := net.ParseIP(strings.TrimSpace(r.Header.Get("X-Real-IP"))); realIP != nil {
		return realIP.String()
	}

	// X-Forwarded-For is appended by every proxy in the chain. The last entry
	// is the one added by the trusted proxy we are talking to.
	forwarded := r.Header.Get("X-Forwarded-For")
	if forwarded == "" {
		return peer
	}
	hops := strings.Split(forwarded, ",")
	if forwardedIP := net.ParseIP(strings.TrimSpace(hops[len(hops)-1])); forwardedIP != nil {
		return forwardedIP.String()
	}
	return peer
}

func remoteHost(remoteAddr string) string {
	host, _, err := net.SplitHostPort(remoteAddr)
	if err != nil {
		return strings.Trim(remoteAddr, "[]")
	}
	return host
}

func (m *IPRateLimitMiddleware) isTrustedProxy(host string) bool {
	ip := net.ParseIP(host)
	if ip == nil {
		return false
	}

	for _, cidr := range m.trustedProxies {
		if cidr.Contains(ip) {
			return true
		}
	}
	return false
}
