package domain

type Hotel struct {
	ID      string
	Name    string
	Address string
}

type HotelFilter struct {
	ListOptions
	Search string
}

type RoomType struct {
	ID        string
	HotelID   string
	Name      string
	Capacity  int32
	BasePrice int64
}

type RoomTypeFilter struct {
	ListOptions
	Search  string
	HotelID string
}
