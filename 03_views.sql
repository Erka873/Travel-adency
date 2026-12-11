-- =====================================================================
-- 03_views.sql — analytics views
--   Ең сұранысқа ие елдер мен бағыттар  -> v_top_countries, v_top_destinations
--   Рентабельді турлар                  -> v_tour_profitability, v_package_profitability
--   Клиенттердің маусымдық белсенділігі -> v_client_season_activity, v_client_favorite_season,
--                                          v_client_activity, v_season_demand, v_monthly_bookings
-- =====================================================================

DROP VIEW IF EXISTS v_travel_readiness, v_destination_ratings, v_monthly_bookings, v_season_demand,
                    v_client_activity, v_client_favorite_season, v_client_season_activity,
                    v_package_profitability, v_tour_profitability, v_top_destinations,
                    v_top_countries, v_active_bookings CASCADE;

-- Base view: paid-up bookings (confirmed / completed) enriched with geography & dates
CREATE VIEW v_active_bookings AS
SELECT b.booking_id, b.client_id, b.tour_id, b.booking_date, b.total_amount, b.status,
       t.start_date, t.end_date,
       tp.package_id, tp.name AS package_name,
       d.destination_id, d.name AS destination,
       c.country_id, c.name AS country,
       (SELECT COUNT(*) FROM booking_participants bp WHERE bp.booking_id = b.booking_id)::int AS travelers,
       CASE
           WHEN EXTRACT(MONTH FROM t.start_date) IN (12, 1, 2) THEN 'winter'
           WHEN EXTRACT(MONTH FROM t.start_date) IN (3, 4, 5)  THEN 'spring'
           WHEN EXTRACT(MONTH FROM t.start_date) IN (6, 7, 8)  THEN 'summer'
           ELSE 'autumn'
       END AS season
FROM bookings b
JOIN tours t          ON t.tour_id      = b.tour_id
JOIN tour_packages tp ON tp.package_id  = t.package_id
JOIN destinations d   ON d.destination_id = tp.destination_id
JOIN countries c      ON c.country_id   = d.country_id
WHERE b.status IN ('confirmed', 'completed');

-- ---------- most demanded countries / destinations -----------------------
CREATE VIEW v_top_countries AS
SELECT RANK() OVER (ORDER BY COUNT(*) DESC, SUM(travelers) DESC) AS rank,
       country,
       COUNT(*)                    AS bookings,
       SUM(travelers)::int         AS travelers,
       SUM(total_amount)           AS revenue
FROM v_active_bookings
GROUP BY country_id, country;

CREATE VIEW v_top_destinations AS
SELECT RANK() OVER (ORDER BY COUNT(*) DESC, SUM(travelers) DESC) AS rank,
       destination, country,
       COUNT(*)                    AS bookings,
       SUM(travelers)::int         AS travelers,
       SUM(total_amount)           AS revenue
FROM v_active_bookings
GROUP BY destination_id, destination, country;

-- ---------- profitability ------------------------------------------------
-- revenue = money actually received (paid payments)
-- cost    = per-person package cost + flights + transport (pass-through)
--           + guide fee (daily_rate * days) + insurance premiums
CREATE VIEW v_tour_profitability AS
SELECT x.*,
       x.revenue - x.cost AS profit,
       ROUND(100 * (x.revenue - x.cost) / NULLIF(x.revenue, 0), 1) AS margin_pct
FROM (
    WITH pax AS (
        SELECT tour_id, SUM(travelers)::int AS travelers
        FROM v_active_bookings GROUP BY tour_id
    ), rev AS (
        SELECT b.tour_id, SUM(p.amount) AS revenue
        FROM payments p JOIN bookings b ON b.booking_id = p.booking_id
        WHERE p.status = 'paid' GROUP BY b.tour_id
    ), ins AS (
        SELECT b.tour_id, SUM(i.price) AS insurance_cost
        FROM insurance i
        JOIN booking_participants bp ON bp.participant_id = i.participant_id
        JOIN bookings b ON b.booking_id = bp.booking_id
        WHERE i.status IN ('active', 'expired') AND b.status IN ('confirmed', 'completed')
        GROUP BY b.tour_id
    )
    SELECT t.tour_id,
           tp.name        AS package_name,
           d.name         AS destination,
           t.start_date,
           t.status,
           pax.travelers,
           COALESCE(rev.revenue, 0) AS revenue,
           pax.travelers * (tp.cost_per_person
                            + COALESCE(f1.price, 0) + COALESCE(f2.price, 0)
                            + COALESCE(tr.price_per_person, 0))
             + COALESCE(g.daily_rate * (t.end_date - t.start_date + 1), 0)
             + COALESCE(ins.insurance_cost, 0)               AS cost
    FROM tours t
    JOIN pax                  ON pax.tour_id = t.tour_id          -- only tours with real sales
    JOIN tour_packages tp     ON tp.package_id = t.package_id
    JOIN destinations d       ON d.destination_id = tp.destination_id
    LEFT JOIN rev             ON rev.tour_id = t.tour_id
    LEFT JOIN ins             ON ins.tour_id = t.tour_id
    LEFT JOIN guides g        ON g.guide_id = t.guide_id
    LEFT JOIN flights f1      ON f1.flight_id = t.outbound_flight_id
    LEFT JOIN flights f2      ON f2.flight_id = t.return_flight_id
    LEFT JOIN transport tr    ON tr.transport_id = tp.transport_id
    WHERE t.status <> 'cancelled'
) x;

