-- Q2: which visit types drive spend? (for 2025)
SELECT e.encounterclass,
COUNT(*) AS visits,
SUM(e.payer_coverage) AS medical_paid,
ROUND(100.0 * SUM(e.payer_coverage) / SUM(SUM(e.payer_coverage)) OVER (), 1) AS pct_of_spend,
ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_visits,
ROUND(SUM(e.payer_coverage) / COUNT(*), 2) AS paid_per_visit
FROM encounters AS e
JOIN member_months AS m
  ON m.patient = e.patient
 AND m.month = DATE_TRUNC('month', e.start)
 AND m.payer = e.payer
WHERE EXTRACT(YEAR FROM e.start)=2025
GROUP BY e.encounterclass
ORDER BY medical_paid DESC;

-- Drill-down: what drives ambulatory cost?   
SELECT e.encounterclass,
e.description,
COUNT(*) AS visits,
SUM(e.payer_coverage) AS medical_paid,
ROUND(100.0 * SUM(e.payer_coverage) / SUM(SUM(e.payer_coverage)) OVER (), 1) AS pct_of_spend,
ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_visits,
ROUND(SUM(e.payer_coverage) / COUNT(*), 2) AS paid_per_visit
FROM encounters AS e
JOIN member_months AS m
  ON m.patient = e.patient
 AND m.month = DATE_TRUNC('month', e.start)
 AND m.payer = e.payer
WHERE EXTRACT(YEAR FROM e.start)=2025 AND e.encounterclass = 'ambulatory'
GROUP BY e.encounterclass, e.description
ORDER BY medical_paid DESC
LIMIT 10;

/* Q2 Finding (2025): ambulatory visits are 58.4% of visits but 78.4% of medical spend.
   Inside ambulatory, prenatal visits are 68% of spend (46.9% routine + 21.0% initial),
   so maternity care is about 53% of all 2025 medical spend (~$9.3M of $17.5M).
   Inpatient stays are rare (84) but cost about $14,400 each.
   ER visits cost about 4x urgent care ($2,197 vs $518), which Q5 explores.
   Limitation: Synthea prices prenatal visits at about $9,000 each, far above real-world
   visit costs, so the maternity share is likely overstated. */