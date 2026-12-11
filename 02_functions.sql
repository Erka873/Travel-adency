-- =====================================================================
-- 02_functions.sql — business functions (PL/pgSQL) + triggers
--   Турпакет құрастыру   -> create_tour_package, create_tour
--   Қонақүй мен ұшуды брондау -> book_tour, cancel_booking, record_payment
--   Гид тағайындау       -> assign_guide
--   Визалық сақтандыру   -> set_visa_status, buy_insurance
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Build a tour package (hotel + transport + price)
--    If p_cost_per_person is NULL it is estimated from the hotel price
--    (double occupancy: nights * price_per_night / 2).
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION create_tour_package(
    p_name             TEXT,
    p_destination_id   INT,
    p_hotel_id         INT,
    p_transport_id     INT,
    p_duration_days    INT,
    p_base_price       NUMERIC,
    p_max_participants INT,
    p_description      TEXT    DEFAULT NULL,
    p_cost_per_person  NUMERIC DEFAULT NULL
) RETURNS INT
LANGUAGE plpgsql AS $$
DECLARE
    v_hotel     hotels%ROWTYPE;
    v_cost      NUMERIC;
    v_package_id INT;
BEGIN
    SELECT * INTO v_hotel FROM hotels WHERE hotel_id = p_hotel_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Hotel % does not exist', p_hotel_id;
    END IF;
    IF v_hotel.destination_id <> p_destination_id THEN
        RAISE EXCEPTION 'Hotel % is not located in destination %', p_hotel_id, p_destination_id;
    END IF;
    IF p_transport_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM transport WHERE transport_id = p_transport_id AND destination_id = p_destination_id
    ) THEN
        RAISE EXCEPTION 'Transport % does not exist for destination %', p_transport_id, p_destination_id;
    END IF;

    v_cost := COALESCE(p_cost_per_person,
                       ROUND(v_hotel.price_per_night * GREATEST(p_duration_days - 1, 1) * 0.5, 2));

    INSERT INTO tour_packages (name, destination_id, hotel_id, transport_id, description,
                               duration_days, base_price, cost_per_person, max_participants)
    VALUES (p_name, p_destination_id, p_hotel_id, p_transport_id, p_description,
            p_duration_days, p_base_price, v_cost, p_max_participants)
    RETURNING package_id INTO v_package_id;

    RETURN v_package_id;
END $$;

-- ---------------------------------------------------------------------
-- 2. Schedule a concrete departure (tour) of a package
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION create_tour(
    p_package_id INT,
    p_start_date DATE,
    p_guide_id   INT DEFAULT NULL,
    p_outbound_flight_id INT DEFAULT NULL,
    p_return_flight_id   INT DEFAULT NULL
) RETURNS INT
LANGUAGE plpgsql AS $$
DECLARE
    v_pkg     tour_packages%ROWTYPE;
    v_tour_id INT;
BEGIN
    SELECT * INTO v_pkg FROM tour_packages WHERE package_id = p_package_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Tour package % does not exist', p_package_id;
    END IF;

    BEGIN
        INSERT INTO tours (package_id, guide_id, outbound_flight_id, return_flight_id,
                           start_date, end_date, seats_available)
        VALUES (p_package_id, p_guide_id, p_outbound_flight_id, p_return_flight_id,
                p_start_date, p_start_date + (v_pkg.duration_days - 1), v_pkg.max_participants)
        RETURNING tour_id INTO v_tour_id;
    EXCEPTION WHEN exclusion_violation THEN
        RAISE EXCEPTION 'Guide % is already assigned to another tour in this period', p_guide_id;
    END;

    RETURN v_tour_id;
END $$;

-- ---------------------------------------------------------------------
-- 3. Assign a guide to a tour (overlap is rejected by the EXCLUDE constraint)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION assign_guide(p_tour_id INT, p_guide_id INT)
RETURNS VOID
LANGUAGE plpgsql AS $$
DECLARE
    v_status tour_status;
BEGIN
    SELECT status INTO v_status FROM tours WHERE tour_id = p_tour_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Tour % does not exist', p_tour_id;
    END IF;
    IF v_status IN ('completed', 'cancelled') THEN
        RAISE EXCEPTION 'Cannot assign a guide to a % tour', v_status;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM guides WHERE guide_id = p_guide_id) THEN
        RAISE EXCEPTION 'Guide % does not exist', p_guide_id;
    END IF;

    UPDATE tours SET guide_id = p_guide_id WHERE tour_id = p_tour_id;
