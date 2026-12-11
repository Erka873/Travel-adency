-- =====================================================================
-- 04_seed.sql — demo data (all business data goes through the real functions)
-- Currency: USD. Dates: 2025 – early 2027.
-- =====================================================================

-- ---------- reference data ----------------------------------------------
INSERT INTO countries (name, iso_code, currency, visa_required) VALUES
 ('Turkey',                'TR', 'TRY', FALSE),   -- 1
 ('United Arab Emirates',  'AE', 'AED', FALSE),   -- 2
 ('Egypt',                 'EG', 'EGP', FALSE),   -- 3
 ('Thailand',              'TH', 'THB', FALSE),   -- 4
 ('Italy',                 'IT', 'EUR', TRUE),    -- 5
 ('Japan',                 'JP', 'JPY', TRUE);    -- 6

INSERT INTO destinations (country_id, name, description, best_season) VALUES
 (1, 'Antalya',         'Mediterranean resort coast',               'summer'),  -- 1
 (1, 'Istanbul',        'City of two continents',                   'spring'),  -- 2
 (2, 'Dubai',           'Skyscrapers, desert and beaches',          'winter'),  -- 3
 (3, 'Sharm El Sheikh', 'Red Sea diving and relaxation',            'autumn'),  -- 4
 (4, 'Phuket',          'Tropical island with beaches',             'winter'),  -- 5
 (5, 'Rome',            'Eternal City: history and cuisine',        'spring'),  -- 6
 (4, 'Bangkok',         'Temples, markets and street food',         'winter'),  -- 7
 (6, 'Tokyo',           'Technology meets tradition',               'spring');  -- 8

INSERT INTO hotels (destination_id, name, stars, price_per_night, address) VALUES
 (1, 'Lara Sun Resort',          5, 140, 'Lara Beach, Antalya'),
 (2, 'Bosphorus Boutique Hotel', 4, 110, 'Sultanahmet, Istanbul'),
 (3, 'Marina Skyline Hotel',     5, 250, 'Dubai Marina'),
 (4, 'Coral Bay Resort',         4, 130, 'Naama Bay, Sharm El Sheikh'),
 (5, 'Andaman Pearl Resort',     5, 160, 'Kata Beach, Phuket'),
 (6, 'Colosseo Palace Hotel',    4, 190, 'Via Cavour, Rome'),
 (7, 'Sukhumvit Garden Hotel',   3,  80, 'Sukhumvit Rd, Bangkok'),
 (8, 'Shinjuku Central Hotel',   4, 210, 'Shinjuku, Tokyo');

INSERT INTO transport (destination_id, type, description, price_per_person) VALUES
 (1, 'minibus', 'Airport transfer + excursions',     15),
 (2, 'bus',     'City transfers and day trips',      10),
 (3, 'minibus', 'Airport transfer + desert safari',  25),
 (4, 'bus',     'Airport transfer + boat trips',     18),
 (5, 'minibus', 'Island transfers',                  30),
 (6, 'train',   'Regional trains (Rome - Florence)', 40),
 (7, 'minibus', 'Airport transfer + city tours',     20),
 (8, 'train',   'Japan Rail regional pass',          55);

INSERT INTO guides (full_name, languages, phone, email, daily_rate) VALUES
 ('Aigerim Nurzhanova', ARRAY['ru','kk','en'],       '+77010000001', 'aigerim@travel.kz', 70),
 ('Marat Sadykov',      ARRAY['ru','kk','tr'],       '+77010000002', 'marat@travel.kz',   65),
 ('Elena Petrova',      ARRAY['ru','en','it'],       '+77010000003', 'elena@travel.kz',   90),
 ('Daniyar Omarov',     ARRAY['ru','kk','en','th'],  '+77010000004', 'daniyar@travel.kz', 75),
 ('Aliya Bekova',       ARRAY['ru','en','ja'],       '+77010000005', 'aliya@travel.kz',  100);

INSERT INTO discounts (code, description, percent, valid_from, valid_to, min_participants) VALUES
 ('WELCOME5', '5% welcome discount',               5,  DATE '2025-01-01', NULL,              1),
 ('GROUP10',  '10% for groups of 4 or more',       10, DATE '2025-01-01', NULL,              4),
 ('SUMMER15', 'Summer 2025 campaign (expired)',    15, DATE '2025-06-01', DATE '2025-08-31', 1);

