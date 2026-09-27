package httpresponse

import (
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"

	"github.com/shagalinD/session_manager/pkg/apperrors"
)

type errorResponse struct {
	Error string `json:"error"`
}

func WriteErrorResponse(w http.ResponseWriter, logger *slog.Logger, err error) {
	var aerr *apperrors.Errors
	if errors.As(err, &aerr) {
		var status int
		switch aerr.Code {
		case apperrors.ValidationError:
			status = http.StatusBadRequest
		case apperrors.InvalidCredentialsError, apperrors.UnauthorizedError:
			status = http.StatusUnauthorized
		case apperrors.NotFoundError:
			status = http.StatusNotFound
		case apperrors.ConflictError:
			status = http.StatusConflict
		case apperrors.InternalServerError:
			status = http.StatusInternalServerError
			if logger != nil {
				logger.Error("Internal server error", "Message", aerr.Message, "Error", aerr.Err)
			}
		default:
			status = http.StatusInternalServerError
		}

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(status)
		_ = json.NewEncoder(w).Encode(errorResponse{Error: aerr.Message})
		if logger != nil {
			logger.Debug("Error response sent", "Status", status, "Message", aerr.Message, "Error", aerr.Err)
		}
		return
	}

	// fallback for unknown errors
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusInternalServerError)
	_ = json.NewEncoder(w).Encode(errorResponse{Error: "internal server error"})
}
