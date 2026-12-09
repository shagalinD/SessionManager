package httpresponse

import (
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/shagalinD/session_manager/pkg/apperrors"
)

func TestWriteErrorResponse(t *testing.T) {
	tests := []struct {
		name       string
		err        error
		wantStatus int
		wantError  string
	}{
		{
			name:       "validation",
			err:        &apperrors.Errors{Code: apperrors.ValidationError, Message: "invalid request body"},
			wantStatus: http.StatusBadRequest,
			wantError:  "invalid request body",
		},
		{
			name:       "unauthorized",
			err:        &apperrors.Errors{Code: apperrors.UnauthorizedError, Message: "invalid token"},
			wantStatus: http.StatusUnauthorized,
			wantError:  "invalid token",
		},
		{
			name:       "not found",
			err:        &apperrors.Errors{Code: apperrors.NotFoundError, Message: "session not found"},
			wantStatus: http.StatusNotFound,
			wantError:  "session not found",
		},
		{
			name:       "conflict",
			err:        &apperrors.Errors{Code: apperrors.ConflictError, Message: "email already exists"},
			wantStatus: http.StatusConflict,
			wantError:  "email already exists",
		},
		{
			name:       "unknown application code",
			err:        &apperrors.Errors{Code: 99, Message: "unexpected"},
			wantStatus: http.StatusInternalServerError,
			wantError:  "unexpected",
		},
		{
			name:       "plain error",
			err:        errors.New("boom"),
			wantStatus: http.StatusInternalServerError,
			wantError:  "internal server error",
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			rec := httptest.NewRecorder()
			WriteErrorResponse(rec, nil, tt.err)

			if rec.Code != tt.wantStatus {
				t.Fatalf("status = %d, want %d", rec.Code, tt.wantStatus)
			}
			if rec.Header().Get("Content-Type") != "application/json" {
				t.Fatalf("content type = %q", rec.Header().Get("Content-Type"))
			}

			var body errorResponse
			if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
				t.Fatalf("decode body: %v", err)
			}
			if body.Error != tt.wantError {
				t.Fatalf("error = %q, want %q", body.Error, tt.wantError)
			}
		})
	}
}
