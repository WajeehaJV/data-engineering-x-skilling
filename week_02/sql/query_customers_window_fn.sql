with customer_orders as (
SELECT customer_id,
  FIRST_VALUE(order_date) OVER w_first  AS first_order_date,
  FIRST_VALUE(order_id)   OVER w_first  AS first_order_id,
  FIRST_VALUE(order_date) OVER w_latest AS latest_order_date,
  FIRST_VALUE(order_id)   OVER w_latest AS latest_order_id
FROM orders
WINDOW
  w_first  AS (PARTITION BY customer_id ORDER BY order_date ASC,  order_id ASC),
  w_latest AS (PARTITION BY customer_id ORDER BY order_date DESC, order_id DESC)
)
select distinct customer_id, first_order_date, first_order_id, latest_order_date, latest_order_id
from customer_orders
order by customer_id;

with orders_cte as (
SELECT *,
ROW_NUMBER() OVER (PARTITION BY order_id, customer_id order by updated_at desc) as most_recent_order
from raw_orders
)
select customer_id, order_id, status, amount, updated_at from orders_cte where most_recent_order=1
order by order_id;