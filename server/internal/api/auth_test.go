package api

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/shagalinD/session_manager/pkg/apperrors"
)

type fakeAuthService struct {
	access   string
	refresh  string
	err      error
	email    string
	password string
	token    string
}

func (f *fakeAuthService) Register(_ context.Context, email, password string) (string, string, error) {
	f.email = email
	f.password = password
	return f.access, f.refresh, f.err
}

func (f *fakeAuthService) Login(_ context.Context, email, password string) (string, string, error) {
	f.email = email
	f.password = password
	return f.access, f.refresh, f.err
}

func (f *fakeAuthService) RefreshTokens(_ context.Context, refreshToken string) (string, string, error) {
	f.token = refreshToken
	return f.access, f.refresh, f.err
}

func TestRegister(t *testing.T) {
	t.Run("invalid json", func(t *testing.T) {
		handler := &AuthHandler{S: &fakeAuthService{}, Logger: testLogger()}
		req := httptest.NewRequest(http.MethodPost, "/v1/auth/register", strings.NewReader("{"))
		rec := httptest.NewRecorder()

		handler.Register(rec, req)

		if rec.Code != http.StatusBadRequest {
			t.Fatalf("status = %d, want 400", rec.Code)
		}
	})

	t.Run("success", func(t *testing.T) {
		service := &fakeAuthService{access: "access-token", refresh: "refresh-token"}
		handler := &AuthHandler{S: service, Logger: testLogger()}
		req := httptest.NewRequest(http.MethodPost, "/v1/auth/register", strings.NewReader(`{"email":"a@b.c","password":"secret"}`))
		rec := httptest.NewRecorder()

		handler.Register(rec, req)

		if rec.Code != http.StatusCreated {
			t.Fatalf("status = %d, body = %s", rec.Code, rec.Body.String())
		}
		if service.email != "a@b.c" || service.password != "secret" {
			t.Fatalf("service received email %q password %q", service.email, service.password)
		}

		var body struct {
			AccessToken  string `json:"access_token"`
			RefreshToken string `json:"refresh_token"`
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
			t.Fatalf("decode: %v", err)
		}
		if body.AccessToken != "access-token" || body.RefreshToken != "refresh-token" {
			t.Fatalf("body = %+v", body)
		}
	})

	t.Run("conflict", func(t *testing.T) {
		handler := &AuthHandler{
			S:      &fakeAuthService{err: &apperrors.Errors{Code: apperrors.ConflictError, Message: "email already exists"}},
			Logger: testLogger(),
		}
		req := httptest.NewRequest(http.MethodPost, "/v1/auth/register", strings.NewReader(`{"email":"a@b.c","password":"secret"}`))
		rec := httptest.NewRecorder()

		handler.Register(rec, req)

		if rec.Code != http.StatusConflict {
			t.Fatalf("status = %d, body = %s", rec.Code, rec.Body.String())
		}
	})
}

func TestLoginAndRefresh(t *testing.T) {
	t.Run("login unauthorized", func(t *testing.T) {
		handler := &AuthHandler{
			S:      &fakeAuthService{err: &apperrors.Errors{Code: apperrors.InvalidCredentialsError, Message: "invalid credentials"}},
			Logger: testLogger(),
		}
		req := httptest.NewRequest(http.MethodPost, "/v1/auth/login", strings.NewReader(`{"email":"a@b.c","password":"bad"}`))
		rec := httptest.NewRecorder()

		handler.Login(rec, req)

		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("status = %d, body = %s", rec.Code, rec.Body.String())
		}
	})

	t.Run("refresh success", func(t *testing.T) {
		service := &fakeAuthService{access: "new-access", refresh: "new-refresh"}
		handler := &AuthHandler{S: service, Logger: testLogger()}
		req := httptest.NewRequest(http.MethodPost, "/v1/auth/refresh", strings.NewReader(`{"refresh_token":"old-refresh"}`))
		rec := httptest.NewRecorder()

		handler.RefreshTokens(rec, req)

		if rec.Code != http.StatusOK {
			t.Fatalf("status = %d, body = %s", rec.Code, rec.Body.String())
		}
		if service.token != "old-refresh" {
			t.Fatalf("refresh token = %q", service.token)
		}

		var body struct {
			AccessToken  string `json:"access_token"`
			RefreshToken string `json:"refresh_token"`
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
			t.Fatalf("decode: %v", err)
		}
		if body.AccessToken != "new-access" || body.RefreshToken != "new-refresh" {
			t.Fatalf("body = %+v", body)
		}
	})
}
