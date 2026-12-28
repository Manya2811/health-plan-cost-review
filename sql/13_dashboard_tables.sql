-- Dashboard: clean tables for Power BI, built from the checked P2 logic

-- Table 1: one row per member month, with medical and pharmacy cost (plan and member share)
DROP TABLE IF EXISTS dash_member_month;
CREATE TABLE dash_member_month AS
WITH med AS (
    -- member visits added up per patient, month and payer
    SELECT e.patient, DATE_TRUNC('month', e.start)::date AS month, e.payer,
           SUM(e.payer_coverage) AS medical_paid,
           SUM(e.total_claim_cost - e.payer_coverage) AS medical_member_paid
    FROM encounters AS e
    GROUP BY 1, 2, 3
),
rx AS (
    -- prescriptions added up per patient, month and payer
    SELECT patient, month, payer,
           SUM(plan_paid_month) AS pharmacy_paid,
           SUM(member_paid_month) AS pharmacy_member_paid
    FROM rx_monthly
    GROUP BY 1, 2, 3
)
SELECT m.patient, m.month, EXTRACT(YEAR FROM m.month)::int AS year,
       p.name AS payer_name,
       COALESCE(med.medical_paid, 0) AS medical_paid,
       COALESCE(rx.pharmacy_paid, 0) AS pharmacy_paid,
       COALESCE(med.medical_member_paid, 0) AS medical_member_paid,
       COALESCE(rx.pharmacy_member_paid, 0) AS pharmacy_member_paid
FROM member_months AS m
JOIN payers AS p ON p.id = m.payer
LEFT JOIN med ON med.patient = m.patient AND med.month = m.month AND med.payer = m.payer
LEFT JOIN rx  ON rx.patient  = m.patient AND rx.month  = m.month AND rx.payer  = m.payer;

-- Table 2: one row per member, with gender, age band (on 1 Jul 2025) and 2025 chronic flags
DROP TABLE IF EXISTS dash_member;
CREATE TABLE dash_member AS
SELECT pa.id AS patient,
       pa.gender,
       CASE WHEN EXTRACT(YEAR FROM AGE(DATE '2025-07-01', pa.birthdate)) < 30 THEN '18-29'
            WHEN EXTRACT(YEAR FROM AGE(DATE '2025-07-01', pa.birthdate)) < 40 THEN '30-39'
            WHEN EXTRACT(YEAR FROM AGE(DATE '2025-07-01', pa.birthdate)) < 50 THEN '40-49'
            ELSE '50-64' END AS age_band_2025,
       COALESCE(BOOL_OR(c.condition_group = 'Diabetes'), false)       AS has_diabetes,
       COALESCE(BOOL_OR(c.condition_group = 'Hypertension'), false)   AS has_hypertension,
       COALESCE(BOOL_OR(c.condition_group = 'Asthma/COPD'), false)    AS has_asthma_copd,
       COALESCE(BOOL_OR(c.condition_group = 'Kidney disease'), false) AS has_kidney_disease,
       COUNT(c.condition_group) > 0                                    AS has_any_chronic
FROM patients AS pa
LEFT JOIN member_conditions_2025 AS c ON c.patient = pa.id
WHERE pa.id IN (SELECT DISTINCT patient FROM member_months)
GROUP BY pa.id, pa.gender, pa.birthdate;

-- Table 3: one row per member visit (only visits matched to member months)
DROP TABLE IF EXISTS dash_visits;
CREATE TABLE dash_visits AS
SELECT e.patient, DATE_TRUNC('month', e.start)::date AS month,
       EXTRACT(YEAR FROM e.start)::int AS year,
       e.encounterclass AS visit_type, e.description,
       e.total_claim_cost, e.payer_coverage AS plan_paid,
       e.total_claim_cost - e.payer_coverage AS member_paid
FROM encounters AS e
JOIN member_months AS m
  ON m.patient = e.patient AND m.month = DATE_TRUNC('month', e.start) AND m.payer = e.payer;

-- Table 4: drug spend per year and drug (member months only)
DROP TABLE IF EXISTS dash_drugs;
CREATE TABLE dash_drugs AS
SELECT EXTRACT(YEAR FROM r.month)::int AS year,
       r.description,
       CASE WHEN r.description LIKE '%[%' THEN 'Brand' ELSE 'Generic' END AS drug_type,
       COUNT(DISTINCT r.rx_id) AS prescriptions,
       COUNT(DISTINCT r.patient) AS members,
       SUM(r.plan_paid_month) AS plan_paid,
       SUM(r.member_paid_month) AS member_paid
FROM rx_monthly AS r
JOIN member_months AS m
  ON m.patient = r.patient AND m.month = r.month AND m.payer = r.payer
GROUP BY 1, 2, 3;

-- Table 5: 2025 member cost with percentile rank, for the high-cost page (Q3)
DROP TABLE IF EXISTS dash_member_cost_2025;
CREATE TABLE dash_member_cost_2025 AS
SELECT patient, medical_paid, pharmacy_paid, total_paid,
       NTILE(100) OVER (ORDER BY total_paid DESC) AS cost_percentile
FROM member_cost_2025;

-- Check: these must match Q1 (total PMPM by year) and Q3 (2025 total)
SELECT year,
       COUNT(*) AS member_months,
       ROUND(SUM(medical_paid) / COUNT(*), 2) AS medical_pmpm,
       ROUND(SUM(pharmacy_paid) / COUNT(*), 2) AS pharmacy_pmpm,
       ROUND(SUM(medical_paid + pharmacy_paid) / COUNT(*), 2) AS total_pmpm
FROM dash_member_month
GROUP BY year
ORDER BY year;

SELECT ROUND(SUM(total_paid)) AS total_2025 FROM dash_member_cost_2025;   -- should be 18,689,884
