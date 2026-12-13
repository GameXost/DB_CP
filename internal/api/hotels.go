package api

import (
	"net/http"

	"hotelbooking/internal/api/mapper"
	"hotelbooking/internal/domain"
)

func (i *Implementation) listHotels(w http.ResponseWriter, r *http.Request) {
	opts, ok := listOptions(w, r, "name", "address")
	if !ok {
		return
	}
	hotels, err := i.service.ListHotels(r.Context(), domain.HotelFilter{
		ListOptions: opts, Search: r.Form.Get("q"),
	})
	i.writeResult(w, r, http.StatusOK, mapper.Slice(hotels, mapper.Hotel), err)
}

func (i *Implementation) listRoomTypes(w http.ResponseWriter, r *http.Request) {
	opts, ok := listOptions(w, r, "hotel_id", "name", "capacity", "base_price")
	if !ok {
		return
	}
	q := r.Form
	types, err := i.service.ListRoomTypes(r.Context(), domain.RoomTypeFilter{
		ListOptions: opts, Search: q.Get("q"), HotelID: q.Get("hotel_id"),
	})
	i.writeResult(w, r, http.StatusOK, mapper.Slice(types, mapper.RoomType), err)
}

func (i *Implementation) listServices(w http.ResponseWriter, r *http.Request) {
	opts, ok := listOptions(w, r, "hotel_id", "name", "kind", "unit_price")
	if !ok {
		return
	}
	q := r.Form
	services, err := i.service.ListServices(r.Context(), domain.ServiceFilter{
		ListOptions: opts, Search: q.Get("q"), HotelID: q.Get("hotel_id"), Kind: q.Get("kind"),
	})
	i.writeResult(w, r, http.StatusOK, mapper.Slice(services, mapper.HotelService), err)
}
