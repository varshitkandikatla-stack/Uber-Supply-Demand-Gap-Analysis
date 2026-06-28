-- =====================================================================
-- Uber Supply-Demand Gap Analysis - SQL Insights
-- Author: Varshith
--
-- Table assumed: uber_requests
--   Request_id      INT
--   Pickup_point    VARCHAR   -- 'City' or 'Airport'
--   Driver_id       INT       -- NULL when no car available
--   Status          VARCHAR   -- 'Trip Completed' / 'Cancelled' / 'No Cars Available'
--   Request_hour    INT       -- hour 0-23 extracted from the request timestamp
--   Time_Slot       VARCHAR   -- Early Morning / Morning / Afternoon / Evening / Night / Late Night
--
-- (Request_hour and Time_Slot are derived during the Excel/Python cleaning step.
--  If your table only has the raw Request_timestamp, derive the hour with
--  HOUR(Request_timestamp) and bucket it with a CASE expression as in Query 0 below.)
-- =====================================================================


-- Query 0 (optional): derive hour and time slot from a raw timestamp
-- SELECT Request_id, Pickup_point, Status,
--        HOUR(Request_timestamp) AS Request_hour,
--        CASE
--          WHEN HOUR(Request_timestamp) BETWEEN 4  AND 6  THEN 'Early Morning'
--          WHEN HOUR(Request_timestamp) BETWEEN 7  AND 11 THEN 'Morning'
--          WHEN HOUR(Request_timestamp) BETWEEN 12 AND 16 THEN 'Afternoon'
--          WHEN HOUR(Request_timestamp) BETWEEN 17 AND 20 THEN 'Evening'
--          WHEN HOUR(Request_timestamp) BETWEEN 21 AND 23 THEN 'Night'
--          ELSE 'Late Night'
--        END AS Time_Slot
-- FROM uber_requests;


-- 1. Overall outcome counts: how many requests completed vs failed?
--    Result: Trip Completed 2831, No Cars Available 2650, Cancelled 1264.
SET GLOBAL local_infile = 1;
USE uber;


RENAME TABLE uber_clean_v2 TO uber_requests;
USE uber;
SELECT COUNT(*) FROM uber_requests;
SELECT * FROM uber_requests LIMIT 10;

SELECT Status, COUNT(*) AS request_count
FROM uber_requests
GROUP BY Status
ORDER BY request_count DESC;

SELECT Status, COUNT(*) AS request_count
FROM uber_requests
GROUP BY Status
ORDER BY request_count DESC;


-- 2. Overall fulfilment rate (% of requests that completed).
--    Result: ~42% -> a ~58% supply-demand gap.
SELECT ROUND(100.0 * SUM(CASE WHEN Status = 'Trip Completed' THEN 1 ELSE 0 END) / COUNT(*), 1)
       AS fulfilment_rate_pct
FROM uber_requests;


-- 3. Size of the supply-demand gap (unfulfilled requests) by pickup point.
--    Result: City 2003, Airport 1911 -> both contribute heavily.
SELECT Pickup_point, COUNT(*) AS unfulfilled_requests
FROM uber_requests
WHERE Status <> 'Trip Completed'
GROUP BY Pickup_point
ORDER BY unfulfilled_requests DESC;


-- 4. Failure mode by pickup point: which problem dominates where?
--    Result: Airport -> 'No Cars Available' (1713); City -> 'Cancelled' (1066).
SELECT Pickup_point, Status, COUNT(*) AS request_count
FROM uber_requests
GROUP BY Pickup_point, Status
ORDER BY Pickup_point, request_count DESC;


-- 5. Supply-demand gap by time slot (when is the gap worst?).
--    Result: Evening and Morning slots have the largest gaps.
SELECT Time_Slot, COUNT(*) AS unfulfilled_requests
FROM uber_requests
WHERE Status <> 'Trip Completed'
GROUP BY Time_Slot
ORDER BY unfulfilled_requests DESC;


-- 6. Airport "No Cars Available" by time slot (the airport problem).
--    Result: Evening 1067, Night 390 -> no cars at the airport in the evening/night.
SELECT Time_Slot, COUNT(*) AS no_cars_count
FROM uber_requests
WHERE Pickup_point = 'Airport' AND Status = 'No Cars Available'
GROUP BY Time_Slot
ORDER BY no_cars_count DESC;


-- 7. City "Cancelled" by time slot (the city problem).
--    Result: Morning 570, Early Morning 362 -> drivers cancel city trips in the morning.
SELECT Time_Slot, COUNT(*) AS cancelled_count
FROM uber_requests
WHERE Pickup_point = 'City' AND Status = 'Cancelled'
GROUP BY Time_Slot
ORDER BY cancelled_count DESC;


-- 8. Fulfilment rate by time slot (KPI to track improvement).
SELECT Time_Slot,
       COUNT(*) AS total_requests,
       SUM(CASE WHEN Status = 'Trip Completed' THEN 1 ELSE 0 END) AS completed,
       ROUND(100.0 * SUM(CASE WHEN Status = 'Trip Completed' THEN 1 ELSE 0 END) / COUNT(*), 1)
       AS fulfilment_rate_pct
FROM uber_requests
GROUP BY Time_Slot
ORDER BY fulfilment_rate_pct ASC;


-- 9. Busiest demand hours (where to focus driver supply).
SELECT Request_hour, COUNT(*) AS total_requests
FROM uber_requests
GROUP BY Request_hour
ORDER BY total_requests DESC
LIMIT 5;


-- 10. Worst pickup-point + time-slot combinations by unfulfilled requests
--     (the exact hotspots to fix first).
SELECT Pickup_point, Time_Slot, COUNT(*) AS unfulfilled_requests
FROM uber_requests
WHERE Status <> 'Trip Completed'
GROUP BY Pickup_point, Time_Slot
ORDER BY unfulfilled_requests DESC
LIMIT 5;
