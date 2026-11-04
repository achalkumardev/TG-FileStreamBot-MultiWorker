package types

import (
	"crypto/md5"
	"encoding/hex"
	"strconv"

	"github.com/gotd/td/tg"
)

type File struct {
	Location tg.InputFileLocationClass
	FileSize int64
	FileName string
	MimeType string
	ID       int64
}

type HashableFileStruct struct {
	FileName string
	FileSize int64
	MimeType string
	FileID   int64
}

// Pack serializes the file struct into MD5 hex string.
// Direct byte writes avoid Go reflection overhead and heap allocations.
func (f *HashableFileStruct) Pack() string {
	hasher := md5.New()
	hasher.Write([]byte(f.FileName))
	hasher.Write([]byte(strconv.FormatInt(f.FileSize, 10)))
	hasher.Write([]byte(f.MimeType))
	hasher.Write([]byte(strconv.FormatInt(f.FileID, 10)))
	return hex.EncodeToString(hasher.Sum(nil))
}
