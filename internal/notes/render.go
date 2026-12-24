package notes

import (
	"bytes"
	"fmt"
	"net/url"
	"regexp"
	"strings"

	"github.com/yuin/goldmark"
	"github.com/yuin/goldmark/extension"
)

var (
	mdEngine         = goldmark.New(goldmark.WithExtensions(extension.GFM))
	renderWikilinkRe = regexp.MustCompile(`\[\[([^\]|]+)(?:\|([^\]]+))?\]\]`)
)

// RenderHTML converts a Markdown note (stripping YAML frontmatter) into GFM HTML,
// turning [[wikilinks]] outside code blocks into karta://note/<target> links.
func RenderHTML(content []byte) (string, error) {
	parsed, _ := Parse("", content)
	body := rewriteWikilinks(parsed.Body)

	var buf bytes.Buffer
	if err := mdEngine.Convert([]byte(body), &buf); err != nil {
		return "", err
	}
	return buf.String(), nil
}

func rewriteWikilinks(body string) string {
	lines := strings.Split(body, "\n")
	inCode := false
	for i, line := range lines {
		if strings.HasPrefix(strings.TrimSpace(line), "```") {
			inCode = !inCode
			continue
		}
		if inCode {
			continue
		}
		lines[i] = rewriteLineWikilinks(line)
	}
	return strings.Join(lines, "\n")
}

func rewriteLineWikilinks(line string) string {
	parts := strings.Split(line, "`")
	for i := 0; i < len(parts); i += 2 {
		parts[i] = renderWikilinkRe.ReplaceAllStringFunc(parts[i], func(match string) string {
			sub := renderWikilinkRe.FindStringSubmatch(match)
			target := strings.TrimSpace(sub[1])
			label := target
			if len(sub) > 2 && strings.TrimSpace(sub[2]) != "" {
				label = strings.TrimSpace(sub[2])
			}
			return fmt.Sprintf("[%s](karta://note/%s)", label, url.PathEscape(target))
		})
	}
	return strings.Join(parts, "`")
}
