# Customer & Marketing Analytics

End-to-end analysis of **customer behavior** (retention, lifetime value, RFM segments) and **marketing campaign performance** (response rate, ROI, who responds), using Python, MySQL and an interactive dashboard.

![Customer overview](dashboards/dashboard_customer_overview.png)

---

## Business questions

1. Which customers bring most of the revenue, and who is about to be lost?
2. How many customers come back, and how much is a customer worth in the first year?
3. Are the marketing campaigns profitable, and who responds to them?

## Datasets

The two datasets are independent (they do not share customers), so each part answers its own questions.

| Part | Dataset | Content |
|---|---|---|
| A. Customer behavior | [Online Retail II](https://archive.ics.uci.edu/dataset/502/online+retail+ii) (UCI) | UK online retailer transactions, Dec 2009 to Dec 2011 (1,067,371 rows) |
| B. Marketing campaigns | Customer Personality Analysis (`marketing_campaign.csv`, Kaggle) | 2,240 customers, 5 past campaigns plus a last campaign |

Raw files are not stored in this repo. Download them from the links above and put them in `data/raw/`.

## Tools

Python (pandas, NumPy, matplotlib, SciPy) · MySQL 8 (CTEs, window functions, views) · dashboard built with HTML and JavaScript

## Project structure

```
customer-marketing-analytics/
├── notebooks/
│   └── customer_marketing_analysis.ipynb   # cleaning, EDA, cohorts, CLV, RFM, campaigns, tests
├── sql/
│   ├── 01_create_schema_and_load.sql       # tables, CSV load, row checks
│   ├── 02_create_views.sql                 # 6 views used by the dashboard
│   ├── 03_customer_analysis.sql            # KPIs, Pareto, cohorts, CLV, RFM
│   └── 04_campaign_analysis.sql            # campaign ROI, response, targeting scenarios
├── data/
│   └── processed/                          # cleaned outputs of the notebook
├── dashboards/
│   ├── dashboard_customer_overview.png     # page 1
│   ├── dashboard_retention_clv.png         # page 2
│   └── dashboard_campaign_performance.png  # page 3
├── .gitignore
└── README.md
```

## Method

**Part A: Online Retail II**
1. Removed exact duplicates, cancelled invoices, quantities and prices of zero or less, non-product codes (postage, fees, adjustments) and rows without a Customer ID. Every rule is logged with the number of rows it removes: 1,067,371 rows became **776,827** (72.8% kept).
2. Measured the return rate **before** removing cancellations: **7.34%** of sales value.
3. Built cohorts by first-purchase month and measured retention at 1 to 12 months, using only cohorts with at least 12 months of history.
4. Calculated historical customer lifetime value as cumulative revenue per customer.
5. Scored Recency, Frequency and Monetary from 1 to 5 (quintiles) and assigned 8 segments with custom rules.

**Part B: Campaigns**
1. Removed 182 duplicate rows (ignoring ID), missing and extreme income values, and impossible birth years. Grouped marital status and education, and created age, income and children groups.
2. Calculated response rate, cost, revenue and ROI for every campaign.
3. Compared response by customer group and tested differences with Chi-square and Cramér's V.

**Validation:** the Python results were re-computed in MySQL and match exactly (row counts, revenue, retention, CLV, segments).

## Dashboard

Every value in the dashboard comes from the notebook outputs and the MySQL views, and matches both.

### 1. Customer overview
![Customer overview](dashboards/dashboard_customer_overview.png)

### 2. Retention and lifetime value
![Retention and CLV](dashboards/dashboard_retention_clv.png)

### 3. Campaign performance
![Campaign performance](dashboards/dashboard_campaign_performance.png)

## Key results

| Metric | Value |
|---|---|
| Revenue (identified customers) | 17.08M |
| Customers / orders | 5,853 / 36,600 |
| Average order value | 466.70 |
| Customers who bought more than once | 72.3% |
| Revenue from the top 20% of customers | 77.2% |
| Customers back after 1 / 3 / 6 / 12 months | 20.2% / 22.2% / 18.2% / 18.3% |
| Revenue per customer after 0 / 6 / 12 months | 468 / 1,108 / 1,755 |
| Last campaign response rate / break-even rate | 15.4% / 27.3% |

## Business insights

1. **Revenue sits with a small group.** The top 20% of customers bring 77.2% of revenue. Champions are 25% of customers (1,463) and bring **68.9%** of revenue.
2. **Repeat customers are the business.** 72.3% of customers bought more than once and they generate 96.7% of revenue (average 3,903 per repeat customer against 344 per one-time customer).
3. **The first year is worth almost 4 times the first month.** The average customer brings 468 in the first month and 1,755 after 12 months.
4. **Retention is steady, not falling every month.** Between 18% and 22% of a cohort buys in any month up to month 12. The numbers move with the season, because November is the peak.
5. **November drives the year.** The two Novembers (2010 and 2011) brought 2.29M, 13.4% of all revenue.
6. **A win-back group is waiting.** 359 "Can’t Lose Them" customers (6.1% of customers) brought 1.04M, and their last order was about 343 days ago on average.
7. **Revenue depends on a few big accounts.** The UK brings 83.7% of revenue. EIRE brings 3.5% from only 3 customers, and the largest single customer brings 581K. Most buyers behave like wholesalers, so the median customer (856) is far below the mean (2,918).
8. **No campaign is profitable at the dataset's costs.** The best one (last campaign, 15.4% response) has an ROI of -43.7%. The break-even response rate is 27.3%.
9. **Response is about household and income, not age.** Customers without children respond at 27.7% and the top income quarter at 27.2%, while customers with 3 children respond at 4.4%. Age is not significant (p = 0.10).

## Recommendations

- **Protect Champions** with early access and loyalty offers, since they carry two thirds of revenue.
- **Run a win-back campaign** for the 359 "Can’t Lose Them" customers, starting with the biggest accounts.
- **Plan stock and staff for November**, and test an earlier push in September and October.
- **Target campaigns instead of mailing everyone.** Scenario results (same data, so test first):

| Target group | Customers | Response | ROI |
|---|---|---|---|
| All customers | 2,030 | 15.4% | -43.6% |
| No children | 571 | 27.7% | +1.5% |
| No children + top income | 353 | 34.6% | +26.7% |
| No children + single | 233 | 40.3% | +47.9% |

## Limitations

- Revenue covers **identified customers only**. 226,857 rows without a Customer ID were removed, so it is not the total revenue of the company.
- Lifetime value is **revenue, not profit**, and it is historical, not a forecast. There is no cost data.
- **December 2011 is incomplete**: the data ends on 9 December 2011, so the last point of the monthly charts and the last cohorts are partial.
- Retention is the share of a cohort active in a month, not cumulative, and it is affected by seasonality. The Dec 2009 cohort includes customers who were already active before the data starts.
- **The ROI uses an assumption.** `Z_CostContact` is read as the cost of one contact and `Z_Revenue` as the revenue of one accepted offer, with every customer contacted in every campaign. The dataset does not document these columns.
- The targeting groups were **selected from the same data they are measured on**, so the estimated ROI is optimistic. Test them on a new campaign.
- Income, children and marital status are related to each other, so the data cannot say which one drives the response.
- The two datasets are separate and cannot be joined.

## How to run

1. Download the two datasets into `data/raw/`.
2. Run `notebooks/customer_marketing_analysis.ipynb` (Google Colab or Jupyter). It writes the cleaned files.
3. In MySQL 8, copy the cleaned CSV files into the folder returned by `SHOW VARIABLES LIKE 'secure_file_priv';`, set that path in `sql/01_create_schema_and_load.sql`, then run the SQL files in order (01 to 04).
4. The dashboard screenshots are in `dashboards/`.
