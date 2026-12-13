package domain

import (
	"encoding/hex"
	"strings"
	"time"
)

func ValidID(id string) bool {
	if len(id) != 36 || id[8] != '-' || id[13] != '-' || id[18] != '-' || id[23] != '-' {
		return false
	}
	decoded, err := hex.DecodeString(strings.ReplaceAll(id, "-", ""))
	return err == nil && len(decoded) == 16
}

func ParseDate(value string) (time.Time, error) {
	date, err := time.Parse(time.DateOnly, value)
	if err != nil || date.Year() < 1 {
		return time.Time{}, &Problem{Invalid, "Dates must use YYYY-MM-DD"}
	}
	return date, nil
}
