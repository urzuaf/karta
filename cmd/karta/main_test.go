package main

import (
	"bytes"
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"karta/internal/creator"
	"karta/internal/index"
	"karta/internal/notes"
)

func TestCLI_JSONContract(t *testing.T) {
	dir := t.TempDir()

	t.Run("empty_list_outputs_empty_json_array", func(t *testing.T) {
		var out, errBuf bytes.Buffer
		if err := run([]string{"list", "--dir", dir, "--json"}, &out, &errBuf); err != nil {
			t.Fatalf("list: %v", err)
		}
		if strings.TrimSpace(out.String()) != "[]" {
			t.Errorf("got %q, want []", strings.TrimSpace(out.String()))
		}
	})

	t.Run("new_and_list_json_roundtrip", func(t *testing.T) {
		var out, errBuf bytes.Buffer
		if err := run([]string{"init", "--dir", dir, "--json"}, &out, &errBuf); err != nil {
			t.Fatalf("init: %v", err)
		}
		out.Reset()
		if err := run([]string{"new", "--dir", dir, "--tag", "go,cli", "--json", "Nota Inicial"}, &out, &errBuf); err != nil {
			t.Fatalf("new: %v", err)
		}
		var created creator.CreateResult
		if err := json.Unmarshal(out.Bytes(), &created); err != nil {
			t.Fatalf("invalid JSON from new: %v\n%s", err, out.String())
		}
		if !created.Created || created.Title != "Nota Inicial" || !strings.HasSuffix(created.Slug, "nota-inicial") {
			t.Errorf("unexpected CreateResult: %+v", created)
		}

		out.Reset()
		if err := run([]string{"list", "--dir", dir, "--tag", "go", "--json"}, &out, &errBuf); err != nil {
			t.Fatalf("list: %v", err)
		}
		var listed []notes.Note
		if err := json.Unmarshal(out.Bytes(), &listed); err != nil {
			t.Fatalf("invalid JSON from list: %v", err)
		}
		if len(listed) != 1 || listed[0].Path != created.Path {
			t.Errorf("listed = %+v, want [%s]", listed, created.Path)
		}

		out.Reset()
		if err := run([]string{"tasks", "--dir", dir, "--json"}, &out, &errBuf); err != nil {
			t.Fatalf("tasks: %v", err)
		}
		var tasks []index.TaskItem
		if err := json.Unmarshal(out.Bytes(), &tasks); err != nil {
			t.Fatalf("invalid JSON from tasks: %v", err)
		}
	})

	t.Run("tasks_defaults_to_latest_daily_and_all_includes_history", func(t *testing.T) {
		repo := t.TempDir()
		var out, errBuf bytes.Buffer
		_ = os.MkdirAll(filepath.Join(repo, ".karta"), 0o755)
		_ = os.WriteFile(filepath.Join(repo, ".karta", "config.yaml"), []byte("types:\n  daily:\n    dir: daily\n    filename: \"{{.Date}}.md\"\n    inherit_last: true\n"), 0o644)
		dailyDir := filepath.Join(repo, "daily")
		if err := os.MkdirAll(dailyDir, 0o755); err != nil {
			t.Fatal(err)
		}
		_ = os.WriteFile(filepath.Join(dailyDir, "2026-12-01.md"), []byte("- [ ] Pendiente\n- [ ] Cerrada\n"), 0o644)
		_ = os.WriteFile(filepath.Join(dailyDir, "2026-12-15.md"), []byte("- [ ] Pendiente\n- [x] Cerrada\n"), 0o644)

		if err := run([]string{"tasks", "--dir", repo, "--json"}, &out, &errBuf); err != nil {
			t.Fatalf("tasks: %v", err)
		}
		var active []index.TaskItem
		if err := json.Unmarshal(out.Bytes(), &active); err != nil {
			t.Fatalf("unmarshal tasks: %v", err)
		}
		if len(active) != 1 || active[0].NotePath != "daily/2026-12-15.md" {
			t.Errorf("active tasks = %+v, want 1 task from 2026-12-15", active)
		}

		out.Reset()
		if err := run([]string{"tasks", "--dir", repo, "--all", "--json"}, &out, &errBuf); err != nil {
			t.Fatalf("tasks --all: %v", err)
		}
		var all []index.TaskItem
		if err := json.Unmarshal(out.Bytes(), &all); err != nil {
			t.Fatalf("unmarshal tasks --all: %v", err)
		}
		if len(all) != 3 {
			t.Errorf("all tasks = %d, want 3", len(all))
		}
	})

	t.Run("search_json_and_missing_query_error", func(t *testing.T) {
		var out, errBuf bytes.Buffer
		if err := run([]string{"search", "--dir", dir, "--json", "Nota", "Inicial"}, &out, &errBuf); err != nil {
			t.Fatalf("search: %v", err)
		}
		var matches []index.SearchMatch
		if err := json.Unmarshal(out.Bytes(), &matches); err != nil {
			t.Fatalf("unmarshal search: %v", err)
		}
		if len(matches) == 0 {
			t.Errorf("expected at least 1 search match, got 0")
		}

		if err := run([]string{"search", "--dir", dir}, &out, &errBuf); err == nil {
			t.Errorf("expected error when query is missing")
		}
	})

	t.Run("snapshot_outputs_full_notebook_state", func(t *testing.T) {
		repo := t.TempDir()
		var out, errBuf bytes.Buffer
		_ = os.MkdirAll(filepath.Join(repo, ".karta"), 0o755)
		_ = os.WriteFile(filepath.Join(repo, ".karta", "config.yaml"), []byte("types:\n  daily:\n    dir: daily\n    filename: \"{{.Date}}.md\"\n    inherit_last: true\n"), 0o644)
		_ = os.MkdirAll(filepath.Join(repo, ".karta"), 0o755)
		_ = os.WriteFile(filepath.Join(repo, ".karta", "config.yaml"), []byte("types:\n  note:\n    dir: notes\n    filename: \"{{.Date}}-{{.Slug}}.md\"\n  daily:\n    dir: daily\n    filename: \"{{.Date}}.md\"\n    inherit_last: true\n"), 0o644)
		_ = os.MkdirAll(filepath.Join(repo, "daily"), 0o755)
		_ = os.MkdirAll(filepath.Join(repo, "notes", "sub"), 0o755)
		_ = os.MkdirAll(filepath.Join(repo, "inbox"), 0o755)
		_ = os.WriteFile(filepath.Join(repo, "notes", "arch.md"), []byte("---\ntitle: Arch\ntags: [go]\n---\n\nHablé con @ana.\n"), 0o644)
		_ = os.WriteFile(filepath.Join(repo, "daily", "2026-12-01.md"), []byte("- [ ] Vieja\n"), 0o644)
		_ = os.WriteFile(filepath.Join(repo, "daily", "2026-12-15.md"), []byte("Ver [[arch]].\n- [ ] Activa\n"), 0o644)

		if err := run([]string{"snapshot", "--dir", repo}, &out, &errBuf); err != nil {
			t.Fatalf("snapshot: %v", err)
		}
		var snap snapshotPayload
		if err := json.Unmarshal(out.Bytes(), &snap); err != nil {
			t.Fatalf("unmarshal snapshot: %v\n%s", err, out.String())
		}
		if len(snap.Notes) != 3 || len(snap.Tags) != 1 || len(snap.Entities) != 1 {
			t.Errorf("unexpected snapshot counts: notes=%d tags=%v entities=%v", len(snap.Notes), snap.Tags, snap.Entities)
		}
		if len(snap.Tasks) != 1 || snap.Tasks[0].Text != "Activa" {
			t.Errorf("tasks = %+v, want only Activa", snap.Tasks)
		}
		if bl := snap.Backlinks["notes/arch.md"]; len(bl) != 1 || bl[0] != "daily/2026-12-15.md" {
			t.Errorf("backlinks = %+v, want notes/arch.md <- daily/2026-12-15.md", snap.Backlinks)
		}
		if len(snap.Types) != 2 || snap.Types[0] != "daily" || snap.Types[1] != "note" {
			t.Errorf("types = %v, want [daily note]", snap.Types)
		}
		if len(snap.Dirs) != 4 || snap.Dirs[0] != "daily" || snap.Dirs[1] != "inbox" || snap.Dirs[2] != "notes" || snap.Dirs[3] != "notes/sub" {
			t.Errorf("dirs = %v, want [daily inbox notes notes/sub]", snap.Dirs)
		}
	})

	t.Run("new_with_folder_and_move_json", func(t *testing.T) {
		repo := t.TempDir()
		var out, errBuf bytes.Buffer
		_ = os.MkdirAll(filepath.Join(repo, ".karta"), 0o755)
		_ = os.WriteFile(filepath.Join(repo, ".karta", "config.yaml"), []byte("types:\n  daily:\n    dir: daily\n    filename: \"{{.Date}}.md\"\n    inherit_last: true\n"), 0o644)
		if err := run([]string{"new", "--dir", repo, "--folder", "inbox", "--json", "Borrador"}, &out, &errBuf); err != nil {
			t.Fatalf("new --folder: %v", err)
		}
		var created creator.CreateResult
		if err := json.Unmarshal(out.Bytes(), &created); err != nil {
			t.Fatalf("unmarshal create: %v", err)
		}
		if !strings.HasPrefix(created.Path, "inbox/") {
			t.Fatalf("created path = %q, want inbox/ prefix", created.Path)
		}

		out.Reset()
		if err := run([]string{"move", "--dir", repo, "--json", created.Path, "archive"}, &out, &errBuf); err != nil {
			t.Fatalf("move: %v", err)
		}
		var moved creator.MoveResult
		if err := json.Unmarshal(out.Bytes(), &moved); err != nil {
			t.Fatalf("unmarshal move: %v", err)
		}
		if moved.OldPath != created.Path || !strings.HasPrefix(moved.NewPath, "archive/") {
			t.Errorf("unexpected move result: %+v", moved)
		}

		out.Reset()
		if err := run([]string{"rename", "--dir", repo, "--json", moved.NewPath, "renamed-draft"}, &out, &errBuf); err != nil {
			t.Fatalf("rename: %v", err)
		}
		var renamed creator.RenameResult
		if err := json.Unmarshal(out.Bytes(), &renamed); err != nil {
			t.Fatalf("unmarshal rename: %v", err)
		}
		if renamed.OldPath != moved.NewPath || renamed.NewPath != "archive/renamed-draft.md" {
			t.Errorf("unexpected rename result: %+v", renamed)
		}

		out.Reset()
		if err := run([]string{"delete", "--dir", repo, "--json", renamed.NewPath}, &out, &errBuf); err != nil {
			t.Fatalf("delete: %v", err)
		}
		var del map[string]string
		if err := json.Unmarshal(out.Bytes(), &del); err != nil {
			t.Fatalf("unmarshal delete: %v", err)
		}
		if del["deleted"] != renamed.NewPath {
			t.Errorf("deleted = %q, want %q", del["deleted"], renamed.NewPath)
		}
	})

	t.Run("type_save_list_and_delete_json", func(t *testing.T) {
		repo := t.TempDir()
		var out, errBuf bytes.Buffer
		payload := `{"name":"weekly","dir":"weekly","filename":"{{.Date}}.md","inherit_last":true,"template_content":"# Weekly\n","tags":["weekly"]}`
		if err := runWithStdin([]string{"type", "save", "--dir", repo}, strings.NewReader(payload), &out, &errBuf); err != nil {
			t.Fatalf("type save: %v", err)
		}

		out.Reset()
		if err := run([]string{"types", "--dir", repo, "--json"}, &out, &errBuf); err != nil {
			t.Fatalf("types: %v", err)
		}
		var defs []creator.TypeDefinition
		if err := json.Unmarshal(out.Bytes(), &defs); err != nil {
			t.Fatalf("unmarshal types: %v", err)
		}
		if len(defs) != 1 || defs[0].Name != "weekly" || !defs[0].InheritLast {
			t.Errorf("unexpected types: %+v", defs)
		}

		out.Reset()
		if err := run([]string{"type", "delete", "--dir", repo, "--json", "weekly"}, &out, &errBuf); err != nil {
			t.Fatalf("type delete: %v", err)
		}
	})

	t.Run("folder_create_and_delete_json", func(t *testing.T) {
		repo := t.TempDir()
		var out, errBuf bytes.Buffer
		if err := run([]string{"folder", "create", "--dir", repo, "--json", "Work/Sub"}, &out, &errBuf); err != nil {
			t.Fatalf("folder create: %v", err)
		}
		if !strings.Contains(out.String(), `"Work/Sub"`) {
			t.Errorf("unexpected folder create output: %s", out.String())
		}

		out.Reset()
		if err := run([]string{"folder", "delete", "--dir", repo, "--force", "--json", "Work"}, &out, &errBuf); err != nil {
			t.Fatalf("folder delete: %v", err)
		}
		if !strings.Contains(out.String(), `"Work"`) {
			t.Errorf("unexpected folder delete output: %s", out.String())
		}
	})

	t.Run("help_agent_and_subcommand_docs", func(t *testing.T) {
		var out, errBuf bytes.Buffer
		if err := run([]string{"help", "--agent"}, &out, &errBuf); err != nil {
			t.Fatalf("help --agent: %v", err)
		}
		if !strings.Contains(out.String(), "Karta CLI — Agent Reference") ||
			!strings.Contains(out.String(), "karta snapshot") ||
			!strings.Contains(out.String(), "{{.Title}}") ||
			!strings.Contains(out.String(), "Utility Commands (do not take --dir or --json)") {
			t.Errorf("unexpected agent guide: %s", out.String())
		}

		out.Reset()
		if err := run([]string{"help", "new"}, &out, &errBuf); err != nil {
			t.Fatalf("help new: %v", err)
		}
		if !strings.Contains(out.String(), "karta new") || !strings.Contains(out.String(), "replaces the type's configured dir") {
			t.Errorf("unexpected help new output: %s", out.String())
		}

		out.Reset()
		if err := run([]string{"help", "type"}, &out, &errBuf); err != nil {
			t.Fatalf("help type: %v", err)
		}
		if !strings.Contains(out.String(), "FULL replacement") || !strings.Contains(out.String(), "{{.Slug}}") {
			t.Errorf("unexpected help type output: %s", out.String())
		}

		if err := run([]string{"help", "daily"}, &out, &errBuf); err == nil {
			t.Errorf("expected error for removed daily help topic")
		}

		if err := run([]string{"help", "nope"}, &out, &errBuf); err == nil {
			t.Errorf("expected error for unknown help topic")
		}
	})

	t.Run("unknown_command_returns_error", func(t *testing.T) {
		var out, errBuf bytes.Buffer
		if err := run([]string{"nope"}, &out, &errBuf); err == nil {
			t.Fatalf("expected error for unknown command")
		}
	})
}
