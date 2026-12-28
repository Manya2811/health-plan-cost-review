# Employer Health Plan Cost & Utilization Review

An end-to-end SQL and Power BI analysis of what an employer's health plan costs, what drives that cost, and where it could be saved, built the way a benefits consultant would present it at plan renewal.

**Tools:** PostgreSQL · SQL (CTEs, window functions, date ranges) · Power BI (DAX, what-if parameters) · Synthea synthetic health data

![Plan summary](dashboard/page1_summary.png)

---

## The business question
An employer pays for its employees' health insurance and, every year at renewal, asks: **how much is this costing us, why, and what can we do about it?**

This project answers nine questions for a privately insured, working-age (18-64) population from **2017 to 2025**, measuring cost the way the industry does: **PMPM**, the plan's cost **per member per month**.

## Key findings (2025 unless stated)
| # | Question | Finding |
|---|---|---|
| Q1 | How has cost changed? | Total PMPM stayed between **$747 and $834** with no upward trend; 2025 was **$791**, down **5.2%** from 2024. The 2024 peak came from price (paid per visit **+7%**) rather than visits (**+2%**). |
| Q2 | Which services drive spend? | Ambulatory (clinic) visits are **58%** of visits but **78%** of medical spend; prenatal care alone is about **53%** of medical spend. |
| Q3 | How concentrated is cost? | The top **10%** of members drive **77%** of spend, and the top **1%** drive **16%**. **126** members cost $50k or more; **43%** cost nothing. |
| Q4 | Do chronic conditions matter? | **27%** of members have a chronic condition. Kidney disease costs **3.0x** and diabetes **1.9x** a member without one, and **41%** of members are prediabetic. |
| Q5 | Could urgent care replace the ER? | An ER visit costs **$2,197** vs **$518** for urgent care, but moving even 30% of ER visits would save under **1%** of PMPM. A real but small lever. |
| Q6 | What drives drug spend? | Insulin is the most costly single drug; heart drugs are the largest group (**21%**). Brand drugs are **34%** of prescriptions but **46%** of drug spend. |
| Q7 | Do check-ups reduce ER use? | No clear link: **11.5%** of members with a 2024 check-up used the ER in 2025 vs **12.8%** without. |
| Q8 | Does cost vary by age and gender? | Women 18-29 cost **$2,086** PMPM vs **$60** for men (maternity); after 50, men cost more (**$864** vs **$489**). |
| Q9 | How much do members pay themselves? | Members paid **36%** of total cost, but **87%** of wellness visit costs and **67%** of drug costs. |

## Recommendations
1. **Manage the high-cost few.** Care management for chronic and maternity cases, and stop-loss cover for $50k+ claimants.
2. **Prevent diabetes.** With 41% prediabetic and 51% obese, weight-management and diabetes-prevention programmes target the next costly group.
3. **Make preventive care free.** Members paying 87% of check-up costs discourages exactly the care that catches problems early.
4. **Push generics.** Generic substitution and diabetes drug management offer the clearest pharmacy savings.

## Dashboard
Three pages, built from SQL tables so every number matches the analysis:

| Page | Shows |
|---|---|
| **Plan summary** | KPI cards, 9-year PMPM trend (medical, pharmacy, total), cost and membership by age band and gender |
| **Cost drivers** | Spend by visit type with drill-down, cost concentration, PMPM by chronic condition |
| **Savings opportunities** | ER-to-urgent-care **what-if slider**, top drugs, brand vs generic, member cost share, recommendations |

![Cost drivers](dashboard/page2_cost_drivers.png)
![Savings opportunities](dashboard/page3_savings.png)

## Data
- **Source:** [Synthea](https://github.com/synthetichealth/synthea) synthetic patient generator (MITRE). No real patient data.
- **Generated:** 5,734 patients (seed 2026, population 5,000 living), about **1.07 million rows** across patients, insurers, coverage periods, visits, prescriptions and diagnoses.
- **Scope:** private insurance, ages 18-64, alive, 2017-2025: **210,421 member months**, about 1,950 members a year.

## Method
1. **Data checks** (`01`): which insurers count as private, which years are complete, overlapping coverage, invalid costs, and whether drug costs are inside visit bills (they are not).
2. **Member months** (`02`): each coverage period expanded into one row per insured month, with age and alive status checked **every month** to avoid survivorship bias.
3. **Pharmacy cost** (`03`): each prescription's cost spread evenly across the months it was taken.
4. **PMPM and the nine questions** (`04`-`12`), each with its finding written next to the query.
5. **Dashboard tables** (`13`-`14`) feed Power BI, so the dashboard cannot drift from the SQL.

### Data problems found and fixed
- **Drug costs were per refill, not per prescription.** `payer_coverage` in the medications table never exceeds the cost of one refill, so it is multiplied by the number of refills.
- **A one-time hospital drug was recorded as monthly refills for up to 20 years.** Alteplase (a clot-busting injection) made up 70-80% of pharmacy spend until it was counted as one dose.
- **The 2021 visit spike was vaccines.** 2,767 extra low-cost vaccine visits made the average visit look 19% cheaper; without them it was 9% more expensive.

## Limitations
- Synthea is simulated: prenatal visits cost about $9,000 each, preventive care is not free to members as it usually is in US plans, and pharmacy is a smaller share of cost than in real employer plans.
- Members are working-age adults on private plans; the data does not separate employees from dependents.
- Q7 compares groups, so it shows correlation, not cause.
- Brand drugs are identified by a `[Brand]` tag in the drug name, which misses some.

## How to reproduce
1. Install Java 17 and download the [Synthea jar](https://github.com/synthetichealth/synthea/releases/download/master-branch-latest/synthea-with-dependencies.jar) into `data/`.
2. Generate the data from `data/`:
   ```
   java -jar synthea-with-dependencies.jar -c synthea_p2.properties -s 2026 -p 5000
   ```
3. Create a PostgreSQL database `health_plan`, then generate and run the load script from `sql/`:
   ```
   python make_load_sql.py ../data/output/csv
   psql -U postgres -d health_plan -f p2_load.sql
   ```
4. Run the SQL files `01` to `14` in order.
5. Open `dashboard/health_plan_cost_review.pbix` and refresh.

## Repository structure
```
health-plan-cost-review/
├── data/
│   └── synthea_p2.properties     Synthea settings (generated CSVs not uploaded)
├── sql/
│   ├── make_load_sql.py          builds the load script from the CSV headers
│   ├── 01_data_quality.sql
│   ├── 02_member_months.sql
│   ├── 03_rx_monthly.sql
│   ├── 04_pmpm.sql               Q1
│   ├── 05_q2_visit_types.sql
│   ├── 06_q3_high_cost.sql
│   ├── 07_q4_chronic.sql
│   ├── 08_q5_er_vs_uc.sql
│   ├── 09_q6_drugs.sql
│   ├── 10_q7_wellness_er.sql
│   ├── 11_q8_age_gender.sql
│   ├── 12_q9_cost_share.sql
│   ├── 13_dashboard_tables.sql
│   └── 14_dashboard_summaries.sql
└── dashboard/
    ├── health_plan_cost_review.pbix
    ├── health_plan_cost_review.pdf
    ├── health_plan_theme.json
    └── page1_summary.png, page2_cost_drivers.png, page3_savings.png
```

---
**Manya Ghai** · [LinkedIn](https://www.linkedin.com/in/manyaghai) · [GitHub](https://github.com/Manya2811)
