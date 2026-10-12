package domain

import "time"

type Credential struct {
	Version    string    `json:"version"`
	PhonePub   string    `json:"phone_pub"`
	Nonce      string    `json:"nonce"`
	Ciphertext string    `json:"ciphertext"`
	CreatedAt  time.Time `json:"created_at"`
}
