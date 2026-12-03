package backend

import (
	"strings"
	"testing"
)

func TestCacheWithAnotherLayoutIsRefused(t *testing.T) {
	s, _, _ := openTest(t)
	var version int
	if err := s.db.QueryRow("PRAGMA user_version").Scan(&version); err != nil || version != schemaVersion {
		t.Fatalf("new cache has layout %d, %v", version, err)
	}
	path := s.path
	if _, err := s.db.Exec("PRAGMA user_version=4"); err != nil {
		t.Fatal(err)
	}
	s.Close()
	if reopened, err := Open(path); err == nil {
		reopened.Close()
		t.Fatal("an older cache was opened")
	} else if !strings.Contains(err.Error(), "delete it") {
		t.Fatalf("the error does not say what to do: %v", err)
	}
}
