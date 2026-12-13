package domain

type User struct {
	ID    string
	Name  string
	Email *string
	Phone *string
}

type CreateUser struct {
	Name  string
	Email *string
	Phone *string
}

type ContactChange struct {
	Set   bool
	Value *string
}

type UserChanges struct {
	Name  *string
	Email ContactChange
	Phone ContactChange
}

type UserFilter struct {
	ListOptions
	Search string
}
