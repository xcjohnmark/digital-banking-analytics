-- Volume and average size by type (successful transactions only)
SELECT
	transaction_type,
	COUNT(*) AS total_transactions,
	SUM(amount) AS total_volume,
	ROUND(AVG(amount), 2) AS avg_transaction_amount
FROM transactions
WHERE status = 'Successful'
GROUP BY transaction_type
ORDER BY total_volume DESC;


-- Success rate by type (all attempts)
SELECT
	transaction_type, COUNT(*) AS total_transactions,
	ROUND(SUM(CASE WHEN status = 'Successful' THEN 1 ELSE 0 END)::NUMERIC /
	COUNT(*) * 100, 2) AS success_rate
FROM transactions
GROUP BY transaction_type
ORDER BY success_rate ASC;


-- Fee revenue by type and its share of the total (successful transactions only)
SELECT
	transaction_type,
	SUM(fee) AS total_revenue,
	ROUND(SUM(fee) / SUM(SUM(fee)) OVER () * 100, 2) AS revenue_share_pct
FROM transactions
WHERE status = 'Successful'
GROUP BY transaction_type
ORDER BY total_revenue DESC;


-- Total fee revenue (successful transactions only)
SELECT SUM(fee) AS total_revenue
FROM transactions
WHERE status = 'Successful';
