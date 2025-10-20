# 📊 End-to-End ETL Pipeline, Data Quality & Analytics Project
This repository contains a complete ETL (Extract, Transform, Load) workflow using real datasets, SQL-based cleaning, LaTeX reporting, and an interactive Looker Studio dashboard. It showcases how raw data is transformed into reliable analytics and published professionally.

---

## ✅ 1. Project Objectives
- Extract raw datasets and load them into PostgreSQL.
- Clean and transform data using SQL ETL workflows.
- Build a Master Table and Master View across 6 datasets.
- Apply data quality checks: missing values, duplicates, integrity constraints.
- Create a professional LaTeX report documenting ETL + Data Quality.
- Build and publish a Looker Studio dashboard.
- Organize and publish everything to GitHub with a clear folder structure.

---

## 📂 2. Repository Structure
```
ETL_PROJECT/
│
├── data/                           # Raw CSV datasets
│   ├── learners.csv
│   ├── learner_opportunity.csv
│   ├── cohort.csv
│   ├── opportunity.csv
│   ├── marketing_campaign.csv
│   └── cognito_users.csv
│
├── sql/                            # SQL scripts used
│   ├── etl_learner.sql
│   ├── etl_learner_opportunity.sql
│   ├── etl_cohort.sql
│   ├── etl_opportunity.sql
│   ├── etl_marketing_campaign.sql
│   ├── etl_cognito.sql
│   └── create_master_table.sql
│
├── latex-report/                   # Report documenting ETL and Data Quality
│   ├── data_analysis_report.pdf
│   ├── etl_process-report.pdf
|
├── dashboard/
│   ├── dashboard_link.txt          # Looker Studio URL
│   └── screenshots/                # (optional) dashboard images
│
├── README.md
└── .gitignore
```

---

## 🛠 3. Technologies Used

| Technology     | Purpose |
|----------------|---------|
| PostgreSQL     | Data cleaning, ETL, master table creation |
| SQL (Window Functions, CTEs) | Deduplication, missing values, transformations |
| LaTeX          | ETL & Data Quality documentation |
| Looker Studio  | Dashboard & data visualization |
| Git & GitHub   | Version control + project publishing |
| VS Code + Ubuntu Terminal | Development environment |

---

## 💾 4. Datasets Overview

| Dataset | Description | Records | Primary Key |
|---------|-------------|----------|-------------|
| Learners | Demographics & academic data | 129,259 | learner_id |
| Learner Opportunity | Application data | 113,602 | enrollment_id |
| Cohort | Cohort metadata | 639 | cohort_code |
| Opportunity | Programs & courses | 187 | opportunity_id |
| Marketing Campaign | Marketing & Ad spend data | 141 → 138 | (ad_account_name, campaign_name, reporting_starts) |
| Cognito Users | Authentication & demographics | 129,178 | user_id |

---

## 🔄 5. ETL Workflow (Summary)

### **Extraction**
- Loaded CSV files into PostgreSQL using `\COPY` or pgAdmin.

### **Transformation**
- Standardized text using `TRIM()`, `INITCAP()`, `LOWER()`.
- Converted 'NULL' strings to actual NULL values using `NULLIF()`.
- Replaced missing values using `COALESCE(..., 'Unknown')`.
- Deduplicated data using:
  ```sql
  ROW_NUMBER() OVER (PARTITION BY key ORDER BY updated_at DESC)
  ```
- Standardized dates using `TO_DATE()` and removed inconsistent timestamps.
- Enforced Primary Keys (PK) and Foreign Keys (FK).

### **Loading**
- Clean tables created as `*_clean`.
- Master Table and Master View created by joining all datasets.

---

## 📑 6. LaTeX Report

📁 **Location:** `/latex-report/`

**Includes:**
- Executive Summary
- Data Quality Reports (all 6 datasets)
- SQL ETL Procedures (with lstlisting formatting)
- Entity Relationship Diagram
- Master Table schema
- Conclusion

**To compile:**
```bash
cd latex-report
pdflatex main.tex
```

---

## 📊 7. Looker Studio Dashboard

📍 **Dashboard Link:** stored in `dashboard/dashboard_link.txt`
https://lookerstudio.google.com/reporting/74bd0724-cbcb-4b95-9803-4b470f891e83

🔹 **Key Metrics Displayed:**
- Cost Per Enrollment
- Conversion by Cohort
- Gender, Age & Country Distribution
- Ad Spend vs Enrollment Outcomes
- Filters for Date, Campaign, Country, Cohort

---

## 🚀 8. How to Run Locally

```bash
# 1. Clone the project
git clone https://github.com/<your-username>/ETL_PROJECT.git
cd ETL_PROJECT

# 2. Open project in VS Code
code .

# 3. Import data into PostgreSQL
\COPY learners FROM 'data/learners.csv' CSV HEADER;

# 4. Run ETL scripts
psql -f sql/etl_learner.sql
psql -f sql/create_master_table.sql

```

---

## 🎯 9. Future Enhancements
- Automate ETL using Python/Airflow
- Add dbt or pytest for ETL testing
- Push dashboard screenshots into `/dashboard/screenshots/`
- Deploy dashboard with auto-refresh CSV integration

---

## ✅ 10. Project Status
- ✔ Data cleaned & validated
- ✔ All ETL transformations complete
- ✔ Master table created
- ✔ LaTeX report structured
- ✔ Dashboard online
- ✔ Ready for GitHub submission

---

Built with SQL, LaTeX, and caffeine ☕ — for learning, analytics, and excellence.