-- =====================================================================
-- demo_business_functions.sql — end-to-end walk-through of the business
-- functions. Runs inside a transaction and ROLLBACKs, so the DB is untouched.
-- =====================================================================
BEGIN;

\echo '--- 1. Турпакет құрастыру: build a package + schedule a tour ---'
SELECT create_tour_package('Antalya Early Bird', 1, 1, 1, 5, 480, 10, 'Short beach getaway') AS package_id \gset
SELECT create_tour(:package_id, DATE '2027-05-01') AS tour_id \gset

INSERT INTO flights (flight_number, airline, origin_city, destination_city,
                     departure_at, arrival_at, price, seats_total, seats_available)
VALUES ('DM001A', 'Silk Road Charter', 'Almaty', 'Antalya', '2027-05-01 08:00', '2027-05-01 13:00', 180, 30, 30),
       ('DM001B', 'Silk Road Charter', 'Antalya', 'Almaty', '2027-05-05 18:00', '2027-05-05 23:00', 180, 30, 30);
UPDATE tours SET outbound_flight_id = (SELECT flight_id FROM flights WHERE flight_number = 'DM001A'),
                 return_flight_id   = (SELECT flight_id FROM flights WHERE flight_number = 'DM001B')
 WHERE tour_id = :tour_id;

\echo '--- 2. Гид тағайындау: assign a guide (overlap is rejected) ---'
SELECT assign_guide(:tour_id, 1);

\echo '--- 3. Қонақүй мен ұшуды брондау: book the tour with a discount ---'
SELECT book_tour(
    2, :tour_id,
    '[{"full_name":"Dana Aldabergenova","passport_number":"N10000002","birth_date":"1992-07-02"},
      {"full_name":"Alibek Aldabergenov","passport_number":"N10000099","birth_date":"2015-02-11"}]'::jsonb,
    'WELCOME5') AS booking_id \gset

SELECT booking_id, status, total_amount FROM bookings WHERE booking_id = :booking_id;
SELECT seats_available FROM tours WHERE tour_id = :tour_id;

\echo '--- 4. Визалық сақтандыруды бекіту: insurance + visa ---'
SELECT buy_insurance(participant_id, 'Nomad Insurance', 50000)
FROM booking_participants WHERE booking_id = :booking_id;
SELECT booking_id, status, total_amount FROM bookings WHERE booking_id = :booking_id;

\echo '--- 5. Pay in two instalments ---'
SELECT record_payment(:booking_id, 300, 'kaspi');
SELECT record_payment(:booking_id);                     -- remaining balance
SELECT booking_id, status, total_amount FROM bookings WHERE booking_id = :booking_id;

\echo '--- 6. Is everybody ready to travel? ---'
SELECT participant_id, full_name, visa_status, has_insurance, fully_paid, ready_to_travel
FROM v_travel_readiness WHERE booking_id = :booking_id;

\echo '--- 7. Cancel: seats return, refund issued (tour starts in >= 14 days) ---'
SELECT cancel_booking(:booking_id) AS refunded_amount;
SELECT seats_available FROM tours WHERE tour_id = :tour_id;

\echo '--- 8. Error handling examples (each should fail) ---'
-- guide double-booking (guide 1 already leads a tour on 2027-05-01..05-05):
-- SELECT create_tour(:package_id, DATE '2027-05-03', 1);
-- overbooking:
-- SELECT book_tour(1, 13, (SELECT jsonb_agg(jsonb_build_object('full_name','X'||k,'passport_number','P'||k)) FROM generate_series(1,50) k));
-- expired discount:
-- SELECT book_tour(1, 13, '[{"full_name":"A","passport_number":"P1"}]', 'SUMMER15');

ROLLBACK;
