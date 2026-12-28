-- P2 | Session 1 | Data checks
-- Write each query yourself. Under each one, add a one-line finding as a comment.

-- C1. Which payers exist, what is each one's ownership, and how many encounters does each have?
--     Decide: which payers count as "privately insured"? Write your rule here.

SELECT p.name, p.ownership, COUNT(e.id) AS total_encounters
FROM payers AS p
LEFT JOIN encounters AS e ON p.id = e.payer
GROUP BY p.id, p.name, p.ownership
ORDER BY total_encounters DESC;

/*- Rule: privately insured = payers.ownership = 'PRIVATE' (6 insurers).
  - Government plans and NO_INSURANCE are excluded, because employers buy private cover.
  - Finding: private insurers cover 129,778 of 333,155 visits (39%).*/



-- C2. What are the first and last encounter dates? How many encounters per calendar year?
--     Decide: which years are complete enough to report?

SELECT MIN(start), MAX(start) FROM encounters;
SELECT EXTRACT(YEAR FROM start) AS year, 
COUNT(*) AS total_visits
FROM encounters
GROUP BY EXTRACT(YEAR FROM start)
ORDER BY year;

/*- Finding: data runs from 1917 to 2026, but only 2017 to 2025 are complete, because 
     Synthea settings keep only the last 10 years in full, and everything older is leftover bits of history.
     2026 is excluded because the year is not over yet.
  - Decision: I will report 2017 to 2025.*/



-- C3. In payer_transitions, can a patient have more than one row? Do any periods overlap
--     for the same patient? (hint: LEAD or LAG on the start column)

SELECT COUNT(patient), COUNT(DISTINCT patient) FROM payer_transitions;
WITH next_start AS 
(SELECT patient, start_date, end_date, LEAD(start_date) OVER(PARTITION BY patient ORDER BY start_date) AS next_start_date
FROM payer_transitions)
SELECT *
FROM next_start
WHERE next_start_date<end_date;

SELECT pt.start_date, pt.end_date, p.name, p.ownership
FROM payer_transitions AS pt
JOIN payers AS p ON p.id = pt.payer
WHERE pt.patient = 'dc35256b-087c-0a28-427a-fe6667cb22b0'
  AND pt.start_date = '2026-05-06 00:45:03';

/* - Finding: 247,240 coverage rows for 5,734 patients, about 43 each.
   1 overlap found: a zero-day Medicare row in May 2026.
   - Decision: no action. It is outside 2017-2025 and not private. */


   
-- C4. Do any encounters have payer_coverage > total_claim_cost, or a negative or NULL cost?

SELECT COUNT(*) FILTER (WHERE payer_coverage > total_claim_cost) AS overpaid,
       COUNT(*) FILTER (WHERE total_claim_cost < 0 OR total_claim_cost IS NULL) AS bad_cost
FROM encounters;
-- Finding: 0 overpaid and 0 bad costs in 333,155 visits. Cost columns are safe to use.



-- C5. How many patients are aged 18-64? On which date are you measuring age, and why?

SELECT COUNT(*) AS working_age_alive
FROM patients
WHERE (deathdate IS NULL OR deathdate > '2025-12-31')
  AND EXTRACT(YEAR FROM AGE(DATE '2025-12-31', birthdate)) BETWEEN 18 AND 64;

-- Finding: 3187 patients were aged 18-64 and alive on 31 Dec 2025.
-- I measured on that date because it's the last date of the period that I chose in C2(2017-2025).



-- C6. DOUBLE-COUNT CHECK. The data dictionary says total_claim_cost includes ALL line items.
--     Take 5 encounters that have medications. Compare base_encounter_cost, total_claim_cost
--     and SUM(medications.totalcost). Is drug cost already inside total_claim_cost?
--     Your medical / pharmacy split depends on this answer.

WITH drugs AS (
SELECT encounter, SUM(totalcost) AS drug_cost
FROM medications
GROUP BY encounter
)
SELECT COUNT(*) AS visits_with_drugs,
       COUNT(*) FILTER (WHERE d.drug_cost > e.total_claim_cost) AS drugs_bigger_than_bill
FROM encounters AS e
JOIN drugs AS d ON d.encounter = e.id;

-- Finding: drug cost is not inside total_claim_cost. In 20,699 of 150,403 visits
-- with drugs (14%), the medicines alone cost more than the full visit bill.
-- Decision:
--   Total cost  = encounters.total_claim_cost + medications.totalcost
--   Plan cost = encounters.payer_coverage + (medications.payer_coverage × dispenses)
--   Member cost = total cost - plan cost