// security_test.go
package security

import (
	"testing"
)

func TestTokenLifecycle(t *testing.T) {
    secret := []byte("my_fixed_secret_1234567890")
    userID := "user-123"
    
    // 1. Создаем токен
    token, err := CreateAccessToken(userID, secret)
    if err != nil {
        t.Fatalf("Create failed: %v", err)
    }
    t.Logf("Token: %s", token)
    
    // 2. Проверяем токен
    claims, err := ParseToken(token, secret)
    if err != nil {
        t.Fatalf("Parse failed: %v", err)
    }
    
    // 3. Проверяем данные
    if claims.UserID != userID {
        t.Errorf("UserID mismatch: got %s, want %s", claims.UserID, userID)
    }
}

func TestRefreshTokenLifecycle(t *testing.T) {
	secret := []byte("refresh-secret")
	userID := "user-456"

	token, err := CreateRefreshToken(userID, secret)
	if err != nil {
		t.Fatalf("CreateRefreshToken: %v", err)
	}

	claims, err := ParseToken(token, secret)
	if err != nil {
		t.Fatalf("ParseToken: %v", err)
	}
	if claims.UserID != userID {
		t.Fatalf("UserID = %q, want %q", claims.UserID, userID)
	}
}

func TestParseTokenRejectsWrongSecret(t *testing.T) {
	token, err := CreateAccessToken("user-123", []byte("one-secret"))
	if err != nil {
		t.Fatalf("CreateAccessToken: %v", err)
	}

	if _, err := ParseToken(token, []byte("other-secret")); err == nil {
		t.Fatal("expected parse error for a different secret")
	}
}

func TestParseTokenRejectsMalformedToken(t *testing.T) {
	if _, err := ParseToken("not-a-jwt", []byte("secret")); err == nil {
		t.Fatal("expected parse error for a malformed token")
	}
}