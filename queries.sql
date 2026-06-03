Customer with the highest spending (Top 5) – used in the extra benefit analysis
SELECT c.customer_id, c.first_name, c.last_name, SUM(ol.price) AS total_spent
FROM customer c
JOIN cust_order o ON o.customer_id = c.customer_id
JOIN order_line ol ON ol.order_id = o.order_id
GROUP BY c.customer_id
ORDER BY total_spent DESC
LIMIT 5;
+-------------+------------+-----------+-------------+
| customer_id | first_name | last_name | total_spent |
+-------------+------------+-----------+-------------+
| 124         | Modesta    | Gullefant | 681.08      |
| 43          | La verne   | Figg      | 629.75      |
| 45          | Zora       | Hurles    | 595.51      |
| 58          | Jeni       | Swarbrigg | 573.94      |
| 40          | Natty      | Bencher   | 555.05      |

Most popular shipping method, with percentage – used for initial analysis explanation
SELECT  sm.method_name, COUNT(*) AS total_usage, 
ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM cust_order ), 2 ) 
AS percentage_of_total
FROM cust_order o
JOIN shipping_method sm ON o.shipping_method_id = sm.method_id
GROUP BY sm.method_id
ORDER BY percentage_of_total DESC;
+-------------+-------------+---------------------+
| method_name | total_usage | percentage_of_total |
+-------------+-------------+---------------------+
| Standard    | 1925        | 25.5                |
| Priority    | 1881        | 24.91               |
| Express     | 1872        | 24.79               |
+-------------+-------------+---------------------+  

Countries with customers but no order – can be used to think how to improve the service and campaign to increase orders from this country
SELECT ctr.country_name
FROM country ctr
WHERE EXISTS (
SELECT 1
FROM address a
JOIN customer_address ca ON ca.address_id = a.address_id
WHERE a.country_id = ctr.country_id)
AND NOT EXISTS (
SELECT 1
FROM address a
JOIN cust_order co ON co.dest_address_id = a.address_id
WHERE a.country_id = ctr.country_id);
Kazakhstan

Create view for using in other queries
CREATE VIEW order_delivery_dates AS
SELECT co.order_id, c.first_name, c.last_name AS customer_name, MIN(di.status_date) AS delivery_in_progress_date, MIN(d.status_date) AS delivered_date
FROM cust_order co
JOIN customer c ON c.customer_id = co.customer_id
JOIN order_history di ON di.order_id = co.order_id
JOIN order_status os_di ON os_di.status_id = di.status_id
JOIN order_history d ON d.order_id = co.order_id
JOIN order_status os_d ON os_d.status_id = d.status_id
WHERE os_di.status_value = 'Delivery In Progress'
AND os_d.status_value = 'Delivered'
GROUP BY co.order_id;
Analysing the efficiency of the shipping methods (Best to worse)
SELECT sm.method_name, COUNT(DISTINCT co.order_id) AS total_orders,
SUM(ol.price) AS total_revenue, 
AVG(julianday(d.delivered_date) - julianday(di.delivery_in_progress_date)) AS avg_delivery_days
FROM shipping_method sm
JOIN cust_order co ON co.shipping_method_id = sm.method_id
JOIN order_line ol ON ol.order_id = co.order_id
JOIN order_delivery_dates di ON di.order_id = co.order_id
JOIN order_delivery_dates d ON d.order_id = co.order_id
GROUP BY sm.method_id
HAVING total_orders > 0
ORDER BY avg_delivery_days DESC;
+-------------+--------------+---------------+-------------------+
| method_name | total_orders | total_revenue | avg_delivery_days |
+-------------+--------------+---------------+-------------------+
| Priority    | 874          | 17709.87      | 0.254736346497311 |
| Express     | 879          | 17957.67      | 0.242477959098968 |
| Standard    | 906          | 18150.43      | 0.241288288287516 |
+-------------+--------------+---------------+-------------------+  
Pending orders by customer
SELECT c.customer_id, c.first_name, c.last_name AS customer_name, COUNT(co.order_id) AS pending_orders
FROM customer c
JOIN cust_order co ON co.customer_id = c.customer_id
JOIN order_history oh ON oh.order_id = co.order_id
JOIN order_status os ON os.status_id = oh.status_id
WHERE os.status_value = 'Pending Delivery'
AND NOT EXISTS (
SELECT 1
FROM order_history oh
JOIN order_status os ON oh.status_id = os.status_id
WHERE oh.order_id = co.order_id
AND os.status_value = 'Cancelled')
AND NOT EXISTS (
SELECT 1
FROM order_history oh
JOIN order_status os ON oh.status_id = os.status_id
WHERE oh.order_id = co.order_id
AND os.status_value = 'Returned')
GROUP BY c.customer_id
HAVING COUNT(co.order_id) > 1
ORDER BY pending_orders DESC;