EXCEPTION WHEN exclusion_violation THEN
    RAISE EXCEPTION 'Guide % is already assigned to another tour in this period', p_guide_id;
END $$;

-- ---------------------------------------------------------------------
-- 4. Book a tour (hotel is part of the package; flights come with the tour)
--    p_participants = JSON array:
--      [{"full_name":"A B","passport_number":"N1234567","birth_date":"1990-05-01"}, ...]
--    Total = (base_price + flights + transport) * participants * (1 - discount%)
--    Reduces seats on the tour and on both flights.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION book_tour(
    p_client_id     INT,
    p_tour_id       INT,
    p_participants  JSONB,
    p_discount_code TEXT DEFAULT NULL
) RETURNS INT
LANGUAGE plpgsql AS $$
DECLARE
    v_tour        tours%ROWTYPE;
    v_pkg         tour_packages%ROWTYPE;
    v_n           INT;
    v_visa_req    BOOLEAN;
    v_flights     NUMERIC;
    v_transport   NUMERIC;
    v_discount    discounts%ROWTYPE;
    v_discount_id INT;
    v_pct         NUMERIC := 0;
    v_total       NUMERIC;
    v_booking_id  INT;
BEGIN
    v_n := jsonb_array_length(p_participants);
    IF v_n IS NULL OR v_n < 1 THEN
        RAISE EXCEPTION 'At least one participant is required';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM clients WHERE client_id = p_client_id) THEN
        RAISE EXCEPTION 'Client % does not exist', p_client_id;
    END IF;

    SELECT * INTO v_tour FROM tours WHERE tour_id = p_tour_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Tour % does not exist', p_tour_id;
    END IF;
    IF v_tour.status <> 'scheduled' THEN
        RAISE EXCEPTION 'Tour % is not open for booking (status: %)', p_tour_id, v_tour.status;
    END IF;
    IF v_tour.seats_available < v_n THEN
        RAISE EXCEPTION 'Only % seat(s) left on tour %, requested %', v_tour.seats_available, p_tour_id, v_n;
    END IF;

    SELECT * INTO v_pkg FROM tour_packages WHERE package_id = v_tour.package_id;

    SELECT c.visa_required INTO v_visa_req
    FROM destinations d JOIN countries c ON c.country_id = d.country_id
    WHERE d.destination_id = v_pkg.destination_id;

    -- flights: lock rows, check seats, sum price
    PERFORM 1 FROM flights
     WHERE flight_id IN (v_tour.outbound_flight_id, v_tour.return_flight_id) FOR UPDATE;
    IF EXISTS (SELECT 1 FROM flights
                WHERE flight_id IN (v_tour.outbound_flight_id, v_tour.return_flight_id)
                  AND seats_available < v_n) THEN
        RAISE EXCEPTION 'Not enough flight seats for % participant(s)', v_n;
    END IF;
    SELECT COALESCE(SUM(price), 0) INTO v_flights
      FROM flights WHERE flight_id IN (v_tour.outbound_flight_id, v_tour.return_flight_id);

    v_transport := COALESCE((SELECT price_per_person FROM transport
                              WHERE transport_id = v_pkg.transport_id), 0);

    -- discount
    IF p_discount_code IS NOT NULL THEN
        SELECT * INTO v_discount FROM discounts
         WHERE code = upper(p_discount_code)
           AND valid_from <= CURRENT_DATE
           AND (valid_to IS NULL OR valid_to >= CURRENT_DATE)
           AND min_participants <= v_n;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Discount code "%" is invalid, expired or not applicable to % participant(s)',
                            p_discount_code, v_n;
        END IF;
        v_discount_id := v_discount.discount_id;
        v_pct := v_discount.percent;
    END IF;

    v_total := ROUND((v_pkg.base_price + v_flights + v_transport) * v_n * (1 - v_pct / 100), 2);

    INSERT INTO bookings (client_id, tour_id, discount_id, total_amount)
    VALUES (p_client_id, p_tour_id, v_discount_id, v_total)
    RETURNING booking_id INTO v_booking_id;

    INSERT INTO booking_participants (booking_id, full_name, passport_number, birth_date, visa_status)
    SELECT v_booking_id, x.full_name, x.passport_number, x.birth_date,
           CASE WHEN v_visa_req THEN 'pending' ELSE 'not_required' END::visa_status
    FROM jsonb_to_recordset(p_participants)
         AS x(full_name TEXT, passport_number TEXT, birth_date DATE);

    UPDATE tours   SET seats_available = seats_available - v_n WHERE tour_id = p_tour_id;
    UPDATE flights SET seats_available = seats_available - v_n
     WHERE flight_id IN (v_tour.outbound_flight_id, v_tour.return_flight_id);

    RETURN v_booking_id;
