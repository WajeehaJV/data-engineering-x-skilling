-- Raw order events (PostgreSQL). The same order_id arrives several times as
-- its status changes, each version with a different updated_at.
-- No primary key on purpose: duplicates are the point of this table.
-- Safe to re-run: the table is emptied and reloaded each time.

CREATE TABLE IF NOT EXISTS raw_orders (
    order_id     INT,
    customer_id  INT,
    status       VARCHAR(20),
    amount       NUMERIC(10, 2),
    updated_at   TIMESTAMP
);

TRUNCATE raw_orders;

INSERT INTO raw_orders (order_id, customer_id, status, amount, updated_at) VALUES
-- order 1001: 3 versions
(1001, 101, 'pending',   1200.00, '2024-01-05 10:15:00'),
(1001, 101, 'paid',      1200.00, '2024-01-05 10:20:00'),
(1001, 101, 'shipped',   1200.00, '2024-01-06 09:00:00'),
-- order 1002: 2 versions, amount corrected
(1002, 102,  'pending',   799.00, '2024-01-10 14:30:00'),
(1002, 102,  'paid',      749.00, '2024-01-10 15:05:00'),
-- order 1003: arrives once
(1003, 103,  'paid',      150.00, '2024-02-20 17:25:00'),
-- order 1004: 4 versions, loaded out of time order
(1004, 101,  'delivered', 450.00, '2024-03-04 16:45:00'),
(1004, 101,  'pending',   450.00, '2024-03-01 12:00:00'),
(1004, 101,  'shipped',   450.00, '2024-03-02 08:30:00'),
(1004, 101,  'paid',      450.00, '2024-03-01 12:10:00'),
-- order 1005: cancelled after payment
(1005, 104,  'pending',   300.00, '2024-03-15 08:50:00'),
(1005, 104,  'paid',      300.00, '2024-03-15 09:00:00'),
(1005, 104,  'cancelled', 300.00, '2024-03-16 11:30:00'),
-- order 1006: exact duplicate row (same event delivered twice)
(1006, 102,  'paid',      999.00, '2024-03-25 13:40:00'),
(1006, 102,  'paid',      999.00, '2024-03-25 13:40:00'),
-- order 1007: 2 versions
(1007, 103,  'pending',    25.00, '2024-04-25 10:30:00'),
(1007, 103,  'shipped',    25.00, '2024-04-26 14:00:00');
