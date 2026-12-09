package apperrors

import (
	"errors"
	"testing"
)

func TestErrorsUnwrap(t *testing.T) {
	base := errors.New("database unavailable")
	err := &Errors{Err: base, Message: "failed to save user"}

	if err.Error() != "failed to save user" {
		t.Fatalf("Error() = %q", err.Error())
	}
	if !errors.Is(err, base) {
		t.Fatal("expected errors.Is to unwrap the original error")
	}
}
