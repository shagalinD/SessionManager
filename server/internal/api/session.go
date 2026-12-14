package api

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"log/slog"
	"net/http"
	"time"

	"github.com/shagalinD/session_manager/internal/api/dto"
	"github.com/shagalinD/session_manager/internal/domain"
	"github.com/shagalinD/session_manager/pkg/httpresponse"
)

type SessionHandler struct {
	Service    domain.SessionService
	Logger     *slog.Logger
	SessionTTL time.Duration
}

func generateSessionID() (string, error) {
	b := make([]byte, 16)
	if _, err := rand.Read(b); err != nil {
		return "", err
	}
	return hex.EncodeToString(b), nil
}

// CreateSession godoc
// @Summary Create a new session
// @Tags session
// @Produce json
// @Success 201 {object} dto.CreateSessionResponse
// @Failure 500 {object} httpresponse.errorResponse
// @Router /v1/api/session [post]
func (h *SessionHandler) CreateSession(w http.ResponseWriter, _ *http.Request) {
	sessionID, err := generateSessionID()
	if err != nil {
		h.Logger.Error("failed to generate session id", "error", err)
		http.Error(w, "failed to create session", http.StatusInternalServerError)
		return
	}

	if err := h.Service.CreateSession(sessionID, h.SessionTTL); err != nil {
		http.Error(w, "failed to create session", http.StatusInternalServerError)
		return
	}

	//TODO: add client_key
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusCreated)
	json.NewEncoder(w).Encode(dto.CreateSessionResponse{
		SessionId: sessionID,
		ExpiresIn: int(h.SessionTTL.Seconds()),
	})
}

// PostCredential godoc
// @Summary Save credentials for a session
// @Tags session
// @Accept json
// @Produce json
// @Param session query string true "Session identifier"
// @Param request body []dto.PostCredentialRequest true "Credential payload list"
// @Success 200 {object} dto.PostCredentialResponse
// @Failure 400 {object} httpresponse.errorResponse
// @Failure 404 {object} httpresponse.errorResponse
// @Failure 500 {object} httpresponse.errorResponse
// @Router /v1/api/credentials [post]
func (h *SessionHandler) PostCredential(w http.ResponseWriter, r *http.Request) {
	sessionID := r.URL.Query().Get("session")
	if sessionID == "" {
		http.Error(w, "session is required", http.StatusBadRequest)
		return
	}

	var cred []dto.PostCredentialRequest
	if err := json.NewDecoder(r.Body).Decode(&cred); err != nil {
		http.Error(w, "invalid JSON", http.StatusBadRequest)
		return
	}

	if err := h.Service.AddCredentials(sessionID, mapCredentialSliceToDomain(cred)); err != nil {
		httpresponse.WriteErrorResponse(w, h.Logger, err)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(dto.PostCredentialResponse{
		Success: true,
		Message: "credential received",
	})
}

// GetCredentials godoc
// @Summary Get and consume credentials for a session
// @Description Credentials are returned once and the session is atomically deleted.
// @Tags session
// @Produce json
// @Param session query string true "Session identifier"
// @Success 200 {object} dto.GetCredentialsResponse
// @Failure 400 {object} httpresponse.errorResponse
// @Failure 404 {object} httpresponse.errorResponse
// @Failure 500 {object} httpresponse.errorResponse
// @Router /v1/api/credentials [get]
func (h *SessionHandler) GetCredentials(w http.ResponseWriter, r *http.Request) {
	sessionID := r.URL.Query().Get("session")
	if sessionID == "" {
		http.Error(w, "session is required", http.StatusBadRequest)
		return
	}

	creds, ttl, err := h.Service.ConsumeCredentials(sessionID)
	if err != nil {
		httpresponse.WriteErrorResponse(w, h.Logger, err)
		return
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(dto.GetCredentialsResponse{
		Credentials: mapCredentialSliceToDTO(creds),
		ExpiresIn:   int(ttl.Seconds()),
		Count:       len(creds),
	})
}

func mapPostCredentialToDomain(cred dto.PostCredentialRequest) domain.Credential {
	return domain.Credential{
		Version:    cred.Version,
		PhonePub:   cred.PhonePub,
		Nonce:      cred.Nonce,
		Ciphertext: cred.Ciphertext,
		CreatedAt:  time.Now(),
	}
}

func mapCredentialToDTO(cred domain.Credential) dto.Credential {
	return dto.Credential{
		Version:    cred.Version,
		PhonePub:   cred.PhonePub,
		Nonce:      cred.Nonce,
		Ciphertext: cred.Ciphertext,
		CreatedAt:  cred.CreatedAt,
	}
}

func mapCredentialSliceToDTO(creds []domain.Credential) []dto.Credential {
	var dtoCreds []dto.Credential
	for _, cred := range creds {
		dtoCreds = append(dtoCreds, mapCredentialToDTO(cred))
	}
	return dtoCreds
}

func mapCredentialSliceToDomain(creds []dto.PostCredentialRequest) []domain.Credential {
	var domainCreds []domain.Credential
	for _, cred := range creds {
		domainCreds = append(domainCreds, mapPostCredentialToDomain(cred))
	}
	return domainCreds
}
