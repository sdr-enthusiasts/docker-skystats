package main

import (
	"database/sql"
	"errors"
	"testing"
)

func TestDecidePlaneAlertUpdate(t *testing.T) {
	errAPI := errors.New("github api returned http code: 403 rate limit exceeded")
	cached := sql.NullString{String: "abc123", Valid: true}

	tests := []struct {
		name           string
		count          int
		existing       sql.NullString
		latest         string
		latestErr      error
		wantUpdate     bool
		wantCommitHash string
	}{
		{"empty table stores the latest hash", 0, sql.NullString{}, "abc123", nil, true, "abc123"},
		{"empty table downloads when the hash check fails", 0, sql.NullString{}, "", errAPI, true, ""},
		{"cached data is kept when the hash check fails", 100, cached, "", errAPI, false, ""},
		{"unchanged hash skips the download", 100, cached, "abc123", nil, false, ""},
		{"changed hash downloads", 100, cached, "def456", nil, true, "def456"},
		{"missing stored hash downloads", 100, sql.NullString{}, "abc123", nil, true, "abc123"},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			gotUpdate, gotCommitHash := decidePlaneAlertUpdate(tt.count, tt.existing, tt.latest, tt.latestErr)
			if gotUpdate != tt.wantUpdate || gotCommitHash != tt.wantCommitHash {
				t.Errorf("decidePlaneAlertUpdate() = (%v, %q), want (%v, %q)", gotUpdate, gotCommitHash, tt.wantUpdate, tt.wantCommitHash)
			}
		})
	}
}
