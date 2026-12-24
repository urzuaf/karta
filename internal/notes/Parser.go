package notes

import (
	"bufio"
	"bytes"
	"path/filepath"
	"regexp"
	"strings"

	"gopkg.in/yaml.v3"
)

var (
	inlineCodeRe = regexp.MustCompile("`[^`]*`")
	entityRe     = regexp.MustCompile(`(?:^|[^a-zA-Z0-9])@([a-zA-Z0-9_-]+)`)
	wikilinkRe   = regexp.MustCompile(`\[\[([^\]|]+)(?:\|[^\]]+)?\]\]`)
)

// Parse receives a .md formatted note from any source and returns a Note.
func Parse(origin string, content []byte) (Note, error) {
	var lines []string
	scanner := bufio.NewScanner(bytes.NewReader(content))
	for scanner.Scan() {
		lines = append(lines, scanner.Text())
	}

	fm, rawFM, fmEnd, fmErr := parseFrontmatter(lines)
	bodyStart := 0
	if fmEnd > 0 && fmErr == nil {
		bodyStart = fmEnd + 1
	}

	note := Note{
		Path:           origin,
		Slug:           toSlug(origin),
		Date:           fm.Date,
		Tags:           fm.Tags,
		RawFrontmatter: rawFM,
		Body:           strings.Join(lines[bodyStart:], "\n"),
		BodyStartLine:  bodyStart,
	}

	firstTitle := extractBody(lines, bodyStart, &note)
	note.Title = resolveTitle(fm.Title, firstTitle, note.Slug)

	return note, fmErr
}

func extractBody(lines []string, start int, note *Note) string {
	var firstTitle string
	var inCode bool
	var codeLang string
	var codeLines []string
	var excerptWords []string
	seenEntities := make(map[string]bool)
	seenLinks := make(map[string]bool)

	for i := start; i < len(lines); i++ {
		line := lines[i]
		trimmed := strings.TrimSpace(line)

		if strings.HasPrefix(trimmed, "```") {
			if !inCode {
				inCode = true
				codeLang = strings.TrimSpace(strings.TrimPrefix(trimmed, "```"))
				codeLines = nil
			} else {
				inCode = false
				note.CodeBlocks = append(note.CodeBlocks, CodeBlock{
					Language: codeLang,
					Content:  strings.Join(codeLines, "\n"),
				})
			}
			continue
		}
		if inCode {
			codeLines = append(codeLines, line)
			continue
		}

		isFirstH1 := false
		if firstTitle == "" && strings.HasPrefix(line, "# ") {
			firstTitle = strings.TrimSpace(strings.TrimPrefix(line, "# "))
			isFirstH1 = true
		}
		if task, ok := parseTask(trimmed, i+1); ok {
			note.Tasks = append(note.Tasks, task)
		}
		if !isFirstH1 && len(excerptWords) <= 25 {
			excerptWords = appendExcerptWords(excerptWords, trimmed)
		}

		clean := inlineCodeRe.ReplaceAllString(line, "")
		for _, m := range entityRe.FindAllStringSubmatch(clean, -1) {
			note.Entities = appendUnique(note.Entities, seenEntities, m[1])
		}
		for _, m := range wikilinkRe.FindAllStringSubmatch(clean, -1) {
			note.Links = appendUnique(note.Links, seenLinks, m[1])
		}
	}

	if len(excerptWords) > 25 {
		note.Excerpt = strings.Join(excerptWords[:25], " ") + "…"
	} else if len(excerptWords) > 0 {
		note.Excerpt = strings.Join(excerptWords, " ")
	}

	return firstTitle
}

func appendExcerptWords(dst []string, trimmed string) []string {
	if trimmed == "" || trimmed == "---" {
		return dst
	}
	s := strings.TrimLeft(trimmed, "#> ")
	for _, prefix := range []string{"- [ ] ", "- [x] ", "- [X] ", "- ", "* "} {
		if cut, ok := strings.CutPrefix(s, prefix); ok {
			s = cut
			break
		}
	}
	for _, w := range strings.Fields(s) {
		dst = append(dst, w)
		if len(dst) > 25 {
			break
		}
	}
	return dst
}

func parseFrontmatter(lines []string) (Frontmatter, string, int, error) {
	if len(lines) < 2 || lines[0] != "---" {
		return Frontmatter{}, "", 0, nil
	}

	end := 0
	for i := 1; i < len(lines); i++ {
		if lines[i] == "---" {
			end = i
			break
		}
	}
	if end == 0 {
		return Frontmatter{}, "", 0, nil
	}

	raw := strings.Join(lines[1:end], "\n")
	var fm Frontmatter
	if err := yaml.Unmarshal([]byte(raw), &fm); err != nil {
		return Frontmatter{}, "", 0, err
	}
	return fm, raw, end, nil
}

func parseTask(trimmed string, line int) (Task, bool) {
	if text, ok := strings.CutPrefix(trimmed, "- [ ] "); ok {
		return Task{Text: strings.TrimSpace(text), Done: false, Line: line}, true
	}
	if text, ok := strings.CutPrefix(trimmed, "- [x] "); ok {
		return Task{Text: strings.TrimSpace(text), Done: true, Line: line}, true
	}
	if text, ok := strings.CutPrefix(trimmed, "- [X] "); ok {
		return Task{Text: strings.TrimSpace(text), Done: true, Line: line}, true
	}
	return Task{}, false
}

func appendUnique(dst []string, seen map[string]bool, val string) []string {
	if seen[val] {
		return dst
	}
	seen[val] = true
	return append(dst, val)
}

func toSlug(origin string) string {
	return strings.TrimSuffix(filepath.Base(origin), ".md")
}

func resolveTitle(fmTitle, firstTitle, slug string) string {
	if fmTitle != "" {
		return fmTitle
	}
	if firstTitle != "" {
		return firstTitle
	}
	return slug
}
