package domain

type Page struct {
	Limit  int
	Offset int
}

type ListOptions struct {
	Page
	Sort       string
	Descending bool
}
