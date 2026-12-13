package mapper

import (
	"time"

	"hotelbooking/internal/domain"
)

type PaymentRequest struct {
	Result domain.PaymentStatus `json:"result"`
}

func (body PaymentRequest) Action() (domain.BookingAction, bool) {
	switch body.Result {
	case domain.PaymentPaid:
		return domain.Pay, true
	case domain.PaymentFailed:
		return domain.FailPayment, true
	default:
		return "", false
	}
}

type PaymentResponse struct {
	ID     string               `json:"id"`
	Amount int64                `json:"amount"`
	Status domain.PaymentStatus `json:"status"`
	PaidAt *time.Time           `json:"paid_at"`
}
