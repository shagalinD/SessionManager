package api

import (
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/shagalinD/session_manager/internal/domain"
	"github.com/shagalinD/session_manager/pkg/apperrors"
)

type fakeSessionService struct {
	createErr  error
	addErr     error
	getErr     error
	ttlErr     error
	creds      []domain.Credential
	ttl        time.Duration
	createdID  string
	createdTTL time.Duration
}

func (f *fakeSessionService) CreateSession(id string, ttl time.Duration) error {
	f.createdID = id
	f.createdTTL = ttl
	return f.createErr
}

func (f *fakeSessionService) SessionExists(string) (bool, error) {
	return false, nil
}

func (f *fakeSessionService) AddCredentials(sessionID string, cred []domain.Credential) error {
	f.createdID = sessionID
	if f.addErr != nil {
		return f.addErr
	}
	f.creds = cred
	return nil
}

func (f *fakeSessionService) GetCredentials(string) ([]domain.Credential, error) {
	if f.getErr != nil {
		return nil, f.getErr
	}
	return f.creds, nil
}

func (f *fakeSessionService) DeleteSession(string) error {
	return nil
}

func (f *fakeSessionService) GetTTL(string) (time.Duration, error) {
	if f.ttlErr != nil {
		return 0, f.ttlErr
	}
	return f.ttl, nil
}

func testLogger() *slog.Logger {
	return slog.New(slog.DiscardHandler)
}

func TestCreateSession(t *testing.T) {
	service := &fakeSessionService{}
	handler := &SessionHandler{
		Service:    service,
		Logger:     testLogger(),
		SessionTTL: 2 * time.Minute,
	}
	req := httptest.NewRequest(http.MethodPost, "/v1/api/session", nil)
	req.Host = "app.local"
	rec := httptest.NewRecorder()

	handler.CreateSession(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d, body = %s", rec.Code, rec.Body.String())
	}

	var body struct {
		SessionID string `json:"session_id"`
		ExpiresIn int    `json:"expires_in"`
		Link      string `json:"link"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
		t.Fatalf("decode: %v", err)
	}
	if len(body.SessionID) != 32 {
		t.Fatalf("session_id = %q, want 32 hex characters", body.SessionID)
	}
	if body.ExpiresIn != 120 {
		t.Fatalf("expires_in = %d, want 120", body.ExpiresIn)
	}
	wantLink := "https://app.local/credentials?session=" + body.SessionID
	if body.Link != wantLink {
		t.Fatalf("link = %q, want %q", body.Link, wantLink)
	}
	if service.createdID != body.SessionID || service.createdTTL != 2*time.Minute {
		t.Fatalf("service received id %q and ttl %s", service.createdID, service.createdTTL)
	}
}

func TestCreateSessionServiceError(t *testing.T) {
	handler := &SessionHandler{
		Service:    &fakeSessionService{createErr: errors.New("store down")},
		Logger:     testLogger(),
		SessionTTL: time.Minute,
	}
	req := httptest.NewRequest(http.MethodPost, "/v1/api/session", nil)
	rec := httptest.NewRecorder()

	handler.CreateSession(rec, req)

	if rec.Code != http.StatusInternalServerError {
		t.Fatalf("status = %d, want 500", rec.Code)
	}
}

func TestPostCredentialValidation(t *testing.T) {
	handler := &SessionHandler{Service: &fakeSessionService{}, Logger: testLogger()}

	t.Run("missing session", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodPost, "/v1/api/credentials", strings.NewReader("[]"))
		rec := httptest.NewRecorder()
		handler.PostCredential(rec, req)
		if rec.Code != http.StatusBadRequest {
			t.Fatalf("status = %d, want 400", rec.Code)
		}
	})

	t.Run("invalid json", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodPost, "/v1/api/credentials?session=abc", strings.NewReader("{"))
		rec := httptest.NewRecorder()
		handler.PostCredential(rec, req)
		if rec.Code != http.StatusBadRequest {
			t.Fatalf("status = %d, want 400", rec.Code)
		}
	})
}

func TestPostAndGetCredentials(t *testing.T) {
	createdAt := time.Date(2026, 11, 26, 10, 0, 0, 0, time.UTC)
	service := &fakeSessionService{ttl: 90 * time.Second}
	handler := &SessionHandler{Service: service, Logger: testLogger()}

	body := `[{"version":"1","phone_pub":"phone","nonce":"nonce","ciphertext":"cipher"}]`
	postReq := httptest.NewRequest(http.MethodPost, "/v1/api/credentials?session=session-1", strings.NewReader(body))
	postRec := httptest.NewRecorder()
	handler.PostCredential(postRec, postReq)

	if postRec.Code != http.StatusOK {
		t.Fatalf("post status = %d, body = %s", postRec.Code, postRec.Body.String())
	}
	if service.createdID != "session-1" || len(service.creds) != 1 || service.creds[0].Ciphertext != "cipher" {
		t.Fatalf("stored credentials = %+v", service.creds)
	}

	service.creds[0].CreatedAt = createdAt
	getReq := httptest.NewRequest(http.MethodGet, "/v1/api/credentials?session=session-1", nil)
	getRec := httptest.NewRecorder()
	handler.GetCredentials(getRec, getReq)

	if getRec.Code != http.StatusOK {
		t.Fatalf("get status = %d, body = %s", getRec.Code, getRec.Body.String())
	}

	var response struct {
		Credentials []struct {
			Version    string `json:"version"`
			Ciphertext string `json:"ciphertext"`
		} `json:"credentials"`
		ExpiresIn int `json:"expires_in"`
		Count     int `json:"count"`
	}
	if err := json.Unmarshal(getRec.Body.Bytes(), &response); err != nil {
		t.Fatalf("decode: %v", err)
	}
	if response.Count != 1 || response.ExpiresIn != 90 {
		t.Fatalf("response = %+v", response)
	}
	if len(response.Credentials) != 1 || response.Credentials[0].Version != "1" || response.Credentials[0].Ciphertext != "cipher" {
		t.Fatalf("credentials = %+v", response.Credentials)
	}
}

func TestGetCredentialsNotFound(t *testing.T) {
	handler := &SessionHandler{
		Service: &fakeSessionService{getErr: &apperrors.Errors{Code: apperrors.NotFoundError, Message: "session not found"}},
		Logger:  testLogger(),
	}
	req := httptest.NewRequest(http.MethodGet, "/v1/api/credentials?session=missing", nil)
	rec := httptest.NewRecorder()

	handler.GetCredentials(rec, req)

	if rec.Code != http.StatusNotFound {
		t.Fatalf("status = %d, body = %s", rec.Code, rec.Body.String())
	}
}
