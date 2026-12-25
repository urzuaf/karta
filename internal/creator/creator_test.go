package creator

import (
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
	"time"

	"karta/internal/notes"
)

func writeFile(t *testing.T, root, rel, content string) {
	t.Helper()
	full := filepath.Join(root, filepath.FromSlash(rel))
	if err := os.MkdirAll(filepath.Dir(full), 0o755); err != nil {
		t.Fatalf("mkdir %s: %v", rel, err)
	}
	if err := os.WriteFile(full, []byte(content), 0o644); err != nil {
		t.Fatalf("write %s: %v", rel, err)
	}
}

func TestLoadConfig(t *testing.T) {
	t.Run("empty_when_missing", func(t *testing.T) {
		cfg, err := LoadConfig(t.TempDir())
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}
		if len(cfg.Types) != 0 {
			t.Errorf("expected empty Types when config missing, got %+v", cfg.Types)
		}
	})

	t.Run("init_config_creates_starter_without_overwriting", func(t *testing.T) {
		root := t.TempDir()
		path, created, err := InitConfig(root)
		if err != nil || !created {
			t.Fatalf("InitConfig first call = (%q, %v, %v)", path, created, err)
		}
		cfg, err := LoadConfig(root)
		if err != nil {
			t.Fatalf("LoadConfig after init: %v", err)
		}
		if len(cfg.Types) != 0 {
			t.Errorf("expected empty Types from agnostic InitConfig, got %+v", cfg.Types)
		}

		_, createdAgain, err := InitConfig(root)
		if err != nil || createdAgain {
			t.Errorf("InitConfig second call = (%v, %v), want (false, nil)", createdAgain, err)
		}
	})

	t.Run("loads_valid_config", func(t *testing.T) {
		root := t.TempDir()
		writeFile(t, root, ".karta/config.yaml", `
types:
  snippet:
    dir: snippets
    filename: "{{.Slug}}.md"
    tags: [snippet]
`)
		cfg, err := LoadConfig(root)
		if err != nil {
			t.Fatalf("expected no error, got %v", err)
		}
		sn, ok := cfg.Types["snippet"]
		if !ok || sn.Dir != "snippets" || sn.Filename != "{{.Slug}}.md" {
			t.Errorf("unexpected snippet config: %+v", sn)
		}
	})

	t.Run("error_on_invalid_yaml", func(t *testing.T) {
		root := t.TempDir()
		writeFile(t, root, ".karta/config.yaml", "types: [broken")
		if _, err := LoadConfig(root); err == nil {
			t.Fatalf("expected error on invalid YAML, got nil")
		}
	})
}

