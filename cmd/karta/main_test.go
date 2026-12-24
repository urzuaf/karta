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

	t.Run("new_daily_and_list_json_roundtrip", func(t *testing.T) {
		var out, errBuf bytes.Buffer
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
		if err := run([]string{"daily", "--dir", dir, "--json"}, &out, &errBuf); err != nil {
			t.Fatalf("daily: %v", err)
		}
		var daily creator.CreateResult
		if err := json.Unmarshal(out.Bytes(), &daily); err != nil {
			t.Fatalf("invalid JSON from daily: %v", err)
		}
		if !daily.Created || !strings.HasPrefix(daily.Path, "daily/") {
			t.Errorf("unexpected daily result: %+v", daily)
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
		dailyDir := filepath.Join(repo, "daily")
		if err := os.MkdirAll(dailyDir, 0o755); err != nil {
			t.Fatal(err)
		}
		_ = os.WriteFile(filepath.Join(dailyDir, "2026-12-01.md"), []byte("- [ ] Pendiente\n- [ ] Cerrada\n"), 0o644)
		_ = os.WriteFile(filepath.Join(dailyDir, "2026-12-15.md"), []byte("- [ ] Pendiente\n- [x] Cerrada\n"), 0o644)

		var out, errBuf bytes.Buffer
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

	t.Run("unknown_command_returns_error", func(t *testing.T) {
		var out, errBuf bytes.Buffer
		if err := run([]string{"nope"}, &out, &errBuf); err == nil {
			t.Fatalf("expected error for unknown command")
		}
	})
}
