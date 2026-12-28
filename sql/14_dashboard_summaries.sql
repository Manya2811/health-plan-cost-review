-- Dashboard: small 2025 summary tables for Power BI (Q3, Q4, Q7)

-- Q3: share of members and share of spend for the top 1%, 5% and 10%
DROP TABLE IF EXISTS dash_q3_concentration;
CREATE TABLE dash_q3_concentration AS
SELECT g.sort_order, g.member_group,
       g.top_pct / 100.0 AS share_of_members,
       SUM(mc.total_paid) / (SELECT SUM(total_paid) FROM dash_member_cost_2025) AS share_of_spend
FROM (VALUES (1, 'Top 1%', 1), (2, 'Top 5%', 5), (3, 'Top 10%', 10)) AS g(sort_order, member_group, top_pct)
JOIN dash_member_cost_2025 AS mc ON mc.cost_percentile <= g.top_pct
GROUP BY g.sort_order, g.member_group, g.top_pct;

-- Q4: members, prevalence and PMPM by chronic condition group
DROP TABLE IF EXISTS dash_q4_conditions;
CREATE TABLE dash_q4_conditions AS
WITH mm AS (
    -- each member's insured months in 2025
    SELECT patient, COUNT(*) AS member_months
    FROM member_months
    WHERE EXTRACT(YEAR FROM month) = 2025
    GROUP BY patient
),
groups AS (
    -- condition groups, stacked with a 'No chronic condition' group
    SELECT patient, condition_group FROM member_conditions_2025
    UNION ALL
    SELECT patient, 'No chronic condition' FROM member_cost_2025
    WHERE patient NOT IN (SELECT patient FROM member_conditions_2025)
),
pmpm AS (
    SELECT g.condition_group,
           COUNT(*) AS members,
           SUM(mc.total_paid) / SUM(mm.member_months) AS pmpm
    FROM groups AS g
    JOIN member_cost_2025 AS mc ON mc.patient = g.patient
    JOIN mm ON mm.patient = g.patient
    GROUP BY g.condition_group
)
SELECT condition_group, members,
       members * 1.0 / (SELECT COUNT(*) FROM member_cost_2025) AS share_of_members,
       pmpm,
       pmpm / (SELECT pmpm FROM pmpm WHERE condition_group = 'No chronic condition') AS times_healthy
FROM pmpm;

-- Q7: 2025 ER use for members with and without a 2024 wellness visit
DROP TABLE IF EXISTS dash_q7_wellness;
CREATE TABLE dash_q7_wellness AS
WITH m24 AS (
    SELECT DISTINCT patient FROM member_months WHERE EXTRACT(YEAR FROM month) = 2024
),
cohort AS (
    SELECT m.patient, COUNT(*) AS member_months
    FROM member_months AS m
    JOIN m24 ON m24.patient = m.patient
    WHERE EXTRACT(YEAR FROM m.month) = 2025
    GROUP BY m.patient
),
well AS (
    SELECT DISTINCT patient FROM dash_visits WHERE visit_type = 'wellness' AND year = 2024
),
er AS (
    SELECT patient, COUNT(*) AS er_visits FROM dash_visits
    WHERE visit_type = 'emergency' AND year = 2025
    GROUP BY patient
)
SELECT CASE WHEN w.patient IS NOT NULL THEN 'Wellness visit in 2024'
            ELSE 'No wellness visit in 2024' END AS group_name,
       COUNT(*) AS members,
       COUNT(er.patient) * 1.0 / COUNT(*) AS share_with_er,
       1000.0 * COALESCE(SUM(er.er_visits), 0) / SUM(c.member_months) AS er_visits_per_1000_mm
FROM cohort AS c
LEFT JOIN well AS w ON w.patient = c.patient
LEFT JOIN er ON er.patient = c.patient
GROUP BY 1;

-- Check: these must match the Q3, Q4 and Q7 findings
SELECT member_group, ROUND(100 * share_of_spend, 1) AS pct_spend FROM dash_q3_concentration ORDER BY sort_order;
SELECT condition_group, members, ROUND(pmpm, 2) AS pmpm, ROUND(times_healthy, 1) AS x FROM dash_q4_conditions ORDER BY pmpm DESC;
SELECT group_name, members, ROUND(100 * share_with_er, 1) AS pct_er, ROUND(er_visits_per_1000_mm, 1) AS er_1000 FROM dash_q7_wellness;
