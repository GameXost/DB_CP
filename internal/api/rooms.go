package api

import (
	"net/http"

	"hotelbooking/internal/api/mapper"
	"hotelbooking/internal/domain"
)

func (i *Implementation) listRooms(w http.ResponseWriter, r *http.Request) {
	opts, ok := listOptions(w, r, "hotel_id", "room_type_id", "number")
	if !ok {
		return
	}
	q := r.Form
	rooms, err := i.service.ListRooms(r.Context(), domain.RoomFilter{
		ListOptions: opts, HotelID: q.Get("hotel_id"), RoomTypeID: q.Get("room_type_id"),
	})
	i.writeResult(w, r, http.StatusOK, mapper.Slice(rooms, mapper.Room), err)
}

func (i *Implementation) getRoom(w http.ResponseWriter, r *http.Request) {
	id, ok := pathID(w, r)
	if !ok {
		return
	}
	room, err := i.service.GetRoom(r.Context(), id)
	i.writeResult(w, r, http.StatusOK, mapper.Room(room), err)
}

func (i *Implementation) createRoom(w http.ResponseWriter, r *http.Request) {
	var body mapper.CreateRoomRequest
	if !decodeBody(w, r, &body) || !validRoomNumber(w, body.Number) {
		return
	}
	input, err := body.ToDomain()
	if err != nil {
		i.operationError(w, r, err)
		return
	}
	room, err := i.service.CreateRoom(r.Context(), input)
	i.writeResult(w, r, http.StatusCreated, mapper.Room(room), err)
}

func (i *Implementation) updateRoom(w http.ResponseWriter, r *http.Request) {
	id, ok := pathID(w, r)
	if !ok {
		return
	}
	var body mapper.UpdateRoomRequest
	if !decodeBody(w, r, &body) || !validRoomNumber(w, body.Number) {
		return
	}
	room, err := i.service.UpdateRoom(r.Context(), id, body.Number)
	i.writeResult(w, r, http.StatusOK, mapper.Room(room), err)
}

func (i *Implementation) deleteRoom(w http.ResponseWriter, r *http.Request) {
	id, ok := pathID(w, r)
	if !ok {
		return
	}
	err := i.service.DeleteRoom(r.Context(), id)
	i.writeResult(w, r, http.StatusNoContent, nil, err)
}

func validRoomNumber(w http.ResponseWriter, number int32) bool {
	if number <= 0 {
		fail(w, http.StatusBadRequest, "number: positive integer required")
		return false
	}
	return true
}
