package domain

import "time"

type Session struct {
    ID          string       `json:"id"`
    Credentials []Credential `json:"credentials"`
    CreatedAt   time.Time    `json:"created_at"`
}