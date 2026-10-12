package dto

import "time"

type (
	CreateSessionResponse struct {
		SessionId string `json:"session_id"`
		ExpiresIn int    `json:"expires_in"`
		Link      string `json:"link"`
	}

	Credential struct {
		Version    string    `json:"version"`
		PhonePub   string    `json:"phone_pub"`
		Nonce      string    `json:"nonce"`
		Ciphertext string    `json:"ciphertext"`
		CreatedAt  time.Time `json:"created_at"`
	}

	PostCredentialRequest struct {
		Version    string `json:"version"`
		PhonePub   string `json:"phone_pub"`
		Nonce      string `json:"nonce"`
		Ciphertext string `json:"ciphertext"`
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