END $$;

-- ---------------------------------------------------------------------
-- 5. Register a payment. NULL amount = pay the whole remaining balance.
--    Booking becomes 'confirmed' once it is fully paid.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION record_payment(
    p_booking_id INT,
    p_amount     NUMERIC        DEFAULT NULL,
    p_method     payment_method DEFAULT 'card'
) RETURNS INT
LANGUAGE plpgsql AS $$
DECLARE
    v_b          bookings%ROWTYPE;
    v_paid       NUMERIC;
    v_due        NUMERIC;
    v_payment_id INT;
BEGIN
    SELECT * INTO v_b FROM bookings WHERE booking_id = p_booking_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Booking % does not exist', p_booking_id;
    END IF;
    IF v_b.status NOT IN ('pending', 'confirmed') THEN
        RAISE EXCEPTION 'Booking % is %, payments are not accepted', p_booking_id, v_b.status;
    END IF;

    SELECT COALESCE(SUM(amount), 0) INTO v_paid
      FROM payments WHERE booking_id = p_booking_id AND status = 'paid';
    v_due := v_b.total_amount - v_paid;

    IF v_due <= 0 THEN
        RAISE EXCEPTION 'Booking % is already fully paid', p_booking_id;
    END IF;
    p_amount := COALESCE(p_amount, v_due);
    IF p_amount <= 0 OR p_amount > v_due THEN
        RAISE EXCEPTION 'Invalid amount %, outstanding balance is %', p_amount, v_due;
    END IF;

    INSERT INTO payments (booking_id, amount, method)
    VALUES (p_booking_id, p_amount, p_method)
    RETURNING payment_id INTO v_payment_id;

    IF p_amount = v_due THEN
        UPDATE bookings SET status = 'confirmed' WHERE booking_id = p_booking_id;
    END IF;

    RETURN v_payment_id;
END $$;

-- ---------------------------------------------------------------------
-- 6. Cancel a booking: free seats, cancel insurance,
--    full refund if the tour starts in >= 14 days, otherwise none.
--    Returns the refunded amount.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION cancel_booking(p_booking_id INT)
RETURNS NUMERIC
LANGUAGE plpgsql AS $$
DECLARE
    v_b      bookings%ROWTYPE;
    v_t      tours%ROWTYPE;
    v_n      INT;
    v_refund NUMERIC := 0;
BEGIN
    SELECT * INTO v_b FROM bookings WHERE booking_id = p_booking_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Booking % does not exist', p_booking_id;
    END IF;
    IF v_b.status IN ('cancelled', 'completed') THEN
        RAISE EXCEPTION 'Booking % is already %', p_booking_id, v_b.status;
    END IF;

    SELECT * INTO v_t FROM tours WHERE tour_id = v_b.tour_id FOR UPDATE;
    SELECT COUNT(*) INTO v_n FROM booking_participants WHERE booking_id = p_booking_id;

    UPDATE tours   SET seats_available = seats_available + v_n WHERE tour_id = v_t.tour_id;
    UPDATE flights SET seats_available = seats_available + v_n
     WHERE flight_id IN (v_t.outbound_flight_id, v_t.return_flight_id);

    UPDATE insurance SET status = 'cancelled'
     WHERE status = 'active'
       AND participant_id IN (SELECT participant_id FROM booking_participants
                               WHERE booking_id = p_booking_id);

    IF v_t.start_date - CURRENT_DATE >= 14 THEN
        SELECT COALESCE(SUM(amount), 0) INTO v_refund
          FROM payments WHERE booking_id = p_booking_id AND status = 'paid';
        UPDATE payments SET status = 'refunded'
         WHERE booking_id = p_booking_id AND status = 'paid';
    END IF;

    UPDATE bookings SET status = 'cancelled' WHERE booking_id = p_booking_id;
    RETURN v_refund;
