-- Monthly cohort retention.
-- A user's cohort is the month of their first session, so every active user is in
-- exactly one cohort and is counted in month 0. Retention for month N is the share
-- of that cohort with at least one session N months later.
WITH first_sessions AS (
	SELECT
		user_id,
		DATE_TRUNC('month', MIN(login_time))::DATE AS cohort_month
	FROM sessions
	GROUP BY user_id
),
user_activity AS (
	SELECT DISTINCT
		f.user_id,
		f.cohort_month,
		(EXTRACT(YEAR FROM s.login_time) - EXTRACT(YEAR FROM f.cohort_month)) * 12 +
		(EXTRACT(MONTH FROM s.login_time) - EXTRACT(MONTH FROM f.cohort_month)) AS month_number
	FROM first_sessions AS f
	JOIN sessions AS s
	ON s.user_id = f.user_id
),
cohort_sizes AS (
	SELECT
		cohort_month,
		COUNT(*) AS total_cohort_size
	FROM first_sessions
	GROUP BY cohort_month
),
active_users_by_period AS (
	SELECT
		cohort_month,
		month_number,
		COUNT(DISTINCT user_id) AS active_users
	FROM user_activity
	GROUP BY cohort_month, month_number
)

SELECT
	a.cohort_month,
	c.total_cohort_size,
	a.month_number,
	a.active_users,
	ROUND(a.active_users::NUMERIC / c.total_cohort_size * 100, 2) AS retention_rate
FROM active_users_by_period AS a
JOIN cohort_sizes AS c
ON a.cohort_month = c.cohort_month
ORDER BY a.cohort_month, a.month_number;
