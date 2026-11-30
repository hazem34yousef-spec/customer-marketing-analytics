-- =====================================================================
-- 04_campaign_analysis.sql
-- Marketing campaign analysis. Run each query on its own.
-- The comment above each query shows the value the Python notebook gave.
-- ASSUMPTION: z_cost_contact = cost per contact, z_revenue = revenue per accepted offer,
--             every customer contacted in every campaign.
-- =====================================================================
USE customer_marketing_db;

-- C1. Performance and ROI of every campaign
-- Python: response rates 6.55 | 1.28 | 7.44 | 7.64 | 7.19 | 15.37  ->  ROI -76.0 | -95.3 | -72.7 | -72.0 | -73.6 | -43.7
SELECT * FROM vw_campaign_performance ORDER BY campaign_order;

-- C2. Break-even response rate
-- Python: 27.3%
SELECT ROUND(MAX(z_cost_contact) / MAX(z_revenue) * 100, 1) AS break_even_response_pct
FROM campaign_customers;

-- C3. Response rate of the last campaign by group
-- Python: no children 27.7% | top income 27.2% | single 22.6% | PhD 20.9% | 3 children 4.4%
SELECT * FROM vw_campaign_segments ORDER BY dimension, response_rate_pct DESC;

-- C4. Responders vs non-responders
-- Python: avg income 60,155 vs 50,571 | avg spend 978 vs 541 | recency 34.9 vs 51.4 days
SELECT CASE WHEN response = 1 THEN 'Responded' ELSE 'Did not respond' END AS customer_type,
       COUNT(*)                          AS customers,
       ROUND(AVG(income), 0)             AS avg_income,
       ROUND(AVG(total_spend), 0)        AS avg_spend,
       ROUND(AVG(total_purchases), 1)    AS avg_purchases,
       ROUND(AVG(recency), 1)            AS avg_recency_days
FROM campaign_customers
GROUP BY response;

-- C5. What if the campaign targeted only some customers?
-- Python: all -43.6% | no children +1.5% | no children + top income +26.7% | no children + single +47.9%
-- CAUTION: these groups were chosen from the same data, so test them on a new campaign before trusting them.
WITH targets AS (
    SELECT 'All customers' AS target, c.* FROM campaign_customers c
    UNION ALL
    SELECT 'No children', c.* FROM campaign_customers c WHERE children = 0
    UNION ALL
    SELECT 'No children + top income', c.* FROM campaign_customers c WHERE children = 0 AND income_group = 'Q4 (highest)'
    UNION ALL
    SELECT 'No children + single', c.* FROM campaign_customers c WHERE children = 0 AND living_status = 'Single'
    UNION ALL
    SELECT 'Has children', c.* FROM campaign_customers c WHERE children > 0
)
SELECT target,
       COUNT(*)                                                         AS customers,
       SUM(response)                                                    AS responders,
       ROUND(AVG(response) * 100, 1)                                    AS response_rate_pct,
       SUM(response) * MAX(z_revenue) - COUNT(*) * MAX(z_cost_contact)  AS net_profit,
       ROUND((SUM(response) * MAX(z_revenue) - COUNT(*) * MAX(z_cost_contact))
             / (COUNT(*) * MAX(z_cost_contact)) * 100, 1)               AS roi_pct
FROM targets
GROUP BY target
ORDER BY roi_pct DESC;

-- C6. How many customers accepted 0, 1, 2 ... campaigns?
-- Python: 0 -> 1,466 | 1 -> 345 | 2 -> 130 | 3 -> 47 | 4 -> 33 | 5 -> 9
SELECT campaigns_accepted, COUNT(*) AS customers,
       ROUND(AVG(total_spend), 0) AS avg_spend
FROM campaign_customers
GROUP BY campaigns_accepted
ORDER BY campaigns_accepted;

-- C7. Share of spend by product
-- Python: wines 50.2% | meat 27.6% | gold 7.2% | fish 6.2% | sweets 4.5% | fruits 4.3%
SELECT product, total_spend, ROUND(total_spend / SUM(total_spend) OVER () * 100, 1) AS share_pct
FROM (
    SELECT 'Wines'  AS product, SUM(mnt_wines)  AS total_spend FROM campaign_customers
    UNION ALL SELECT 'Meat',   SUM(mnt_meat)   FROM campaign_customers
    UNION ALL SELECT 'Gold',   SUM(mnt_gold)   FROM campaign_customers
    UNION ALL SELECT 'Fish',   SUM(mnt_fish)   FROM campaign_customers
    UNION ALL SELECT 'Sweets', SUM(mnt_sweets) FROM campaign_customers
    UNION ALL SELECT 'Fruits', SUM(mnt_fruits) FROM campaign_customers
) p
ORDER BY total_spend DESC;
