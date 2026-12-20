-- EventHive · queries.sql
-- Database: PostgreSQL
-- Tables used: users, events, bookings

-- Query 1
-- Booking history: every booking with the attendee's name and the event title.
-- INNER JOIN across all three tables. No status filter, so cancelled
-- bookings are included. total_price is the amount stored at booking time.
SELECT
    b.id             AS booking_id,
    u.name           AS attendee_name,
    e.id             AS event_id,
    e.title          AS event_title,
    b.tickets_booked AS tickets_booked,
    b.total_price    AS total_price,
    b.status         AS status
FROM bookings AS b
INNER JOIN users  AS u ON u.id = b.attendee_id
INNER JOIN events AS e ON e.id = b.event_id
ORDER BY b.id ASC;

-- Query 2
-- Events that have never received a booking.
-- NOT EXISTS drops an event if even one booking points to it. There is no
-- status filter, so an event with only cancelled bookings still has history.
SELECT
    e.id       AS event_id,
    e.title    AS title,
    e.category AS category
FROM events AS e
WHERE NOT EXISTS (
    SELECT 1
    FROM bookings AS b
    WHERE b.event_id = e.id
)
ORDER BY e.id ASC;

-- Query 3
-- Tech events with at least one free seat that start on or after
-- 1 Feb 2027 09:00 Dhaka time. The cutoff is a fixed timestamp, not NOW(),
-- and >= keeps an event that starts exactly at the cutoff.
SELECT
    e.id              AS event_id,
    e.title           AS title,
    e.available_seats AS available_seats,
    e.price           AS price
FROM events AS e
WHERE e.category = 'tech'
  AND e.available_seats > 0
  AND e.date >= TIMESTAMPTZ '2027-02-01 09:00:00+06'
ORDER BY e.date ASC, e.id ASC;

-- Query 4
-- Ticket sales and revenue for events with more than two confirmed bookings.
-- WHERE removes cancelled bookings before grouping. GROUP BY e.id keeps events
-- with the same title separate. HAVING counts bookings (not tickets) per event.
-- Revenue sums the stored total_price, so later price changes don't affect it.
SELECT
    e.id                  AS event_id,
    e.title               AS title,
    COUNT(b.id)           AS confirmed_bookings,
    SUM(b.tickets_booked) AS tickets_sold,
    SUM(b.total_price)    AS revenue
FROM events AS e
INNER JOIN bookings AS b ON b.event_id = e.id
WHERE b.status = 'confirmed'
GROUP BY e.id, e.title
HAVING COUNT(b.id) > 2
ORDER BY revenue DESC, e.id ASC;