INSERT INTO clients (first_name, last_name, email, phone, passport_number, birth_date) VALUES
 ('Aidos',   'Kenzhebayev',    'aidos@example.com',  '+77011111101', 'N10000001', '1988-03-14'),  -- 1
 ('Dana',    'Aldabergenova',  'dana@example.com',   '+77011111102', 'N10000002', '1992-07-02'),  -- 2
 ('Timur',   'Iskakov',        'timur@example.com',  '+77011111103', 'N10000003', '1985-11-23'),  -- 3
 ('Madina',  'Zhaksylykova',   'madina@example.com', '+77011111104', 'N10000004', '1995-01-30'),  -- 4
 ('Ruslan',  'Abenov',         'ruslan@example.com', '+77011111105', 'N10000005', '1990-09-09'),  -- 5
 ('Sofia',   'Lee',            'sofia@example.com',  '+77011111106', 'N10000006', '1993-05-18'),  -- 6
 ('Nurlan',  'Bekov',          'nurlan@example.com', '+77011111107', 'N10000007', '1982-12-05'),  -- 7
 ('Alina',   'Smagulova',      'alina@example.com',  '+77011111108', 'N10000008', '1998-04-21'),  -- 8
 ('Yerlan',  'Tulegenov',      'yerlan@example.com', '+77011111109', 'N10000009', '1979-08-12'),  -- 9
 ('Zarina',  'Mukhametova',    'zarina@example.com', '+77011111110', 'N10000010', '1991-10-27');  -- 10

-- ---------- tour packages (via business function) ------------------------
SELECT create_tour_package('Antalya All-Inclusive Week',      1, 1, 1,  7,  600, 20, 'All-inclusive beach holiday');
SELECT create_tour_package('Istanbul City Break',             2, 2, 2,  5,  450, 15, 'Historic Istanbul in 5 days');
SELECT create_tour_package('Dubai Luxury Escape',             3, 3, 3,  6,  900, 12, 'Skyline, desert safari, shopping');
SELECT create_tour_package('Sharm Red Sea Relax',             4, 4, 4,  8,  650, 20, 'Snorkeling and sun');
SELECT create_tour_package('Phuket Island Paradise',          5, 5, 5, 10, 1100, 16, 'Islands, beaches and Thai massage');
SELECT create_tour_package('Roman Holiday',                   6, 6, 6,  7, 1200, 12, 'Rome and Florence classics');
SELECT create_tour_package('Bangkok Street Food & Temples',   7, 7, 7,  6,  750, 14, 'Culinary and cultural Bangkok');
SELECT create_tour_package('Tokyo Discovery',                 8, 8, 8,  9, 1800, 10, 'From Shibuya to Kyoto by train');

-- ---------- tours (departures) with guides --------------------------------
SELECT create_tour(1, DATE '2025-06-10', 1);   --  1 Antalya  summer
SELECT create_tour(2, DATE '2025-09-05', 2);   --  2 Istanbul autumn
SELECT create_tour(5, DATE '2025-12-20', 4);   --  3 Phuket   winter
SELECT create_tour(3, DATE '2026-02-14', 3);   --  4 Dubai    winter
SELECT create_tour(4, DATE '2026-04-03', 2);   --  5 Sharm    spring
SELECT create_tour(1, DATE '2026-07-12', 1);   --  6 Antalya  summer
SELECT create_tour(6, DATE '2026-05-20', 3);   --  7 Rome     spring
SELECT create_tour(7, DATE '2026-10-08', 4);   --  8 Bangkok  autumn
SELECT create_tour(8, DATE '2026-04-05', 5);   --  9 Tokyo    spring
SELECT create_tour(1, DATE '2026-08-01', 1);   -- 10 Antalya  summer
SELECT create_tour(5, DATE '2027-01-10', 4);   -- 11 Phuket   upcoming
SELECT create_tour(6, DATE '2027-02-20', 3);   -- 12 Rome     upcoming
SELECT create_tour(2, DATE '2027-03-15', NULL);-- 13 Istanbul upcoming, guide not yet assigned
SELECT assign_guide(13, 2);

