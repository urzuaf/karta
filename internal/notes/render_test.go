package notes

import (
	"strings"
	"testing"
)

func TestRenderHTML(t *testing.T) {
	input := strings.Join([]string{
		"---",
		"title: Demo",
		"tags: [go]",
		"---",
		"",
		"# Hola Karta",
		"",
		"| Col A | Col B |",
		"| ----- | ----- |",
		"| 1     | 2     |",
		"",
		"- [ ] Pendiente",
		"- [x] Lista",
		"",
		"Ver [[arquitectura]] y [[clean-code|Clean Code]] pero no `[[inline]]`.",
		"Coordinado con @juan y correo test@example.com, pero no `@decorator`.",
		"",
		"> [!INFO]",
		"> Dato importante de contexto.",
		"",
		"> [!WARNING] Cuidado",
		"> No olvidar respaldar.",
		"",
		"```go",
		"func hi() {} // [[fenced]] @fenced",
		"```",
	}, "\n")

	html, err := RenderHTML([]byte(input))
	if err != nil {
		t.Fatalf("RenderHTML: %v", err)
	}

	checks := []string{
		"<h1>Hola Karta</h1>",
		"<table>",
		"<th>Col A</th>",
		`type="checkbox"`,
		`<a href="karta://note/arquitectura">arquitectura</a>`,
		`<a href="karta://note/clean-code">Clean Code</a>`,
		`<a href="karta://entity/juan">@juan</a>`,
		"<code>[[inline]]</code>",
		"<code>@decorator</code>",
		`class="chroma"`,
		"// [[fenced]] @fenced",
		`class="callout callout-info"`,
		`<div class="callout-title">INFO</div>`,
		"Dato importante de contexto.",
		`class="callout callout-warning"`,
		`<div class="callout-title">Cuidado</div>`,
		"No olvidar respaldar.",
	}
	for _, want := range checks {
		if !strings.Contains(html, want) {
			t.Errorf("HTML missing %q\nGot:\n%s", want, html)
		}
	}
	if strings.Contains(html, "karta://entity/example") {
		t.Errorf("HTML should not turn emails into entity links, got:\n%s", html)
	}
	if strings.Contains(html, "tags: [go]") {
		t.Errorf("HTML should strip YAML frontmatter, got:\n%s", html)
	}
}
