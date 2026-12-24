package creator

import (
	"errors"
	"os"
	"path/filepath"

	"gopkg.in/yaml.v3"
)

type NoteType struct {
	Dir         string   `yaml:"dir"`
	Filename    string   `yaml:"filename"`
	Template    string   `yaml:"template"`
	InheritLast bool     `yaml:"inherit_last"`
	Tags        []string `yaml:"tags"`
}

type Config struct {
	Types map[string]NoteType `yaml:"types"`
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
