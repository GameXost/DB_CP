package api

import (
	"net/http"
	"net/mail"
	"regexp"
	"strings"

	"hotelbooking/internal/api/mapper"
	"hotelbooking/internal/domain"
)

var phonePattern = regexp.MustCompile(`^[+]?[0-9]{7,15}$`)

func (i *Implementation) listUsers(w http.ResponseWriter, r *http.Request) {
	opts, ok := listOptions(w, r, "name", "email", "phone")
	if !ok {
		return
	}
	users, err := i.service.ListUsers(r.Context(), domain.UserFilter{
		ListOptions: opts, Search: r.Form.Get("q"),
	})
	i.writeResult(w, r, http.StatusOK, mapper.Slice(users, mapper.User), err)
}

func (i *Implementation) getUser(w http.ResponseWriter, r *http.Request) {
	id, ok := pathID(w, r)
	if !ok {
		return
	}
	user, err := i.service.GetUser(r.Context(), id)
	i.writeResult(w, r, http.StatusOK, mapper.User(user), err)
}

func (i *Implementation) createUser(w http.ResponseWriter, r *http.Request) {
	body, ok := readUser(w, r)
	if !ok {
		return
	}
	input, err := body.Create()
	if err != nil {
		i.operationError(w, r, err)
		return
	}
	user, err := i.service.CreateUser(r.Context(), input)
	i.writeResult(w, r, http.StatusCreated, mapper.User(user), err)
}

func (i *Implementation) updateUser(w http.ResponseWriter, r *http.Request) {
	id, ok := pathID(w, r)
	if !ok {
		return
	}
	body, ok := readUser(w, r)
	if !ok {
		return
	}
	user, err := i.service.UpdateUser(r.Context(), id, body.Changes())
	i.writeResult(w, r, http.StatusOK, mapper.User(user), err)
}

func (i *Implementation) deleteUser(w http.ResponseWriter, r *http.Request) {
	id, ok := pathID(w, r)
	if !ok {
		return
	}
	err := i.service.DeleteUser(r.Context(), id)
	i.writeResult(w, r, http.StatusNoContent, nil, err)
}

func readUser(w http.ResponseWriter, r *http.Request) (mapper.UserRequest, bool) {
	var body mapper.UserRequest
	if !decodeBody(w, r, &body) {
		return nil, false
	}
	if len(body) == 0 {
		fail(w, http.StatusBadRequest, "at least one field is required")
		return nil, false
	}
	for key, value := range body {
		if key != "name" && key != "email" && key != "phone" {
			fail(w, http.StatusBadRequest, "unknown field")
			return nil, false
		}
		if value != nil {
			*value = strings.TrimSpace(*value)
			if *value == "" || !validText(*value) {
				fail(w, http.StatusBadRequest, key+": non-empty text without null bytes required")
				return nil, false
			}
		}
	}
	if name, sent := body["name"]; sent && name == nil {
		fail(w, http.StatusBadRequest, "name cannot be null")
		return nil, false
	}
	if email := body["email"]; email != nil {
		address, err := mail.ParseAddress(*email)
		if err != nil || address.Address != *email {
			fail(w, http.StatusBadRequest, "email: email address required")
			return nil, false
		}
	}
	if phone := body["phone"]; phone != nil && !phonePattern.MatchString(*phone) {
		fail(w, http.StatusBadRequest, "phone: expected 7 to 15 digits with an optional leading +")
		return nil, false
	}
	return body, true
}
