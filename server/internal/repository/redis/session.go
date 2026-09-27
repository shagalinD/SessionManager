package redis

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"time"

	"github.com/redis/go-redis/v9"
	"github.com/shagalinD/session_manager/internal/domain"
	"github.com/shagalinD/session_manager/pkg/apperrors"
)

var _ domain.SessionStore = (*RedisStorage)(nil)

var addCredentialScript = redis.NewScript(`
if redis.call('EXISTS', KEYS[1]) == 0 then
    return 'NOT_FOUND'
end
redis.call('RPUSH', KEYS[1], ARGV[1])
return 'OK'
`)

type RedisStorage struct {
	client *redis.Client
	ctx    context.Context
	logger *slog.Logger
}

// sessionKey формирует ключ для сессии
func sessionKey(id string) string {
	return "session:" + id
}

func (s *RedisStorage) CreateSession(id string, ttl time.Duration) error {
	emptyList := []domain.Credential{}
	data, err := json.Marshal(emptyList)
	if err != nil {
		return err
	}

	return s.client.Set(s.ctx, sessionKey(id), data, ttl).Err()
}

func (s *RedisStorage) SessionExists(id string) (bool, error) {
	n, err := s.client.Exists(s.ctx, sessionKey(id)).Result()
	if err != nil {
		return false, err
	}
	return n > 0, nil
}

// AddCredential добавляет запись в сессию.
func (s *RedisStorage) AddCredential(sessionID string, cred domain.Credential) error {
	key := sessionKey(sessionID)

	credJSON, err := json.Marshal(cred)
	if err != nil {
		return MapError(fmt.Errorf("failed to marshal credential: %w", err), apperrors.InternalServerError, "Internal server error")
	}

	result, err := addCredentialScript.Run(
		s.ctx,
		s.client,
		[]string{key},
		credJSON,
	).Result()

	if err != nil {
		return MapError(fmt.Errorf("lua script failed: %w", err), apperrors.InternalServerError, "Internal server error")
	}

	if str, ok := result.(string); ok {
		if str == "NOT_FOUND" {
			return MapError(errors.New("session not found"), apperrors.NotFoundError, "Session not found")
		}
		if str == "OK" {
			return nil
		}
	}

	return MapError(fmt.Errorf("unexpected lua result: %v", result), apperrors.InternalServerError, "Internal server error")
}

func (s *RedisStorage) GetCredentials(sessionID string) ([]domain.Credential, error) {
	raw, err := s.client.Get(s.ctx, sessionKey(sessionID)).Bytes()
	if err == redis.Nil {
		return nil, MapError(errors.New("session not found"), apperrors.NotFoundError, "Session not found")
	}
	if err != nil {
		return nil, MapError(err, apperrors.InternalServerError, "Internal server error")
	}

	var creds []domain.Credential
	if err := json.Unmarshal(raw, &creds); err != nil {
		return nil, MapError(err, apperrors.InternalServerError, "Internal server error")
	}
	return creds, nil
}

// DeleteSession удаляет сессию
func (s *RedisStorage) DeleteSession(id string) error {
	return s.client.Del(s.ctx, sessionKey(id)).Err()
}

// GetTTL возвращает оставшееся время жизни сессии
func (s *RedisStorage) GetTTL(id string) (time.Duration, error) {
	ttl, err := s.client.TTL(s.ctx, sessionKey(id)).Result()
	if err != nil {
		return 0, err
	}
	if ttl < 0 {
		return 0, MapError(errors.New("session not found"), apperrors.NotFoundError, "Session not found")
	}
	return ttl, nil
}

// Close закрывает соединение
func (s *RedisStorage) Close() error {
	return s.client.Close()
}