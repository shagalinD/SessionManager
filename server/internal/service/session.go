package service

import (
	"time"

	"github.com/shagalinD/session_manager/internal/domain"
)

var _ domain.SessionService = (*SessionService)(nil)

type SessionService struct {
	SessionStore domain.SessionStore
}

func (s *SessionService) NewSessionService() domain.SessionService {
	return &SessionService{
		SessionStore: s.SessionStore,
	}
}

func (s *SessionService) CreateSession(id string, ttl time.Duration) error {
	return s.SessionStore.CreateSession(id, ttl)
}

func (s *SessionService) SessionExists(id string) (bool, error) {
	return s.SessionStore.SessionExists(id)
}

func (s *SessionService) AddCredentials(sessionID string, cred []domain.Credential) error {
	return s.SessionStore.AddCredentials(sessionID, cred)
}

func (s *SessionService) GetCredentials(sessionID string) ([]domain.Credential, error) {
	return s.SessionStore.GetCredentials(sessionID)
}

func (s *SessionService) ConsumeCredentials(sessionID string) ([]domain.Credential, time.Duration, error) {
	return s.SessionStore.ConsumeCredentials(sessionID)
}

func (s *SessionService) DeleteSession(id string) error {
	return s.SessionStore.DeleteSession(id)
}

func (s *SessionService) GetTTL(id string) (time.Duration, error) {
	return s.SessionStore.GetTTL(id)
}
