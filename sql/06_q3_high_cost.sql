-- Q3: what share of 2025 spend comes from the top 1%, 5% and 10% of members?
DROP TABLE IF EXISTS member_cost_2025;
CREATE TABLE member_cost_2025 AS
WITH members AS (
    SELECT DISTINCT patient
    FROM member_months
    WHERE EXTRACT(YEAR FROM month) = 2025
),
med AS (
    SELECT e.patient, SUM(e.payer_coverage) AS medical_paid
    FROM encounters AS e
    JOIN member_months AS m
      ON m.patient = e.patient AND m.month = DATE_TRUNC('month', e.start) AND m.payer = e.payer
    WHERE EXTRACT(YEAR FROM e.start) = 2025
    GROUP BY e.patient
),
rx AS (
    SELECT r.patient, SUM(r.plan_paid_month) AS pharmacy_paid
    FROM rx_monthly AS r
    JOIN member_months AS m
      ON m.patient = r.patient
     AND m.month = r.month
     AND m.payer = r.payer
    WHERE EXTRACT(YEAR FROM r.month) = 2025
    GROUP BY r.patient
)
SELECT mb.patient,
       COALESCE(med.medical_paid, 0) AS medical_paid,
       COALESCE(rx.pharmacy_paid, 0) AS pharmacy_paid,
       COALESCE(med.medical_paid, 0) + COALESCE(rx.pharmacy_paid, 0) AS total_paid
FROM members AS mb
LEFT JOIN med ON med.patient = mb.patient
LEFT JOIN rx  ON rx.patient  = mb.patient;

SELECT COUNT(*) AS members,
       ROUND(SUM(total_paid)) AS total_2025
FROM member_cost_2025;

WITH ranked AS (
    SELECT patient, total_paid,
           NTILE(100) OVER (ORDER BY total_paid DESC) AS pctile
    FROM member_cost_2025
)
SELECT ROUND(100.0 * SUM(total_paid) FILTER (WHERE pctile <= 1)  / SUM(total_paid), 1) AS top_1_pct_share,
       ROUND(100.0 * SUM(total_paid) FILTER (WHERE pctile <= 5) / SUM(total_paid), 1) AS top_5_pct_share,
       ROUND(100.0 * SUM(total_paid) FILTER (WHERE pctile <= 10) / SUM(total_paid), 1) AS top_10_pct_share,
       COUNT(*) FILTER (WHERE total_paid >= 50000) AS claimants_50k_plus,
       COUNT(*) FILTER (WHERE total_paid = 0) AS zero_cost_members
FROM ranked;

/* Q3 Finding (2025): the top 1% of members (~20 people) drive 16.3% of plan spend,
   the top 5% drive 56.8%, and the top 10% drive 77.1%.
   126 members (6.2% of 2,022) cost $50k or more; 871 members (43.1%) cost $0.
   So: cost control should target the small high-cost group (care management for
   chronic and maternity cases, stop-loss cover for $50k+ claimants), not across-the-board cuts.
   Limitations: the top-10% share is above typical real-world levels, likely because of the
   high prenatal visit prices seen in Q2; the 43% zero-cost share is also higher than expected. */