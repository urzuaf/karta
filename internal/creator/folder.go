package creator

import (
	"fmt"
	"os"
	"strings"
)

// CreateFolder creates a folder (and parents) inside root.
func CreateFolder(root, relPath string) (string, error) {
	rel, full, err := safeFolderPath(root, relPath)
	if err != nil {
		return "", err
	}
	if err := os.MkdirAll(full, 0o755); err != nil {
		return "", err
	}
	return rel, nil
}

// DeleteFolder deletes a directory inside root. When force is false, non-empty directories fail.
func DeleteFolder(root, relPath string, force bool) (string, error) {
	rel, full, err := safeFolderPath(root, relPath)
	if err != nil {
		return "", err
	}
	info, err := os.Stat(full)
	if err != nil {
		return "", err
	}
	if !info.IsDir() {
		return "", fmt.Errorf("target %q is not a directory", rel)
	}
	if !force {
		entries, err := os.ReadDir(full)
		if err != nil {
			return "", err
		}
		if len(entries) > 0 {
			return "", fmt.Errorf("folder %q is not empty (use --force to delete)", rel)
		}
	}
	if err := os.RemoveAll(full); err != nil {
		return "", err
	}
	return rel, nil
}

func safeFolderPath(root, relPath string) (string, string, error) {
	rel, full, err := safeJoin(root, relPath)
	if err != nil {
		return "", "", err
	}
	for _, seg := range strings.Split(rel, "/") {
		if strings.HasPrefix(seg, ".") {
			return "", "", fmt.Errorf("hidden folder %q is not allowed", rel)
		}
	}
	return rel, full, nil
}
