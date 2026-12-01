# Digital Banking Product Analytics

Product analytics for a simulated Nigerian digital bank: how many sign-ups finish onboarding, how active users are, how transactions perform, and how well each monthly cohort is retained. Built with PostgreSQL, SQL and Python (pandas, seaborn).

> **The data is synthetic.** [`scripts/generate_data.py`](scripts/generate_data.py) creates 5,000 users with their events, sessions and transactions using fixed probabilities (for example, 75% of users who verify their email go on to submit a BVN). Many results below therefore measure the generator's settings, not real behaviour. The point of the project is the data model, the SQL and the checks around them. Where a result simply reflects a setting, this README says so.

## Questions

1. What share of sign-ups create an account, and where do the rest drop off?
2. How many users are active each day, week and month?
3. How do volume, success rate and fee revenue break down by transaction type?
4. How well is each monthly cohort retained?
5. Are there outlier transaction amounts, and is slow onboarding linked to lower activity later?

## Data

Five tables covering January to June 2026, loaded into PostgreSQL ([schema](sql/create_tables.sql)). All times are Lagos local time.

| Table | Rows | Contents |
|---|---:|---|
| `users` | 5,000 | sign-up date, country (all Nigeria, since onboarding uses BVN), device, OS, referral source |
| `events` | 61,012 | onboarding steps, app opens, transaction events |
| `accounts` | 2,349 | one per user who finished onboarding: account type, KYC tier, status |
| `sessions` | 21,919 | login and logout times |
| `transactions` | 6,635 | type, amount, status, fee |

## Results

### 1. Onboarding funnel

[`sql/onboarding_funnel.sql`](sql/onboarding_funnel.sql)

2,349 of 5,000 sign-ups (46.98%) created an account.

| Stage | Users | Drop-off from previous stage | Share of first stage |
|---|---:|---:|---:|
| Sign Up Started | 5,000 | | 100.00% |
| Email Verified | 4,515 | 9.70% | 90.30% |
| BVN Submitted | 3,382 | 25.09% | 67.64% |
| BVN Verified | 3,096 | 8.46% | 61.92% |
| KYC Completed | 2,481 | 19.86% | 49.62% |
| Account Created | 2,349 | 5.32% | 46.98% |

The drop-off and share columns come from window functions over the stage counts:

```sql
SELECT
	event_name AS stage,
	users,
	ROUND((1 - users::NUMERIC / LAG(users) OVER (ORDER BY stage_order)) * 100, 2) AS dropoff_pct,
	ROUND(users::NUMERIC / FIRST_VALUE(users) OVER (ORDER BY stage_order) * 100, 2) AS pct_of_first_stage
FROM stage_counts
ORDER BY stage_order;
```

- The largest losses are at BVN submission (25.09%) and KYC (19.86%). The generator lets 75% and 80% of users through these steps, so the query recovers those settings within random variation. The same holds for email verification (90%), BVN verification (92%) and account creation (95%).
- The funnel starts at Sign Up Started. App Opened is logged on every session, not only during onboarding, so it isn't a funnel stage.

### 2. Engagement

[`sql/user_engagement.sql`](sql/user_engagement.sql)

On average there are 121.8 daily and 659.8 weekly active users. The weekly average counts only the 25 full Monday-to-Sunday weeks, since the data starts on a Thursday and ends on a Monday.

| Month | MAU | Average DAU | DAU / MAU |
|---|---:|---:|---:|
| January | 368 | 32.3 | 8.78% |
| February | 642 | 78.8 | 12.28% |
| March | 907 | 111.8 | 12.33% |
| April | 1,118 | 144.7 | 12.95% |
| May | 1,309 | 172.4 | 13.17% |
| June | 1,396 | 191.6 | 13.72% |

- Monthly active users rise from 368 in January to 1,396 in June. This is not acquisition growth: sign-ups are steady at 747 to 872 a month. The simulation starts on 1 January with no existing users, so the active base builds up as each month's sign-ups are added.
- January's DAU/MAU is low because its users join throughout the month, so few are active on any given day. From February it stays between 12% and 14%, which follows from the generator spacing each user's sessions 1 to 10 days apart.

### 3. Transactions

[`sql/transactions_analysis.sql`](sql/transactions_analysis.sql)

Volume, average size and fees count successful transactions only. Success rate counts every attempt.

