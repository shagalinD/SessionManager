package middleware

import (
	"log/slog"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/shagalinD/session_manager/pkg/security"
)

func TestAuthMiddleware(t *testing.T) {
	secret := []byte("access-secret")
	logger := slog.New(slog.DiscardHandler)
	mw := &AuthMiddleware{Logger: logger, JWTAccessSecret: secret}

	t.Run("missing header", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/private", nil)
		rec := httptest.NewRecorder()

		mw.Auth(http.HandlerFunc(func(http.ResponseWriter, *http.Request) {
			t.Fatal("next handler should not be called")
		})).ServeHTTP(rec, req)

		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("status = %d, want 401", rec.Code)
		}
	})

	t.Run("invalid header", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/private", nil)
		req.Header.Set("Authorization", "Token abc")
		rec := httptest.NewRecorder()

		mw.Auth(http.NotFoundHandler()).ServeHTTP(rec, req)

		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("status = %d, want 401", rec.Code)
		}
	})

	t.Run("valid token", func(t *testing.T) {
		token, err := security.CreateAccessToken("user-7", secret)
		if err != nil {
			t.Fatalf("CreateAccessToken: %v", err)
		}

		req := httptest.NewRequest(http.MethodGet, "/private", nil)
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		called := false

		mw.Auth(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			called = true
			userID, ok := UserIDFromContext(r.Context())
			if !ok || userID != "user-7" {
				t.Fatalf("user id = %q, ok = %v", userID, ok)
			}
			w.WriteHeader(http.StatusNoContent)
		})).ServeHTTP(rec, req)

		if !called {
			t.Fatal("next handler was not called")
		}
		if rec.Code != http.StatusNoContent {
			t.Fatalf("status = %d, want 204", rec.Code)
		}
	})

	t.Run("wrong secret", func(t *testing.T) {
		token, err := security.CreateAccessToken("user-7", []byte("other-secret"))
		if err != nil {
			t.Fatalf("CreateAccessToken: %v", err)
		}
		req := httptest.NewRequest(http.MethodGet, "/private", nil)
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()

		mw.Auth(http.NotFoundHandler()).ServeHTTP(rec, req)

		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("status = %d, want 401", rec.Code)
		}
	})
}
