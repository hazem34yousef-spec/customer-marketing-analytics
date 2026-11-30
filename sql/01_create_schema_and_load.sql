-- =====================================================================
-- 01_create_schema_and_load.sql
-- Customer & Marketing Analytics: create database, load the CSV files, run row checks.
-- Needs MySQL 8+.
--
-- BEFORE YOU RUN:
-- 1) Run:  SHOW VARIABLES LIKE 'secure_file_priv';   and copy the folder it shows.
-- 2) Copy transactions_clean.csv, customer_summary.csv and campaign_clean.csv into that folder.
-- 3) Replace the path below (search for 'C:/ProgramData/...') with that folder (use / not \).
-- 4) If the files were saved on Windows with CRLF line endings, change '\n' to '\r\n' in the LOAD commands.
-- =====================================================================

CREATE DATABASE IF NOT EXISTS customer_marketing_db CHARACTER SET utf8mb4;
USE customer_marketing_db;

-- ---------------------------------------------------------------------
-- 1. Tables
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS transactions;
CREATE TABLE transactions (
    line_id       INT AUTO_INCREMENT PRIMARY KEY,
    invoice       VARCHAR(20)   NOT NULL,
    stock_code    VARCHAR(20)   NOT NULL,
    quantity      INT           NOT NULL,
    invoice_date  DATETIME      NOT NULL,
    price         DECIMAL(10,4) NOT NULL,
    customer_id   VARCHAR(10)   NOT NULL,
    country       VARCHAR(60)   NOT NULL,
    revenue       DECIMAL(16,4) NOT NULL,
    INDEX idx_customer (customer_id),
    INDEX idx_date (invoice_date),
    INDEX idx_invoice (invoice)
);

DROP TABLE IF EXISTS customers;
CREATE TABLE customers (
    customer_id      VARCHAR(10) PRIMARY KEY,
    first_order      DATETIME,
    last_order       DATETIME,
    orders           INT,
    items            INT,
    revenue          DECIMAL(16,4),
    country          VARCHAR(60),
    avg_order_value  DECIMAL(16,4),
    tenure_days      INT,
    is_repeat        TINYINT(1),
    recency          INT,
    frequency        INT,
    monetary         DECIMAL(16,4),
    r_score          TINYINT,
    f_score          TINYINT,
    m_score          TINYINT,
    rfm_score        TINYINT,
    segment          VARCHAR(30),
    INDEX idx_segment (segment)
);

DROP TABLE IF EXISTS campaign_customers;
CREATE TABLE campaign_customers (
    id                     INT PRIMARY KEY,
    year_birth             INT,
    education_raw          VARCHAR(30),
    marital_status         VARCHAR(30),
    income                 DECIMAL(12,2),
    kidhome                INT,
    teenhome               INT,
    dt_customer            DATE,
    recency                INT,
    mnt_wines              INT,
    mnt_fruits             INT,
    mnt_meat               INT,
    mnt_fish               INT,
    mnt_sweets             INT,
    mnt_gold               INT,
    num_deals_purchases    INT,
    num_web_purchases      INT,
    num_catalog_purchases  INT,
    num_store_purchases    INT,
    num_web_visits_month   INT,
    accepted_cmp3          TINYINT,
    accepted_cmp4          TINYINT,
    accepted_cmp5          TINYINT,
    accepted_cmp1          TINYINT,
    accepted_cmp2          TINYINT,
    complain               TINYINT,
    z_cost_contact         INT,
    z_revenue              INT,
    response               TINYINT,
    education              VARCHAR(30),
    living_status          VARCHAR(20),
    age                    INT,
    age_group              VARCHAR(10),
    income_group           VARCHAR(20),
    children               INT,
    total_spend            INT,
    total_purchases        INT,
    campaigns_accepted     INT
);

-- ---------------------------------------------------------------------
-- 2. Load the CSV files  (CHANGE THE PATH)
-- ---------------------------------------------------------------------
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 26.10/Uploads/transactions_clean.csv'
INTO TABLE transactions
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(invoice, stock_code, quantity, invoice_date, price, customer_id, country, revenue);

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 26.10/Uploads/customer_summary.csv'
INTO TABLE customers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(customer_id, first_order, last_order, orders, items, revenue, country, avg_order_value,
 tenure_days, @is_repeat, recency, frequency, monetary, r_score, f_score, m_score, rfm_score, segment)
SET is_repeat = (@is_repeat = 'True');

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 26.10/Uploads/campaign_clean.csv'
INTO TABLE campaign_customers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

-- ---------------------------------------------------------------------
-- 3. Checks: every value must match the Python notebook
-- ---------------------------------------------------------------------
SELECT 'transactions rows'      AS check_name, COUNT(*)                     AS mysql_value, 776827      AS expected FROM transactions
UNION ALL SELECT 'transactions revenue',    ROUND(SUM(revenue), 0),        17081129  FROM transactions
UNION ALL SELECT 'distinct invoices',       COUNT(DISTINCT invoice),       36600     FROM transactions
UNION ALL SELECT 'distinct customers',      COUNT(DISTINCT customer_id),   5853      FROM transactions
UNION ALL SELECT 'customers rows',          COUNT(*),                      5853      FROM customers
UNION ALL SELECT 'customers revenue',       ROUND(SUM(revenue), 0),        17081129  FROM customers
UNION ALL SELECT 'campaign rows',           COUNT(*),                      2030      FROM campaign_customers
UNION ALL SELECT 'campaign responders',     SUM(response),                 312       FROM campaign_customers;

-- Customers in transactions that are missing from the customers table (must be 0)
SELECT COUNT(DISTINCT t.customer_id) AS orphan_customers
FROM transactions t
LEFT JOIN customers c ON c.customer_id = t.customer_id
WHERE c.customer_id IS NULL;
