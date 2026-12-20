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

---

## queries.sql Explanation

The four queries are in `queries.sql`, in order, each labelled `-- Query 1` to `-- Query 4`. Each one returns exactly the column names the assignment asks for, and all four were checked against the sample data and expected results.

---

### Query 1: INNER JOIN
Requirement:  
Show every booking with the attendee's name, the event ID and title, the number of tickets, the original total and the status, ordered by booking ID.

Explanation:  
`bookings` is joined to `users` through `attendee_id` and to `events` through `event_id`, both with INNER JOIN.
The foreign keys guarantee that every booking has a matching user and event, so no booking is dropped by the joins.
There is no filter on status, so cancelled bookings are included. `total_price` comes straight from the booking, so it shows the amount charged at booking time, not today's price.

---

### Query 2: NOT EXISTS
Requirement:  
Find events that have never received a booking.

Explanation:  
For each event, the subquery looks for any booking that points to it. NOT EXISTS keeps the event only when nothing is found.
The subquery doesn't filter by status, so a cancelled booking still counts as history. That's why event 106, whose only booking was cancelled, is left out, and only events 103 and 105 are returned.

---

### Query 3: WHERE, AND, ORDER BY
Requirement:  
List tech events that still have at least one seat and start on or after 1 February 2027 at 09:00 Dhaka time.

Explanation:  
Three conditions are combined with AND: the category is `tech`, `available_seats` is above zero, and `date` is on or after the fixed timestamp `2027-02-01 09:00:00+06`.
`>=` includes event 103, which starts exactly at the cutoff. Event 104 starts later but is sold out, so it is filtered out.
The cutoff is a fixed value rather than `NOW()`, so the result doesn't depend on the day the query runs. Results are sorted by start time, then by event ID.

---

### Query 4: WHERE, GROUP BY, HAVING, COUNT, SUM
Requirement:  
For events with more than two confirmed bookings, show the number of confirmed bookings, the tickets sold and the revenue, highest revenue first.

Explanation:  
WHERE removes cancelled bookings first, because WHERE filters individual rows before grouping.
GROUP BY event ID makes one group per event, which keeps events 101 and 104 apart even though both are called "SQL Bootcamp".
COUNT gives the number of confirmed bookings and SUM gives the tickets sold and the revenue. Revenue adds up the stored `total_price`, so it uses the price at booking time.
HAVING then keeps only groups with more than two bookings, because HAVING filters groups after they are counted. Event 102 sold five tickets but has only two confirmed bookings, so it doesn't qualify.
Results are sorted by revenue (highest first), then by event ID, so 101 comes before 107 when both earn 3000.00.

---

## Key Features
- Three-table design with primary keys, foreign keys, and unique, required, default and range rules
- Ticket price stored on each booking at booking time, so later price changes don't affect past totals or revenue
- Cancelled bookings kept as history but left out of sales and revenue
- Queries use INNER JOIN, NOT EXISTS, WHERE, ORDER BY, GROUP BY, HAVING, COUNT and SUM
- Tested in PostgreSQL against the sample dataset (5 users, 7 events, 15 bookings)

---

## Viva Video
All four answers: [Drive folder](https://drive.google.com/drive/folders/1_Iht02ddu7Qqxp3Ep4z5wWW9A8kpp-FL?usp=sharing)

- [Question 1: Primary keys](https://drive.google.com/file/d/1xMtsO1f0dIq2MSEcoNz3jEkZodD7vTJS/view?usp=sharing)
- [Question 2: Foreign keys](https://drive.google.com/file/d/1l9SuMOVDGUxN4_LgkDcRcWyfum0-TlTO/view?usp=sharing)
- [Question 3: WHERE vs HAVING](https://drive.google.com/file/d/1-vELUkcgZj_cCwSYWOyxCTT_w7XAX7Wa/view?usp=sharing)
- [Question 4: INNER JOIN vs LEFT JOIN](https://drive.google.com/file/d/1r9ml_rNddvIiCm04liH8xJh4YFM7P3Ja/view?usp=sharing)

---

## Conclusion
EventHive models an event booking platform with three related tables. The schema keeps seat counts, prices and booking history consistent, and the four queries turn that data into the reports an organizer needs.
