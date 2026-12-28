-- Q5: how much would the plan save if some ER visits went to urgent care instead?
WITH costs AS (
    SELECT COUNT(*) FILTER (WHERE e.encounterclass = 'emergency') AS er_visits,
           AVG(e.payer_coverage) FILTER (WHERE e.encounterclass = 'emergency') AS er_cost,
           AVG(e.payer_coverage) FILTER (WHERE e.encounterclass = 'urgentcare') AS uc_cost
    FROM encounters AS e
    JOIN member_months AS m
      ON m.patient = e.patient AND m.month = DATE_TRUNC('month', e.start) AND m.payer = e.payer
    WHERE EXTRACT(YEAR FROM e.start) = 2025
)
SELECT s.shift_pct,
       ROUND(c.er_visits * s.shift_pct / 100.0) AS visits_shifted,
       ROUND(c.er_visits * s.shift_pct / 100.0 * (c.er_cost - c.uc_cost)) AS savings,
       ROUND(c.er_visits * s.shift_pct / 100.0 * (c.er_cost - c.uc_cost) / 23626, 2) AS pmpm_saved
FROM costs AS c
CROSS JOIN (VALUES (10), (20), (30)) AS s(shift_pct);

/* Q5 Finding (2025): an ER visit costs about $2,197 vs $518 for urgent care.
   Shifting 10% / 20% / 30% of ER visits would save about $46,678 / $93,355 / $140,033 a year
   ($1.98 / $3.95 / $5.93 PMPM, under 1% of the $905.51 total PMPM).
   So: steering minor cases to urgent care (lower copays, nurse lines, telehealth) is
   worth doing, but it is a small lever; bigger savings lie in high-cost members (Q3),
   chronic conditions (Q4) and maternity (Q2).
   Limitations: savings use the average ER visit cost, but the visits that could move
   are the minor ones, which cost less, so these savings are an upper estimate. */