-- ---------- charter flights for every tour -------------------------------
DO $$
DECLARE
    r       RECORD;
    v_out   INT;
    v_ret   INT;
    v_price NUMERIC;
    v_hours INT;
BEGIN
    FOR r IN
        SELECT t.tour_id, t.start_date, t.end_date, d.name AS city, d.destination_id
        FROM tours t
        JOIN tour_packages tp ON tp.package_id = t.package_id
        JOIN destinations d   ON d.destination_id = tp.destination_id
    LOOP
        v_price := CASE r.destination_id
                     WHEN 1 THEN 180 WHEN 2 THEN 200 WHEN 3 THEN 220 WHEN 4 THEN 210
                     WHEN 5 THEN 420 WHEN 6 THEN 380 WHEN 7 THEN 400 ELSE 650 END;
        v_hours := CASE WHEN r.destination_id IN (5, 7, 8) THEN 8 ELSE 5 END;

        INSERT INTO flights (flight_number, airline, origin_city, destination_city,
                             departure_at, arrival_at, price, seats_total, seats_available)
        VALUES ('KZ' || lpad(r.tour_id::text, 3, '0') || 'A', 'Silk Road Charter', 'Almaty', r.city,
                r.start_date + TIME '08:00', r.start_date + TIME '08:00' + make_interval(hours => v_hours),
                v_price, 40, 40)
        RETURNING flight_id INTO v_out;

        INSERT INTO flights (flight_number, airline, origin_city, destination_city,
                             departure_at, arrival_at, price, seats_total, seats_available)
        VALUES ('KZ' || lpad(r.tour_id::text, 3, '0') || 'B', 'Silk Road Charter', r.city, 'Almaty',
                r.end_date + TIME '18:00', r.end_date + TIME '18:00' + make_interval(hours => v_hours),
                v_price, 40, 40)
        RETURNING flight_id INTO v_ret;

        UPDATE tours SET outbound_flight_id = v_out, return_flight_id = v_ret
         WHERE tour_id = r.tour_id;
    END LOOP;
END $$;

-- ---------- bookings, insurance, visas, payments --------------------------
-- helpers live only for this session (pg_temp)
CREATE FUNCTION pg_temp.mk_part(p_name TEXT, p_n INT, p_seq INT) RETURNS JSONB
LANGUAGE sql AS $$
    SELECT jsonb_agg(jsonb_build_object(
               'full_name',       CASE WHEN k = 1 THEN p_name ELSE 'Guest ' || (k - 1) || ' of ' || p_name END,
               'passport_number', 'N' || lpad((p_seq * 100 + k)::text, 7, '0'),
               'birth_date',      (DATE '1985-01-01' + (p_seq * 37 + k * 911))::text
           ) ORDER BY k)
    FROM generate_series(1, p_n) AS k;
$$;

CREATE FUNCTION pg_temp.seed_booking(p_client INT, p_tour INT, p_n INT, p_code TEXT DEFAULT NULL)
RETURNS INT LANGUAGE sql AS $$
    SELECT book_tour(p_client, p_tour,
                     pg_temp.mk_part((SELECT first_name || ' ' || last_name FROM clients WHERE client_id = p_client),
                                     p_n, p_client * 20 + p_tour),
                     p_code);
$$;

DO $$
DECLARE
    r RECORD;
