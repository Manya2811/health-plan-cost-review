-- Q9: what share of each service's cost do members pay themselves in 2025?
WITH med AS (
    SELECT e.encounterclass AS service_type,
           SUM(e.total_claim_cost) AS total_cost,
           SUM(e.payer_coverage) AS plan_paid
    FROM encounters AS e
    JOIN member_months AS m
      ON m.patient = e.patient AND m.month = DATE_TRUNC('month', e.start) AND m.payer = e.payer
    WHERE EXTRACT(YEAR FROM e.start) = 2025
    GROUP BY e.encounterclass
),
rx AS (
    SELECT 'pharmacy' AS service_type,
           SUM(r.plan_paid_month + r.member_paid_month) AS total_cost,
           SUM(r.plan_paid_month) AS plan_paid
    FROM rx_monthly AS r
    JOIN member_months AS m
      ON m.patient = r.patient AND m.month = r.month AND m.payer = r.payer
    WHERE EXTRACT(YEAR FROM r.month) = 2025
)
SELECT service_type,
       ROUND(total_cost) AS total_cost,
       ROUND(plan_paid) AS plan_paid,
       ROUND(total_cost - plan_paid) AS member_paid,
       ROUND(100.0 * (total_cost - plan_paid) / total_cost, 1) AS member_share_pct
FROM (SELECT * FROM med UNION ALL SELECT * FROM rx) AS t
ORDER BY member_share_pct DESC;

/* Q9 Finding (2025): members paid $10.49M of $29.18M total cost (36.0%).
   Member share is highest for wellness visits (86.9%) and pharmacy (67.3%),
   and lowest for inpatient stays (10.8%) and emergency (25.9%).
   So: members pay most of the cost of check-ups and medicines, which discourages
   exactly the care that prevents bigger bills later (41% are prediabetic, 51% obese, Q4).
   The employer could cover preventive visits in full and lower drug copays, especially
   for diabetes and heart medicines (Q6), to push care earlier and cheaper.
   Limitations: in real US plans most preventive care is free to the member, so the 87%
   wellness share shows Synthea does not model this; overall member share also looks high.
   Inpatient is low because big bills hit the member's out-of-pocket maximum. */