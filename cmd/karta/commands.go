package main

import (
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"os"
	"slices"
	"strings"

	"karta/internal/creator"
	"karta/internal/index"
	"karta/internal/notes"
)

const usageText = `karta - plain Markdown note engine

Usage:
  karta <command> [flags] [args]

Commands:
  init       Create starter .karta/config.yaml in the notebook
  list       List notes (filter with --tag, --entity)
  search     Search notes by name, title, and content
  backlinks  List notes linking to a target note
  tasks      List pending tasks (- [ ], use --all for full history)
  snippets   List code blocks (filter with --lang)
  tags       List all unique tags
  entities   List all unique @entities
  new        Create a new note (--type, --tag, --folder)
  move       Move a note to another folder (<src> <dest-dir>)
  rename     Rename a note and update incoming [[wikilinks]] (<src> <new-name>)
  delete     Delete a note (<path>)
  folder     Manage folders ('folder create <path>', 'folder delete [--force] <path>')
  types      List configured note types and templates
  type       Manage note types ('type save' from stdin, 'type delete <name>')
  render     Render Markdown (file or stdin) to GFM HTML
  snapshot   Output full notebook state as JSON
  help       Show help for a command ('karta help <cmd>' or 'karta help --agent')

Common flags:
  --dir <path>  Notebook directory (default: $KARTA_DIR or ".")
  --json        Output structured JSON
`

func run(args []string, stdout, stderr io.Writer) error {
	return runWithStdin(args, os.Stdin, stdout, stderr)
}

func runWithStdin(args []string, stdin io.Reader, stdout, stderr io.Writer) error {
	if len(args) == 0 || args[0] == "-h" || args[0] == "--help" {
		fmt.Fprint(stdout, usageText)
		return nil
	}
	if args[0] == "help" {
		return cmdHelp(args[1:], stdout)
	}

	switch args[0] {
	case "init":
		return cmdInit(args[1:], stdout, stderr)
	case "list":
		return cmdList(args[1:], stdout, stderr)
	case "search":
		return cmdSearch(args[1:], stdout, stderr)
	case "backlinks":
		return cmdBacklinks(args[1:], stdout, stderr)
	case "tasks":
		return cmdTasks(args[1:], stdout, stderr)
	case "snippets":
		return cmdSnippets(args[1:], stdout, stderr)
	case "tags":
		return cmdCatalog(args[1:], stdout, stderr, "tags")
	case "entities":
		return cmdCatalog(args[1:], stdout, stderr, "entities")
	case "new":
		return cmdNew(args[1:], stdout, stderr, "")
	case "move":
		return cmdMove(args[1:], stdout, stderr)
	case "rename":
		return cmdRename(args[1:], stdout, stderr)
	case "delete":
		return cmdDelete(args[1:], stdout, stderr)
	case "folder":
		return cmdFolder(args[1:], stdout, stderr)
	case "types":
		return cmdTypes(args[1:], stdout, stderr)
	case "type":
		return cmdType(args[1:], stdin, stdout, stderr)
	case "render":
		return cmdRender(args[1:], stdin, stdout, stderr)
	case "snapshot":
		return cmdSnapshot(args[1:], stdout, stderr)
	default:
		return fmt.Errorf("unknown command %q (run 'karta help')", args[0])
	}
}

func cmdInit(args []string, stdout, stderr io.Writer) error {
	fs, dir, asJSON := newFlagSet("init", stderr)
	if err := fs.Parse(args); err != nil {
		return err
	}
	path, created, err := creator.InitConfig(*dir)
	if err != nil {
		return err
	}
	if *asJSON {
		return writeJSON(stdout, map[string]any{"path": path, "created": created})
	}
	fmt.Fprintln(stdout, path)
	return nil
}

func cmdList(args []string, stdout, stderr io.Writer) error {
	fs, dir, asJSON := newFlagSet("list", stderr)
	tagFlag := fs.String("tag", "", "comma-separated tags")
	entityFlag := fs.String("entity", "", "filter by @entity")
	if err := fs.Parse(args); err != nil {
		return err
	}

	idx, err := loadIndex(*dir, stderr)
	if err != nil {
		return err
	}

	result := idx.ByTags(splitCSV(*tagFlag)...)
	if *entityFlag != "" {
		target := strings.TrimPrefix(*entityFlag, "@")
		var filtered []notes.Note
		for _, n := range result {
			for _, e := range n.Entities {
				if strings.EqualFold(e, target) {
					filtered = append(filtered, n)
					break
				}
			}
		}
		result = filtered
	}

	if *asJSON {
		return writeJSON(stdout, nonNil(result))
	}
	for _, n := range result {
		fmt.Fprintf(stdout, "%s\t%s\n", n.Path, n.Title)
	}
	return nil
}

