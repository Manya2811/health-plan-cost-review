-- Q8: how does 2025 PMPM differ by age band and gender?
WITH mm AS (
    -- each member's insured months in 2025
    SELECT patient, COUNT(*) AS member_months
    FROM member_months
    WHERE EXTRACT(YEAR FROM month) = 2025
    GROUP BY patient
),
members AS (
    -- one row per member: cost, months, gender, age at mid-year
    SELECT mc.patient, mc.total_paid, mm.member_months, pa.gender,
           EXTRACT(YEAR FROM AGE(DATE '2025-07-01', pa.birthdate)) AS age
    FROM member_cost_2025 AS mc
    JOIN mm ON mm.patient = mc.patient
    JOIN patients AS pa ON pa.id = mc.patient
)
SELECT CASE WHEN age < 30 THEN '18-29'
            WHEN age < 40 THEN '30-39'
            WHEN age < 50 THEN '40-49'
            ELSE '50-64' END AS age_band,
       gender,
       COUNT(*) AS members,
       ROUND(SUM(total_paid) / SUM(member_months), 2) AS pmpm
FROM members
GROUP BY age_band, gender
ORDER BY age_band, gender;

/* Q8 Finding (2025): women aged 18-29 cost $2086 PMPM vs $60 for men (35x), and women
   30-39 cost $1512 vs $124 for men, driven by prenatal care (Q2).
   Men's cost rises steadily with age, from $60 (18-29) to $864 (50-64); after 50,
   men cost more than women ($303 vs $864).
   So: plan cost depends on the workforce's mix of age and gender. An employer with many 
   young women should expect higher maternity costs and invest in prenatal and maternity
   programmes. One with older men should focus on heart and diabetes screening (Q4, Q6). 
   Insurers price renewals on this mix, so the employer should know theirs.
   Limitations: age is measured on 1 Jul 2025; the female/male gap is overstated by
   Synthea's high prenatal visit prices. */