END $$;

-- ---------------------------------------------------------------------
-- 7. Visa handling
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION set_visa_status(p_participant_id INT, p_status visa_status)
RETURNS VOID
LANGUAGE plpgsql AS $$
BEGIN
    UPDATE booking_participants SET visa_status = p_status
     WHERE participant_id = p_participant_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Participant % does not exist', p_participant_id;
    END IF;
END $$;

-- ---------------------------------------------------------------------
-- 8. Sell travel insurance to a participant (covers the whole tour).
--    Price = days * coverage * 0.0001. The price is added to the booking
--    total; a confirmed booking goes back to 'pending' until the extra
--    amount is paid.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION buy_insurance(
    p_participant_id INT,
    p_provider       TEXT,
    p_coverage       NUMERIC DEFAULT 30000
) RETURNS INT
LANGUAGE plpgsql AS $$
DECLARE
    v_booking_id INT;
    v_status     booking_status;
    v_start      DATE;
    v_end        DATE;
    v_price      NUMERIC;
    v_id         INT;
BEGIN
    SELECT b.booking_id, b.status, t.start_date, t.end_date
      INTO v_booking_id, v_status, v_start, v_end
      FROM booking_participants bp
      JOIN bookings b ON b.booking_id = bp.booking_id
      JOIN tours    t ON t.tour_id    = b.tour_id
     WHERE bp.participant_id = p_participant_id
       FOR UPDATE OF b;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Participant % does not exist', p_participant_id;
    END IF;
    IF v_status IN ('cancelled', 'completed') THEN
        RAISE EXCEPTION 'Cannot buy insurance for a % booking', v_status;
    END IF;
    IF EXISTS (SELECT 1 FROM insurance WHERE participant_id = p_participant_id AND status = 'active') THEN
        RAISE EXCEPTION 'Participant % already has an active insurance policy', p_participant_id;
    END IF;

    v_price := ROUND((v_end - v_start + 1) * p_coverage * 0.0001, 2);

    INSERT INTO insurance (participant_id, provider, policy_number, coverage_amount, price, start_date, end_date)
    VALUES (p_participant_id, p_provider,
            'POL-' || to_char(CURRENT_DATE, 'YYYY') || '-' || lpad(nextval('insurance_policy_seq')::text, 6, '0'),
            p_coverage, v_price, v_start, v_end)
    RETURNING insurance_id INTO v_id;

    UPDATE bookings
       SET total_amount = total_amount + v_price,
           status = CASE WHEN status = 'confirmed' THEN 'pending'::booking_status ELSE status END
     WHERE booking_id = v_booking_id;

    RETURN v_id;
END $$;

-- ---------------------------------------------------------------------
-- 9. Housekeeping: close finished tours and their confirmed bookings
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION complete_finished_tours()
RETURNS INT
LANGUAGE plpgsql AS $$
DECLARE
    v_count INT;
BEGIN
    UPDATE tours SET status = 'completed'
     WHERE status IN ('scheduled', 'ongoing') AND end_date < CURRENT_DATE;
    GET DIAGNOSTICS v_count = ROW_COUNT;

    UPDATE bookings SET status = 'completed'
     WHERE status = 'confirmed'
       AND tour_id IN (SELECT tour_id FROM tours WHERE status = 'completed');

    UPDATE insurance SET status = 'expired'
     WHERE status = 'active' AND end_date < CURRENT_DATE;

    RETURN v_count;
END $$;

-- ---------------------------------------------------------------------
-- 10. Trigger: only clients who completed the tour can review it
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION trg_check_review() RETURNS TRIGGER
LANGUAGE plpgsql AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
          FROM bookings b
          JOIN tours t ON t.tour_id = b.tour_id
         WHERE b.client_id = NEW.client_id
           AND b.tour_id   = NEW.tour_id
           AND b.status    = 'completed'
           AND t.status    = 'completed'
    ) THEN
        RAISE EXCEPTION 'Client % has no completed booking for tour %', NEW.client_id, NEW.tour_id;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER reviews_check_completed
    BEFORE INSERT ON reviews
    FOR EACH ROW EXECUTE FUNCTION trg_check_review();
