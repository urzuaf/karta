package index

import (
	"io/fs"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"time"

	"karta/internal/notes"
)

type Warning struct {
	Path string
	Err  error
}

type Index struct {
	Notes     []notes.Note
	Dirs      []string
	Warnings  []Warning
	byRel     map[string]string
	bySlug    map[string]string
	backlinks map[string][]notes.Note
}

// Build scans root recursively for Markdown files and builds an in-memory Index.
func Build(root string) (*Index, error) {
	idx := &Index{
		byRel:     make(map[string]string),
		bySlug:    make(map[string]string),
		backlinks: make(map[string][]notes.Note),
	}

	modTimes := make(map[string]time.Time)

	err := filepath.WalkDir(root, func(path string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if d.IsDir() {
			if path == root {
				return nil
			}
			if strings.HasPrefix(d.Name(), ".") {
				return filepath.SkipDir
			}
			rel, err := filepath.Rel(root, path)
			if err != nil {
				return err
			}
			idx.Dirs = append(idx.Dirs, filepath.ToSlash(rel))
			return nil
		}
		if strings.HasPrefix(d.Name(), ".") || !strings.HasSuffix(d.Name(), ".md") {
			return nil
		}

		content, err := os.ReadFile(path)
		if err != nil {
			return err
		}
		rel, err := filepath.Rel(root, path)
		if err != nil {
			return err
		}
		rel = filepath.ToSlash(rel)

		note, parseErr := notes.Parse(rel, content)
		if parseErr != nil {
			idx.Warnings = append(idx.Warnings, Warning{Path: rel, Err: parseErr})
		}
		if info, err := d.Info(); err == nil {
			modTimes[rel] = info.ModTime()
		}

		idx.Notes = append(idx.Notes, note)
		idx.byRel[strings.TrimSuffix(rel, ".md")] = rel
		if _, exists := idx.bySlug[note.Slug]; !exists {
			idx.bySlug[note.Slug] = rel
		}
		return nil
	})
	if err != nil {
		return nil, err
	}

	sortNotesNewestFirst(idx.Notes, modTimes)
	idx.buildBacklinks()
	return idx, nil
}

func sortNotesNewestFirst(all []notes.Note, modTimes map[string]time.Time) {
	effectiveDate := func(n notes.Note) string {
		if n.Date != "" {
			return n.Date
		}
		if mt := modTimes[n.Path]; !mt.IsZero() {
			return mt.Format("2006-01-02")
		}
		return ""
	}
	slices.SortFunc(all, func(a, b notes.Note) int {
		if c := strings.Compare(effectiveDate(b), effectiveDate(a)); c != 0 {
			return c
		}
		if c := modTimes[b.Path].Compare(modTimes[a.Path]); c != 0 {
			return c
		}
		return strings.Compare(b.Path, a.Path)
	})
}

// Backlinks returns all notes linking to target (by relative path or slug).
func (idx *Index) Backlinks(target string) []notes.Note {
	path, ok := idx.resolveTarget(target)
	if !ok {
		return nil
	}
	return idx.backlinks[path]
}

// BacklinkPaths returns a map of target note path to source note paths linking to it.
func (idx *Index) BacklinkPaths() map[string][]string {
	out := make(map[string][]string, len(idx.backlinks))
	for target, sources := range idx.backlinks {
		paths := make([]string, len(sources))
		for i, s := range sources {
			paths[i] = s.Path
		}
		out[target] = paths
	}
	return out
}

func (idx *Index) buildBacklinks() {
	for _, note := range idx.Notes {
		seen := make(map[string]bool)
		for _, link := range note.Links {
			targetPath, ok := idx.resolveTarget(link)
			if !ok || seen[targetPath] {
				continue
			}
			seen[targetPath] = true
			idx.backlinks[targetPath] = append(idx.backlinks[targetPath], note)
		}
	}
}

func (idx *Index) resolveTarget(target string) (string, bool) {
	clean := strings.TrimSuffix(filepath.ToSlash(target), ".md")
	if path, ok := idx.byRel[clean]; ok {
		return path, true
	}
	if path, ok := idx.bySlug[clean]; ok {
		return path, true
	}
	return "", false
}