BEGIN
    --            client, tour, travelers, discount
    PERFORM pg_temp.seed_booking(1,  1, 2);
    PERFORM pg_temp.seed_booking(2,  1, 4, 'GROUP10');
    PERFORM pg_temp.seed_booking(3,  2, 2);
    PERFORM pg_temp.seed_booking(4,  2, 1);
    PERFORM pg_temp.seed_booking(1,  3, 3);
    PERFORM pg_temp.seed_booking(5,  3, 2, 'WELCOME5');
    PERFORM pg_temp.seed_booking(6,  4, 2);
    PERFORM pg_temp.seed_booking(7,  4, 2);
    PERFORM pg_temp.seed_booking(2,  5, 2);
    PERFORM pg_temp.seed_booking(8,  5, 3);
    PERFORM pg_temp.seed_booking(9,  9, 2);
    PERFORM pg_temp.seed_booking(6,  9, 1);
    PERFORM pg_temp.seed_booking(3,  7, 2);
    PERFORM pg_temp.seed_booking(10, 7, 4, 'GROUP10');
    PERFORM pg_temp.seed_booking(1,  6, 4, 'GROUP10');
    PERFORM pg_temp.seed_booking(5,  6, 2);
    PERFORM pg_temp.seed_booking(8,  6, 2);
    PERFORM pg_temp.seed_booking(4, 10, 3);
    PERFORM pg_temp.seed_booking(7, 10, 2);
    PERFORM pg_temp.seed_booking(2,  8, 2);
    PERFORM pg_temp.seed_booking(9,  8, 2);
    PERFORM pg_temp.seed_booking(1, 11, 2);
    PERFORM pg_temp.seed_booking(6, 11, 2);
    PERFORM pg_temp.seed_booking(10, 11, 3);
    PERFORM pg_temp.seed_booking(3, 12, 2);

    -- insurance for Rome, Tokyo, Phuket (upcoming) and Rome (upcoming) — before payment so it is part of the total
    FOR r IN
        SELECT bp.participant_id
        FROM booking_participants bp JOIN bookings b ON b.booking_id = bp.booking_id
        WHERE b.tour_id IN (7, 9, 11, 12)
        ORDER BY bp.participant_id
    LOOP
        PERFORM buy_insurance(r.participant_id, 'Nomad Insurance', 30000);
    END LOOP;

    -- visas: Rome / Tokyo participants of past tours are approved
    UPDATE booking_participants SET visa_status = 'approved'
     WHERE visa_status = 'pending'
       AND booking_id IN (SELECT booking_id FROM bookings WHERE tour_id IN (7, 9));

    -- pay everything in full except tour 12 (Rome 2027), which gets a partial payment
    FOR r IN SELECT booking_id FROM bookings WHERE tour_id <> 12 ORDER BY booking_id LOOP
        PERFORM record_payment(r.booking_id, NULL,
                (ARRAY['card','kaspi','transfer','cash'])[1 + r.booking_id % 4]::payment_method);
    END LOOP;
    PERFORM record_payment((SELECT booking_id FROM bookings WHERE tour_id = 12), 500, 'transfer');

    -- one visa approved for the upcoming Rome tour, others still pending
    PERFORM set_visa_status((SELECT MIN(bp.participant_id)
                               FROM booking_participants bp JOIN bookings b ON b.booking_id = bp.booking_id
                              WHERE b.tour_id = 12), 'approved');

    -- a cancelled (and refunded) booking for the upcoming Phuket tour
    PERFORM cancel_booking((SELECT booking_id FROM bookings WHERE client_id = 10 AND tour_id = 11));
END $$;

-- ---------- back-date history so analytics have realistic seasons ---------
UPDATE bookings b
   SET booking_date = t.start_date - (20 + (b.booking_id * 7) % 40)
  FROM tours t WHERE t.tour_id = b.tour_id;

UPDATE payments p
   SET paid_at = b.booking_date + TIME '12:00' + INTERVAL '1 day'
  FROM bookings b WHERE b.booking_id = p.booking_id;

-- close tours that ended before 2026-12-01
UPDATE tours SET status = 'completed' WHERE end_date < DATE '2026-12-01';
UPDATE bookings SET status = 'completed'
 WHERE status = 'confirmed'
   AND tour_id IN (SELECT tour_id FROM tours WHERE status = 'completed');
UPDATE insurance SET status = 'expired'
 WHERE status = 'active' AND end_date < DATE '2026-12-01';

-- ---------- reviews (trigger allows only completed bookings) --------------
INSERT INTO reviews (client_id, tour_id, rating, comment) VALUES
 (1, 1, 5, 'Great hotel and service, kids loved it.'),
 (2, 1, 4, 'Good value, flight was a bit early.'),
 (3, 2, 5, 'Istanbul is amazing, guide was fantastic.'),
 (1, 3, 5, 'Perfect winter escape.'),
 (6, 4, 4, 'Dubai was spectacular.'),
 (8, 5, 3, 'Nice but crowded.'),
 (9, 9, 5, 'Tokyo trip of a lifetime.'),
 (10, 7, 5, 'Rome with the group discount - superb.'),
 (1, 6, 4, 'Second time in Antalya, still great.'),
 (4, 10, 4, 'Relaxing week.'),
 (2, 8, 5, 'Bangkok food tour was the best.');
