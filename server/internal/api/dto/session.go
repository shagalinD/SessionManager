package dto

import "time"

type (
	CreateSessionResponse struct {
		SessionId string `json:"session_id"`
		ExpiresIn int    `json:"expires_in"`
		Link      string `json:"link"`
	}

	Credential struct {
		URL       string    `json:"url"`
		Login     string    `json:"login"`
		Password  string    `json:"password"`
		CreatedAt time.Time `json:"created_at"`
	}
	
	PostCredentialRequest struct {
		URL       string    `json:"url"`
		Login     string    `json:"login"`
		Password  string    `json:"password"`
	}

	PostCredentialResponse struct {
		Success bool   `json:"success"`
		Message string `json:"message"`
	}

	GetCredentialsResponse struct {
		Credentials []Credential `json:"credentials"`
		ExpiresIn   int          `json:"expires_in"`
		Count       int          `json:"count"`
	}
)