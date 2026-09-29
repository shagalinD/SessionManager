package domain

import (
	"context"
)

type (
	User struct {
		ID           string
		Email        string
		PasswordHash string
	}

	UserCommand struct {
		Email        string
		PasswordHash string
	}

	UserRepository interface {
		Create(ctx context.Context, user *UserCommand) (string, error)
		GetByEmail(ctx context.Context, email string) (*User, error)
		GetByID(ctx context.Context, id string) (*User, error)
	}
)
