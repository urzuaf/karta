package notes

type Note struct {
	Path           string
	Slug           string
	Title          string
	Date           string
	Tags           []string
	RawFrontmatter string
	Body           string
	Entities       []string
	Links          []string
	Tasks          []Task
	CodeBlocks     []CodeBlock
}

type Task struct {
	Text string
	Done bool
	Line int
}

type CodeBlock struct {
	Language string
	Content  string
}

type Frontmatter struct {
	Title string   `yaml:"title"`
	Date  string   `yaml:"date"`
	Tags  []string `yaml:"tags"`
}
