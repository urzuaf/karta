package creator

import (
	"fmt"
	"io/fs"
	"os"
	"path"
	"path/filepath"
	"regexp"
	"strings"
)

type RenameResult struct {
	OldPath      string `json:"old_path"`
	NewPath      string `json:"new_path"`
	FullPath     string `json:"full_path"`
	UpdatedLinks int    `json:"updated_links"`
}

var wikilinkReplaceRe = regexp.MustCompile(`\[\[([^\]|]+)(?:\|([^\]]+))?\]\]`)

// Rename renames a note inside root and updates incoming [[wikilinks]] across the notebook.
func Rename(root, srcRel, newName string) (RenameResult, error) {
	oldRel, srcFull, err := safeJoin(root, srcRel)
	if err != nil {
		return RenameResult{}, err
	}
	info, err := os.Stat(srcFull)
	if err != nil {
		return RenameResult{}, err
	}
	if info.IsDir() {
		return RenameResult{}, fmt.Errorf("source %q is a directory", oldRel)
	}

	target := strings.TrimSpace(newName)
	if target == "" {
		return RenameResult{}, fmt.Errorf("new name cannot be empty")
	}
	if !strings.HasSuffix(strings.ToLower(target), ".md") {
		target += ".md"
	}
	if !strings.Contains(target, "/") {
		if dir := path.Dir(oldRel); dir != "." {
			target = dir + "/" + target
		}
	}

	newRel, destFull, err := safeJoin(root, filepath.FromSlash(target))
	if err != nil {
		return RenameResult{}, err
	}
	if newRel == oldRel {
		return RenameResult{OldPath: oldRel, NewPath: newRel, FullPath: srcFull}, nil
	}
	if _, err := os.Stat(destFull); err == nil {
		return RenameResult{}, fmt.Errorf("destination %q already exists", newRel)
	}

	if err := os.MkdirAll(filepath.Dir(destFull), 0o755); err != nil {
		return RenameResult{}, err
	}
	if err := os.Rename(srcFull, destFull); err != nil {
		return RenameResult{}, err
	}

	updated, err := rewriteIncomingWikilinks(root, oldRel, newRel)
	if err != nil {
		return RenameResult{}, err
	}
	return RenameResult{
		OldPath:      oldRel,
		NewPath:      newRel,
		FullPath:     destFull,
		UpdatedLinks: updated,
	}, nil
}

func rewriteIncomingWikilinks(root, oldRel, newRel string) (int, error) {
	oldNoExt := strings.TrimSuffix(oldRel, ".md")
	newNoExt := strings.TrimSuffix(newRel, ".md")
	oldSlug := path.Base(oldNoExt)
	newSlug := path.Base(newNoExt)

	total := 0
	err := filepath.WalkDir(root, func(p string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if d.IsDir() {
			if p != root && strings.HasPrefix(d.Name(), ".") {
				return filepath.SkipDir
			}
			return nil
		}
		if strings.HasPrefix(d.Name(), ".") || !strings.HasSuffix(strings.ToLower(d.Name()), ".md") {
			return nil
		}

		raw, err := os.ReadFile(p)
		if err != nil {
			return err
		}
		rewritten, count := replaceNoteWikilinks(string(raw), oldNoExt, newNoExt, oldSlug, newSlug)
		if count == 0 {
			return nil
		}
		total += count
		return os.WriteFile(p, []byte(rewritten), 0o644)
	})
	return total, err
}

func replaceNoteWikilinks(content, oldNoExt, newNoExt, oldSlug, newSlug string) (string, int) {
	lines := strings.Split(content, "\n")
	inFence := false
	count := 0
	oldNoExtLow := strings.ToLower(oldNoExt)
	oldSlugLow := strings.ToLower(oldSlug)

	for i, line := range lines {
		if strings.HasPrefix(strings.TrimSpace(line), "```") {
			inFence = !inFence
			continue
		}
		if inFence {
			continue
		}
		parts := strings.Split(line, "`")
		for j := 0; j < len(parts); j += 2 {
			parts[j] = wikilinkReplaceRe.ReplaceAllStringFunc(parts[j], func(match string) string {
				sub := wikilinkReplaceRe.FindStringSubmatch(match)
				target := strings.TrimSpace(sub[1])
				targetLow := strings.ToLower(strings.TrimSuffix(target, ".md"))

				var replacement string
				switch targetLow {
				case oldNoExtLow:
					replacement = newNoExt
				case oldSlugLow:
					replacement = newSlug
				default:
					return match
				}
				count++
				if len(sub) > 2 && sub[2] != "" {
					return "[[" + replacement + "|" + sub[2] + "]]"
				}
				return "[[" + replacement + "]]"
			})
		}
		lines[i] = strings.Join(parts, "`")
	}
	return strings.Join(lines, "\n"), count
}
