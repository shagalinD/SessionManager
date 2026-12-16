package middleware

import (
	"context"
	"log/slog"
	"net/http"
	"strings"

	"github.com/shagalinD/session_manager/pkg/apperrors"
	"github.com/shagalinD/session_manager/pkg/httpresponse"
	"github.com/shagalinD/session_manager/pkg/security"
)

type contextKey string

const (
	userIDContextKey contextKey = "user_id"
)

type AuthMiddleware struct {
	Logger          *slog.Logger
	JWTAccessSecret []byte
}

func (m *AuthMiddleware) Auth(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		authHeader := strings.TrimSpace(r.Header.Get("Authorization"))
		if authHeader == "" {
			httpresponse.WriteErrorResponse(w, m.Logger, &apperrors.Errors{Code: apperrors.UnauthorizedError, Message: "missing authorization header"})
			return
		}

		parts := strings.SplitN(authHeader, " ", 2)
		if len(parts) != 2 || !strings.EqualFold(parts[0], "Bearer") || strings.TrimSpace(parts[1]) == "" {
			httpresponse.WriteErrorResponse(w, m.Logger, &apperrors.Errors{Code: apperrors.UnauthorizedError, Message: "invalid authorization header format"})
			return
		}

		claims, err := security.ParseToken(parts[1], m.JWTAccessSecret)
		if err != nil {
			httpresponse.WriteErrorResponse(w, m.Logger, &apperrors.Errors{Code: apperrors.UnauthorizedError, Message: "invalid or expired token", Err: err})
			return
		}

		ctx := context.WithValue(r.Context(), userIDContextKey, claims.UserID)

		next.ServeHTTP(w, r.WithContext(ctx))
	})
}

func UserIDFromContext(ctx context.Context) (string, bool) {
	userID, ok := ctx.Value(userIDContextKey).(string)
	return userID, ok
}