func cmdSearch(args []string, stdout, stderr io.Writer) error {
	fs, dir, asJSON := newFlagSet("search", stderr)
	if err := fs.Parse(args); err != nil {
		return err
	}
	query := strings.TrimSpace(strings.Join(fs.Args(), " "))
	if query == "" {
		return errors.New("usage: karta search [flags] <query>")
	}

	idx, err := loadIndex(*dir, stderr)
	if err != nil {
		return err
	}
	matches := idx.Search(query)
	if *asJSON {
		return writeJSON(stdout, nonNil(matches))
	}
	for _, m := range matches {
		if m.Line > 0 {
			fmt.Fprintf(stdout, "%s:%d\t%s\n", m.NotePath, m.Line, m.Text)
		} else {
			fmt.Fprintf(stdout, "%s\t%s\n", m.NotePath, m.Text)
		}
	}
	return nil
}

func cmdBacklinks(args []string, stdout, stderr io.Writer) error {
	fs, dir, asJSON := newFlagSet("backlinks", stderr)
	if err := fs.Parse(args); err != nil {
		return err
	}
	if fs.NArg() < 1 {
		return errors.New("usage: karta backlinks [flags] <target>")
	}

	idx, err := loadIndex(*dir, stderr)
	if err != nil {
		return err
	}
	result := idx.Backlinks(fs.Arg(0))
	if *asJSON {
		return writeJSON(stdout, nonNil(result))
	}
	for _, n := range result {
		fmt.Fprintf(stdout, "%s\t%s\n", n.Path, n.Title)
	}
	return nil
}

func cmdTasks(args []string, stdout, stderr io.Writer) error {
	fs, dir, asJSON := newFlagSet("tasks", stderr)
	all := fs.Bool("all", false, "include tasks from historical inherit_last notes")
	if err := fs.Parse(args); err != nil {
		return err
	}

	idx, err := loadIndex(*dir, stderr)
	if err != nil {
		return err
	}

	var latestDirs []string
	if !*all {
		cfg, err := creator.LoadConfig(*dir)
		if err != nil {
			return err
		}
		latestDirs = inheritLastDirs(cfg)
	}

	tasks := idx.PendingTasks(latestDirs...)
	if *asJSON {
		return writeJSON(stdout, nonNil(tasks))
	}
	for _, t := range tasks {
		fmt.Fprintf(stdout, "%s:%d\t%s\n", t.NotePath, t.Line, t.Text)
	}
	return nil
}

func cmdSnippets(args []string, stdout, stderr io.Writer) error {
	fs, dir, asJSON := newFlagSet("snippets", stderr)
	lang := fs.String("lang", "", "filter by language")
	if err := fs.Parse(args); err != nil {
		return err
	}

	idx, err := loadIndex(*dir, stderr)
	if err != nil {
		return err
	}
	snippets := idx.Snippets(*lang)
	if *asJSON {
		return writeJSON(stdout, nonNil(snippets))
	}
	for _, s := range snippets {
		fmt.Fprintf(stdout, "%s [%s]\t%s\n", s.NotePath, s.Language, s.NoteTitle)
	}
	return nil
}

func cmdCatalog(args []string, stdout, stderr io.Writer, kind string) error {
	fs, dir, asJSON := newFlagSet(kind, stderr)
	if err := fs.Parse(args); err != nil {
		return err
	}

	idx, err := loadIndex(*dir, stderr)
	if err != nil {
		return err
	}

	var items []string
	if kind == "tags" {
		items = idx.Tags()
	} else {
		items = idx.Entities()
	}
	if *asJSON {
		return writeJSON(stdout, nonNil(items))
	}
	for _, item := range items {
		fmt.Fprintln(stdout, item)
	}
	return nil
}

func cmdNew(args []string, stdout, stderr io.Writer, forcedType string) error {
	name := "new"
	if forcedType != "" {
		name = forcedType
	}
	fs, dir, asJSON := newFlagSet(name, stderr)
	typeFlag := fs.String("type", "", "note type from config (empty for plain note)")
	tagFlag := fs.String("tag", "", "extra comma-separated tags")
	folderFlag := fs.String("folder", "", "override destination subfolder")
	if err := fs.Parse(args); err != nil {
		return err
	}

	noteType := *typeFlag
	if forcedType != "" {
		noteType = forcedType
	}

	cfg, err := creator.LoadConfig(*dir)
	if err != nil {
		return err
	}
	res, err := creator.Create(*dir, cfg, creator.CreateOptions{
		Type:  noteType,
		Title: strings.Join(fs.Args(), " "),
		Dir:   *folderFlag,
		Tags:  splitCSV(*tagFlag),
	})
	if err != nil {
		return err
	}

	if *asJSON {
		return writeJSON(stdout, res)
	}
	fmt.Fprintln(stdout, res.FullPath)
	return nil
}

