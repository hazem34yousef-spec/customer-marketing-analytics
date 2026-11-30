-- =====================================================================
-- 02_create_views.sql
-- Views used by Power BI (and by the analysis scripts).
-- =====================================================================
USE customer_marketing_db;

-- Monthly revenue, orders and active customers
CREATE OR REPLACE VIEW vw_monthly_revenue AS
SELECT DATE_FORMAT(invoice_date, '%Y-%m')  AS order_month,
       SUM(revenue)                        AS revenue,
       COUNT(DISTINCT invoice)             AS orders,
       COUNT(DISTINCT customer_id)         AS customers
FROM transactions
GROUP BY DATE_FORMAT(invoice_date, '%Y-%m');

-- Cohort retention: share of each cohort that bought again N months after the first purchase
CREATE OR REPLACE VIEW vw_cohort_retention AS
WITH first_order AS (
    SELECT customer_id,
           CAST(DATE_FORMAT(MIN(invoice_date), '%Y-%m-01') AS DATE) AS cohort_month
    FROM transactions
    GROUP BY customer_id
),
activity AS (
    SELECT DISTINCT customer_id,
           CAST(DATE_FORMAT(invoice_date, '%Y-%m-01') AS DATE) AS order_month
    FROM transactions
),
cohort_activity AS (
    SELECT f.cohort_month,
           TIMESTAMPDIFF(MONTH, f.cohort_month, a.order_month) AS period,
           COUNT(*) AS customers
    FROM first_order f
    JOIN activity a ON a.customer_id = f.customer_id
    GROUP BY f.cohort_month, TIMESTAMPDIFF(MONTH, f.cohort_month, a.order_month)
),
sizes AS (
    SELECT cohort_month, customers AS cohort_size
    FROM cohort_activity
    WHERE period = 0
)
SELECT c.cohort_month,
       c.period,
       c.customers,
       s.cohort_size,
       ROUND(c.customers / s.cohort_size * 100, 2) AS retention_pct
FROM cohort_activity c
JOIN sizes s ON s.cohort_month = c.cohort_month;

-- Cumulative revenue per customer by months since the first purchase (historical CLV curve)
CREATE OR REPLACE VIEW vw_clv_curve AS
WITH first_order AS (
    SELECT customer_id,
           CAST(DATE_FORMAT(MIN(invoice_date), '%Y-%m-01') AS DATE) AS cohort_month
    FROM transactions
    GROUP BY customer_id
),
cohort_size AS (
    SELECT cohort_month, COUNT(*) AS cohort_size
    FROM first_order
    GROUP BY cohort_month
),
rev AS (
    SELECT f.cohort_month,
           TIMESTAMPDIFF(MONTH, f.cohort_month, CAST(DATE_FORMAT(t.invoice_date, '%Y-%m-01') AS DATE)) AS period,
           SUM(t.revenue) AS revenue
    FROM transactions t
    JOIN first_order f ON f.customer_id = t.customer_id
    GROUP BY f.cohort_month,
             TIMESTAMPDIFF(MONTH, f.cohort_month, CAST(DATE_FORMAT(t.invoice_date, '%Y-%m-01') AS DATE))
)
SELECT r.cohort_month,
       r.period,
       s.cohort_size,
       SUM(r.revenue) OVER (PARTITION BY r.cohort_month ORDER BY r.period)               AS cumulative_revenue,
       ROUND(SUM(r.revenue) OVER (PARTITION BY r.cohort_month ORDER BY r.period) / s.cohort_size, 2) AS cumulative_revenue_per_customer
FROM rev r
JOIN cohort_size s ON s.cohort_month = r.cohort_month;

-- RFM segment summary
CREATE OR REPLACE VIEW vw_rfm_segments AS
SELECT segment,
       COUNT(*)                                        AS customers,
       ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100, 2) AS customers_pct,
       ROUND(SUM(monetary), 2)                         AS revenue,
       ROUND(SUM(monetary) / SUM(SUM(monetary)) OVER () * 100, 2) AS revenue_pct,
       ROUND(AVG(recency), 1)                          AS avg_recency_days,
       ROUND(AVG(frequency), 2)                        AS avg_orders,
       ROUND(AVG(monetary), 2)                         AS avg_monetary
FROM customers
GROUP BY segment;

-- Campaign performance and ROI
-- ASSUMPTION: z_cost_contact = cost of contacting one customer, z_revenue = revenue of one accepted offer,
-- and every customer was contacted in every campaign.
CREATE OR REPLACE VIEW vw_campaign_performance AS
SELECT campaign,
       campaign_order,
       contacted,
       accepted,
       ROUND(accepted / contacted * 100, 2)                                   AS response_rate_pct,
       contacted * cost_per_contact                                           AS cost,
       accepted * revenue_per_accept                                          AS revenue,
       accepted * revenue_per_accept - contacted * cost_per_contact           AS net_profit,
       ROUND((accepted * revenue_per_accept - contacted * cost_per_contact)
             / (contacted * cost_per_contact) * 100, 2)                       AS roi_pct
FROM (
    SELECT 'Campaign 1' AS campaign, 1 AS campaign_order, COUNT(*) AS contacted, SUM(accepted_cmp1) AS accepted, MAX(z_cost_contact) AS cost_per_contact, MAX(z_revenue) AS revenue_per_accept FROM campaign_customers
    UNION ALL
    SELECT 'Campaign 2', 2, COUNT(*), SUM(accepted_cmp2), MAX(z_cost_contact), MAX(z_revenue) FROM campaign_customers
    UNION ALL
    SELECT 'Campaign 3', 3, COUNT(*), SUM(accepted_cmp3), MAX(z_cost_contact), MAX(z_revenue) FROM campaign_customers
    UNION ALL
    SELECT 'Campaign 4', 4, COUNT(*), SUM(accepted_cmp4), MAX(z_cost_contact), MAX(z_revenue) FROM campaign_customers
    UNION ALL
    SELECT 'Campaign 5', 5, COUNT(*), SUM(accepted_cmp5), MAX(z_cost_contact), MAX(z_revenue) FROM campaign_customers
    UNION ALL
    SELECT 'Last Campaign', 6, COUNT(*), SUM(response), MAX(z_cost_contact), MAX(z_revenue) FROM campaign_customers
) x;

-- Response rate of the last campaign by customer group
CREATE OR REPLACE VIEW vw_campaign_segments AS
SELECT 'Income group' AS dimension, income_group AS segment_value,
       COUNT(*) AS customers, SUM(response) AS responders, ROUND(AVG(response) * 100, 2) AS response_rate_pct
FROM campaign_customers GROUP BY income_group
UNION ALL
SELECT 'Age group', age_group, COUNT(*), SUM(response), ROUND(AVG(response) * 100, 2)
FROM campaign_customers GROUP BY age_group
UNION ALL
SELECT 'Education', education, COUNT(*), SUM(response), ROUND(AVG(response) * 100, 2)
FROM campaign_customers GROUP BY education
UNION ALL
SELECT 'Living status', living_status, COUNT(*), SUM(response), ROUND(AVG(response) * 100, 2)
FROM campaign_customers GROUP BY living_status
UNION ALL
SELECT 'Children', CAST(children AS CHAR), COUNT(*), SUM(response), ROUND(AVG(response) * 100, 2)
FROM campaign_customers GROUP BY children;

SELECT * FROM vw_campaign_performance ORDER BY campaign_order;
