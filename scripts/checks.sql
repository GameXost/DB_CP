\set ON_ERROR_STOP on
BEGIN;

DO $$
DECLARE
    guest constant uuid := '10000000-0000-4000-8000-000000000001';
    room constant uuid := '40000000-0000-4000-8000-000000000001';
    second_room constant uuid := '40000000-0000-4000-8000-000000000002';
    category constant uuid := '30000000-0000-4000-8000-000000000001';
    meal constant uuid := '50000000-0000-4000-8000-000000000001';
    reservation uuid;
BEGIN
    IF (SELECT count(*) FROM bookings) <> 2000 OR (SELECT count(*) FROM payments) <> 2000
       OR (SELECT sum(amount) FROM payments WHERE status = 'paid') <> 2630150000 THEN
        RAISE EXCEPTION 'изменилось контрольное наполнение';
    END IF;
    IF has_table_privilege('hotel_api', 'bookings', 'UPDATE')
       OR has_table_privilege('hotel_api', 'payments', 'UPDATE') THEN
        RAISE EXCEPTION 'роль API может менять статусы в обход функций';
    END IF;

    -- старую бронь без платежа можно отменить, но нельзя подтвердить
    INSERT INTO bookings (user_id, status) VALUES (guest, 'pending') RETURNING id INTO reservation;
    INSERT INTO booking_rooms (booking_id, room_id, date_from, date_to)
    VALUES (reservation, room, '2030-06-10', '2030-06-12');
    BEGIN
        PERFORM transition_booking(reservation, 'pay');
        RAISE EXCEPTION 'оплата без платежа';
    EXCEPTION WHEN SQLSTATE 'HB409' THEN NULL;
    END;
    PERFORM transition_booking(reservation, 'cancel');
    IF (SELECT status FROM bookings WHERE id = reservation) <> 'cancelled'
       OR EXISTS (SELECT FROM payments WHERE booking_id = reservation) THEN
        RAISE EXCEPTION 'отмена старой брони не сохранила отсутствие платежа';
    END IF;

    reservation := create_booking(guest, ARRAY[
        ROW(room, '2030-06-10', '2030-06-12', ARRAY[ROW(meal, NULL)::booking_service_input])::booking_room_input,
        ROW(second_room, '2030-06-11', '2030-06-12', NULL)::booking_room_input
    ]);
    PERFORM transition_booking(reservation, 'pay');
    UPDATE room_types SET base_price = 420000 WHERE id = category;
    UPDATE services SET unit_price = 90000 WHERE id = meal;
    IF NOT EXISTS (SELECT FROM audit_log WHERE entity_type = 'room_types' AND entity_id = category
        AND operation = 'UPDATE' AND old_price = 400000 AND new_price = 420000)
       OR NOT EXISTS (SELECT FROM audit_log WHERE entity_type = 'services' AND entity_id = meal
        AND operation = 'UPDATE' AND old_price = 80000 AND new_price = 90000) THEN
        RAISE EXCEPTION 'нет истории изменения цен';
    END IF;
    IF NOT EXISTS (SELECT FROM booking_rooms br JOIN booking_services bs ON bs.booking_room_id = br.id
        JOIN payments p ON p.booking_id = br.booking_id
        WHERE br.booking_id = reservation AND br.nightly_price = 400000
          AND bs.unit_price = 80000 AND bs.quantity = 2 AND p.amount = 1360000) THEN
        RAISE EXCEPTION 'изменились условия уже оплаченной брони';
    END IF;
END;
$$;

REFRESH MATERIALIZED VIEW mv_hotel_month_stats;
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM mv_hotel_month_stats WHERE month = '2030-06-01'
                   AND nights = 3 AND paid_count = 1 AND revenue = 1360000) THEN
        RAISE EXCEPTION 'неверная выручка после обновления отчёта';
    END IF;
END;
$$;

ROLLBACK;
