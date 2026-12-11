-- =====================================================================
-- analytics.sql — Аналитикалық есептер / Analytical reports
-- Run after db/*.sql:   psql -d travel_agency -f queries/analytics.sql
-- =====================================================================

\echo '=== 1. Ең сұранысқа ие елдер / Most demanded countries ==='
SELECT * FROM v_top_countries ORDER BY rank;

\echo '=== 1b. Ең сұранысқа ие бағыттар / Most demanded destinations ==='
SELECT * FROM v_top_destinations ORDER BY rank;

\echo '=== 2. Рентабельді турлар / Most profitable tours (top 5 by profit) ==='
SELECT tour_id, package_name, destination, start_date, travelers,
       revenue, cost, profit, margin_pct
FROM v_tour_profitability
ORDER BY profit DESC
LIMIT 5;

\echo '=== 2b. Least profitable tours ==='
SELECT tour_id, package_name, start_date, travelers, revenue, cost, profit, margin_pct
FROM v_tour_profitability
ORDER BY profit ASC
LIMIT 3;

\echo '=== 2c. Profitability by package ==='
SELECT * FROM v_package_profitability ORDER BY profit DESC;

\echo '=== 3. Клиенттердің маусымдық белсенділігі / Client seasonal activity ==='
SELECT * FROM v_client_activity ORDER BY trips DESC, total_spent DESC;

\echo '=== 3b. Trips per client per season (pivot) ==='
SELECT client,
       COALESCE(SUM(trips) FILTER (WHERE season = 'winter'), 0) AS winter,
       COALESCE(SUM(trips) FILTER (WHERE season = 'spring'), 0) AS spring,
       COALESCE(SUM(trips) FILTER (WHERE season = 'summer'), 0) AS summer,
       COALESCE(SUM(trips) FILTER (WHERE season = 'autumn'), 0) AS autumn
FROM v_client_season_activity
GROUP BY client_id, client
ORDER BY client;

\echo '=== 3c. Demand by season ==='
SELECT * FROM v_season_demand ORDER BY bookings DESC;

\echo '=== 3d. Bookings by month (when clients book) ==='
SELECT * FROM v_monthly_bookings ORDER BY month;

\echo '=== Bonus: top clients by spend ==='
SELECT client, trips, total_spent, segment
FROM v_client_activity
ORDER BY total_spent DESC
LIMIT 5;

\echo '=== Bonus: average rating by destination ==='
SELECT * FROM v_destination_ratings ORDER BY avg_rating DESC, reviews DESC;

\echo '=== Bonus: tour occupancy ==='
SELECT t.tour_id, tp.name, t.start_date, t.status,
       tp.max_participants - t.seats_available AS sold,
       tp.max_participants,
       ROUND(100.0 * (tp.max_participants - t.seats_available) / tp.max_participants, 1) AS occupancy_pct
FROM tours t JOIN tour_packages tp ON tp.package_id = t.package_id
ORDER BY occupancy_pct DESC;

\echo '=== Bonus: guide workload ==='
SELECT g.full_name,
       COUNT(t.tour_id)                                   AS tours,
       COALESCE(SUM(t.end_date - t.start_date + 1), 0)    AS days_worked
FROM guides g LEFT JOIN tours t ON t.guide_id = g.guide_id AND t.status <> 'cancelled'
GROUP BY g.guide_id, g.full_name
ORDER BY days_worked DESC;

\echo '=== Bonus: who is ready to travel? (visa + insurance + paid) ==='
SELECT * FROM v_travel_readiness
WHERE start_date >= DATE '2027-01-01'
ORDER BY start_date, booking_id, participant_id;
