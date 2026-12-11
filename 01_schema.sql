-- =====================================================================
-- CASE 14: Travel Agency Management System (Туристік агенттік)
-- 01_schema.sql — enums, tables, constraints, indexes
-- DBMS: PostgreSQL 14+
-- =====================================================================

CREATE EXTENSION IF NOT EXISTS btree_gist;   -- needed for the "guide cannot be double-booked" constraint

-- ---------- clean re-run -------------------------------------------------
DROP TABLE IF EXISTS reviews, insurance, payments, booking_participants, bookings,
                     tours, tour_packages, discounts, transport, guides, flights,
                     hotels, clients, destinations, countries CASCADE;
DROP SEQUENCE IF EXISTS insurance_policy_seq;
DROP TYPE IF EXISTS booking_status, payment_status, payment_method, visa_status,
                    tour_status, transport_type, insurance_status CASCADE;

-- ---------- enums --------------------------------------------------------
CREATE TYPE booking_status   AS ENUM ('pending', 'confirmed', 'cancelled', 'completed');
CREATE TYPE payment_status   AS ENUM ('paid', 'refunded', 'failed');
CREATE TYPE payment_method   AS ENUM ('card', 'cash', 'transfer', 'kaspi');
CREATE TYPE visa_status      AS ENUM ('not_required', 'pending', 'approved', 'rejected');
CREATE TYPE tour_status      AS ENUM ('scheduled', 'ongoing', 'completed', 'cancelled');
CREATE TYPE transport_type   AS ENUM ('bus', 'minibus', 'train', 'car', 'ferry');
CREATE TYPE insurance_status AS ENUM ('active', 'expired', 'cancelled');

CREATE SEQUENCE insurance_policy_seq START 1;

-- ---------- reference data ----------------------------------------------
CREATE TABLE countries (
    country_id    INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name          VARCHAR(100) NOT NULL UNIQUE,
    iso_code      CHAR(2)      NOT NULL UNIQUE,
    currency      CHAR(3)      NOT NULL,
    visa_required BOOLEAN      NOT NULL DEFAULT FALSE
);

CREATE TABLE destinations (
    destination_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    country_id     INT          NOT NULL REFERENCES countries(country_id),
    name           VARCHAR(100) NOT NULL,
    description    TEXT,
    best_season    VARCHAR(20),
    UNIQUE (country_id, name)
);

CREATE TABLE clients (
    client_id       INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_name      VARCHAR(60)  NOT NULL,
    last_name       VARCHAR(60)  NOT NULL,
    email           VARCHAR(120) NOT NULL UNIQUE,
    phone           VARCHAR(30),
    passport_number VARCHAR(20)  UNIQUE,
    birth_date      DATE,
    registered_at   TIMESTAMP    NOT NULL DEFAULT now(),
    CONSTRAINT chk_client_email CHECK (email LIKE '%_@_%')
);

CREATE TABLE hotels (
    hotel_id        INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    destination_id  INT           NOT NULL REFERENCES destinations(destination_id),
    name            VARCHAR(120)  NOT NULL,
    stars           SMALLINT      NOT NULL CHECK (stars BETWEEN 1 AND 5),
    price_per_night NUMERIC(10,2) NOT NULL CHECK (price_per_night > 0),
    address         VARCHAR(200),
    UNIQUE (destination_id, name)
);

CREATE TABLE transport (
    transport_id     INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    destination_id   INT            NOT NULL REFERENCES destinations(destination_id),
    type             transport_type NOT NULL,
    description      VARCHAR(200),
    price_per_person NUMERIC(10,2)  NOT NULL CHECK (price_per_person >= 0)
);

CREATE TABLE guides (
    guide_id   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name  VARCHAR(120)  NOT NULL,
    languages  TEXT[]        NOT NULL,
    phone      VARCHAR(30),
    email      VARCHAR(120)  UNIQUE,
    daily_rate NUMERIC(10,2) NOT NULL CHECK (daily_rate >= 0)
);

CREATE TABLE discounts (
    discount_id      INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code             VARCHAR(30)  NOT NULL UNIQUE,
    description      VARCHAR(200),
    percent          NUMERIC(5,2) NOT NULL CHECK (percent > 0 AND percent <= 100),
    valid_from       DATE         NOT NULL,
    valid_to         DATE,                      -- NULL = open-ended
    min_participants INT          NOT NULL DEFAULT 1 CHECK (min_participants >= 1),
    CONSTRAINT chk_discount_dates CHECK (valid_to IS NULL OR valid_to >= valid_from)
);

-- ---------- products -----------------------------------------------------
CREATE TABLE tour_packages (
    package_id       INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name             VARCHAR(150)  NOT NULL UNIQUE,
    destination_id   INT           NOT NULL REFERENCES destinations(destination_id),
    hotel_id         INT           NOT NULL REFERENCES hotels(hotel_id),
    transport_id     INT           REFERENCES transport(transport_id),
    description      TEXT,
    duration_days    INT           NOT NULL CHECK (duration_days BETWEEN 1 AND 60),
    base_price       NUMERIC(10,2) NOT NULL CHECK (base_price > 0),   -- per person, excl. flights & transport
    cost_per_person  NUMERIC(10,2) NOT NULL CHECK (cost_per_person >= 0), -- agency's own cost (hotel etc.)
    max_participants INT           NOT NULL CHECK (max_participants > 0)
);

