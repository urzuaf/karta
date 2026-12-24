package index

import (
	"path"
	"slices"
	"strings"

	"karta/internal/notes"
)

type TaskItem struct {
	NotePath  string `json:"note_path"`
	NoteTitle string `json:"note_title"`
	Text      string `json:"text"`
	Done      bool   `json:"done"`
	Line      int    `json:"line"`
}

type SnippetItem struct {
	NotePath  string `json:"note_path"`
	NoteTitle string `json:"note_title"`
	Language  string `json:"language"`
	Content   string `json:"content"`
}

// ByTags returns notes containing all given tags (case-insensitive).
func (idx *Index) ByTags(tags ...string) []notes.Note {
	if len(tags) == 0 {
		return idx.Notes
	}
	var out []notes.Note
	for _, n := range idx.Notes {
		if hasAllFold(n.Tags, tags) {
			out = append(out, n)
		}
	}
	return out
}

// ByEntity returns notes mentioning the given @entity (case-insensitive).
func (idx *Index) ByEntity(entity string) []notes.Note {
	target := strings.TrimPrefix(entity, "@")
	var out []notes.Note
	for _, n := range idx.Notes {
		if hasFold(n.Entities, target) {
			out = append(out, n)
		}
	}
	return out
}

// PendingTasks returns incomplete tasks across the repository.
// For directories listed in latestOnlyDirs, only the lexicographically latest note in each directory is included.
func (idx *Index) PendingTasks(latestOnlyDirs ...string) []TaskItem {
	latest := latestInDirs(idx.Notes, latestOnlyDirs)
	var out []TaskItem
	for _, n := range idx.Notes {
		dir := path.Dir(n.Path)
		if latestPath, restricted := latest[dir]; restricted && n.Path != latestPath {
			continue
		}
		for _, t := range n.Tasks {
			if t.Done {
				continue
			}
			out = append(out, TaskItem{
				NotePath:  n.Path,
				NoteTitle: n.Title,
				Text:      t.Text,
				Done:      t.Done,
				Line:      t.Line,
			})
		}
	}
	return out
}

func latestInDirs(all []notes.Note, dirs []string) map[string]string {
	latest := make(map[string]string, len(dirs))
	for _, d := range dirs {
		clean := strings.Trim(path.Clean(strings.ReplaceAll(d, "\\", "/")), "/")
		if clean != "" {
			latest[clean] = ""
		}
	}
	if len(latest) == 0 {
		return latest
	}
	for _, n := range all {
		dir := path.Dir(n.Path)
		if cur, ok := latest[dir]; ok && n.Path > cur {
			latest[dir] = n.Path
		}
	}
	return latest
}

// Snippets returns all code blocks across the repository, optionally filtered by language.
func (idx *Index) Snippets(lang string) []SnippetItem {
	var out []SnippetItem
	for _, n := range idx.Notes {
		for _, cb := range n.CodeBlocks {
			if lang != "" && !strings.EqualFold(cb.Language, lang) {
				continue
			}
			out = append(out, SnippetItem{
				NotePath:  n.Path,
				NoteTitle: n.Title,
				Language:  cb.Language,
				Content:   cb.Content,
			})
		}
	}
	return out
}

// Tags returns all unique tags across the repository, sorted alphabetically.
func (idx *Index) Tags() []string {
	var all []string
	for _, n := range idx.Notes {
		all = append(all, n.Tags...)
	}
	slices.Sort(all)
	return slices.Compact(all)
}

// Entities returns all unique @entities across the repository, sorted alphabetically.
func (idx *Index) Entities() []string {
	var all []string
	for _, n := range idx.Notes {
		all = append(all, n.Entities...)
	}
	slices.Sort(all)
	return slices.Compact(all)
}

func hasAllFold(list, targets []string) bool {
	for _, t := range targets {
		if !hasFold(list, t) {
			return false
		}
	}
	return true
}

func hasFold(list []string, target string) bool {
	for _, item := range list {
		if strings.EqualFold(item, target) {
			return true
		}
	}
	return false
}
