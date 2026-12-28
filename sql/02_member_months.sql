/* MEMBER MONTHS
   One row = one person insured on the 1st of that month.
   Included: private insurance, aged 18-64 in that month, alive in that month, 2017-2025.
   Age and alive status are checked every month, not on one fixed date, so people who
   turned 65 or died still count for the months before that (avoids survivorship bias).
   Partial months are not prorated; joins and exits roughly cancel out. */
   
DROP TABLE IF EXISTS member_months;
CREATE TABLE member_months AS
SELECT pt.patient, m.month::date AS month, pt.payer
FROM generate_series(DATE '2017-01-01', DATE '2025-12-01', INTERVAL '1 month') AS m(month)
JOIN payer_transitions AS pt
  ON pt.start_date <= m.month
 AND pt.end_date > m.month
JOIN payers AS p ON p.id = pt.payer
JOIN patients AS pa ON pa.id = pt.patient
WHERE p.ownership = 'PRIVATE'
  AND EXTRACT(YEAR FROM AGE(m.month, pa.birthdate)) BETWEEN 18 AND 64
  AND (pa.deathdate IS NULL OR pa.deathdate > m.month);

CREATE INDEX ON member_months (patient, month);

SELECT COUNT(*) AS total_rows,
       COUNT(DISTINCT (patient, month)) AS unique_person_months
FROM member_months;  

SELECT EXTRACT(YEAR FROM month) AS yr,
       COUNT(*) AS member_months,
       ROUND(COUNT(*) / 12.0) AS avg_members
FROM member_months
GROUP BY yr
ORDER BY yr;

/* Finding: 210,421 member months, no duplicates.
   Average members grew slowly from 1,930 (2017) to 1,969 (2025), so changes in
   total cost are not caused by a big change in membership. */