CREATE TABLE flights (
    flight_id        INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    flight_number    VARCHAR(10)   NOT NULL UNIQUE,
    airline          VARCHAR(80)   NOT NULL,
    origin_city      VARCHAR(100)  NOT NULL,
    destination_city VARCHAR(100)  NOT NULL,
    departure_at     TIMESTAMP     NOT NULL,
    arrival_at       TIMESTAMP     NOT NULL,
    price            NUMERIC(10,2) NOT NULL CHECK (price >= 0),
    seats_total      INT           NOT NULL CHECK (seats_total > 0),
    seats_available  INT           NOT NULL CHECK (seats_available >= 0),
    CONSTRAINT chk_flight_times CHECK (arrival_at > departure_at),
    CONSTRAINT chk_flight_seats CHECK (seats_available <= seats_total)
);

CREATE TABLE tours (
    tour_id            INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    package_id         INT         NOT NULL REFERENCES tour_packages(package_id),
    guide_id           INT         REFERENCES guides(guide_id),
    outbound_flight_id INT         REFERENCES flights(flight_id),
    return_flight_id   INT         REFERENCES flights(flight_id),
    start_date         DATE        NOT NULL,
    end_date           DATE        NOT NULL,
    status             tour_status NOT NULL DEFAULT 'scheduled',
    seats_available    INT         NOT NULL CHECK (seats_available >= 0),
    CONSTRAINT chk_tour_dates CHECK (end_date >= start_date),
    -- a guide cannot lead two overlapping (non-cancelled) tours
    CONSTRAINT tours_guide_no_overlap EXCLUDE USING gist (
        guide_id WITH =,
        daterange(start_date, end_date, '[]') WITH &&
    ) WHERE (guide_id IS NOT NULL AND status <> 'cancelled')
);

-- ---------- sales --------------------------------------------------------
CREATE TABLE bookings (
    booking_id   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    client_id    INT            NOT NULL REFERENCES clients(client_id),
    tour_id      INT            NOT NULL REFERENCES tours(tour_id),
    discount_id  INT            REFERENCES discounts(discount_id),
    booking_date DATE           NOT NULL DEFAULT CURRENT_DATE,
    status       booking_status NOT NULL DEFAULT 'pending',
    total_amount NUMERIC(12,2)  NOT NULL CHECK (total_amount >= 0)
);

CREATE TABLE booking_participants (
    participant_id  INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    booking_id      INT         NOT NULL REFERENCES bookings(booking_id) ON DELETE CASCADE,
    full_name       VARCHAR(120) NOT NULL,
    passport_number VARCHAR(20)  NOT NULL,
    birth_date      DATE,
    visa_status     visa_status  NOT NULL DEFAULT 'not_required',
    UNIQUE (booking_id, passport_number)
);

CREATE TABLE payments (
    payment_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    booking_id INT            NOT NULL REFERENCES bookings(booking_id),
    amount     NUMERIC(12,2)  NOT NULL CHECK (amount > 0),
    method     payment_method NOT NULL,
    status     payment_status NOT NULL DEFAULT 'paid',
    paid_at    TIMESTAMP      NOT NULL DEFAULT now()
);

CREATE TABLE insurance (
    insurance_id    INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    participant_id  INT              NOT NULL REFERENCES booking_participants(participant_id) ON DELETE CASCADE,
    provider        VARCHAR(100)     NOT NULL,
    policy_number   VARCHAR(30)      NOT NULL UNIQUE,
    coverage_amount NUMERIC(12,2)    NOT NULL CHECK (coverage_amount > 0),
    price           NUMERIC(10,2)    NOT NULL CHECK (price >= 0),
    start_date      DATE             NOT NULL,
    end_date        DATE             NOT NULL,
    status          insurance_status NOT NULL DEFAULT 'active',
    CONSTRAINT chk_insurance_dates CHECK (end_date >= start_date)
);
-- one active policy per participant
CREATE UNIQUE INDEX ux_insurance_one_active ON insurance(participant_id) WHERE status = 'active';

CREATE TABLE reviews (
    review_id  INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    client_id  INT      NOT NULL REFERENCES clients(client_id),
    tour_id    INT      NOT NULL REFERENCES tours(tour_id),
    rating     SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment    TEXT,
    created_at TIMESTAMP NOT NULL DEFAULT now(),
    UNIQUE (client_id, tour_id)
);

-- ---------- indexes for FK joins & analytics -----------------------------
CREATE INDEX ix_destinations_country ON destinations(country_id);
CREATE INDEX ix_hotels_destination   ON hotels(destination_id);
CREATE INDEX ix_packages_destination ON tour_packages(destination_id);
CREATE INDEX ix_tours_package        ON tours(package_id);
CREATE INDEX ix_tours_guide          ON tours(guide_id);
CREATE INDEX ix_tours_start          ON tours(start_date);
CREATE INDEX ix_bookings_client      ON bookings(client_id);
CREATE INDEX ix_bookings_tour        ON bookings(tour_id);
CREATE INDEX ix_bookings_status      ON bookings(status);
CREATE INDEX ix_participants_booking ON booking_participants(booking_id);
CREATE INDEX ix_payments_booking     ON payments(booking_id);
CREATE INDEX ix_reviews_tour         ON reviews(tour_id);
