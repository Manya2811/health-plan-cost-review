-- Q1: PMPM 
WITH mm AS (
    SELECT EXTRACT(YEAR FROM month) AS yr, COUNT(*) AS member_months
    FROM member_months
    GROUP BY yr
),
med AS (
SELECT EXTRACT(YEAR FROM e.start) AS yr,
COUNT(*) AS visits,
SUM(e.payer_coverage) AS medical_paid
FROM encounters AS e
JOIN member_months AS m
  ON m.patient = e.patient
 AND m.month = DATE_TRUNC('month', e.start)
 AND m.payer = e.payer
GROUP BY yr
),
rx AS (
SELECT EXTRACT(YEAR FROM r.month) AS yr,
       SUM(r.plan_paid_month) AS pharmacy_paid
FROM rx_monthly AS r
JOIN member_months AS m
  ON m.patient = r.patient
 AND m.month = r.month
 AND m.payer = r.payer
GROUP BY yr
)
SELECT mm.yr,
       mm.member_months,
       med.visits,
       ROUND(med.medical_paid / mm.member_months, 2) AS medical_pmpm,
       ROUND(med.medical_paid / med.visits, 2) AS paid_per_visit,
	   ROUND(rx.pharmacy_paid / mm.member_months, 2) AS pharmacy_pmpm,
	   ROUND((med.medical_paid + rx.pharmacy_paid) / mm.member_months, 2) AS total_pmpm
FROM mm
JOIN med ON med.yr = mm.yr
JOIN rx ON rx.yr = mm.yr
ORDER BY mm.yr;

-- Why did visits jump in 2021?
SELECT EXTRACT(YEAR FROM e.start) AS yr,
       COUNT(*) AS vaccine_visits,
       ROUND(AVG(e.payer_coverage), 2) AS avg_paid
FROM encounters AS e
JOIN member_months AS m
  ON m.patient = e.patient
 AND m.month = DATE_TRUNC('month', e.start)
 AND m.payer = e.payer
WHERE e.description ILIKE '%vaccine%'
GROUP BY yr
ORDER BY yr;

/* Q1 Finding: total PMPM moved between $747 and $834 with no upward trend; 2024 was the highest year.
   2024 medical rise was driven by price, not visits: paid per visit +7%, visits per member +2%.
   Pharmacy is $44-63 PMPM, about 5.5% to 7.6% of total.

   2021 check: visits rose 34% vs 2020, but 2,767 of them were vaccine visits (~$72 each).
   Without vaccines, paid per visit rose about 9%, not fell.

   Limitations:
   - Pharmacy share is much lower than in real US employer plans; Synthea's drug data is thin.
   - A prescription's cost is spread evenly over the months it was taken.
   - Alteplase (a one-time hospital injection) is recorded in Synthea as monthly refills for
     years; it is counted as one dose, otherwise it would be 70-80% of pharmacy spend. */