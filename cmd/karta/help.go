package main

import (
	"fmt"
	"io"
)

const agentGuideText = `# Karta CLI — Agent Reference

Karta manages a plain-Markdown notebook directory. Every .md file is a valid note.

## Conventions
- **Notebook dir:** resolved via --dir <path>, then $KARTA_DIR, then ".".
- **Streams:** clean output/JSON on stdout; parse warnings & errors on stderr. Empty JSON lists are always [] (never null).
- **Frontmatter:** optional YAML (title, date: YYYY-MM-DD, tags: [a, b]). Title fallback: frontmatter title -> first # H1 -> filename slug.
- **Semantics (outside fenced/inline code):** @entity (not emails), [[wikilink]] or [[target|alias]], tasks (- [ ] / - [x] with 1-based real line).
- **Config:** optional .karta/config.yaml defines custom note types (dir, filename, template, inherit_last, tags).
- **Sorting:** notes are ordered newest-first (frontmatter date -> file mtime -> path desc).

## Read Commands (all support --dir and --json)
- karta snapshot
  Full state in one call: { notes, dirs, tags, entities, tasks, backlinks, types, inherit_types }.
- karta list [--tag t1,t2] [--entity @name]
  Returns []Note ({ path, slug, title, date, tags, excerpt, entities, links, tasks, code_blocks }).
- karta search <query...>
  Case-insensitive path/title (line: 0) and body line match (line >= 1): []{ note_path, note_title, line, text }.
- karta backlinks <path-or-slug>
  Notes linking to target: []Note.
- karta tasks [--all]
  Pending - [ ] tasks: []{ note_path, note_title, text, done, line }.
  By default, inherit_last folders only include tasks from their latest note; use --all for full history.
- karta snippets [--lang go]
  Code blocks: []{ note_path, note_title, language, content }.
- karta tags | karta entities
  Sorted unique []string catalogs.
- karta types
  Configured types with template contents: []{ name, dir, filename, template, template_content, inherit_last, tags }.

## Write Commands (all support --dir and --json)
- karta new [--type <name>] [--folder <subpath>] [--tag t1,t2] [title...]
  Creates a note (omit --type for a plain freeform note; omit title for inherit_last types to use today's date).
  Note: --folder replaces the type's configured dir (it does not concatenate).
  Idempotent: does not overwrite if file exists. Returns { path, full_path, slug, title, created }.
- karta move <src-rel> <dest-dir>
  Moves note safely inside notebook. Returns { old_path, new_path, full_path }.
- karta rename <src-rel> <new-name>
  Renames note safely and rewrites incoming [[wikilinks]] across the notebook. Returns { old_path, new_path, full_path, updated_links }.
- karta delete <rel-path>
  Deletes a note file. Returns { deleted }.
- karta folder create <rel-path> | karta folder delete [--force] <rel-path>
  Creates or deletes folders (--force required for non-empty).
- karta type save (reads TypeDefinition JSON from stdin) | karta type delete <name>
  Manages .karta/config.yaml and .karta/templates/<name>.md.
  Note: type save performs a FULL replacement of the type definition (not a partial merge); omitting template/template_content clears any existing template reference.
  Template/filename placeholders: {{.Title}}, {{.Date}} (YYYY-MM-DD), {{.Slug}}, {{.Tags}}.
- karta init
  Creates an empty, agnostic .karta/config.yaml (types: {}) if missing.

## Utility Commands (do not take --dir or --json)
- karta render [file]
  Converts Markdown (file or stdin) to GFM HTML with callouts, karta://note/<target>, and karta://entity/<name>.
`

