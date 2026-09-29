package repository

import (
	"context"

	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/shagalinD/session_manager/internal/db"
	"github.com/shagalinD/session_manager/internal/domain"
)

type UserRepository struct {
	DB *db.Queries
}

func NewUserRepository(pool *pgxpool.Pool) *UserRepository {
	return &UserRepository{db.New(pool)}
}

func (ur *UserRepository) Create(ctx context.Context, user *domain.UserCommand) (string, error) {
	id, err := ur.DB.CreateUser(ctx, db.CreateUserParams{
		Email:        user.Email,
		PasswordHash: user.PasswordHash,
	})

	return id.String(), MapError(err)
}

func (ur *UserRepository) GetByEmail(ctx context.Context, email string) (*domain.User, error) {
	userRow, err := ur.DB.GetUserByEmail(ctx, email)
	if err != nil {
		return nil, MapError(err)
	}

	return &domain.User{
		ID:             userRow.ID.String(),
		Email:          userRow.Email,
		PasswordHash: userRow.PasswordHash,
	}, nil
}


func (ur *UserRepository) GetByID(ctx context.Context, id string) (*domain.User, error) {
	pgUUID, err := ParseUUID(id)

	if err != nil {
		return nil, MapError(err)
	}
	
	userRow, err := ur.DB.GetUserByID(ctx, pgUUID)
	if err != nil {
		return nil, MapError(err)
	}

	return &domain.User{
		ID:             userRow.ID.String(),
		Email:          userRow.Email,
		PasswordHash: userRow.PasswordHash,
	}, nil
}