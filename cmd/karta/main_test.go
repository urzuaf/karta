package main

import (
	"bytes"
	"encoding/json"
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

	t.Run("unknown_command_returns_error", func(t *testing.T) {
		var out, errBuf bytes.Buffer
		if err := run([]string{"nope"}, &out, &errBuf); err == nil {
			t.Fatalf("expected error for unknown command")
		}
	})
}
