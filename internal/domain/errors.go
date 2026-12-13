package domain

type ProblemKind int

const (
	Invalid ProblemKind = iota
	Missing
	Conflict
)

type Problem struct {
	Kind    ProblemKind
	Message string
}

func (p *Problem) Error() string { return p.Message }
