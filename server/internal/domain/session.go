package domain

import "time"

type Session struct {
	ID          string       `json:"id"`
	Credentials []Credential `json:"credentials"`
	CreatedAt   time.Time    `json:"created_at"`
}

type SessionStore interface {
	CreateSession(id string, ttl time.Duration) error
	SessionExists(id string) (bool, error)
	AddCredentials(sessionID string, cred []Credential) error
	ConsumeCredentials(sessionID string) ([]Credential, time.Duration, error)
	GetCredentials(sessionID string) ([]Credential, error)
	DeleteSession(id string) error
	GetTTL(id string) (time.Duration, error)
}

type SessionService interface {
	CreateSession(id string, ttl time.Duration) error
	SessionExists(id string) (bool, error)
	AddCredentials(sessionID string, cred []Credential) error
	ConsumeCredentials(sessionID string) ([]Credential, time.Duration, error)
	GetCredentials(sessionID string) ([]Credential, error)
	DeleteSession(id string) error
	GetTTL(id string) (time.Duration, error)
}
