package api

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"log/slog"
	"net/http"
	"time"

	"github.com/skip2/go-qrcode"

	"github.com/shagalinD/session_manager/internal/api/dto"
	"github.com/shagalinD/session_manager/internal/domain"
	"github.com/shagalinD/session_manager/pkg/httpresponse"
)

type SessionHandler struct {
	Service    domain.SessionService
	Logger     *slog.Logger
	SessionTTL time.Duration
}

func generateSessionID() string {
    b := make([]byte, 16)
    rand.Read(b)
    return hex.EncodeToString(b)
}

// CreateSession godoc
// @Summary Create a new session
// @Tags session
// @Produce json
// @Success 200 {object} dto.CreateSessionResponse
// @Failure 500 {object} httpresponse.errorResponse
// @Router /api/session [post]
func (h *SessionHandler) CreateSession(w http.ResponseWriter, r *http.Request) {
    sessionID := generateSessionID()

    if err := h.Service.CreateSession(sessionID, h.SessionTTL); err != nil {
        http.Error(w, "failed to create session", http.StatusInternalServerError)
        return
    }

    w.Header().Set("Content-Type", "application/json")
    json.NewEncoder(w).Encode(dto.CreateSessionResponse{
        SessionId: sessionID,
        ExpiresIn: int(h.SessionTTL.Seconds()),
    })
}

// GetQR godoc
// @Summary Get QR code for a session
// @Tags session
// @Produce image/png
// @Param session query string true "Session identifier"
// @Success 200 {string} string "PNG image"
// @Failure 400 {object} httpresponse.errorResponse
// @Failure 404 {object} httpresponse.errorResponse
// @Failure 500 {object} httpresponse.errorResponse
// @Router /api/qr [get]
func (h *SessionHandler) GetQR(w http.ResponseWriter, r *http.Request) {
    sessionID := r.URL.Query().Get("session")
    if sessionID == "" {
        http.Error(w, "session is required", http.StatusBadRequest)
        return
    }

    exists, err := h.Service.SessionExists(sessionID)
    if err != nil || !exists {
        http.Error(w, "session not found or expired", http.StatusNotFound)
        return
    }

    // Формируем URL для мобильного приложения.
    // Важно: r.Host подставит IP, по которому пришёл запрос.
    // Если сайт открыт по IP — QR будет с IP. Если по домену — с доменом.
    qrURL := "http://" + r.Host + "/request?session=" + sessionID

    png, err := qrcode.Encode(qrURL, qrcode.Medium, 256)
    if err != nil {
        http.Error(w, "QR generation failed", http.StatusInternalServerError)
        return
    }

    w.Header().Set("Content-Type", "image/png")
    w.Header().Set("Cache-Control", "no-store")
    w.Write(png)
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
// @Router /api/credentials [post]
func (h *SessionHandler) PostCredential(w http.ResponseWriter, r *http.Request) {
    sessionID := r.URL.Query().Get("session")
    if sessionID == "" {
        http.Error(w, "session is required", http.StatusBadRequest)
        return
    }

    var cred []dto.Credential
    if err := json.NewDecoder(r.Body).Decode(&cred); err != nil {
        http.Error(w, "invalid JSON", http.StatusBadRequest)
        return
    }

		for _, c := range cred {
			c.CreatedAt = time.Now()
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
// @Summary Get stored credentials for a session
// @Tags session
// @Produce json
// @Param session query string true "Session identifier"
// @Success 200 {object} dto.GetCredentialsResponse
// @Failure 400 {object} httpresponse.errorResponse
// @Failure 404 {object} httpresponse.errorResponse
// @Failure 500 {object} httpresponse.errorResponse
// @Router /api/credentials [get]
func (h *SessionHandler) GetCredentials(w http.ResponseWriter, r *http.Request) {
    sessionID := r.URL.Query().Get("session")
    if sessionID == "" {
        http.Error(w, "session is required", http.StatusBadRequest)
        return
    }

    creds, err := h.Service.GetCredentials(sessionID)
    if err != nil {
			httpresponse.WriteErrorResponse(w, h.Logger, err)
        return
    }

    ttl, err := h.Service.GetTTL(sessionID)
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

func mapCredentialToDomain(cred dto.Credential) domain.Credential {
		return domain.Credential{
				URL:       cred.URL,
				Login:     cred.Login,
				Password:  cred.Password,
				CreatedAt: cred.CreatedAt,
		}
}

func mapCredentialToDTO(cred domain.Credential) dto.Credential {
		return dto.Credential{
				URL:       cred.URL,
				Login:     cred.Login,
				Password:  cred.Password,
				CreatedAt: cred.CreatedAt,
		}
}

func mapCredentialSliceToDTO(creds []domain.Credential) []dto.Credential {
	var dtoCreds []dto.Credential
	for _, cred := range creds {
		dtoCreds = append(dtoCreds, mapCredentialToDTO(cred))
	}
	return dtoCreds
}

func mapCredentialSliceToDomain(creds []dto.Credential) []domain.Credential {
	var domainCreds []domain.Credential
	for _, cred := range creds {
		domainCreds = append(domainCreds, mapCredentialToDomain(cred))
	}
	return domainCreds
}