func TestCreate(t *testing.T) {
	day := time.Date(2026, 12, 23, 10, 0, 0, 0, time.UTC)

	initStarter := func(t *testing.T, root string) Config {
		t.Helper()
		cfg := Config{
			Types: map[string]NoteType{
				"note":  {Dir: "notes", Filename: "{{.Date}}-{{.Slug}}.md"},
				"daily": {Dir: "daily", Filename: "{{.Date}}.md", InheritLast: true, Tags: []string{"daily"}},
			},
		}
		if err := SaveConfig(root, cfg); err != nil {
			t.Fatalf("SaveConfig: %v", err)
		}
		return cfg
	}

	t.Run("plain_note_works_without_config_and_unknown_type_fails", func(t *testing.T) {
		root := t.TempDir()
		cfg, _ := LoadConfig(root)

		res, err := Create(root, cfg, CreateOptions{Title: "Nota Libre", Date: day})
		if err != nil {
			t.Fatalf("Create plain note without config: %v", err)
		}
		if res.Path != "2026-12-23-nota-libre.md" {
			t.Errorf("Path = %q, want 2026-12-23-nota-libre.md", res.Path)
		}

		if _, err := Create(root, cfg, CreateOptions{Type: "inexistente", Title: "Hola", Date: day}); err == nil {
			t.Fatalf("expected error for unknown type when config is empty")
		}
	})

	t.Run("default_template_and_extra_tags", func(t *testing.T) {
		root := t.TempDir()
		cfg := initStarter(t, root)

		res, err := Create(root, cfg, CreateOptions{
			Type:  "note",
			Title: "Arquitectura Karta!",
			Date:  day,
			Tags:  []string{"go", "karta"},
		})
		if err != nil {
			t.Fatalf("Create: %v", err)
		}
		if !res.Created || res.Path != "notes/2026-12-23-arquitectura-karta.md" || res.Slug != "2026-12-23-arquitectura-karta" {
			t.Fatalf("unexpected CreateResult: %+v", res)
		}

		raw, err := os.ReadFile(res.FullPath)
		if err != nil {
			t.Fatalf("ReadFile: %v", err)
		}
		if !strings.Contains(string(raw), "tags: [go, karta]") {
			t.Errorf("expected inline tags format, got:\n%s", string(raw))
		}
		parsed, err := notes.Parse(res.Path, raw)
		if err != nil {
			t.Fatalf("Parse created note: %v", err)
		}
		if parsed.Title != "Arquitectura Karta!" || parsed.Date != "2026-12-23" {
			t.Errorf("parsed metadata = (%q, %q)", parsed.Title, parsed.Date)
		}
		if !slices.Equal(parsed.Tags, []string{"go", "karta"}) {
			t.Errorf("Tags = %v, want [go karta]", parsed.Tags)
		}

		emptyRes, err := Create(root, cfg, CreateOptions{Type: "note", Title: "Sin Tags", Date: day})
		if err != nil {
			t.Fatalf("Create empty tags: %v", err)
		}
		emptyRaw, _ := os.ReadFile(emptyRes.FullPath)
		if !strings.Contains(string(emptyRaw), "tags: []") {
			t.Errorf("expected tags: [] for note without tags, got:\n%s", string(emptyRaw))
		}
	})

	t.Run("custom_template", func(t *testing.T) {
		root := t.TempDir()
		writeFile(t, root, ".karta/config.yaml", `
types:
  snippet:
    dir: snippets
    filename: "{{.Slug}}.md"
    template: templates/snippet.md
    tags: [snippet]
`)
		writeFile(t, root, ".karta/templates/snippet.md", "# {{.Title}}\n\n```go\n// TODO\n```\n")

		cfg, err := LoadConfig(root)
		if err != nil {
			t.Fatalf("LoadConfig: %v", err)
		}
		res, err := Create(root, cfg, CreateOptions{Type: "snippet", Title: "HTTP Client", Date: day})
		if err != nil {
			t.Fatalf("Create: %v", err)
		}
		raw, _ := os.ReadFile(res.FullPath)
		if !strings.Contains(string(raw), "# HTTP Client") || !strings.Contains(string(raw), "```go") {
			t.Errorf("unexpected rendered template:\n%s", string(raw))
		}
	})

	t.Run("inherit_last_copies_previous_body_and_updates_frontmatter", func(t *testing.T) {
		root := t.TempDir()
		writeFile(t, root, "daily/2026-12-20.md", "---\ntitle: \"2026-12-20\"\ndate: \"2026-12-20\"\ntags: [daily]\n---\n\n## Pendientes\n- [ ] Viejo\n")
		writeFile(t, root, "daily/2026-12-22.md", "---\ntitle: \"2026-12-22\"\ndate: \"2026-12-22\"\ntags: [daily]\n---\n\n## Pendientes\n- [ ] Revisar PR\n- [x] Hecho\n")

		cfg := initStarter(t, root)
		res, err := Create(root, cfg, CreateOptions{Type: "daily", Date: day})
		if err != nil {
			t.Fatalf("Create: %v", err)
		}
		if !res.Created || res.Path != "daily/2026-12-23.md" {
			t.Fatalf("unexpected CreateResult: %+v", res)
		}

		raw, _ := os.ReadFile(res.FullPath)
		parsed, err := notes.Parse(res.Path, raw)
		if err != nil {
			t.Fatalf("Parse inherited note: %v", err)
		}
		if parsed.Date != "2026-12-23" || parsed.Title != "2026-12-23" {
			t.Errorf("frontmatter not updated: title=%q date=%q", parsed.Title, parsed.Date)
		}
		if !strings.Contains(parsed.Body, "- [ ] Revisar PR") || !strings.Contains(parsed.Body, "- [x] Hecho") {
			t.Errorf("Body did not inherit last note intact:\n%s", parsed.Body)
		}
	})

	t.Run("inherit_last_from_plain_note_without_frontmatter", func(t *testing.T) {
		root := t.TempDir()
		writeFile(t, root, "daily/2026-12-22.md", "## Notas\n- Apunte suelto\n")

		cfg := initStarter(t, root)
		res, err := Create(root, cfg, CreateOptions{Type: "daily", Date: day})
		if err != nil {
			t.Fatalf("Create: %v", err)
		}
		raw, _ := os.ReadFile(res.FullPath)
		parsed, err := notes.Parse(res.Path, raw)
		if err != nil {
			t.Fatalf("Parse: %v", err)
		}
		if !strings.Contains(parsed.Body, "- Apunte suelto") {
			t.Errorf("Body missing inherited plain content:\n%s", parsed.Body)
		}
	})

	t.Run("inherit_last_empty_dir_falls_back_to_template", func(t *testing.T) {
		root := t.TempDir()
		cfg := initStarter(t, root)
		res, err := Create(root, cfg, CreateOptions{Type: "daily", Date: day})
		if err != nil {
			t.Fatalf("Create: %v", err)
		}
		raw, _ := os.ReadFile(res.FullPath)
		if !strings.Contains(string(raw), "# 2026-12-23") {
			t.Errorf("expected default heading in empty-dir fallback, got:\n%s", string(raw))
		}
	})

	t.Run("does_not_overwrite_existing_note", func(t *testing.T) {
		root := t.TempDir()
		writeFile(t, root, "daily/2026-12-23.md", "Contenido ya existente")

		cfg := initStarter(t, root)
		res, err := Create(root, cfg, CreateOptions{Type: "daily", Date: day})
		if err != nil {
			t.Fatalf("Create: %v", err)
		}
		if res.Created {
			t.Errorf("expected Created=false for existing file")
		}
		raw, _ := os.ReadFile(res.FullPath)
		if string(raw) != "Contenido ya existente" {
			t.Errorf("existing file was overwritten: %q", string(raw))
		}
	})

	t.Run("unknown_type_returns_error", func(t *testing.T) {
		root := t.TempDir()
		cfg := initStarter(t, root)
		if _, err := Create(root, cfg, CreateOptions{Type: "unknown"}); err == nil {
			t.Fatalf("expected error for unknown type, got nil")
		}
	})

	t.Run("custom_dir_override_and_traversal_rejected", func(t *testing.T) {
		root := t.TempDir()
		cfg := initStarter(t, root)

		res, err := Create(root, cfg, CreateOptions{Type: "note", Title: "Sub Nota", Dir: "projects/alpha", Date: day})
		if err != nil {
			t.Fatalf("Create with Dir: %v", err)
		}
		if res.Path != "projects/alpha/2026-12-23-sub-nota.md" {
			t.Errorf("Path = %q, want projects/alpha/2026-12-23-sub-nota.md", res.Path)
		}

		if _, err := Create(root, cfg, CreateOptions{Type: "note", Title: "Escape", Dir: "../outside", Date: day}); err == nil {
			t.Errorf("expected error for path traversal in Dir")
		}
	})
}

