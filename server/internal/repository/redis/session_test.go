package cache

import (
	"context"
	"encoding/json"
	"errors"
	"testing"
	"time"

	"github.com/alicebob/miniredis/v2"
	"github.com/redis/go-redis/v9"
	"github.com/shagalinD/session_manager/internal/domain"
	"github.com/shagalinD/session_manager/pkg/apperrors"
)

func newTestRedisStorage(t *testing.T) (*RedisStorage, *miniredis.Miniredis) {
	t.Helper()

	server, err := miniredis.Run()
	if err != nil {
		t.Fatal(err)
	}

	client := redis.NewClient(&redis.Options{Addr: server.Addr()})
	t.Cleanup(func() {
		_ = client.Close()
		server.Close()
	})

	return &RedisStorage{Client: client, Ctx: context.Background()}, server
}

func TestConsumeCredentialsDeletesSessionAfterFirstRead(t *testing.T) {
	storage, server := newTestRedisStorage(t)
	sessionID := "test-session"
	originalTTL := time.Minute
	credentials := []domain.Credential{{Version: "1", Ciphertext: "encrypted"}}
	payload, err := json.Marshal(credentials)
	if err != nil {
		t.Fatal(err)
	}
	server.Set(sessionKey(sessionID), string(payload))
	server.SetTTL(sessionKey(sessionID), originalTTL)

	got, remainingTTL, err := storage.ConsumeCredentials(sessionID)
	if err != nil {
		t.Fatalf("first consume returned error: %v", err)
	}
	if len(got) != 1 || got[0].Ciphertext != credentials[0].Ciphertext {
		t.Fatalf("first consume returned credentials %#v, want %#v", got, credentials)
	}
	if remainingTTL <= 0 || remainingTTL > originalTTL {
		t.Fatalf("remaining TTL = %s, want a value in (0, %s]", remainingTTL, originalTTL)
	}

	_, _, err = storage.ConsumeCredentials(sessionID)
	var appErr *apperrors.Errors
	if !errors.As(err, &appErr) || appErr.Code != apperrors.NotFoundError {
		t.Fatalf("second consume error = %v, want session-not-found", err)
	}
}

func TestConsumeCredentialsKeepsEmptySessionAvailableForPolling(t *testing.T) {
	storage, server := newTestRedisStorage(t)
	sessionID := "waiting-session"
	if err := storage.CreateSession(sessionID, time.Minute); err != nil {
		t.Fatal(err)
	}

	got, remainingTTL, err := storage.ConsumeCredentials(sessionID)
	if err != nil {
		t.Fatalf("empty poll returned error: %v", err)
	}
	if len(got) != 0 {
		t.Fatalf("empty poll returned %d credentials, want 0", len(got))
	}
	if remainingTTL <= 0 {
		t.Fatalf("empty poll returned TTL %s, want positive TTL", remainingTTL)
	}
	if !server.Exists(sessionKey(sessionID)) {
		t.Fatal("empty poll deleted the session before credentials were posted")
	}

	credential := domain.Credential{Version: "1", Ciphertext: "encrypted"}
	if err := storage.AddCredentials(sessionID, []domain.Credential{credential}); err != nil {
		t.Fatalf("adding credentials after empty poll returned error: %v", err)
	}
	got, _, err = storage.ConsumeCredentials(sessionID)
	if err != nil {
		t.Fatalf("consume after posting credentials returned error: %v", err)
	}
	if len(got) != 1 || got[0].Ciphertext != credential.Ciphertext {
		t.Fatalf("consume returned %#v, want the posted credential", got)
	}
}

func TestConsumeCredentialsReturnsNotFoundForExpiredSession(t *testing.T) {
	storage, server := newTestRedisStorage(t)
	sessionID := "expired-session"
	server.Set(sessionKey(sessionID), "[]")
	server.SetTTL(sessionKey(sessionID), time.Second)
	server.FastForward(2 * time.Second)

	_, _, err := storage.ConsumeCredentials(sessionID)
	var appErr *apperrors.Errors
	if !errors.As(err, &appErr) || appErr.Code != apperrors.NotFoundError {
		t.Fatalf("consume error = %v, want session-not-found", err)
	}
}
