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

---

## Table Relationships

| Relationship | Forward | Reverse | Meaning |
|---|:---:|:---:|---|
| User organizes events (`events.organizer_id → users.id`) | 1:N | N:1 | An organizer can run zero or more events. Each event has exactly one organizer. |
| User makes bookings (`bookings.attendee_id → users.id`) | 1:N | N:1 | A user can make zero or more bookings. Each booking belongs to one user. |
| Event receives bookings (`bookings.event_id → events.id`) | 1:N | N:1 | An event can have zero or more bookings. Each booking is for one event. |
| Users ↔ Events (attendance) | M:N | M:N | A user can attend many events, and an event can have many attendees. The `bookings` table resolves this through the last two relationships and holds the booking details: tickets, total price and status. |

The organizer relationship is separate from attendance. An organizer is linked to their own events through `organizer_id`, and can attend other organizers' events through `bookings` like any other user.

---

## ERD

[EventHive ERD (diagrams.net)](https://viewer.diagrams.net/?highlight=0000ff&nav=1&title=EventHive-ERD#Uhttps%3A%2F%2Fgist.githubusercontent.com%2Fiammahir2020%2Fcffea15f9e67f47131d75bf1f352c884%2Fraw%2Feventhive-erd.drawio)

The diagram shows every field with its PostgreSQL type, the primary and foreign keys, the unique, required, default and range rules, and the three relationships with their 1 and N ends labelled.
