package index

import (
	"os"
	"path/filepath"
	"slices"
	"testing"
	"time"
)

func writeNote(t *testing.T, root, rel, content string) {
	t.Helper()
	full := filepath.Join(root, filepath.FromSlash(rel))
	if err := os.MkdirAll(filepath.Dir(full), 0o755); err != nil {
		t.Fatalf("mkdir %s: %v", rel, err)
	}
	if err := os.WriteFile(full, []byte(content), 0o644); err != nil {
		t.Fatalf("write %s: %v", rel, err)
	}
}

func TestBuild(t *testing.T) {
	t.Run("empty_repo", func(t *testing.T) {
		idx, err := Build(t.TempDir())
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}
		if len(idx.Notes) != 0 || len(idx.Warnings) != 0 {
			t.Errorf("expected empty index, got %d notes and %d warnings", len(idx.Notes), len(idx.Warnings))
		}
	})

	t.Run("nonexistent_root_returns_error", func(t *testing.T) {
		_, err := Build(filepath.Join(t.TempDir(), "does-not-exist"))
		if err == nil {
			t.Fatalf("expected error for missing root, got nil")
		}
	})

	t.Run("scans_recursively_and_ignores_hidden_and_non_md", func(t *testing.T) {
		root := t.TempDir()
		writeNote(t, root, "daily/2026-12-23.md", "# Daily")
		writeNote(t, root, "notes/sub/arch.md", "# Arquitectura")
		writeNote(t, root, "notes/readme.txt", "ignored")
		writeNote(t, root, ".git/HEAD.md", "ignored")
		writeNote(t, root, ".karta/template.md", "ignored")
		writeNote(t, root, ".hidden.md", "ignored")

		idx, err := Build(root)
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		var got []string
		for _, n := range idx.Notes {
			got = append(got, n.Path)
		}
		slices.Sort(got)
		want := []string{"daily/2026-12-23.md", "notes/sub/arch.md"}
		if !slices.Equal(got, want) {
			t.Errorf("Paths = %v, want %v", got, want)
		}
	})

	t.Run("resolves_backlinks_by_slug_and_relative_path", func(t *testing.T) {
		root := t.TempDir()
		writeNote(t, root, "notes/arch.md", "# Arquitectura")
		writeNote(t, root, "daily/2026-12-23.md", "Revisar [[arch]], [[notes/arch]] y [[inexistente]].")
		writeNote(t, root, "notes/plan.md", "Basado en [[notes/arch|Doc de Arch]].")

		idx, err := Build(root)
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}

		for _, query := range []string{"arch", "notes/arch", "notes/arch.md"} {
			bls := idx.Backlinks(query)
			var got []string
			for _, n := range bls {
				got = append(got, n.Path)
			}
			slices.Sort(got)
			want := []string{"daily/2026-12-23.md", "notes/plan.md"}
			if !slices.Equal(got, want) {
				t.Errorf("Backlinks(%q) = %v, want %v", query, got, want)
			}
		}

		if got := idx.Backlinks("inexistente"); len(got) != 0 {
			t.Errorf("expected no backlinks for nonexistent note, got %v", got)
		}
	})

	t.Run("invalid_frontmatter_records_warning_and_keeps_note_indexed", func(t *testing.T) {
		root := t.TempDir()
		writeNote(t, root, "notes/target.md", "# Target")
		writeNote(t, root, "notes/broken.md", "---\ntags: [unclosed\n---\n\nLink a [[target]].\n")

		idx, err := Build(root)
		if err != nil {
			t.Fatalf("expected no fatal error, got %v", err)
		}
		if len(idx.Warnings) != 1 || idx.Warnings[0].Path != "notes/broken.md" {
			t.Fatalf("Warnings = %+v, want 1 warning for notes/broken.md", idx.Warnings)
		}
		if len(idx.Notes) != 2 {
			t.Fatalf("len(Notes) = %d, want 2", len(idx.Notes))
		}
		bls := idx.Backlinks("target")
		if len(bls) != 1 || bls[0].Path != "notes/broken.md" {
			t.Errorf("Backlinks(target) = %+v, want notes/broken.md", bls)
		}
	})

	t.Run("sorts_notes_newest_first_by_date_and_modtime", func(t *testing.T) {
		root := t.TempDir()
		writeNote(t, root, "daily/2026-12-18.md", "---\ndate: 2026-12-18\n---\n")
		writeNote(t, root, "daily/2026-12-24.md", "---\ndate: 2026-12-24\n---\n")
		writeNote(t, root, "notes/old-plain.md", "# Old plain")
		oldTime := time.Date(2026, 12, 10, 12, 0, 0, 0, time.UTC)
		_ = os.Chtimes(filepath.Join(root, "notes", "old-plain.md"), oldTime, oldTime)

		idx, err := Build(root)
		if err != nil {
			t.Fatalf("Build: %v", err)
		}
		var got []string
		for _, n := range idx.Notes {
			got = append(got, n.Path)
		}
		want := []string{"daily/2026-12-24.md", "daily/2026-12-18.md", "notes/old-plain.md"}
		if !slices.Equal(got, want) {
			t.Errorf("sorted Paths = %v, want %v", got, want)
		}
	})
}
