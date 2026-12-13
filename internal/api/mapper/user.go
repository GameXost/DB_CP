package mapper

import "hotelbooking/internal/domain"

type UserRequest map[string]*string

func (body UserRequest) Create() (domain.CreateUser, error) {
	name := body["name"]
	if name == nil {
		return domain.CreateUser{}, &domain.Problem{Kind: domain.Invalid, Message: "name is required"}
	}
	return domain.CreateUser{Name: *name, Email: body["email"], Phone: body["phone"]}, nil
}

// пропущенное поле не трогаем, null очищает контакт
func (body UserRequest) Changes() domain.UserChanges {
	changes := domain.UserChanges{Name: body["name"]}
	changes.Email.Value, changes.Email.Set = body["email"]
	changes.Phone.Value, changes.Phone.Set = body["phone"]
	return changes
}

type UserResponse struct {
	ID    string  `json:"id"`
	Name  string  `json:"name"`
	Email *string `json:"email"`
	Phone *string `json:"phone"`
}

func User(user domain.User) UserResponse { return UserResponse(user) }
