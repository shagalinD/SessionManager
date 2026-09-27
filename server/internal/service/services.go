package service

import (
	"errors"

	"github.com/shagalinD/session_manager/pkg/apperrors"
)

type Services struct {
	AuthService *AuthService
	SessionService *SessionService
}

func serviceError(err error, message string) error {
	var aerr *apperrors.Errors
	if errors.As(err, &aerr) {
		return aerr 
	} 

	return &apperrors.Errors{
		Message: message,
		Code: apperrors.ValidationError,
		Err: err,
	}
}

