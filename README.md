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
