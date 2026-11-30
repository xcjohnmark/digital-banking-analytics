-- Activation conversion Rates
SELECT
	(SELECT COUNT(DISTINCT(user_id)) FROM users) AS total_users,
	(SELECT COUNT(DISTINCT(account_id)) FROM accounts) AS total_accounts,
	ROUND((SELECT COUNT(DISTINCT(account_id))
FROM accounts)::NUMERIC / (SELECT COUNT(DISTINCT(user_id)) FROM users) * 100, 2) AS conversion_rate_percentage;

-- Onboarding funnel: users at each stage and drop-off from the stage before
WITH stages (stage_order, event_name) AS (
	VALUES
		(1, 'App Opened'),
		(2, 'Sign Up Started'),
		(3, 'Email Verified'),
		(4, 'BVN Submitted'),
		(5, 'BVN Verified'),
		(6, 'KYC Completed'),
		(7, 'Account Created')
),
stage_counts AS (
	SELECT
		s.stage_order,
		s.event_name,
		COUNT(DISTINCT e.user_id) AS users
	FROM stages AS s
	LEFT JOIN events AS e
	ON e.event_name = s.event_name
	GROUP BY s.stage_order, s.event_name
)

SELECT
	event_name AS stage,
	users,
	LAG(users) OVER (ORDER BY stage_order) AS previous_stage_users,
	ROUND((1 - users::NUMERIC / LAG(users) OVER (ORDER BY stage_order)) * 100, 2) AS dropoff_pct,
	ROUND(users::NUMERIC / FIRST_VALUE(users) OVER (ORDER BY stage_order) * 100, 2) AS pct_of_first_stage
FROM stage_counts
ORDER BY stage_order;