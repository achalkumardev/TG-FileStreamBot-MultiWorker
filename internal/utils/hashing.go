package utils

import (
	"EverythingSuckz/fsb/config"
	"EverythingSuckz/fsb/internal/types"
	"crypto/md5"
	"encoding/hex"
	"strconv"
)

func PackFile(fileName string, fileSize int64, mimeType string, fileID int64) string {
	return (&types.HashableFileStruct{FileName: fileName, FileSize: fileSize, MimeType: mimeType, FileID: fileID}).Pack()
}

func GetShortHash(fullHash string) string {
	if len(fullHash) < config.ValueOf.HashLength {
		return fullHash
	}
	return fullHash[:config.ValueOf.HashLength]
}

func CheckHash(inputHash string, expectedHash string) bool {
	return inputHash == GetShortHash(expectedHash)
}

func CheckHashWithFallback(inputHash string, expectedHash string, fileName string, fileSize int64) bool {
	if CheckHash(inputHash, expectedHash) {
		return true
	}
	// Fallback hash check: MD5(fileName + fileSize)[:6]
	hasher := md5.New()
	hasher.Write([]byte(fileName))
	hasher.Write([]byte(strconv.FormatInt(fileSize, 10)))
	fallback := hex.EncodeToString(hasher.Sum(nil))
	return inputHash == GetShortHash(fallback)
}
