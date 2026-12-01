-- counting rows to confirm importing didn't lose any
SELECT COUNT(*) FROM olist_order_reviews_dataset;
SELECT COUNT(*) FROM olist_customers_dataset;
SELECT COUNT(*) FROM olist_order_items_dataset;
SELECT COUNT(*) FROM olist_orders_dataset;

-- count how many orders are in each order status
SELECT order_status, COUNT (*)
FROM olist_orders_dataset
GROUP BY order_status;

-- checking how missing delivery dates are stored and their type
SELECT
COUNT(*) AS total_delivered,
SUM(order_delivered_customer_date IS NULL) AS null_count,
SUM(order_delivered_customer_date = '') AS empty_string_count,
SUM(order_delivered_customer_date = ' ') AS single_space_count
FROM olist_orders_dataset
WHERE order_status = 'delivered';

-- preview of 10 orders to check the code
SELECT
order_id,
order_estimated_delivery_date,
order_delivered_customer_date,
julianday(date(order_delivered_customer_date)) - julianday(date(order_estimated_delivery_date)) AS days_late
FROM olist_orders_dataset
WHERE order_status = 'delivered'
AND order_delivered_customer_date IS NOT NULL
LIMIT 10;

-- which orders are late vs not late
SELECT
CASE 
WHEN julianday (date(order_delivered_customer_date)) - julianday(date(order_estimated_delivery_date)) > 0
THEN 'late'
ELSE 'not late'
END AS delivery_status,
COUNT (*) AS num_orders
FROM olist_orders_dataset
WHERE order_status = 'delivered'
AND order_delivered_customer_date IS NOT NULL
GROUP BY delivery_status;

SELECT 
COUNT(*) AS total_rows, 
COUNT(DISTINCT order_id) AS unique_orders
FROM olist_order_reviews_dataset;
-- more review rows than unique orders, meaning some orders have multiple reviews

-- looking at the duplicates
SELECT order_id, review_score, review_creation_date
FROM olist_order_reviews_dataset
WHERE order_id IN(
SELECT order_id
FROM olist_order_reviews_dataset
GROUP BY order_id
HAVING COUNT(*) > 1
)
ORDER BY order_id
LIMIT 20;

-- creating a view without duplicate reviews
DROP VIEW IF EXISTS latest_review_date;
CREATE VIEW latest_review_date AS
SELECT order_id, MAX(review_creation_date) AS latest_date
FROM olist_order_reviews_dataset
GROUP BY order_id;

DROP VIEW IF EXISTS order_review;
CREATE VIEW order_review AS
SELECT reviews.order_id, MIN(reviews.review_score) AS review_score
FROM olist_order_reviews_dataset reviews
JOIN latest_review_date latest
  ON reviews.order_id = latest.order_id
 AND reviews.review_creation_date = latest.latest_date
GROUP BY reviews.order_id;

SELECT 
COUNT(*) AS total_rows, 
COUNT(DISTINCT order_id) AS unique_orders
FROM order_review;

-- creating a view for finding late orders (is_late = 1)
DROP VIEW IF EXISTS delivered_orders;
CREATE VIEW delivered_orders AS
SELECT order_id, customer_id, julianday(date(order_delivered_customer_date)) - julianday(date(order_estimated_delivery_date)) AS days_late,
CASE WHEN 
julianday(date(order_delivered_customer_date)) - julianday(date(order_estimated_delivery_date)) > 0
THEN 1 ELSE 0
END AS is_late
FROM olist_orders_dataset
WHERE order_status = 'delivered'
AND order_delivered_customer_date IS NOT NULL;

SELECT 
COUNT (*) AS total_rows, 
COUNT (DISTINCT order_id) AS unique_orders
FROM delivered_orders;

-- average score of late vs on time orders
SELECT
d.is_late,
COUNT(*) AS orders,
ROUND(AVG(r.review_score), 2)  AS avg_score,
ROUND(100.0* SUM(CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END) / COUNT(*) , 1) AS percent_dissatisfied,
ROUND(100.0* SUM(CASE WHEN r.review_score >=4 THEN 1 ELSE 0 END) / COUNT(*), 1) AS percent_satisfied
FROM delivered_orders d
JOIN order_review r ON d.order_id = r.order_id
GROUP BY  d.is_late;