CREATE VIEW v_package_profitability AS
SELECT package_name, destination,
       COUNT(*)                  AS tours_sold,
       SUM(travelers)::int       AS travelers,
       SUM(revenue)              AS revenue,
       SUM(cost)                 AS cost,
       SUM(profit)               AS profit,
       ROUND(100 * SUM(profit) / NULLIF(SUM(revenue), 0), 1) AS margin_pct
FROM v_tour_profitability
GROUP BY package_name, destination;

-- ---------- client seasonality ------------------------------------------
CREATE VIEW v_client_season_activity AS
SELECT cl.client_id,
       cl.first_name || ' ' || cl.last_name AS client,
       ab.season,
       COUNT(*)              AS trips,
       SUM(ab.travelers)::int AS travelers,
       SUM(ab.total_amount)  AS spent
FROM v_active_bookings ab
JOIN clients cl ON cl.client_id = ab.client_id
GROUP BY cl.client_id, client, ab.season;

CREATE VIEW v_client_favorite_season AS
SELECT DISTINCT ON (client_id) client_id, client, season AS favorite_season, trips
FROM v_client_season_activity
ORDER BY client_id, trips DESC, spent DESC;

CREATE VIEW v_client_activity AS
SELECT cl.client_id,
       cl.first_name || ' ' || cl.last_name AS client,
       COUNT(ab.booking_id)                 AS trips,
       COALESCE(SUM(ab.total_amount), 0)    AS total_spent,
       MIN(ab.start_date)                   AS first_trip,
       MAX(ab.start_date)                   AS last_trip,
       fs.favorite_season,
       CASE
           WHEN COUNT(ab.booking_id) >= 4 THEN 'VIP'
           WHEN COUNT(ab.booking_id) >= 2 THEN 'loyal'
           WHEN COUNT(ab.booking_id) = 1  THEN 'new'
           ELSE 'no trips'
       END AS segment
FROM clients cl
LEFT JOIN v_active_bookings ab ON ab.client_id = cl.client_id
LEFT JOIN v_client_favorite_season fs ON fs.client_id = cl.client_id
GROUP BY cl.client_id, client, fs.favorite_season;

CREATE VIEW v_season_demand AS
SELECT season,
       COUNT(*)            AS bookings,
       SUM(travelers)::int AS travelers,
       SUM(total_amount)   AS revenue
FROM v_active_bookings
GROUP BY season;

CREATE VIEW v_monthly_bookings AS
SELECT date_trunc('month', booking_date)::date AS month,
       COUNT(*)            AS bookings,
       SUM(travelers)::int AS travelers,
       SUM(total_amount)   AS revenue
FROM v_active_bookings
GROUP BY 1;

-- ---------- extras -------------------------------------------------------
CREATE VIEW v_destination_ratings AS
SELECT d.name AS destination, c.name AS country,
       COUNT(r.review_id)          AS reviews,
       ROUND(AVG(r.rating), 2)     AS avg_rating
FROM reviews r
JOIN tours t          ON t.tour_id = r.tour_id
JOIN tour_packages tp ON tp.package_id = t.package_id
JOIN destinations d   ON d.destination_id = tp.destination_id
JOIN countries c      ON c.country_id = d.country_id
GROUP BY d.destination_id, d.name, c.name;

-- Is every traveller ready to depart? (visa + insurance + fully paid)
CREATE VIEW v_travel_readiness AS
SELECT b.booking_id, bp.participant_id, bp.full_name,
       tp.name AS package_name, t.start_date,
       bp.visa_status,
       (i.insurance_id IS NOT NULL)        AS has_insurance,
       (b.status IN ('confirmed','completed')) AS fully_paid,
       (bp.visa_status IN ('not_required', 'approved')
        AND i.insurance_id IS NOT NULL
        AND b.status IN ('confirmed','completed')) AS ready_to_travel
FROM booking_participants bp
JOIN bookings b       ON b.booking_id = bp.booking_id
JOIN tours t          ON t.tour_id = b.tour_id
JOIN tour_packages tp ON tp.package_id = t.package_id
LEFT JOIN insurance i ON i.participant_id = bp.participant_id AND i.status = 'active'
WHERE b.status <> 'cancelled';
