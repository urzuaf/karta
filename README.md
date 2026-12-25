<div align="center">

<img src="macos/Resources/AppIcon.svg" width="108" height="108" alt="Karta App Icon" />

# Karta

**A small macOS app and Go CLI for taking customizable plain-Markdown notes.**

</div>

---

Karta works directly on a plain folder of `.md` files with no database, no proprietary format, and no vendor lock-in. You can define custom note types with Markdown templates or content inheritance from the previous note (useful for dailies or recurring logs), and keep editing your files with any other editor or tool at any time.

The Go CLI works standalone (with JSON output and a compact `help --agent` reference for AI agents) and runs on other platforms, while macOS gets the full experience with the native `Karta.app` desktop client.

## Install

Requires **Go 1.25+** and **macOS 14+** (with Swift 6 / Command Line Tools for the macOS app).

### macOS App (`Karta.app`)

Builds `Karta.app` (with the `karta` CLI embedded) and installs or updates it in `/Applications`:

```sh
./macos/bundle.sh --install
```

To build without installing (`macos/dist/Karta.app`):

```sh
./macos/bundle.sh
```

### CLI Only

```sh
go install ./cmd/karta
```

## CLI

```sh
karta list                       # list all notes
karta search "query"             # full-text search by title and content
karta new "Note Title"           # create a plain note
karta new --type daily           # create a note using a custom type
karta tasks                      # list pending tasks
karta backlinks path/to/note.md  # list notes linking to a note
karta tags                       # list #tags
karta entities                   # list @entities
```

All commands accept `--dir <path>` (or `$KARTA_DIR`) and `--json`.

### Help

```sh
karta help               # list all commands
karta help <command>     # detailed flags and examples for a command
karta help --agent       # complete compact reference (ideal for AI agents)
```

## Agent Skill

This repository includes a base agent skill at [`.agents/skills/karta/SKILL.md`](.agents/skills/karta/SKILL.md) so AI agents know how to operate your notebook without running `karta help --agent` in every conversation.

To install it globally, copy the `karta` skill folder to your agent's global skills directory:

- **Antigravity / Gemini:**
  ```sh
  mkdir -p ~/.gemini/config/skills/karta
  cp .agents/skills/karta/SKILL.md ~/.gemini/config/skills/karta/SKILL.md
  ```
- **Claude Code:**
  ```sh
  mkdir -p ~/.claude/skills/karta
  cp .agents/skills/karta/SKILL.md ~/.claude/skills/karta/SKILL.md
  ```
- **Other agents:** follow the global or workspace skills location defined in your preferred agent's documentation.

After copying, edit `SKILL.md` to set `<NOTEBOOK_DIR>` to your notebook path and optionally add your own writing or organization guidelines.
