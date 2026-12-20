# EventHive: Database Design and SQL Queries

## Project Overview

EventHive is a PostgreSQL database for an event and ticket booking platform. Organizers publish events, and users book tickets for them. One booking can cover several tickets, and a booking can later be cancelled, which gives its seats back.

The database answers the questions an organizer cares about: the full booking history, which events have never been booked, which upcoming tech events still have seats, and how much each popular event has earned.

---

## Design Considerations

- There are three tables: `users`, `events` and `bookings`. `bookings` links users to the events they attend.
- A user can book the same event more than once, so there is no unique rule on `(event_id, attendee_id)`.
- Two events can have the same title (events 101 and 104 are both "SQL Bootcamp"), so `title` is not unique and reports group by event ID.
- Each booking stores its own `total_price`, worked out as tickets × price at the moment of booking. If an organizer changes the ticket price later, older bookings keep their original total.
- Cancelling a booking only changes its status to `cancelled`. The row stays in the history, its seats go back to the event, and it no longer counts towards ticket sales or revenue.
- Money uses `NUMERIC(10,2)` instead of a floating-point type, so totals add up to the exact cent.
- `date` uses `TIMESTAMPTZ`, so an event's start time is stored with its time zone (Dhaka, UTC+06:00 in the sample data).
- Roles and booking statuses use CHECK constraints instead of ENUM types, so the allowed values are easy to change later.
- Foreign keys use `ON DELETE RESTRICT`. A user or event that has bookings can't be deleted, so booking history is never lost.
- Every table has an auto-generated `id` and `created_at` / `updated_at` timestamps that fill in automatically. A trigger refreshes `updated_at` whenever a row changes.

---

## Database Tables

### Users Table
Stores every account. Both roles can book tickets.

Attributes:
- id (Primary Key, auto-generated)
- name (required)
- email (Unique, required)
- password (required, stored as a hash)
- role (attendee or organizer, default attendee)
- created_at, updated_at

---

### Events Table
Stores the events that organizers run.

Attributes:
- id (Primary Key, auto-generated)
- title (required, not unique)
- description (required)
- category (required)
- date (required, start date and time with time zone)
- location (required)
- total_seats (greater than 0)
- available_seats (between 0 and total_seats; a new event starts with all seats available)
- price (0 or more, two decimal places, per ticket)
- organizer_id (Foreign Key referencing Users; the user must be an organizer)
- created_at, updated_at

---

### Bookings Table
Stores every booking. It sits between users and events.

Attributes:
- id (Primary Key, auto-generated)
- event_id (Foreign Key referencing Events)
- attendee_id (Foreign Key referencing Users; an organizer can't book their own event)
- tickets_booked (at least 1)
- total_price (0 or more, fixed at booking time)
- status (confirmed or cancelled, default confirmed)
- created_at, updated_at

A confirmed booking reduces the event's available_seats by tickets_booked, and a booking is rejected if there are too few seats. Cancelling gives the seats back. A cancelled booking can't be confirmed again.
