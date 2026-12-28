-- Q4: how common are chronic conditions in 2025, and how much more do those members cost?

-- Step 1: label each 2025 member's chronic conditions (one row per member per group)
DROP TABLE IF EXISTS member_conditions_2025;
CREATE TABLE member_conditions_2025 AS
SELECT DISTINCT c.patient,
       CASE
           -- 'diabetes mellitus', not 'diabetes', so prediabetes is not counted
           WHEN c.description ILIKE '%diabetes mellitus%' THEN 'Diabetes'
           WHEN c.description ILIKE '%hypertension%'      THEN 'Hypertension'
           WHEN c.description ILIKE '%asthma%'
             OR c.description ILIKE '%emphysema%'
             OR c.description ILIKE '%chronic obstructive%' THEN 'Asthma/COPD'
           WHEN c.description ILIKE '%chronic kidney disease%'
             OR c.description ILIKE '%end-stage renal%'   THEN 'Kidney disease'
           WHEN c.description ILIKE '%major depress%'     THEN 'Depression'
       END AS condition_group                             -- anything else becomes NULL
FROM conditions AS c
JOIN member_cost_2025 AS mc ON mc.patient = c.patient     -- keep 2025 members only
WHERE c.start <= '2025-12-31'                             -- condition active at some point in 2025
  AND (c.stop IS NULL OR c.stop >= '2025-01-01');

-- Step 2: remove non-chronic rows (DISTINCT leaves one NULL row per member)
DELETE FROM member_conditions_2025 WHERE condition_group IS NULL;

-- Check: why exactly 2,022 NULL rows? Every member has at least one other active diagnosis
SELECT COUNT(DISTINCT c.patient) AS members_with_other_diagnosis   -- result: 2,022
FROM conditions AS c
JOIN member_cost_2025 AS mc ON mc.patient = c.patient
WHERE c.start <= '2025-12-31'
  AND (c.stop IS NULL OR c.stop >= '2025-01-01')
  AND NOT (c.description ILIKE '%diabetes mellitus%'
        OR c.description ILIKE '%hypertension%'
        OR c.description ILIKE '%asthma%'
        OR c.description ILIKE '%emphysema%'
        OR c.description ILIKE '%chronic obstructive%'
        OR c.description ILIKE '%chronic kidney disease%'
        OR c.description ILIKE '%end-stage renal%'
        OR c.description ILIKE '%major depress%');

-- Check: most common active diagnoses (shows the table also holds social findings)
SELECT c.description, COUNT(DISTINCT c.patient) AS members
FROM conditions AS c
JOIN member_cost_2025 AS mc ON mc.patient = c.patient
WHERE c.start <= '2025-12-31'
  AND (c.stop IS NULL OR c.stop >= '2025-01-01')
GROUP BY c.description
ORDER BY members DESC
LIMIT 10;

-- Check: did any member ever have depression? (result: no rows)
SELECT c.description, c.start, c.stop
FROM conditions AS c
JOIN member_cost_2025 AS mc ON mc.patient = c.patient
WHERE c.description ILIKE '%depress%';

-- Step 3: how many different members have at least one chronic condition (result: 543)
SELECT COUNT(DISTINCT patient) AS chronic_members
FROM member_conditions_2025;

-- Step 4: prevalence, share of ALL members with each condition
SELECT condition_group,
       COUNT(*) AS members,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM member_cost_2025), 1) AS pct_of_members
FROM member_conditions_2025
GROUP BY condition_group
ORDER BY members DESC;

-- Step 5: PMPM by condition group vs members with no chronic condition
WITH mm AS (
    -- each member's number of insured months in 2025
    SELECT patient, COUNT(*) AS member_months
    FROM member_months
    WHERE EXTRACT(YEAR FROM month) = 2025
    GROUP BY patient
),
groups AS (
    -- condition groups, stacked with a 'No chronic condition' group
    SELECT patient, condition_group
    FROM member_conditions_2025
    UNION ALL
    SELECT patient, 'No chronic condition'
    FROM member_cost_2025
    WHERE patient NOT IN (SELECT patient FROM member_conditions_2025)
)
SELECT g.condition_group,
       COUNT(*) AS members,
       ROUND(SUM(mc.total_paid) / SUM(mm.member_months), 2) AS pmpm
FROM groups AS g
JOIN member_cost_2025 AS mc ON mc.patient = g.patient
JOIN mm ON mm.patient = g.patient
GROUP BY g.condition_group
ORDER BY pmpm DESC;

/* Q4 Finding (2025): 543 members (26.9% of 2,022) have at least one of 4 chronic conditions.
   Most common: hypertension (19.8%) and diabetes (10.6%).
   Most costly: kidney disease at $2,242 PMPM (3.0x members with no chronic condition, $754)
   and diabetes at $1,404 (1.9x).
   A further 41% of members have prediabetes and 51% obesity, so many are at risk of
   becoming diabetic, the second most costly group.
   So: kidney disease and diabetes are the most costly members today; with 41% prediabetic
   and 51% obese, many more could become diabetic, so weight-management and
   diabetes-prevention programmes could lower future costs.
   Limitations:
   - Depression excluded: no members had it in the data.
   - Asthma/COPD costs about the same as healthy members, lower than expected.
   - Members with several conditions appear in each group, so group costs overlap and must not be added.
   - The conditions table also holds social findings (employment, stress); only named chronic diseases were used. */