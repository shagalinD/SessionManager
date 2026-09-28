package api

import (
	"encoding/json"
	"log/slog"
	"net/http"

	"github.com/shagalinD/session_manager/internal/api/dto"
	"github.com/shagalinD/session_manager/internal/domain"
	"github.com/shagalinD/session_manager/pkg/apperrors"
	"github.com/shagalinD/session_manager/pkg/httpresponse"
)

type AuthHandler struct {
	S      domain.AuthService
	Logger *slog.Logger
}

// Register godoc
// @Summary Register a new user
// @Tags auth
// @Accept json
// @Produce json
// @Param request body dto.RegisterRequest true "User registration payload"
// @Success 201 {object} dto.RegisterResponse
// @Failure 400 {object} httpresponse.errorResponse
// @Failure 409 {object} httpresponse.errorResponse
// @Failure 500 {object} httpresponse.errorResponse
// @Router /auth/register [post]
func (h *AuthHandler) Register(w http.ResponseWriter, r *http.Request) {
	var user dto.RegisterRequest
	defer r.Body.Close()

	if err := json.NewDecoder(r.Body).Decode(&user); err != nil {
		httpresponse.WriteErrorResponse(w, h.Logger, &apperrors.Errors{Code: apperrors.ValidationError, Message: "invalid request body"})
		return
	}

	// obtain tokens by logging in immediately
	accessToken, refreshToken, err := h.S.Register(r.Context(), user.Email, user.Password, user.FirstName, user.LastName, "user")
	if err != nil {
		httpresponse.WriteErrorResponse(w, h.Logger, err)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
	_ = json.NewEncoder(w).Encode(dto.RegisterResponse{
		AccessToken:  accessToken,
		RefreshToken: refreshToken,
	})
}

// Login godoc
// @Summary Login user
// @Tags auth
// @Accept json
// @Produce json
// @Param request body dto.LoginRequest true "Credentials to authenticate"
// @Success 200 {object} dto.LoginResponse
// @Failure 400 {object} httpresponse.errorResponse
// @Failure 401 {object} httpresponse.errorResponse
// @Failure 500 {object} httpresponse.errorResponse
// @Router /auth/login [post]
func (h *AuthHandler) Login(w http.ResponseWriter, r *http.Request) {
	var user dto.LoginRequest
	defer r.Body.Close()

	if err := json.NewDecoder(r.Body).Decode(&user); err != nil {
		httpresponse.WriteErrorResponse(w, h.Logger, &apperrors.Errors{Code: apperrors.ValidationError, Message: "invalid request body"})
		return
	}
	accessToken, refreshToken, err := h.S.Login(r.Context(), user.Email, user.Password)
	if err != nil {
		httpresponse.WriteErrorResponse(w, h.Logger, err)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusOK)
	_ = json.NewEncoder(w).Encode(dto.LoginResponse{
		AccessToken:  accessToken,
		RefreshToken: refreshToken,
	})
}

// RefreshTokens godoc
// @Summary Refresh access and refresh tokens
// @Tags auth
// @Accept json
// @Produce json
// @Param request body dto.RefreshRequest true "Refresh token payload"
// @Success 200 {object} dto.RefreshResponse
// @Failure 400 {object} httpresponse.errorResponse
// @Failure 401 {object} httpresponse.errorResponse
// @Failure 500 {object} httpresponse.errorResponse
// @Router /auth/refresh [post]
func (h *AuthHandler) RefreshTokens(w http.ResponseWriter, r *http.Request) {
	var req dto.RefreshRequest

	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		httpresponse.WriteErrorResponse(w, h.Logger, &apperrors.Errors{Code: apperrors.ValidationError, Message: "invalid request body"})
		return 
	}

	accessToken, refreshToken, err := h.S.RefreshTokens(r.Context(), req.RefreshToken)

	if err != nil {
		httpresponse.WriteErrorResponse(w, h.Logger, err)
		return 
	}

	_ = json.NewEncoder(w).Encode(dto.RefreshResponse{
		AccessToken: accessToken,
		RefreshToken: refreshToken,
	})
}