-- MAU
SELECT
	DATE_TRUNC('month', login_time)::DATE AS active_month,
	COUNT(DISTINCT user_id) AS monthly_active_users
FROM sessions
GROUP BY active_month
ORDER BY active_month;


-- Average WAU, counting only full Monday-to-Sunday weeks inside the data
WITH bounds AS (
	SELECT
		MIN(login_time)::DATE AS first_day,
		MAX(login_time)::DATE AS last_day
	FROM sessions
),
weekly_active AS (
	SELECT
		DATE_TRUNC('week', login_time)::DATE AS active_week,
		COUNT(DISTINCT user_id) AS weekly_users
	FROM sessions
	GROUP BY active_week
)
SELECT
	ROUND(AVG(weekly_users), 1) AS avg_weekly_users
FROM weekly_active, bounds
WHERE active_week >= first_day
	AND active_week + 6 <= last_day;


-- Average DAU
WITH daily_active AS (
	SELECT
		login_time::DATE AS active_day,
		COUNT(DISTINCT user_id) AS daily_users
	FROM sessions
	GROUP BY active_day
)
SELECT
	ROUND(AVG(daily_users), 1) AS avg_daily_users
FROM daily_active;


-- Stickiness per month: average DAU in the month as a share of that month's MAU
WITH daily_active AS (
	SELECT
		login_time::DATE AS active_day,
		COUNT(DISTINCT user_id) AS daily_users
	FROM sessions
	GROUP BY active_day
),
monthly_active AS (
	SELECT
		DATE_TRUNC('month', login_time)::DATE AS active_month,
		COUNT(DISTINCT user_id) AS monthly_users
	FROM sessions
	GROUP BY active_month
)
SELECT
	m.active_month,
	ROUND(AVG(d.daily_users), 1) AS avg_dau,
	m.monthly_users AS mau,
	ROUND(AVG(d.daily_users) / m.monthly_users * 100, 2) AS stickiness_pct
FROM monthly_active AS m
JOIN daily_active AS d
ON DATE_TRUNC('month', d.active_day)::DATE = m.active_month
GROUP BY m.active_month, m.monthly_users
ORDER BY m.active_month;
