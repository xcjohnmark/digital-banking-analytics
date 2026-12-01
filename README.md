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

Five tables covering January to June 2026, loaded into PostgreSQL ([schema](sql/create_tables.sql)):

| Table | Rows | Contents |
|---|---:|---|
| `users` | 5,000 | sign-up date, country (all Nigeria, since onboarding uses BVN), device, OS, referral source |
| `events` | 63,806 | onboarding steps, app opens, transaction events |
| `accounts` | 2,532 | one per user who finished onboarding: account type, KYC tier, status |
| `sessions` | 23,466 | login and logout times |
| `transactions` | 7,017 | type, amount, status, fee |

## Results

### 1. Onboarding funnel

[`sql/onboarding_funnel.sql`](sql/onboarding_funnel.sql)

2,532 of 5,000 sign-ups (50.64%) created an account.

| Stage | Users | Drop-off from previous stage | Share of first stage |
|---|---:|---:|---:|
| App Opened | 5,000 | | 100.00% |
| Sign Up Started | 5,000 | 0.00% | 100.00% |
| Email Verified | 4,461 | 10.78% | 89.22% |
| BVN Submitted | 3,321 | 25.55% | 66.42% |
| BVN Verified | 3,321 | 0.00% | 66.42% |
| KYC Completed | 2,671 | 19.57% | 53.42% |
| Account Created | 2,532 | 5.20% | 50.64% |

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

- The largest losses are at BVN submission (25.55%) and KYC (19.57%). The generator lets 75% and 80% of users through these steps, so the query recovers those settings within random variation. The same holds for email verification (90%) and account creation (95%).
- Two stages never lose anyone, because the generator always records them together: everyone who opens the app starts sign-up, and every submitted BVN is verified. In real data these would be separate drop-off points.

### 2. Engagement

[`sql/user_engagement.sql`](sql/user_engagement.sql)

Averaged over the six months there are 130.4 daily, 664.3 weekly and 1,030.2 monthly active users, so average DAU is 12.65% of average MAU.

- Monthly active users rise from 415 in January to 1,479 in June. This is not acquisition growth: sign-ups are steady at 745 to 877 a month. The simulation starts on 1 January with no existing users, so the active base builds up as each month's sign-ups are added.
- Because the user base more than triples over the period, a six-month average mixes very different months. The 12.65% is a rough figure; DAU/MAU per month would be more useful.

### 3. Transactions

[`sql/transactions_analysis.sql`](sql/transactions_analysis.sql)

Volume, average size and fees count successful transactions only. Success rate counts every attempt.

| Type | Attempts | Success rate | Successful volume (₦) | Average (₦) | Fee revenue (₦) | Share of fees |
|---|---:|---:|---:|---:|---:|---:|
| Transfer | 1,228 | 94.54% | 29,754,107.15 | 25,628.00 | 446,311.58 | 90.76% |
| Deposit | 1,230 | 100.00% | 3,151,888.33 | 2,562.51 | 0.00 | 0.00% |
| Bill payment | 1,173 | 100.00% | 3,027,646.30 | 2,581.11 | 45,414.74 | 9.24% |
| Savings | 1,126 | 100.00% | 2,915,400.22 | 2,589.17 | 0.00 | 0.00% |
| Airtime | 1,104 | 100.00% | 2,839,417.90 | 2,571.94 | 0.00 | 0.00% |
| Card payment | 1,156 | 95.07% | 2,752,327.21 | 2,504.39 | 0.00 | 0.00% |

Total fee revenue is ₦491,726.32.

- Transfers are 17% of successful transactions but 67% of successful volume and 90.76% of fee revenue. In the generator, transfer amounts range from ₦500 to ₦50,000 while other types range from ₦100 to ₦5,000, and only transfers and bill payments carry a fee (1.5%).
- Only transfers and card payments can fail, each with a 5% chance in the generator. The measured 5.46% and 4.93% differ only by random variation.

### 4. Cohort retention

[`sql/cohort_retention.sql`](sql/cohort_retention.sql)

A user's cohort is the month of their first session. Retention for month N is the share of the cohort with at least one session N months later. Cohort sizes are 415, 377, 433, 428, 434 and 409 users from January to June.

![Monthly cohort retention heatmap](images/cohort_heatmap.png)

- 79% to 82% of each cohort is active in the month after their first session, and about half are still active in month 3.
- The cohorts behave almost identically. That is expected: every user is generated the same way whatever month they join, so differences of a few points are random variation.
- Retention falls each month because the generator gives each user a set number of sessions (1 to 40) spaced 1 to 10 days apart, after which they stop logging in.

### 5. Outliers and onboarding time

[`notebooks/product_analytics.ipynb`](notebooks/product_analytics.ipynb)

- The IQR rule (amounts above Q3 + 1.5 × IQR) flags 1,030 of 7,017 transactions (14.68%), all of them transfers. Applied within each type, it flags none. Transfers just come from a higher range, and each type's amounts are uniform, so there are no unusual values.
- The correlation between onboarding time (Sign Up Started to Account Created) and later transaction count is r = −0.017 across 2,532 users: no relationship. The generator does not link the two.

## With real data

The same queries would answer real questions. These are the first things worth checking:

- **BVN step:** is the drop-off caused by users not trusting a new app with their BVN, or by verification failures? Compare drop-off by referral source and device, and time spent on the BVN screen.
- **KYC:** does completion differ by device? Low-end Android cameras could make selfie and document capture fail more often.
- **Failed transfers:** do users whose early transfers fail become inactive sooner? This needs failures joined to the cohort query.
- **Revenue concentration:** with about 91% of fees coming from transfers, revenue depends heavily on transfer pricing.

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
- Two funnel stages always show 0% drop-off (see the funnel section).
- Engagement figures are six-month averages over a user base that is still building up.
- Timestamps are stored with a time zone and read in the database's time zone (Africa/Lagos here), so month boundaries depend on that setting.