func TestMove(t *testing.T) {
	t.Run("moves_note_and_creates_dest_dir", func(t *testing.T) {
		root := t.TempDir()
		writeFile(t, root, "notes/demo.md", "# Demo\n")

		res, err := Move(root, "notes/demo.md", "archive/2026")
		if err != nil {
			t.Fatalf("Move: %v", err)
		}
		if res.OldPath != "notes/demo.md" || res.NewPath != "archive/2026/demo.md" {
			t.Errorf("unexpected MoveResult: %+v", res)
		}
		if _, err := os.Stat(filepath.Join(root, "notes", "demo.md")); !os.IsNotExist(err) {
			t.Errorf("old file still exists")
		}
		if _, err := os.Stat(res.FullPath); err != nil {
			t.Errorf("new file missing: %v", err)
		}
	})

	t.Run("rejects_overwrite_and_path_traversal", func(t *testing.T) {
		root := t.TempDir()
		writeFile(t, root, "notes/a.md", "A")
		writeFile(t, root, "archive/a.md", "Existing")

		if _, err := Move(root, "notes/a.md", "archive"); err == nil {
			t.Errorf("expected error when destination already exists")
		}
		if _, err := Move(root, "../outside.md", "archive"); err == nil {
			t.Errorf("expected error for source path traversal")
		}
		if _, err := Move(root, "notes/a.md", "../../outside"); err == nil {
			t.Errorf("expected error for dest path traversal")
		}
	})
}

