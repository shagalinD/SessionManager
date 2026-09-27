package cache

import (
	"errors"

	"github.com/shagalinD/session_manager/pkg/apperrors"
)

func MapError(err error, code int, message string) error {
	if err == nil {
		return nil
	}

	var redisErr *apperrors.Errors
	if errors.As(err, &redisErr) {
		return redisErr
	}

	return &apperrors.Errors{
		Err:     err,
		Code:    code,
		Message: message,
	}
}