package creator

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestRename(t *testing.T) {
	t.Run("renames_note_and_updates_wikilinks_preserving_aliases_and_code", func(t *testing.T) {
		root := t.TempDir()
		writeFile(t, root, "notes/old-arch.md", "# Old Arch\n")
		writeFile(t, root, "notes/ref.md", strings.Join([]string{
			"Ver [[old-arch]] y [[notes/old-arch|Arquitectura]].",
			"No tocar `[[old-arch]]` en inline code.",
			"```md",
			"[[old-arch]]",
			"```",
		}, "\n"))

		res, err := Rename(root, "notes/old-arch.md", "new-arch")
		if err != nil {
			t.Fatalf("Rename: %v", err)
		}
		if res.OldPath != "notes/old-arch.md" || res.NewPath != "notes/new-arch.md" || res.UpdatedLinks != 2 {
			t.Fatalf("unexpected RenameResult: %+v", res)
		}
		if _, err := os.Stat(filepath.Join(root, "notes/old-arch.md")); !os.IsNotExist(err) {
			t.Errorf("old file still exists")
		}
		if _, err := os.Stat(res.FullPath); err != nil {
			t.Errorf("new file missing: %v", err)
		}

		raw, _ := os.ReadFile(filepath.Join(root, "notes/ref.md"))
		got := string(raw)
		if !strings.Contains(got, "Ver [[new-arch]] y [[notes/new-arch|Arquitectura]].") {
			t.Errorf("wikilinks not rewritten properly:\n%s", got)
		}
		if !strings.Contains(got, "`[[old-arch]]`") || !strings.Contains(got, "```md\n[[old-arch]]\n```") {
			t.Errorf("code block wikilinks should not be rewritten:\n%s", got)
		}
	})

	t.Run("rejects_existing_destination_without_overwriting", func(t *testing.T) {
		root := t.TempDir()
		writeFile(t, root, "a.md", "A")
		writeFile(t, root, "b.md", "B")

		if _, err := Rename(root, "a.md", "b"); err == nil {
			t.Fatalf("expected collision error, got nil")
		}
		rawB, _ := os.ReadFile(filepath.Join(root, "b.md"))
		if string(rawB) != "B" {
			t.Errorf("destination file was overwritten: %q", string(rawB))
		}
	})
}
