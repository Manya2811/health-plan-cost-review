DROP TABLE IF EXISTS rx_monthly;
CREATE TABLE rx_monthly AS
WITH rx AS (
    -- one row per prescription, with its total plan payment and first/last month
    SELECT ROW_NUMBER() OVER () AS rx_id,
           patient, payer, description,
           -- Alteplase is a one-time hospital injection; Synthea records it as monthly refills for years
           payer_coverage * CASE WHEN description ILIKE 'Alteplase%' THEN 1 ELSE dispenses END AS plan_paid,
		   (base_cost - payer_coverage) * CASE WHEN description ILIKE 'Alteplase%' THEN 1 ELSE dispenses END AS member_paid,
           DATE_TRUNC('month', start)::date AS first_month,
           CASE WHEN description ILIKE 'Alteplase%' THEN DATE_TRUNC('month', start)::date
                ELSE DATE_TRUNC('month', GREATEST(start, COALESCE(stop, TIMESTAMP '2026-12-17')))::date
           END AS last_month           
    FROM medications
),
months AS (
    -- one row per prescription per month, like member months
    SELECT rx.rx_id, rx.patient, rx.payer, rx.description, rx.plan_paid, rx.member_paid, g.month::date AS month
    FROM rx,
         generate_series(rx.first_month, rx.last_month, INTERVAL '1 month') AS g(month)
)
-- split each prescription's total equally over its months
SELECT rx_id, patient, payer, description, month,
       plan_paid / COUNT(*) OVER (PARTITION BY rx_id) AS plan_paid_month,
	   member_paid / COUNT(*) OVER (PARTITION BY rx_id) AS member_paid_month
FROM months;

SELECT (SELECT SUM(plan_paid_month) FROM rx_monthly) AS spread_total,
       (SELECT SUM(payer_coverage * CASE WHEN description ILIKE 'Alteplase%' THEN 1 ELSE dispenses END)
 FROM medications) AS original_total;

-- Check: Alteplase rows, showing the problem the fix handles
-- (no stop date, dispensed monthly for up to 20 years)
SELECT patient, start, stop, dispenses, base_cost, payer_coverage,
       payer_coverage * dispenses AS plan_paid
FROM medications
WHERE description ILIKE 'Alteplase%'
  AND patient IN (SELECT patient FROM member_cost_2025)
ORDER BY plan_paid DESC;

-- Check: pharmacy PMPM with and without Alteplase
-- (after the fix the two columns are close; before it, Alteplase was 70-80% of pharmacy)
SELECT EXTRACT(YEAR FROM r.month) AS yr,
       ROUND(SUM(r.plan_paid_month) / mm.member_months, 2) AS pharmacy_pmpm,
       ROUND(SUM(r.plan_paid_month) FILTER (WHERE r.description NOT ILIKE 'Alteplase%') / mm.member_months, 2) AS pmpm_without_alteplase
FROM rx_monthly AS r
JOIN member_months AS m
  ON m.patient = r.patient AND m.month = r.month AND m.payer = r.payer
JOIN (SELECT EXTRACT(YEAR FROM month) AS yr, COUNT(*) AS member_months
      FROM member_months GROUP BY 1) AS mm
  ON mm.yr = EXTRACT(YEAR FROM r.month)
GROUP BY EXTRACT(YEAR FROM r.month), mm.member_months
ORDER BY yr;