-- finding out whether more lateness decreases score using bucketing
SELECT
CASE
WHEN d.days_late <= 0 THEN '1. On Time'
WHEN d.days_late <= 3 THEN '2. 1 to 3 Days Late'
WHEN d.days_late <= 7 THEN '3. 4 to 7 Days Late'
WHEN d.days_late <= 14 THEN '4. 8 to 14 Days Late'
ELSE '5. 15+ Days Late'
END AS lateness_buckets,
COUNT (*) AS orders,
ROUND(AVG(r.review_score), 2)  AS avg_score,
ROUND(100.0* SUM(CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END) / COUNT(*) , 1) AS percent_dissatisfied,
ROUND(100.0* SUM(CASE WHEN r.review_score >=4 THEN 1 ELSE 0 END) / COUNT(*), 1) AS percent_satisfied
FROM delivered_orders d
JOIN order_review r ON d.order_id = r.order_id
GROUP BY lateness_buckets
ORDER BY lateness_buckets;

-- FINDINGS on the impact of late orders on customer satisfaction
-- late orders score 2 points lower in reviews
-- late orders are 6.7x more likely to leave customer dissatisfied
-- 56 percentage point drop in satisfaction from late orders

-- finding out how long each stage of delivery process took
-- checking for missing values
SELECT 
COUNT (*) AS total_delivered,
SUM(CASE WHEN order_approved_at IS NULL THEN 1 ELSE 0 END) AS missing_approved,
SUM(CASE WHEN order_delivered_carrier_date IS NULL THEN 1 ELSE 0 END) AS missing_carrier_date,
SUM(CASE WHEN order_delivered_customer_date IS NULL THEN 1 ELSE 0 END) AS missing_delivery_date
FROM olist_orders_dataset
WHERE order_status = 'delivered';
-- the missing values are very small, dropping them won't change the results in a meaningful way

-- creating view to see how long each delivery stage took
DROP VIEW IF EXISTS delivery_stages;
CREATE VIEW delivery_stages AS
SELECT 
order_id,
julianday (order_approved_at) - julianday (order_purchase_timestamp) AS purchase_to_approval,
julianday (order_delivered_carrier_date) - julianday(order_approved_at) AS approval_to_carrier,
julianday (order_delivered_customer_date) - julianday(order_delivered_carrier_date)AS carrier_to_delivery
FROM olist_orders_dataset
WHERE order_status = 'delivered'
AND order_approved_at IS NOT NULL
AND order_delivered_carrier_date IS NOT NULL
AND order_delivered_customer_date IS NOT NULL
AND julianday(order_approved_at) - julianday(order_purchase_timestamp) >= 0
AND julianday(order_delivered_carrier_date) - julianday(order_approved_at) >= 0
AND julianday(order_delivered_customer_date) - julianday(order_delivered_carrier_date) >= 0;
SELECT COUNT(*) FROM delivery_stages
WHERE purchase_to_approval < 0 OR approval_to_carrier < 0 OR carrier_to_delivery < 0;

SELECT
d.is_late,
COUNT (*) AS orders,
ROUND(AVG(s.purchase_to_approval), 2) AS avg_approval_days,
ROUND(AVG(s.approval_to_carrier), 2) AS avg_handling_days,
ROUND(AVG(s.carrier_to_delivery), 2) AS avg_transit_days
FROM delivered_orders d
JOIN delivery_stages s ON d.order_id = s.order_id
GROUP BY d.is_late;

-- FINDINGS:
-- biggest difference in transit days with a difference of 19.9 days for late orders

SELECT
c.customer_state,
COUNT(*) AS orders,
SUM(d.is_late) AS late_orders,
ROUND(100.0* SUM(d.is_late)/ COUNT(*), 1) AS percent_late,
ROUND(AVG(r.review_score), 2) AS avg_score
FROM delivered_orders d
JOIN olist_customers_dataset c ON d.customer_id = c.customer_id
JOIN order_review r ON d.order_id = r.order_id
GROUP BY c.customer_state
ORDER BY percent_late DESC;

SELECT
c.customer_state,
COUNT(*) AS orders,
SUM(d.is_late) AS late_orders,
ROUND(100.0* SUM(d.is_late)/ COUNT(*), 1) AS percent_late,
ROUND(AVG(r.review_score), 2) AS avg_score
FROM delivered_orders d
JOIN olist_customers_dataset c ON d.customer_id = c.customer_id
JOIN order_review r ON d.order_id = r.order_id
GROUP BY c.customer_state
ORDER BY late_orders DESC;

-- FINDINGS:
-- RJ and BA are the regions with the highest late rates among states with 3000+ orders 

