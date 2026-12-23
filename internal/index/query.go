package index

import (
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

// PendingTasks returns all incomplete tasks across the repository.
func (idx *Index) PendingTasks() []TaskItem {
	var out []TaskItem
	for _, n := range idx.Notes {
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
