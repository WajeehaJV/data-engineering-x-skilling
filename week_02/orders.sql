-- Orders table for the question:
--   "For every customer, return the first and latest order date and order ID."
-- One row per order (no duplicates). Includes edge cases a good answer must handle.
-- Safe to re-run: the table is emptied and reloaded each time.

CREATE TABLE IF NOT EXISTS orders (
    order_id     INT PRIMARY KEY,
    customer_id  INT NOT NULL,
    order_date   DATE NOT NULL,
    amount       NUMERIC(10, 2)
);

TRUNCATE orders;

INSERT INTO orders (order_id, customer_id, order_date, amount) VALUES
-- customer 101: four orders, the normal case
(1,  101, '2024-01-05', 1200.00),
(3,  101, '2024-02-15',  450.00),
(5,  101, '2024-03-01',  300.00),
(8,  101, '2024-04-10',   80.00),
-- customer 102: two orders
(2,  102, '2024-01-10',  799.00),
(7,  102, '2024-03-25', 1100.00),
-- customer 103: two orders
(4,  103, '2024-02-20',  150.00),
(9,  103, '2024-04-25',   25.00),
-- customer 104: inserted newest first (insert order is not date order)
(10, 104, '2024-05-01',  220.00),
(6,  104, '2024-03-15',  350.00),
-- customer 105: only one order (first and latest are the same order)
(11, 105, '2024-05-10',   60.00),
-- customer 106: two orders on the same first date (tie for first)
(12, 106, '2024-05-12',   40.00),
(13, 106, '2024-05-12',   90.00),
(14, 106, '2024-06-01',  500.00),
-- customer 107: two orders on the same latest date (tie for latest)
(15, 107, '2024-05-20',   75.00),
(16, 107, '2024-06-03',  130.00),
(17, 107, '2024-06-03',   15.00);
