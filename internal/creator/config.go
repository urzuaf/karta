package creator

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"slices"
	"strings"

	"gopkg.in/yaml.v3"
)

type NoteType struct {
	Dir         string   `yaml:"dir"`
	Filename    string   `yaml:"filename"`
	Template    string   `yaml:"template,omitempty"`
	InheritLast bool     `yaml:"inherit_last,omitempty"`
	Tags        []string `yaml:"tags,omitempty"`
}

type Config struct {
	Types map[string]NoteType `yaml:"types"`
}

type TypeDefinition struct {
	Name            string   `json:"name"`
	Dir             string   `json:"dir"`
	Filename        string   `json:"filename"`
	Template        string   `json:"template,omitempty"`
	TemplateContent string   `json:"template_content,omitempty"`
	InheritLast     bool     `json:"inherit_last"`
	Tags            []string `json:"tags"`
}

const starterConfigYAML = `types:
  note:
    dir: notes
    filename: "{{.Date}}-{{.Slug}}.md"
  daily:
    dir: daily
    filename: "{{.Date}}.md"
    inherit_last: true
    tags: [daily]
`

// LoadConfig reads .karta/config.yaml from root. If missing, returns an empty Config.
func LoadConfig(root string) (Config, error) {
	path := filepath.Join(root, ".karta", "config.yaml")
	data, err := os.ReadFile(path)
	if errors.Is(err, os.ErrNotExist) {
		return Config{Types: make(map[string]NoteType)}, nil
	}
	if err != nil {
		return Config{}, err
	}

	var cfg Config
	if err := yaml.Unmarshal(data, &cfg); err != nil {
		return Config{}, err
	}
	if cfg.Types == nil {
		cfg.Types = make(map[string]NoteType)
	}
	return cfg, nil
}

// SaveConfig writes cfg to .karta/config.yaml inside root.
func SaveConfig(root string, cfg Config) error {
	path := filepath.Join(root, ".karta", "config.yaml")
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return err
	}
	data, err := yaml.Marshal(cfg)
	if err != nil {
		return err
	}
	return os.WriteFile(path, data, 0o644)
}

// InitConfig creates a starter .karta/config.yaml if one does not already exist.
func InitConfig(root string) (string, bool, error) {
	path := filepath.Join(root, ".karta", "config.yaml")
	if _, err := os.Stat(path); err == nil {
		return path, false, nil
	}
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return "", false, err
	}
	if err := os.WriteFile(path, []byte(starterConfigYAML), 0o644); err != nil {
		return "", false, err
	}
	return path, true, nil
}

// ListTypes returns all configured note types sorted by name, including template contents.
func ListTypes(root string) ([]TypeDefinition, error) {
	cfg, err := LoadConfig(root)
	if err != nil {
		return nil, err
	}
	names := make([]string, 0, len(cfg.Types))
	for name := range cfg.Types {
		names = append(names, name)
	}
	slices.Sort(names)

	out := make([]TypeDefinition, 0, len(names))
	for _, name := range names {
		nt := cfg.Types[name]
		tags := nt.Tags
		if tags == nil {
			tags = []string{}
		}
		var tmplContent string
		if nt.Template != "" {
			if raw, err := os.ReadFile(filepath.Join(root, ".karta", filepath.FromSlash(nt.Template))); err == nil {
				tmplContent = string(raw)
			}
		}
		out = append(out, TypeDefinition{
			Name:            name,
			Dir:             nt.Dir,
			Filename:        nt.Filename,
			Template:        nt.Template,
			TemplateContent: tmplContent,
			InheritLast:     nt.InheritLast,
			Tags:            tags,
		})
	}
	return out, nil
}

// SaveType creates or updates a note type in .karta/config.yaml and writes its template file if provided.
func SaveType(root string, def TypeDefinition) (TypeDefinition, error) {
	name := strings.TrimSpace(def.Name)
	if name == "" || strings.ContainsAny(name, `/\`) || strings.Contains(name, "..") {
		return TypeDefinition{}, fmt.Errorf("invalid type name %q", def.Name)
	}

	cfg, err := LoadConfig(root)
	if err != nil {
		return TypeDefinition{}, err
	}

	nt := NoteType{
		Dir:         strings.TrimSpace(def.Dir),
		Filename:    strings.TrimSpace(def.Filename),
		InheritLast: def.InheritLast,
		Tags:        mergeTags(nil, def.Tags),
	}

	if strings.TrimSpace(def.TemplateContent) != "" {
		tmplRel := filepath.ToSlash(filepath.Join("templates", name+".md"))
		tmplFull := filepath.Join(root, ".karta", filepath.FromSlash(tmplRel))
		if err := os.MkdirAll(filepath.Dir(tmplFull), 0o755); err != nil {
			return TypeDefinition{}, err
		}
		if err := os.WriteFile(tmplFull, []byte(def.TemplateContent), 0o644); err != nil {
			return TypeDefinition{}, err
		}
		nt.Template = tmplRel
	}

	cfg.Types[name] = nt
	if err := SaveConfig(root, cfg); err != nil {
		return TypeDefinition{}, err
	}

	tags := nt.Tags
	if tags == nil {
		tags = []string{}
	}
	return TypeDefinition{
		Name:            name,
		Dir:             nt.Dir,
		Filename:        nt.Filename,
		Template:        nt.Template,
		TemplateContent: def.TemplateContent,
		InheritLast:     nt.InheritLast,
		Tags:            tags,
	}, nil
}

// DeleteType removes a note type from .karta/config.yaml without touching existing notes.
func DeleteType(root, name string) error {
	cfg, err := LoadConfig(root)
	if err != nil {
		return err
	}
	if _, ok := cfg.Types[name]; !ok {
		return fmt.Errorf("unknown note type %q", name)
	}
	delete(cfg.Types, name)
	return SaveConfig(root, cfg)
}
