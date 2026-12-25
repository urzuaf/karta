---
name: karta
description: >-
  Use this skill when the user asks to read, search, create, organize, rename,
  or document information in a Karta Markdown notebook.
---

# Karta Notebook Skill

Manage plain-Markdown notebooks through the `karta` CLI while editing note contents directly as `.md` files.

## Configuration & Notebook Path

- **Notebook directory:** `<NOTEBOOK_DIR>` (if unset, resolve via `--dir <path>`, `$KARTA_DIR`, or `.`).
- **Custom guidelines:** _(Optional — add your personal rules, naming conventions, or folder preferences here.)_

## Discovering Structure & Templates

- Run `karta types --dir <dir> --json` to see configured note types, target folders, filename patterns, and template contents.
- Inspect `<dir>/.karta/config.yaml` and `<dir>/.karta/templates/` if you need to review raw type definitions or templates.

## Core Workflows

### Read & Search
- **Full index (metadata, dirs, tags, entities, tasks, backlinks):** `karta snapshot --dir <dir>`
- **Search by name, title, or content:** `karta search --dir <dir> --json <query>`
- **Filter notes:** `karta list --dir <dir> --json [--tag t1,t2] [--entity @name]`
- **Read full note content:** Open the `.md` file directly from its `path` (e.g. `<dir>/<path>`). `snapshot` and `list` return metadata/excerpts, not the full body.

### Create, Organize & Edit
- **Create note:** `karta new --dir <dir> --json [--type <name>] [--folder <subpath>] [--tag t1,t2] [title]`
- **Rename note (updates incoming `[[wikilinks]]`):** `karta rename --dir <dir> --json <src-rel> <new-name>`
- **Move note:** `karta move --dir <dir> --json <src-rel> <dest-dir>`
- **Manage folders:** `karta folder create --dir <dir> --json <rel-path>`
- **Edit note body:** Patch the `.md` file directly with your file-editing tool, preserving YAML frontmatter (`title`, `date`, `tags`) if present.

## Full CLI Reference

Run `karta help --agent` (or `karta help <command>`) whenever you need exact flags, template placeholders (`{{.Title}}`, `{{.Date}}`, `{{.Slug}}`, `{{.Tags}}`), or JSON schemas.
