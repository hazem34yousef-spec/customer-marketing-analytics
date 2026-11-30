-- =====================================================================
-- 03_customer_analysis.sql
-- Customer behavior analysis (Online Retail II). Run each query on its own.
-- The comment above each query shows the value the Python notebook gave.
-- =====================================================================
USE customer_marketing_db;

-- Q1. Business KPIs
-- Python: revenue 17,081,128.72 | orders 36,600 | customers 5,853 | AOV 466.70 | revenue/customer 2,918.35
SELECT ROUND(SUM(revenue), 2)                                  AS total_revenue,
       COUNT(DISTINCT invoice)                                 AS total_orders,
       COUNT(DISTINCT customer_id)                             AS total_customers,
       ROUND(SUM(revenue) / COUNT(DISTINCT invoice), 2)        AS avg_order_value,
       ROUND(SUM(revenue) / COUNT(DISTINCT customer_id), 2)    AS revenue_per_customer,
       ROUND(COUNT(DISTINCT invoice) / COUNT(DISTINCT customer_id), 2) AS orders_per_customer
FROM transactions;

-- Q2. Top 5 months by revenue
-- Python: 2010-11 (1.157M), 2011-11 (1.138M), 2010-10, 2011-10, 2011-09
SELECT * FROM vw_monthly_revenue ORDER BY revenue DESC LIMIT 5;

-- Q3. Revenue by country (top 10), with customers and share
-- Python: United Kingdom 83.67% | EIRE 3.49% (3 customers) | Netherlands 3.22% (22 customers)
SELECT country,
       ROUND(SUM(revenue), 2)                                     AS revenue,
       COUNT(DISTINCT customer_id)                                AS customers,
       ROUND(SUM(revenue) / SUM(SUM(revenue)) OVER () * 100, 2)   AS revenue_share_pct
FROM transactions
GROUP BY country
ORDER BY revenue DESC
LIMIT 10;

-- Q4. Repeat customers vs one-time customers
-- Python: repeat 72.3% | avg revenue 3,902.79 vs 343.87
SELECT CASE WHEN is_repeat = 1 THEN 'Repeat' ELSE 'One-time' END AS customer_type,
       COUNT(*)                                                    AS customers,
       ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100, 1)            AS customers_pct,
       ROUND(AVG(revenue), 2)                                      AS avg_revenue,
       ROUND(SUM(revenue), 2)                                      AS total_revenue
FROM customers
GROUP BY is_repeat;

-- Q5. Pareto: revenue share of the top 20% of customers
-- Python: top 20% (1,170 customers) = 77.2% of revenue
WITH ranked AS (
    SELECT revenue,
           ROW_NUMBER() OVER (ORDER BY revenue DESC) AS rn,
           COUNT(*) OVER ()                          AS n
    FROM customers
)
SELECT MAX(FLOOR(n * 0.2))                                                   AS top_customers,
       ROUND(SUM(CASE WHEN rn <= FLOOR(n * 0.2) THEN revenue END) / SUM(revenue) * 100, 1) AS top20_revenue_pct
FROM ranked;

-- Q6. Concentration: how much of the revenue do the 10 biggest customers bring?
SELECT customer_id, country, orders, ROUND(revenue, 2) AS revenue,
       ROUND(revenue / SUM(revenue) OVER () * 100, 2)   AS revenue_share_pct
FROM customers
ORDER BY revenue DESC
LIMIT 10;

-- Q7. New vs returning customers per month
WITH first_order AS (
    SELECT customer_id, DATE_FORMAT(MIN(invoice_date), '%Y-%m') AS first_month
    FROM transactions
    GROUP BY customer_id
)
SELECT DATE_FORMAT(t.invoice_date, '%Y-%m')                                                        AS order_month,
       COUNT(DISTINCT CASE WHEN DATE_FORMAT(t.invoice_date, '%Y-%m') = f.first_month THEN t.customer_id END) AS new_customers,
       COUNT(DISTINCT CASE WHEN DATE_FORMAT(t.invoice_date, '%Y-%m') > f.first_month THEN t.customer_id END) AS returning_customers
FROM transactions t
JOIN first_order f ON f.customer_id = t.customer_id
GROUP BY DATE_FORMAT(t.invoice_date, '%Y-%m')
ORDER BY order_month;

-- Q8. Average retention after 1, 3, 6 and 12 months (cohorts with at least 12 months of follow-up)
-- Python: 1 -> 20.2% | 3 -> 22.2% | 6 -> 18.2% | 12 -> 18.3%  (13 cohorts)
SELECT period,
       COUNT(*)                        AS cohorts_used,
       ROUND(AVG(retention_pct), 1)    AS avg_retention_pct
FROM vw_cohort_retention
WHERE period IN (1, 3, 6, 12)
  AND cohort_month <= DATE_SUB(
        (SELECT CAST(DATE_FORMAT(MAX(invoice_date), '%Y-%m-01') AS DATE) FROM transactions),
        INTERVAL 12 MONTH)
GROUP BY period
ORDER BY period;

-- Q9. Average cumulative revenue per customer after 0, 3, 6 and 12 months
-- Python: 0 -> 468.10 | 3 -> 798.01 | 6 -> 1,107.79 | 12 -> 1,755.02
SELECT period,
       ROUND(AVG(cumulative_revenue_per_customer), 2) AS avg_cumulative_revenue_per_customer
FROM vw_clv_curve
WHERE period IN (0, 3, 6, 12)
  AND cohort_month <= DATE_SUB(
        (SELECT CAST(DATE_FORMAT(MAX(invoice_date), '%Y-%m-01') AS DATE) FROM transactions),
        INTERVAL 12 MONTH)
GROUP BY period
ORDER BY period;

-- Q10. RFM segments: size and value
-- Python: Champions 1,463 customers (25.0%) = 68.91% of revenue | Can't Lose Them 359 (6.13%) = 6.07%
SELECT * FROM vw_rfm_segments ORDER BY revenue DESC;

-- Q11. Which countries do the Champions come from?
SELECT country, COUNT(*) AS champions, ROUND(SUM(monetary), 2) AS revenue
FROM customers
WHERE segment = 'Champions'
GROUP BY country
ORDER BY champions DESC
LIMIT 5;

-- Q12. Win-back list: Can't Lose Them customers, biggest first (for the marketing team)
SELECT customer_id, country, orders, ROUND(monetary, 2) AS revenue, recency AS days_since_last_order
FROM customers
WHERE segment = "Can't Lose Them"
ORDER BY monetary DESC
LIMIT 20;
