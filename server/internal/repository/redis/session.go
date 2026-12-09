package cache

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

var addCredentialsScript = redis.NewScript(`
if redis.call('EXISTS', KEYS[1]) == 0 then
    return 'NOT_FOUND'
end

local raw = redis.call('GET', KEYS[1])
if not raw or raw == '' or raw == 'null' then
    raw = '[]'
end

local body = raw:sub(2, -2)
local parts = {}
if body ~= '' then
    table.insert(parts, body)
end

for i = 1, #ARGV do
    table.insert(parts, ARGV[i])
end

if #parts == 0 then
    redis.call('SET', KEYS[1], '[]', 'KEEPTTL')
    return 'OK'
end

redis.call('SET', KEYS[1], '[' .. table.concat(parts, ',') .. ']', 'KEEPTTL')
return 'OK'
`)

var consumeCredentialsScript = redis.NewScript(`
local raw = redis.call('GET', KEYS[1])
if not raw then
    return {false, -2}
end

local ttl = redis.call('PTTL', KEYS[1])
if ttl == -2 then
    return {false, -2}
end

if raw == '[]' then
    return {raw, ttl}
end

redis.call('DEL', KEYS[1])
return {raw, ttl}
`)

type RedisStorage struct {
	Client *redis.Client
	Ctx    context.Context
	Logger *slog.Logger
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

	return s.Client.Set(s.Ctx, sessionKey(id), data, ttl).Err()
}

func (s *RedisStorage) SessionExists(id string) (bool, error) {
	n, err := s.Client.Exists(s.Ctx, sessionKey(id)).Result()
	if err != nil {
		return false, err
	}
	return n > 0, nil
}

// AddCredentials добавляет записи в сессию одним Redis-скриптом.
func (s *RedisStorage) AddCredentials(sessionID string, creds []domain.Credential) error {
	if len(creds) == 0 {
		return nil
	}

	key := sessionKey(sessionID)
	args := make([]interface{}, 0, len(creds))
	for _, cred := range creds {
		credJSON, err := json.Marshal(cred)
		if err != nil {
			return MapError(fmt.Errorf("failed to marshal credential: %w", err), apperrors.InternalServerError, "Internal server error")
		}
		args = append(args, string(credJSON))
	}

	result, err := addCredentialsScript.Run(
		s.Ctx,
		s.Client,
		[]string{key},
		args...,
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
	raw, err := s.Client.Get(s.Ctx, sessionKey(sessionID)).Bytes()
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

func (s *RedisStorage) ConsumeCredentials(sessionID string) ([]domain.Credential, time.Duration, error) {
	result, err := consumeCredentialsScript.Run(
		s.Ctx,
		s.Client,
		[]string{sessionKey(sessionID)},
	).Result()
	if err != nil {
		return nil, 0, MapError(fmt.Errorf("failed to consume session: %w", err), apperrors.InternalServerError, "Internal server error")
	}

	values, ok := result.([]interface{})
	if !ok || len(values) != 2 {
		return nil, 0, MapError(fmt.Errorf("unexpected consume result: %v", result), apperrors.InternalServerError, "Internal server error")
	}
	if values[0] == nil {
		return nil, 0, MapError(errors.New("session not found"), apperrors.NotFoundError, "Session not found")
	}

	raw, ok := values[0].(string)
	if !ok {
		return nil, 0, MapError(fmt.Errorf("unexpected session payload type: %T", values[0]), apperrors.InternalServerError, "Internal server error")
	}
	ttlMillis, ok := values[1].(int64)
	if !ok {
		return nil, 0, MapError(fmt.Errorf("unexpected session TTL type: %T", values[1]), apperrors.InternalServerError, "Internal server error")
	}

	var creds []domain.Credential
	if err := json.Unmarshal([]byte(raw), &creds); err != nil {
		return nil, 0, MapError(fmt.Errorf("failed to decode session credentials: %w", err), apperrors.InternalServerError, "Internal server error")
	}

	return creds, time.Duration(ttlMillis) * time.Millisecond, nil
}

// DeleteSession удаляет сессию
func (s *RedisStorage) DeleteSession(id string) error {
	return s.Client.Del(s.Ctx, sessionKey(id)).Err()
}

// GetTTL возвращает оставшееся время жизни сессии
func (s *RedisStorage) GetTTL(id string) (time.Duration, error) {
	ttl, err := s.Client.TTL(s.Ctx, sessionKey(id)).Result()
	if err == redis.Nil {
		return 0, MapError(errors.New("session not found"), apperrors.NotFoundError, "Session not found")
	}
	if err != nil {
		return 0, MapError(err, apperrors.InternalServerError, "Internal server error")
	}
	if ttl < 0 {
		return 0, MapError(errors.New("session not found"), apperrors.NotFoundError, "Session not found")
	}
	return ttl, nil
}

// Close закрывает соединение
func (s *RedisStorage) Close() error {
	return s.Client.Close()
}