DROP VIEW IF EXISTS sellers_orders;
CREATE VIEW  sellers_orders AS 
SELECT DISTINCT
d.order_id,
i.seller_id,
d.is_late,
d.days_late
FROM delivered_orders d
JOIN olist_order_items_dataset i ON d.order_id = i.order_id;

SELECT 
COUNT(*) AS  total_rows,
COUNT(DISTINCT order_id) AS unique_orders
FROM sellers_orders;

SELECT
seller_id,
COUNT(DISTINCT order_id) AS orders,
SUM(is_late) AS late_orders,
ROUND(100.0 * SUM(is_late)/ COUNT(DISTINCT order_id), 1) AS percent_late
FROM sellers_orders
GROUP BY seller_id
HAVING COUNT (DISTINCT order_id) >= 30
ORDER BY percent_late DESC
LIMIT 10;

SELECT
CASE
WHEN percent_late < 5  THEN '1. under 5%'
WHEN percent_late < 10 THEN '2. 5 to 10%'
WHEN percent_late < 20 THEN '3. 10 to 20%'
ELSE '4. 20% or more'
END AS seller_lateness_group,
COUNT(*) AS sellers,
SUM(late_orders) AS late_orders,
ROUND(100.0 * SUM(late_orders) / (SELECT SUM(is_late) FROM sellers_orders), 1) AS percent_of_all_late_orders
FROM (
SELECT
seller_id,
SUM(is_late) AS late_orders,
100.0 * SUM(is_late) / COUNT(DISTINCT order_id) AS percent_late
FROM sellers_orders
GROUP BY seller_id
HAVING COUNT(DISTINCT order_id) >= 30
)
GROUP BY seller_lateness_group
ORDER BY seller_lateness_group;

-- FINDINGS:
-- among sellers with 30+ orders, late orders are spread across many sellers: most come from the 5-10% (44.7%) and 10-20% (23.1%) groups
-- the worst group (20%+) is only 13 sellers and 2.4% of all late orders
-- the remaining approx.16% of late orders come from sellers with under 30 orders


-- where the delay happens in RJ and BA in the delivery stages
SELECT
c.customer_state,
ROUND(AVG (s.purchase_to_approval), 2) AS avg_approval_days,
ROUND(AVG (s.approval_to_carrier), 2) AS avg_approval_to_carrier,
ROUND(AVG (s.carrier_to_delivery), 2) AS avg_carrier_to_delivery
FROM delivery_stages s
JOIN delivered_orders d ON s.order_id = d.order_id
JOIN olist_customers_dataset c ON d.customer_id = c.customer_id
WHERE c.customer_state IN ('RJ' , 'BA', 'SP') -- SP is added to compare
GROUP BY c.customer_state;

-- FINDINGS:
-- carrier to delivery is the main reason for the delays
-- RJ takes about 6.4 days longer than SP and BA takes about 10.5 days longer

DROP VIEW IF EXISTS order_shipping_route;
CREATE VIEW order_shipping_route AS
SELECT DISTINCT
c.customer_state,
d.order_id,
d.is_late,
s.carrier_to_delivery,
ss.seller_state
FROM delivery_stages s
JOIN delivered_orders d ON s.order_id = d.order_id
JOIN olist_customers_dataset c ON d.customer_id = c.customer_id
JOIN olist_order_items_dataset i ON d.order_id = i.order_id
JOIN olist_sellers_dataset ss ON i.seller_id = ss.seller_id;

SELECT
CASE WHEN customer_state = seller_state THEN 'Same State' ELSE 'Different State' 
END AS state_type,
COUNT(DISTINCT order_id) AS orders,
ROUND(AVG(carrier_to_delivery), 2) AS avg_transit_days,
ROUND (100.0* SUM(is_late) / COUNT (*), 1) AS percent_late
FROM order_shipping_route
GROUP BY state_type;

-- FINDINGS:
-- different state makes transit about 7 days longer and late percent nearly double
-- most orders are in different states

SELECT
customer_state,
COUNT(DISTINCT order_id) AS orders,
SUM(CASE WHEN customer_state <> seller_state THEN 1 ELSE 0 END) AS out_of_state_orders,
ROUND(100.0 * SUM(CASE WHEN customer_state <> seller_state THEN 1 ELSE 0 END) / COUNT(*), 1) AS percent_out_of_state
FROM order_shipping_route
WHERE customer_state IN ('RJ', 'BA', 'SP')
GROUP BY customer_state;

-- FINDINGS:
-- almost every BA and RJ order is out of state, while only about a quarter of SP's orders are out of state, consistent with BA and RJ having so many late orders