| Type | Attempts | Success rate | Successful volume (₦) | Average (₦) | Fee revenue (₦) | Share of fees |
|---|---:|---:|---:|---:|---:|---:|
| Transfer | 1,146 | 94.59% | 26,670,440.49 | 24,603.73 | 400,056.58 | 90.40% |
| Deposit | 1,142 | 100.00% | 2,948,041.42 | 2,581.47 | 0.00 | 0.00% |
| Bill Payment | 1,088 | 100.00% | 2,831,839.08 | 2,602.79 | 42,477.66 | 9.60% |
| Airtime | 1,081 | 100.00% | 2,763,294.64 | 2,556.24 | 0.00 | 0.00% |
| Savings | 1,076 | 100.00% | 2,749,072.75 | 2,554.90 | 0.00 | 0.00% |
| Card Payment | 1,102 | 95.28% | 2,632,159.17 | 2,506.82 | 0.00 | 0.00% |

Total fee revenue is ₦442,534.24.

- Transfers are 17% of successful transactions but 66% of successful volume and 90.40% of fee revenue. In the generator, transfer amounts range from ₦500 to ₦50,000 while other types range from ₦100 to ₦5,000, and only transfers and bill payments carry a fee (1.5%).
- Only transfers and card payments can fail, each with a 5% chance in the generator. The measured 5.41% and 4.72% differ only by random variation.

### 4. Cohort retention

[`sql/cohort_retention.sql`](sql/cohort_retention.sql)

A user's cohort is the month of their first session. Retention for month N is the share of the cohort with at least one session N months later. Cohort sizes are 368, 345, 402, 400, 421 and 370 users from January to June.

![Monthly cohort retention heatmap](images/cohort_heatmap.png)

- 79% to 81% of each cohort is active in the month after their first session, and about half are still active in month 3.
- The cohorts behave almost identically. That is expected: every user is generated the same way whatever month they join, so differences of a few points are random variation.
- Retention falls each month because the generator gives each user a set number of sessions (1 to 40) spaced 1 to 10 days apart, after which they stop logging in.

### 5. Outliers and onboarding time

[`notebooks/product_analytics.ipynb`](notebooks/product_analytics.ipynb)

- The IQR rule (amounts above Q3 + 1.5 × IQR) flags 948 of 6,635 transactions (14.29%), all of them transfers. Applied within each type, it flags none. Transfers just come from a higher range, and each type's amounts are uniform, so there are no unusual values.
- The correlation between onboarding time (Sign Up Started to Account Created) and later transaction count is r = 0.009 across 2,349 users: no relationship. The generator does not link the two.

## With real data

The same queries would answer real questions. These are the first things worth checking:

- **BVN step:** is the drop-off caused by users not trusting a new app with their BVN, or by verification failures? Compare drop-off by referral source and device, and time spent on the BVN screen.
- **KYC:** does completion differ by device? Low-end Android cameras could make selfie and document capture fail more often.
- **Failed transfers:** do users whose early transfers fail become inactive sooner? This needs failures joined to the cohort query.
- **Revenue concentration:** with about 90% of fees coming from transfers, revenue depends heavily on transfer pricing.

## How to run

Needs Python 3 and PostgreSQL (tested with Python 3.14 and PostgreSQL 18).

1. Create an empty database called `digital_banking_analytics`, in pgAdmin or with `createdb digital_banking_analytics`.
2. Install the Python packages:

   ```bash
   python -m venv venv
   venv\Scripts\Activate.ps1      # Windows PowerShell
   source venv/bin/activate       # macOS / Linux
   pip install -r requirements.txt
   ```

3. Copy `.env.example` to `.env` and fill in your database details.
4. From the project folder, generate the data and load it:

   ```bash
   python scripts/generate_data.py
   python scripts/db_setup.py
   ```

   `db_setup.py` drops and recreates the five tables each run, so it can be rerun after regenerating the data. The generator uses a fixed random seed, so it reproduces the numbers above.
5. Run the queries in `sql/` with pgAdmin or `psql`, and open the notebook in Jupyter.

## Project structure

```
├── data/                       CSVs written by generate_data.py (not committed)
├── images/                     cohort heatmap saved by the notebook
├── notebooks/
│   └── product_analytics.ipynb
├── scripts/
│   ├── generate_data.py        creates the synthetic CSVs
│   └── db_setup.py             creates the tables and loads the CSVs
├── sql/
│   ├── create_tables.sql
│   ├── onboarding_funnel.sql
│   ├── user_engagement.sql
│   ├── transactions_analysis.sql
│   └── cohort_retention.sql
├── .env.example
└── requirements.txt
```

## Limitations

- The data is synthetic, so the results show that the SQL measures the generator's settings correctly, not how real users behave.
- The simulation starts with no users on 1 January, so early months, January especially, aren't comparable with later ones.
