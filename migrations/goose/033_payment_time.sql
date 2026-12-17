-- +goose Up
ALTER TABLE public.payments
    DROP CONSTRAINT payments_paid_at_check,
    ADD CONSTRAINT payments_paid_at_check
        CHECK ((status IN ('paid', 'refunded')) = (paid_at IS NOT NULL));

-- +goose Down
ALTER TABLE public.payments
    DROP CONSTRAINT payments_paid_at_check,
    ADD CONSTRAINT payments_paid_at_check CHECK (status <> 'paid' OR paid_at IS NOT NULL);
