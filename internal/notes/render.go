package notes

import (
	"bytes"
	"fmt"
	"net/url"
	"regexp"
	"strings"

	chromahtml "github.com/alecthomas/chroma/v2/formatters/html"
	"github.com/yuin/goldmark"
	"github.com/yuin/goldmark/extension"
	highlighting "github.com/yuin/goldmark-highlighting/v2"
)

var (
	mdEngine = goldmark.New(
		goldmark.WithExtensions(
			extension.GFM,
			highlighting.NewHighlighting(
				highlighting.WithFormatOptions(chromahtml.WithClasses(true)),
			),
		),
	)
	renderWikilinkRe = regexp.MustCompile(`\[\[([^\]|]+)(?:\|([^\]]+))?\]\]`)
	renderEntityRe   = regexp.MustCompile(`(^|[^a-zA-Z0-9/_])@([a-zA-Z0-9_-]+)`)
	calloutRe        = regexp.MustCompile(`(?s)<blockquote>\s*<p>\[!([A-Za-z]+)\](?:[ \t]*([^\n<]+))?(?:\n|<br\s*/?>)?(.*?)</blockquote>`)
)

// RenderHTML converts a Markdown note (stripping YAML frontmatter) into GFM HTML,
// turning [[wikilinks]] outside code blocks into karta://note/<target> links
// and styling GitHub/Obsidian callouts (> [!INFO], > [!WARNING], etc.).
func RenderHTML(content []byte) (string, error) {
	parsed, _ := Parse("", content)
	body := rewriteWikilinks(parsed.Body)

	var buf bytes.Buffer
	if err := mdEngine.Convert([]byte(body), &buf); err != nil {
		return "", err
	}
	return styleCallouts(buf.String()), nil
}

func styleCallouts(html string) string {
	return calloutRe.ReplaceAllStringFunc(html, func(block string) string {
		m := calloutRe.FindStringSubmatch(block)
		kind := strings.ToLower(m[1])
		title := strings.TrimSpace(m[2])
		if title == "" {
			title = strings.ToUpper(kind)
		}
		rest := strings.TrimSpace(m[3])
		// Close or drop leading empty </p> if the marker was on its own paragraph.
		if strings.HasPrefix(rest, "</p>") {
			rest = strings.TrimSpace(strings.TrimPrefix(rest, "</p>"))
		} else if rest != "" {
			rest = "<p>" + rest
		}
		return fmt.Sprintf(
			`<div class="callout callout-%s"><div class="callout-title">%s</div><div class="callout-body">%s</div></div>`,
			kind, title, rest,
		)
	})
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
		segment := renderWikilinkRe.ReplaceAllStringFunc(parts[i], func(match string) string {
			sub := renderWikilinkRe.FindStringSubmatch(match)
			target := strings.TrimSpace(sub[1])
			label := target
			if len(sub) > 2 && strings.TrimSpace(sub[2]) != "" {
				label = strings.TrimSpace(sub[2])
			}
			return fmt.Sprintf("[%s](karta://note/%s)", label, url.PathEscape(target))
		})
		parts[i] = renderEntityRe.ReplaceAllStringFunc(segment, func(match string) string {
			sub := renderEntityRe.FindStringSubmatch(match)
			return fmt.Sprintf("%s[@%s](karta://entity/%s)", sub[1], sub[2], url.PathEscape(sub[2]))
		})
	}
	return strings.Join(parts, "`")
}
