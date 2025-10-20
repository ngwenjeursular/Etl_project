/* ==========================================================
   STEP 1 — Create RAW table (structure matches source data)
   ========================================================== */

DROP TABLE IF EXISTS learner_opportunity_raw;

CREATE TABLE learner_opportunity_raw (
    enrollment_id      TEXT,
    learner_id         TEXT,
    assigned_cohort    TEXT,
    apply_date         TIMESTAMP, -- stored as proper date-time
    status             INTEGER
);

COPY learner_opportunity_raw 
FROM 'C:/temp/LearnerOpportunity_Raw (1).csv'
DELIMITER ',' 
CSV HEADER
NULL 'NULL';

/* ==========================================================
   STEP 2 — Inspect RAW data for quality issues
   ========================================================== */

-- Missing values check
SELECT
    COUNT(*) FILTER (WHERE enrollment_id IS NULL) AS enrollment_id_nulls,
    COUNT(*) FILTER (WHERE learner_id IS NULL) AS learner_id_nulls,
    COUNT(*) FILTER (WHERE assigned_cohort IS NULL) AS assigned_cohort_nulls,
    COUNT(*) FILTER (WHERE apply_date IS NULL) AS apply_date_nulls,
    COUNT(*) FILTER (WHERE status IS NULL) AS status_nulls
FROM learner_opportunity_raw;

-- Duplicate enrollment_id check
SELECT enrollment_id, COUNT(*) AS row_count
FROM learner_opportunity_raw
GROUP BY enrollment_id
HAVING COUNT(*) > 1
ORDER BY row_count DESC;
-- multiple duplicates of enrollment id found ~ 55,000

SELECT learner_id, COUNT(*) AS row_count
FROM learner_opportunity_raw
GROUP BY learner_id
HAVING COUNT(*) > 1
ORDER BY row_count DESC;
-- learner_id also not unique but is a foreign key

/* ----------------------------------------------------------
	 CREATE CLEAN TABLE FROM RAW (NO RAW UPDATES)
   ---------------------------------------------------------- */
DROP TABLE IF EXISTS learner_opportunity_clean;
CREATE TABLE learner_opportunity_clean AS
SELECT
    enrollment_id,
    learner_id,
    COALESCE(TRIM(assigned_cohort), 'Unknown') AS assigned_cohort, -- fill missing text
    NULLIF(apply_date, NULL)::DATE AS apply_date,                 -- convert placeholder to NULL
    status
FROM learner_opportunity_raw;

SELECT COUNT(*) FROM learner_opportunity_clean;
SELECT COUNT(*) FROM learner_opportunity_raw;

-- Spot check sample
SELECT * FROM learner_opportunity_clean LIMIT 20;

/* ----------------------------------------------------------
   STANDARDIZE FORMATTING
   ---------------------------------------------------------- */
UPDATE learner_opportunity_clean
SET assigned_cohort = INITCAP(assigned_cohort);

/* ----------------------------------------------------------
   OUTLIER DETECTION
   ---------------------------------------------------------- */

-- 3 Standard Deviations
SELECT *
FROM learner_opportunity_clean
WHERE status > (SELECT AVG(status) + 3 * STDDEV(status) FROM learner_opportunity_clean)
   OR status < (SELECT AVG(status) - 3 * STDDEV(status) FROM learner_opportunity_clean);
-- outcome: no statistical outliers in status

-- IQR Method
WITH quartiles AS (
    SELECT
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY status) AS Q1,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY status) AS Q3
    FROM learner_opportunity_raw
),
iqr_calc AS (
    SELECT Q1, Q3, (Q3 - Q1) AS IQR
    FROM quartiles
)
SELECT r.*,
       i.Q1, i.Q3, i.IQR,
       CASE 
           WHEN r.status < (i.Q1 - 1.5 * i.IQR) THEN 'Low Outlier'
           WHEN r.status > (i.Q3 + 1.5 * i.IQR) THEN 'High Outlier'
           ELSE 'Normal'
       END AS outlier_flag
FROM learner_opportunity_raw r
CROSS JOIN iqr_calc i
WHERE r.status IS NOT NULL;

--counting the outliers outside normal range
WITH quartiles AS (
    SELECT
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY status) AS Q1,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY status) AS Q3
    FROM learner_opportunity_clean
),
iqr_calc AS (
    SELECT Q1, Q3, (Q3 - Q1) AS IQR FROM quartiles
)
SELECT
    COUNT(*) FILTER (
        WHERE status > (Q3 + 1.5 * IQR)
    ) AS high_outliers,
    COUNT(*) FILTER (
        WHERE status < (Q1 - 1.5 * IQR)
    ) AS low_outliers
FROM learner_opportunity_clean, iqr_calc;





/* ==========================================================
   DATA CLEANING & AUDIT SCRIPT
   Source: learner_opportunity_raw
   Target: learner_opportunity_clean
   ========================================================== */


/* ----------------------------------------------------------
   STEP 0 — DUPLICATE HISTORY DETECTION
   ---------------------------------------------------------- */

-- Find enrollment_ids that have conflicting values across columns
SELECT enrollment_id,
       COUNT(*) AS total_rows,
       COUNT(DISTINCT learner_id) AS distinct_learners,
       COUNT(DISTINCT assigned_cohort) AS distinct_cohorts,
       COUNT(DISTINCT status) AS distinct_statuses
FROM learner_opportunity_raw
GROUP BY enrollment_id
HAVING COUNT(*) > 1;



-- Preview details for duplicates
SELECT *
FROM learner_opportunity_raw
WHERE enrollment_id IN (
    SELECT enrollment_id
    FROM learner_opportunity_raw
    GROUP BY enrollment_id
    HAVING COUNT(*) > 1
)
ORDER BY enrollment_id, apply_date NULLS LAST;

/* ----------------------------------------------------------
   VERIFICATION CHECKS
   ---------------------------------------------------------- */

-- Confirm uniqueness
SELECT COUNT(DISTINCT enrollment_id) AS distinct_ids,
       COUNT(*) AS total_rows
FROM learner_opportunity_clean;

-- Check null counts
SELECT
    COUNT(*) FILTER (WHERE assigned_cohort IS NULL) AS null_cohort,
    COUNT(*) FILTER (WHERE apply_date IS NULL) AS null_apply_date,
    COUNT(*) FILTER (WHERE status IS NULL) AS null_status
FROM learner_opportunity_clean;

-- Quick sample
SELECT * FROM learner_opportunity_clean LIMIT 200;


SELECT COUNT(*) FROM learner_opportunity_clean;
SELECT COUNT(*) FROM learner_opportunity_raw;


SELECT 
    (SELECT COUNT(*) FROM learner_opportunity_raw) AS raw_count,
    (SELECT COUNT(*) FROM learner_opportunity_clean) AS clean_count,
    (SELECT COUNT(*) FROM learner_opportunity_raw) - (SELECT COUNT(*) FROM learner_opportunity_clean) AS records_difference;