-- Q7: do members with a 2024 wellness visit use the ER less in 2025?
WITH m24 AS (
    -- members insured at some point in 2024
    SELECT DISTINCT patient FROM member_months
    WHERE EXTRACT(YEAR FROM month) = 2024
),
cohort AS (
    -- members in both years, with their 2025 insured months
    SELECT m.patient, COUNT(*) AS member_months
    FROM member_months AS m
    JOIN m24 ON m24.patient = m.patient
    WHERE EXTRACT(YEAR FROM m.month) = 2025
    GROUP BY m.patient
),
well AS (
    -- members with a wellness visit in 2024
    SELECT DISTINCT e.patient
    FROM encounters AS e
    JOIN member_months AS m
      ON m.patient = e.patient AND m.month = DATE_TRUNC('month', e.start) AND m.payer = e.payer
    WHERE e.encounterclass = 'wellness' AND EXTRACT(YEAR FROM e.start) = 2024
),
er AS (
    -- each member's ER visits in 2025
    SELECT e.patient, COUNT(*) AS er_visits
    FROM encounters AS e
    JOIN member_months AS m
      ON m.patient = e.patient AND m.month = DATE_TRUNC('month', e.start) AND m.payer = e.payer
    WHERE e.encounterclass = 'emergency' AND EXTRACT(YEAR FROM e.start) = 2025
    GROUP BY e.patient
)
SELECT CASE WHEN w.patient IS NOT NULL THEN 'Wellness visit in 2024'
            ELSE 'No wellness visit in 2024' END AS group_name,
       COUNT(*) AS members,
       ROUND(100.0 * COUNT(er.patient) / COUNT(*), 1) AS pct_with_er_2025,
       ROUND(1000.0 * COALESCE(SUM(er.er_visits), 0) / SUM(c.member_months), 1) AS er_visits_per_1000_mm
FROM cohort AS c
LEFT JOIN well AS w ON w.patient = c.patient
LEFT JOIN er ON er.patient = c.patient
GROUP BY group_name;

/* Q7 Finding: of 1,972 members insured in both 2024 and 2025, 71% had a wellness visit in 2024.
   Their 2025 ER use was about the same as members without one
   (11.5% vs 12.8% had an ER visit; 11.9 vs 11.6 ER visits per 1,000 member months).
   So: in this data, check-ups show no clear link to fewer ER visits. Wellness should still be
   encouraged for early detection (Q4), but not sold to the employer as an ER cost saving.
   Limitations: this compares groups, so it shows correlation, not cause; members who get
   check-ups may differ in age or health; one year of follow-up is short. */