package domain

import "time"

type Credential struct {
	URL       string    `json:"url"`
	Login     string    `json:"login"`
	Password  string    `json:"password"`
	CreatedAt time.Time `json:"created_at"`
}