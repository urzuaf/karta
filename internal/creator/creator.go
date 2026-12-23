package creator

import (
	"bytes"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"text/template"
	"time"
	"unicode"

	"gopkg.in/yaml.v3"
	"karta/internal/notes"
)

type CreateOptions struct {
	Type  string
	Title string
	Date  time.Time
	Tags  []string
}

type CreateResult struct {
	Path     string `json:"path"`
	FullPath string `json:"full_path"`
	Slug     string `json:"slug"`
	Title    string `json:"title"`
	Created  bool   `json:"created"`
}

type templateData struct {
	Title string
	Date  string
	Slug  string
	Tags  []string
}

// Create creates a new note according to cfg and opts. If the target file already exists,
// it is not overwritten and Created is false.
func Create(root string, cfg Config, opts CreateOptions) (CreateResult, error) {
	typeName := opts.Type
	if typeName == "" {
		typeName = "note"
	}
	nt, ok := cfg.Types[typeName]
	if !ok {
		return CreateResult{}, fmt.Errorf("unknown note type %q", typeName)
	}

	now := opts.Date
	if now.IsZero() {
		now = time.Now()
	}
	dateStr := now.Format("2006-01-02")
	title := strings.TrimSpace(opts.Title)
	if title == "" {
		title = dateStr
	}

	data := templateData{
		Title: title,
		Date:  dateStr,
		Slug:  slugify(title),
		Tags:  mergeTags(nt.Tags, opts.Tags),
	}

	filenameTmpl := nt.Filename
	if filenameTmpl == "" {
		filenameTmpl = "{{.Date}}-{{.Slug}}.md"
	}
	filename, err := renderTemplate("filename", filenameTmpl, data)
	if err != nil {
		return CreateResult{}, err
	}

	relPath := filepath.ToSlash(filepath.Join(nt.Dir, filename))
	fullPath := filepath.Join(root, filepath.FromSlash(relPath))
	result := CreateResult{
		Path:     relPath,
		FullPath: fullPath,
		Slug:     strings.TrimSuffix(filepath.Base(filename), ".md"),
		Title:    data.Title,
	}

	if _, err := os.Stat(fullPath); err == nil {
		return result, nil
	}

	content, err := buildContent(root, nt, data)
	if err != nil {
		return CreateResult{}, err
	}

	if err := os.MkdirAll(filepath.Dir(fullPath), 0o755); err != nil {
		return CreateResult{}, err
	}
	if err := os.WriteFile(fullPath, []byte(content), 0o644); err != nil {
		return CreateResult{}, err
	}

	result.Created = true
	return result, nil
}

func buildContent(root string, nt NoteType, data templateData) (string, error) {
	if nt.InheritLast {
		targetDir := filepath.Join(root, filepath.FromSlash(nt.Dir))
		if prevPath, ok, err := lastMarkdownFile(targetDir); err != nil {
			return "", err
		} else if ok {
			raw, err := os.ReadFile(prevPath)
			if err != nil {
				return "", err
			}
			prev, _ := notes.Parse(filepath.Base(prevPath), raw)
			fm, err := renderFrontmatter(data)
			if err != nil {
				return "", err
			}
			body := strings.TrimLeft(prev.Body, "\n")
			if body == "" {
				return fm, nil
			}
			return fm + "\n" + body + "\n", nil
		}
	}

	if nt.Template != "" {
		tmplBytes, err := os.ReadFile(filepath.Join(root, ".karta", filepath.FromSlash(nt.Template)))
		if err != nil {
			return "", err
		}
		return renderTemplate("note", string(tmplBytes), data)
	}

	fm, err := renderFrontmatter(data)
	if err != nil {
		return "", err
	}
	return fmt.Sprintf("%s\n# %s\n", fm, data.Title), nil
}

func renderFrontmatter(data templateData) (string, error) {
	fmBytes, err := yaml.Marshal(notes.Frontmatter{
		Title: data.Title,
		Date:  data.Date,
		Tags:  data.Tags,
	})
	if err != nil {
		return "", err
	}
	return "---\n" + string(fmBytes) + "---\n", nil
}

func renderTemplate(name, text string, data templateData) (string, error) {
	tmpl, err := template.New(name).Parse(text)
	if err != nil {
		return "", err
	}
	var buf bytes.Buffer
	if err := tmpl.Execute(&buf, data); err != nil {
		return "", err
	}
	return buf.String(), nil
}

func lastMarkdownFile(dir string) (string, bool, error) {
	entries, err := os.ReadDir(dir)
	if errors.Is(err, os.ErrNotExist) {
		return "", false, nil
	}
	if err != nil {
		return "", false, err
	}
	for i := len(entries) - 1; i >= 0; i-- {
		e := entries[i]
		if !e.IsDir() && !strings.HasPrefix(e.Name(), ".") && strings.HasSuffix(e.Name(), ".md") {
			return filepath.Join(dir, e.Name()), true, nil
		}
	}
	return "", false, nil
}

func mergeTags(base, extra []string) []string {
	seen := make(map[string]bool)
	var out []string
	for _, list := range [][]string{base, extra} {
		for _, tag := range list {
			if tag == "" || seen[tag] {
				continue
			}
			seen[tag] = true
			out = append(out, tag)
		}
	}
	return out
}

func slugify(s string) string {
	var b strings.Builder
	prevDash := false
	for _, r := range strings.ToLower(s) {
		if unicode.IsLetter(r) || unicode.IsDigit(r) {
			b.WriteRune(r)
			prevDash = false
		} else if !prevDash && b.Len() > 0 {
			b.WriteByte('-')
			prevDash = true
		}
	}
	return strings.TrimRight(b.String(), "-")
}