func cmdMove(args []string, stdout, stderr io.Writer) error {
	fs, dir, asJSON := newFlagSet("move", stderr)
	if err := fs.Parse(args); err != nil {
		return err
	}
	if fs.NArg() != 2 {
		return errors.New("usage: karta move [flags] <src> <dest-dir>")
	}

	res, err := creator.Move(*dir, fs.Arg(0), fs.Arg(1))
	if err != nil {
		return err
	}
	if *asJSON {
		return writeJSON(stdout, res)
	}
	fmt.Fprintln(stdout, res.NewPath)
	return nil
}

func cmdRename(args []string, stdout, stderr io.Writer) error {
	fs, dir, asJSON := newFlagSet("rename", stderr)
	if err := fs.Parse(args); err != nil {
		return err
	}
	if fs.NArg() != 2 {
		return errors.New("usage: karta rename [flags] <src> <new-name>")
	}

	res, err := creator.Rename(*dir, fs.Arg(0), fs.Arg(1))
	if err != nil {
		return err
	}
	if *asJSON {
		return writeJSON(stdout, res)
	}
	fmt.Fprintln(stdout, res.NewPath)
	return nil
}

func cmdDelete(args []string, stdout, stderr io.Writer) error {
	fs, dir, asJSON := newFlagSet("delete", stderr)
	if err := fs.Parse(args); err != nil {
		return err
	}
	if fs.NArg() != 1 {
		return errors.New("usage: karta delete [flags] <path>")
	}

	deleted, err := creator.Delete(*dir, fs.Arg(0))
	if err != nil {
		return err
	}
	if *asJSON {
		return writeJSON(stdout, map[string]string{"deleted": deleted})
	}
	fmt.Fprintln(stdout, deleted)
	return nil
}

func cmdFolder(args []string, stdout, stderr io.Writer) error {
	if len(args) == 0 {
		return errors.New("usage: karta folder <create|delete> [flags] <path>")
	}
	switch args[0] {
	case "create":
		fs, dir, asJSON := newFlagSet("folder create", stderr)
		if err := fs.Parse(args[1:]); err != nil {
			return err
		}
		if fs.NArg() != 1 {
			return errors.New("usage: karta folder create [flags] <path>")
		}
		rel, err := creator.CreateFolder(*dir, fs.Arg(0))
		if err != nil {
			return err
		}
		if *asJSON {
			return writeJSON(stdout, map[string]string{"path": rel})
		}
		fmt.Fprintln(stdout, rel)
		return nil
	case "delete":
		fs, dir, asJSON := newFlagSet("folder delete", stderr)
		force := fs.Bool("force", false, "delete non-empty folder recursively")
		if err := fs.Parse(args[1:]); err != nil {
			return err
		}
		if fs.NArg() != 1 {
			return errors.New("usage: karta folder delete [flags] <path>")
		}
		deleted, err := creator.DeleteFolder(*dir, fs.Arg(0), *force)
		if err != nil {
			return err
		}
		if *asJSON {
			return writeJSON(stdout, map[string]string{"deleted": deleted})
		}
		fmt.Fprintln(stdout, deleted)
		return nil
	default:
		return fmt.Errorf("unknown folder subcommand %q (use 'create' or 'delete')", args[0])
	}
}

func cmdTypes(args []string, stdout, stderr io.Writer) error {
	fs, dir, asJSON := newFlagSet("types", stderr)
	if err := fs.Parse(args); err != nil {
		return err
	}
	defs, err := creator.ListTypes(*dir)
	if err != nil {
		return err
	}
	if *asJSON {
		return writeJSON(stdout, nonNil(defs))
	}
	for _, d := range defs {
		fmt.Fprintf(stdout, "%s\t%s\t%s\n", d.Name, d.Dir, d.Filename)
	}
	return nil
}

