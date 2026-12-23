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

// LoadConfig reads .karta/config.yaml from root or returns built-in defaults if missing.
func LoadConfig(root string) (Config, error) {
	path := filepath.Join(root, ".karta", "config.yaml")
	data, err := os.ReadFile(path)
	if errors.Is(err, os.ErrNotExist) {
		return defaultConfig(), nil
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

func defaultConfig() Config {
	return Config{
		Types: map[string]NoteType{
			"note": {
				Dir:      "notes",
				Filename: "{{.Date}}-{{.Slug}}.md",
				Tags:     []string{"note"},
			},
			"daily": {
				Dir:         "daily",
				Filename:    "{{.Date}}.md",
				InheritLast: true,
				Tags:        []string{"daily"},
			},
		},
	}
}