WITH publisher_revenue AS (
    SELECT
        p.publisher_id,
        p.publisher_name,
        SUM(ol.price*ol.quantity) AS revenue
    FROM publisher p
    JOIN book b ON b.publisher_id = p.publisher_id
    JOIN order_line ol ON ol.book_id = b.book_id
    GROUP BY p.publisher_id
),
total_revenue AS (
    SELECT SUM(revenue) AS total_rev
    FROM publisher_revenue
),
ranked_publishers AS (
    SELECT
        pr.publisher_id,
        pr.publisher_name,
        pr.revenue,
        (
            SELECT SUM(pr2.revenue)
            FROM publisher_revenue pr2
            WHERE pr2.revenue >= pr.revenue
        ) AS cumulative_revenue
    FROM publisher_revenue pr
)
SELECT
    rp.publisher_id,
    rp.publisher_name,
    rp.revenue,
    ROUND(rp.cumulative_revenue * 100.0 / tr.total_rev, 2) AS cumulative_percentage
FROM ranked_publishers rp
JOIN total_revenue tr
WHERE (rp.cumulative_revenue * 1.0 / tr.total_rev) <= 0.05
ORDER BY rp.revenue DESC

WITH customer_spending AS (
    SELECT
        c.customer_id,
        c.first_name,
        c.last_name,
        SUM(ol.price) AS total_spent_items,
        SUM(sm.cost) AS total_shipping
    FROM customer c
    JOIN cust_order o ON o.customer_id = c.customer_id
    JOIN order_line ol ON ol.order_id = o.order_id
    JOIN shipping_method sm ON o.shipping_method_id = sm.method_id
    GROUP BY c.customer_id
),
free_shipping_impact AS (
    SELECT
        c.customer_id,
        c.total_spent_items,
        c.total_shipping,
        (c.total_spent_items + c.total_shipping) - c.total_spent_items AS revenue_difference
    FROM customer_spending c
    WHERE c.total_spent_items >= 500
)
SELECT
    SUM(revenue_difference) AS total_revenue_lost_from_shipping
FROM free_shipping_impact;

SELECT
    -- Total revenue lost if shipping waived for customers spending >500
    (SELECT SUM(cs.total_shipping)
     FROM (
         SELECT c.customer_id,
                SUM(ol.price) AS total_spent_items,
                SUM(sm.cost) AS total_shipping
         FROM customer c
         JOIN cust_order o ON c.customer_id = o.customer_id
         JOIN order_line ol ON o.order_id = ol.order_id
         JOIN shipping_method sm ON o.shipping_method_id = sm.method_id
         GROUP BY c.customer_id
     ) AS cs
     WHERE cs.total_spent_items > 500
    ) AS total_revenue_lost_over_500,

    -- Count of customers spending >500
    (SELECT COUNT(*)
     FROM (
         SELECT c.customer_id,
                SUM(ol.price) AS total_spent_items
         FROM customer c
         JOIN cust_order o ON c.customer_id = o.customer_id
         JOIN order_line ol ON o.order_id = ol.order_id
         GROUP BY c.customer_id
     ) AS cs
     WHERE cs.total_spent_items > 500
    ) AS num_customers_over_500,

    -- Count of customers spending >400
    (SELECT COUNT(*)
     FROM (
         SELECT c.customer_id,
                SUM(ol.price) AS total_spent_items
         FROM customer c
         JOIN cust_order o ON c.customer_id = o.customer_id
         JOIN order_line ol ON o.order_id = ol.order_id
         GROUP BY c.customer_id
     ) AS cs
     WHERE cs.total_spent_items > 400
    ) AS num_customers_over_400,

SELECT 
    SUM(cs.total_shipping) AS total_revenue_lost_over_100
FROM (
    SELECT 
        c.customer_id,
        SUM(ol.price) AS total_spent_items,
        SUM(sm.cost) AS total_shipping
    FROM customer c
    JOIN cust_order o ON c.customer_id = o.customer_id
    JOIN order_line ol ON o.order_id = ol.order_id
    JOIN shipping_method sm ON o.shipping_method_id = sm.method_id
    GROUP BY c.customer_id
) AS cs
WHERE cs.total_spent_items > 500;


SELECT 
    a.author_name,
    COUNT(DISTINCT b.book_id) AS num_books,
    MAX(br.book_revenue) AS top_book_revenue,
    ar.author_revenue_contrib AS total_author_revenue,
    ROUND(MAX(br.book_revenue) * 100.0 / ar.author_revenue_contrib, 2) AS top_book_percentage,
    ar.contrib_percentage AS contribution_of_total_revenue
FROM author_revenues ar
JOIN author a ON a.author_name = ar.author_name
JOIN book_author ba ON a.author_id = ba.author_id
JOIN book b ON ba.book_id = b.book_id
JOIN (
    SELECT b.book_id, SUM(ol.price) AS book_revenue
    FROM book b
    JOIN order_line ol ON b.book_id = ol.book_id
    GROUP BY b.book_id
) AS br ON br.book_id = b.book_id
GROUP BY ar.author_name, ar.author_revenue_contrib, ar.contrib_percentage
HAVING COUNT(DISTINCT b.book_id) > 1
   AND (MAX(br.book_revenue) * 1.0 / ar.author_revenue_contrib) > 0.9
ORDER BY top_book_percentage DESC;

SELECT
    sm.method_name
FROM
    shipping_method sm
WHERE
    NOT EXISTS (
        SELECT
            cy_all.country_id
        FROM
            country cy_all 
        WHERE
            AND NOT EXISTS (
                SELECT
                    co.order_id
                FROM
                    cust_order co
                JOIN
                    address a ON co.dest_address_id = a.address_id
                WHERE
                    co.shipping_method_id = sm.method_id 
                    AND a.country_id = cy_all.country_id
            )
    );