func cmdType(args []string, stdin io.Reader, stdout, stderr io.Writer) error {
	if len(args) == 0 {
		return errors.New("usage: karta type <save|delete> [flags]")
	}
	switch args[0] {
	case "save":
		fs, dir, _ := newFlagSet("type save", stderr)
		if err := fs.Parse(args[1:]); err != nil {
			return err
		}
		var def creator.TypeDefinition
		if err := json.NewDecoder(stdin).Decode(&def); err != nil {
			return fmt.Errorf("invalid type JSON: %w", err)
		}
		saved, err := creator.SaveType(*dir, def)
		if err != nil {
			return err
		}
		return writeJSON(stdout, saved)
	case "delete":
		fs, dir, asJSON := newFlagSet("type delete", stderr)
		if err := fs.Parse(args[1:]); err != nil {
			return err
		}
		if fs.NArg() != 1 {
			return errors.New("usage: karta type delete [flags] <name>")
		}
		name := fs.Arg(0)
		if err := creator.DeleteType(*dir, name); err != nil {
			return err
		}
		if *asJSON {
			return writeJSON(stdout, map[string]string{"deleted": name})
		}
		fmt.Fprintln(stdout, name)
		return nil
	default:
		return fmt.Errorf("unknown type subcommand %q (use 'save' or 'delete')", args[0])
	}
}

func cmdRender(args []string, stdin io.Reader, stdout, stderr io.Writer) error {
	fs := flag.NewFlagSet("render", flag.ContinueOnError)
	fs.SetOutput(stderr)
	if err := fs.Parse(args); err != nil {
		return err
	}

	var raw []byte
	var err error
	if fs.NArg() > 0 {
		raw, err = os.ReadFile(fs.Arg(0))
	} else {
		raw, err = io.ReadAll(stdin)
	}
	if err != nil {
		return err
	}

	html, err := notes.RenderHTML(raw)
	if err != nil {
		return err
	}
	_, err = io.WriteString(stdout, html)
	return err
}

type snapshotPayload struct {
	Notes        []notes.Note        `json:"notes"`
	Dirs         []string            `json:"dirs"`
	Tags         []string            `json:"tags"`
	Entities     []string            `json:"entities"`
	Tasks        []index.TaskItem    `json:"tasks"`
	Backlinks    map[string][]string `json:"backlinks"`
	Types        []string            `json:"types"`
	InheritTypes []string            `json:"inherit_types"`
}

func cmdSnapshot(args []string, stdout, stderr io.Writer) error {
	fs, dir, _ := newFlagSet("snapshot", stderr)
	if err := fs.Parse(args); err != nil {
		return err
	}

	idx, err := loadIndex(*dir, stderr)
	if err != nil {
		return err
	}
	cfg, err := creator.LoadConfig(*dir)
	if err != nil {
		return err
	}

	types := make([]string, 0, len(cfg.Types))
	inheritTypes := make([]string, 0)
	for name, nt := range cfg.Types {
		types = append(types, name)
		if nt.InheritLast {
			inheritTypes = append(inheritTypes, name)
		}
	}
	slices.Sort(types)
	slices.Sort(inheritTypes)

	return writeJSON(stdout, snapshotPayload{
		Notes:        nonNil(idx.Notes),
		Dirs:         nonNil(idx.Dirs),
		Tags:         nonNil(idx.Tags()),
		Entities:     nonNil(idx.Entities()),
		Tasks:        nonNil(idx.PendingTasks(inheritLastDirs(cfg)...)),
		Backlinks:    idx.BacklinkPaths(),
		Types:        types,
		InheritTypes: inheritTypes,
	})
}

func inheritLastDirs(cfg creator.Config) []string {
	var dirs []string
	for _, nt := range cfg.Types {
		if nt.InheritLast && nt.Dir != "" {
			dirs = append(dirs, nt.Dir)
		}
	}
	return dirs
}

func newFlagSet(name string, stderr io.Writer) (*flag.FlagSet, *string, *bool) {
	defaultDir := os.Getenv("KARTA_DIR")
	if defaultDir == "" {
		defaultDir = "."
	}
	fs := flag.NewFlagSet(name, flag.ContinueOnError)
	fs.SetOutput(stderr)
	dir := fs.String("dir", defaultDir, "notebook directory")
	asJSON := fs.Bool("json", false, "output JSON")
	return fs, dir, asJSON
}

func loadIndex(dir string, stderr io.Writer) (*index.Index, error) {
	idx, err := index.Build(dir)
	if err != nil {
		return nil, err
	}
	for _, w := range idx.Warnings {
		fmt.Fprintf(stderr, "warning: %s: %v\n", w.Path, w.Err)
	}
	return idx, nil
}

func writeJSON(w io.Writer, v any) error {
	enc := json.NewEncoder(w)
	enc.SetIndent("", "  ")
	return enc.Encode(v)
}

func splitCSV(raw string) []string {
	if strings.TrimSpace(raw) == "" {
		return nil
	}
	var out []string
	for _, part := range strings.Split(raw, ",") {
		if trimmed := strings.TrimSpace(part); trimmed != "" {
			out = append(out, trimmed)
		}
	}
	return out
}

func nonNil[T any](s []T) []T {
	if s == nil {
		return []T{}
	}
	return s
}