var commandHelp = map[string]string{
	"snapshot": `karta snapshot [--dir <path>]
Output full notebook state as JSON in a single call.
JSON: { "notes": [], "dirs": [], "tags": [], "entities": [], "tasks": [], "backlinks": {}, "types": [], "inherit_types": [] }
Example: karta snapshot --dir ~/notes`,

	"list": `karta list [--dir <path>] [--tag t1,t2] [--entity @name] [--json]
List notes ordered newest-first. Multiple tags use AND matching (case-insensitive).
JSON: []Note ({ path, slug, title, date, tags, excerpt, entities, links, tasks, code_blocks })
Example: karta list --tag go,backend --entity @juan --json`,

	"search": `karta search [--dir <path>] [--json] <query...>
Case-insensitive substring search across note paths, titles (line: 0), and body lines (real 1-based line).
JSON: []{ "note_path", "note_title", "line", "text" }
Example: karta search --json replication lag`,

	"backlinks": `karta backlinks [--dir <path>] [--json] <path-or-slug>
List notes containing [[wikilinks]] pointing to target (resolved by relative path or slug).
JSON: []Note
Example: karta backlinks arquitectura --json`,

	"tasks": `karta tasks [--dir <path>] [--all] [--json]
List pending (- [ ]) tasks with real 1-based file line numbers.
By default, inherit_last folders only report tasks from their latest note; pass --all for full history.
JSON: []{ "note_path", "note_title", "text", "done", "line" }
Example: karta tasks --json`,

	"snippets": `karta snippets [--dir <path>] [--lang <lang>] [--json]
List fenced code blocks across the notebook, optionally filtered by language.
JSON: []{ "note_path", "note_title", "language", "content" }
Example: karta snippets --lang go --json`,

	"tags": `karta tags [--dir <path>] [--json]
List all unique frontmatter tags sorted alphabetically.
JSON: []string`,

	"entities": `karta entities [--dir <path>] [--json]
List all unique inline @entities sorted alphabetically.
JSON: []string`,

	"new": `karta new [--dir <path>] [--type <name>] [--folder <subpath>] [--tag t1,t2] [--json] [title...]
Create a note. Omit --type for a plain freeform note; omit title on inherit_last types to default to today's date.
--folder <subpath> replaces the type's configured dir (it does not concatenate).
Does not overwrite an existing file (created: false).
JSON: { "path", "full_path", "slug", "title", "created" }
Example: karta new --type Libro --folder Libros/Arquitectura --json "Clean Code"`,

	"move": `karta move [--dir <path>] [--json] <src-rel> <dest-dir>
Move a note to another folder inside the notebook without overwriting existing files.
JSON: { "old_path", "new_path", "full_path" }
Example: karta move notes/draft.md archive --json`,

	"rename": `karta rename [--dir <path>] [--json] <src-rel> <new-name>
Rename a note inside the notebook (keeping its folder if <new-name> has no '/') and update incoming [[wikilinks]].
Never overwrites an existing file.
JSON: { "old_path", "new_path", "full_path", "updated_links" }
Example: karta rename notes/old-name.md new-name --json`,

	"delete": `karta delete [--dir <path>] [--json] <rel-path>
Delete a single note file inside the notebook.
JSON: { "deleted": "<rel-path>" }
Example: karta delete notes/old.md --json`,

	"folder": `karta folder <create|delete> [flags] <rel-path>
Create or delete folders inside the notebook (hidden folders starting with '.' are rejected).
  create [--dir] [--json] <path>          -> { "path": "<rel>" }
  delete [--dir] [--force] [--json] <path> -> { "deleted": "<rel>" } (--force required if non-empty)
Example: karta folder create Projects/Alpha --json`,

	"types": `karta types [--dir <path>] [--json]
List configured note types from .karta/config.yaml including template contents.
JSON: []{ "name", "dir", "filename", "template", "template_content", "inherit_last", "tags" }`,

	"type": `karta type <save|delete> [flags]
Manage note types in .karta/config.yaml and templates in .karta/templates/.
  save [--dir]                 Reads TypeDefinition JSON from stdin and returns saved JSON.
                               Performs a FULL replacement (not merge): omitting template/template_content clears the template reference.
  delete [--dir] [--json] <n>  Removes type from config (keeps existing notes).
Template/filename placeholders: {{.Title}}, {{.Date}} (YYYY-MM-DD), {{.Slug}}, {{.Tags}}.`,

	"render": `karta render [file]
Render Markdown (from file path or stdin) to GFM HTML, stripping YAML frontmatter,
styling callouts (> [!INFO], > [!WARNING], ...), and linking [[wikilinks]] and @entities.
Note: render does not accept --dir or --json.
Example: karta render notes/arch.md`,

	"init": `karta init [--dir <path>] [--json]
Create an empty, agnostic .karta/config.yaml (types: {}) if one does not already exist.
JSON: { "path", "created" }`,
}

func cmdHelp(args []string, stdout io.Writer) error {
	if len(args) == 0 {
		fmt.Fprint(stdout, usageText)
		return nil
	}
	if args[0] == "--agent" || args[0] == "-agent" || args[0] == "agent" {
		fmt.Fprint(stdout, agentGuideText)
		return nil
	}
	doc, ok := commandHelp[args[0]]
	if !ok {
		return fmt.Errorf("no help entry for %q (run 'karta help' or 'karta help --agent')", args[0])
	}
	fmt.Fprintln(stdout, doc)
	return nil
}
