package domain

type HotelService struct {
	ID        string
	HotelID   string
	Name      string
	Kind      string
	UnitPrice int64
}

type ServiceFilter struct {
	ListOptions
	Search  string
	HotelID string
	Kind    string
}

type ServiceRequest struct {
	ServiceID string
	Quantity  *int32
}

type BookedService struct {
	ServiceID string
	Name      string
	Quantity  int32
	UnitPrice int64
}
