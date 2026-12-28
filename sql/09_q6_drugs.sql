-- Q6: which drugs cost the plan most in 2025, and how much is brand vs generic?
-- Step 1: top 10 drugs by plan spend
SELECT r.description,
       COUNT(DISTINCT r.patient) AS members,
       ROUND(SUM(r.plan_paid_month)) AS pharmacy_paid,
       ROUND(100.0 * SUM(r.plan_paid_month) / SUM(SUM(r.plan_paid_month)) OVER (), 1) AS pct_of_pharmacy
FROM rx_monthly AS r
JOIN member_months AS m
  ON m.patient = r.patient AND m.month = r.month AND m.payer = r.payer
WHERE EXTRACT(YEAR FROM r.month) = 2025
GROUP BY r.description
ORDER BY pharmacy_paid DESC
LIMIT 10;                                  -- % is out of all drugs: LIMIT runs after the window

-- Step 2: brand vs generic (brand drugs carry a [Brand] tag in the name)
SELECT CASE WHEN r.description LIKE '%[%' THEN 'Brand' ELSE 'Generic' END AS drug_type,
       COUNT(DISTINCT r.rx_id) AS prescriptions,
       COUNT(DISTINCT r.patient) AS members,
       ROUND(SUM(r.plan_paid_month)) AS pharmacy_paid,
       ROUND(100.0 * SUM(r.plan_paid_month) / SUM(SUM(r.plan_paid_month)) OVER (), 1) AS pct_of_pharmacy
FROM rx_monthly AS r
JOIN member_months AS m
  ON m.patient = r.patient AND m.month = r.month AND m.payer = r.payer
WHERE EXTRACT(YEAR FROM r.month) = 2025
GROUP BY drug_type
ORDER BY pharmacy_paid DESC;

/* Q6 Finding (2025): insulin is the single most costly drug (10.6% of pharmacy spend).
   By group, heart drugs lead (clopidogrel, nitroglycerin, simvastatin, metoprolol: 21.3%),
   then diabetes drugs (insulin + liraglutide: 14.1%) and contraceptives (13.5%).
   Brand drugs are 34% of prescriptions but 46% of pharmacy spend.
   So: generic substitution and diabetes drug management offer the clearest pharmacy savings;
   this links to Q4, where diabetes is the second most costly condition.
   Limitations: brand is identified by a [Brand] tag in the drug name, which misses some
   (liraglutide is sold as brand Victoza), so the brand share is likely understated. */