func TestDelete(t *testing.T) {
	t.Run("deletes_existing_note", func(t *testing.T) {
		root := t.TempDir()
		writeFile(t, root, "notes/bye.md", "# Bye\n")

		deleted, err := Delete(root, "notes/bye.md")
		if err != nil {
			t.Fatalf("Delete: %v", err)
		}
		if deleted != "notes/bye.md" {
			t.Errorf("deleted = %q, want notes/bye.md", deleted)
		}
		if _, err := os.Stat(filepath.Join(root, "notes", "bye.md")); !os.IsNotExist(err) {
			t.Errorf("file still exists after Delete")
		}
	})

	t.Run("rejects_directory_missing_and_traversal", func(t *testing.T) {
		root := t.TempDir()
		_ = os.MkdirAll(filepath.Join(root, "notes"), 0o755)

		if _, err := Delete(root, "notes"); err == nil {
			t.Errorf("expected error deleting directory")
		}
		if _, err := Delete(root, "notes/missing.md"); err == nil {
			t.Errorf("expected error deleting missing file")
		}
		if _, err := Delete(root, "../outside.md"); err == nil {
			t.Errorf("expected error for path traversal")
		}
	})
}

func TestTypeManagement(t *testing.T) {
	root := t.TempDir()

	saved, err := SaveType(root, TypeDefinition{
		Name:            "libro",
		Dir:             "books",
		Filename:        "{{.Slug}}.md",
		TemplateContent: "# {{.Title}}\n\n## Notas\n",
		InheritLast:     false,
		Tags:            []string{"libro"},
	})
	if err != nil {
		t.Fatalf("SaveType: %v", err)
	}
	if saved.Template != "templates/libro.md" {
		t.Errorf("Template = %q, want templates/libro.md", saved.Template)
	}

	list, err := ListTypes(root)
	if err != nil {
		t.Fatalf("ListTypes: %v", err)
	}
	if len(list) != 1 || list[0].Name != "libro" || !strings.Contains(list[0].TemplateContent, "## Notas") {
		t.Errorf("unexpected ListTypes: %+v", list)
	}

	if err := DeleteType(root, "libro"); err != nil {
		t.Fatalf("DeleteType: %v", err)
	}
	listAfter, _ := ListTypes(root)
	if len(listAfter) != 0 {
		t.Errorf("expected 0 types after delete, got %+v", listAfter)
	}
}

func TestFolders(t *testing.T) {
	root := t.TempDir()

	created, err := CreateFolder(root, "Proyectos/Sub")
	if err != nil || created != "Proyectos/Sub" {
		t.Fatalf("CreateFolder = (%q, %v)", created, err)
	}
	if _, err := CreateFolder(root, ".hidden"); err == nil {
		t.Errorf("expected error for hidden folder")
	}
	if _, err := CreateFolder(root, "../outside"); err == nil {
		t.Errorf("expected error for path traversal")
	}

	writeFile(t, root, "Proyectos/Sub/a.md", "# A")
	if _, err := DeleteFolder(root, "Proyectos", false); err == nil {
		t.Errorf("expected error deleting non-empty folder without force")
	}
	if _, err := DeleteFolder(root, "Proyectos", true); err != nil {
		t.Fatalf("DeleteFolder with force: %v", err)
	}
	if _, err := os.Stat(filepath.Join(root, "Proyectos")); !os.IsNotExist(err) {
		t.Errorf("folder still exists after forced delete")
	}
}
