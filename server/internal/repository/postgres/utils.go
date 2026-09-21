package repository

import (
	"errors"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/shagalinD/session_manager/pkg/apperrors"
)
func MapError(err error) error {
    if err == nil {
        return nil
    }

    var pgErr *pgconn.PgError
    if errors.As(err, &pgErr) {
        switch pgErr.Code {
        case "23505":
            return &apperrors.Errors{
                Err:     err,
                Code:    apperrors.ConflictError,
                Message: "Conflict with existing data",
            }
        case "23503":
            return &apperrors.Errors{
                Err:     err,
                Code:    apperrors.ConflictError,
                Message: "Referenced record does not exist",
            }
        }
    }

    if errors.Is(err, pgx.ErrNoRows) {
        return &apperrors.Errors{
            Err:     err,
            Code:    apperrors.NotFoundError,
            Message: "Resource not found",
        }
    }

    return &apperrors.Errors{
        Err:     err,
        Code:    apperrors.InternalServerError,
        Message: "Internal server error",
    }
}


func StringToText(input string) (pgtype.Text, error){
	var text pgtype.Text 
	if err := text.Scan(input); err != nil {
		return pgtype.Text{}, err 
	} else {
		return text, nil
	}
}

func ParseUUID(id string) (pgtype.UUID, error) {
    var pgUUID pgtype.UUID
    if err := pgUUID.Scan(id); err != nil {
        return pgtype.UUID{}, err
    }

    return pgUUID, nil
}

