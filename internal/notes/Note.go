package notes

type Note struct {
	Path           string      `json:"path"`
	Slug           string      `json:"slug"`
	Title          string      `json:"title"`
	Date           string      `json:"date,omitempty"`
	Tags           []string    `json:"tags,omitempty"`
	Excerpt        string      `json:"excerpt,omitempty"`
	RawFrontmatter string      `json:"-"`
	Body           string      `json:"-"`
	BodyStartLine  int         `json:"-"`
	Entities       []string    `json:"entities,omitempty"`
	Links          []string    `json:"links,omitempty"`
	Tasks          []Task      `json:"tasks,omitempty"`
	CodeBlocks     []CodeBlock `json:"code_blocks,omitempty"`
}

type Task struct {
	Text string `json:"text"`
	Done bool   `json:"done"`
	Line int    `json:"line"`
}

type CodeBlock struct {
	Language string `json:"language"`
	Content  string `json:"content"`
}

type Frontmatter struct {
	Title string   `yaml:"title"`
	Date  string   `yaml:"date"`
	Tags  []string `yaml:"tags"`
}
