-- Drop if exists to avoid conflicts
DROP TABLE IF EXISTS cognito_raw;

-- Create table based on XLSX structure
CREATE TABLE cognito_raw (
    user_id UUID,
    email TEXT,
    gender TEXT,
    UserCreateDate TIMESTAMP,
    UserLastModifiedDate TIMESTAMP,
    birthdate DATE,
    city TEXT,
    zip TEXT,
    state TEXT
);

COPY cognito_raw 
FROM 'C:/temp/Cognito_Raw2.csv'
DELIMITER ',' 
CSV HEADER
NULL 'NULL';


SELECT COUNT(*) AS total_rows
FROM cognito_raw;
-- returns 129,178


-- Data Types & Null Check
-- Check data types from system catalog
SELECT column_name, data_type
FROM information_schema.columns
WHERE table_name = 'cognito_raw';

-- Count NULLs per column
SELECT
    COUNT(*) FILTER (WHERE user_id IS NULL) AS user_id_nulls,
    COUNT(*) FILTER (WHERE email IS NULL) AS email_nulls,
    COUNT(*) FILTER (WHERE gender IS NULL) AS gender_nulls,
    COUNT(*) FILTER (WHERE UserCreateDate IS NULL) AS create_date_nulls,
    COUNT(*) FILTER (WHERE UserLastModifiedDate IS NULL) AS last_modified_nulls,
    COUNT(*) FILTER (WHERE birthdate IS NULL) AS birthdate_nulls,
    COUNT(*) FILTER (WHERE city IS NULL) AS city_nulls,
    COUNT(*) FILTER (WHERE zip IS NULL) AS zip_nulls,
    COUNT(*) FILTER (WHERE state IS NULL) AS state_nulls
FROM cognito_raw;


-- Duplicate Checks

-- Row-level duplicates:
SELECT user_id, email, gender, UserCreateDate, UserLastModifiedDate, birthdate, city, zip, state, COUNT(*)
FROM cognito_raw
GROUP BY user_id, email, gender, UserCreateDate, UserLastModifiedDate, birthdate, city, zip, state
HAVING COUNT(*) > 1;
-- returned 0

-- Business key duplicates:
-- If user_id is supposed to be unique:
SELECT user_id, COUNT(*) AS dup_count
FROM cognito_raw
GROUP BY user_id
HAVING COUNT(*) > 1;
-- No duplicates found

-- Value Distribution Checks
-- Categorical columns:
SELECT gender, COUNT(*) AS freq
FROM cognito_raw
GROUP BY gender
ORDER BY freq DESC;

SELECT state, COUNT(*) AS freq
FROM cognito_raw
GROUP BY state
ORDER BY freq DESC;

-- Date range checks:
SELECT MIN(UserCreateDate) AS min_create, MAX(UserCreateDate) AS max_create
FROM cognito_raw;
-- "2023-01-05 16:32:30.99"	"2025-02-25 00:34:25.207"

SELECT MIN(UserLastModifiedDate) AS min_last_mod, MAX(UserLastModifiedDate) AS max_last_mod
FROM cognito_raw;
-- "2023-01-05 19:03:50.665"	"2025-02-25 00:34:25.207"

SELECT MIN(birthdate) AS min_birth, MAX(birthdate) AS max_birth
FROM cognito_raw;
-- "1924-06-19"	"2022-05-27"

-- Outlier Detection (IQR method)
WITH date_as_age AS (
    SELECT EXTRACT(YEAR FROM AGE(CURRENT_DATE, birthdate)) AS age
    FROM cognito_raw
    WHERE birthdate IS NOT NULL
),
quartiles AS (
    SELECT
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY age) AS q1,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY age) AS q3
    FROM date_as_age
),
iqr_calc AS (
    SELECT q1, q3, (q3 - q1) AS iqr
    FROM quartiles
)
SELECT *
FROM date_as_age, iqr_calc
WHERE age < (q1 - 1.5 * iqr)
   OR age > (q3 + 1.5 * iqr);

/* ==========================================================
   CLEANING EXECUTION
   ========================================================== */

   -- Drop clean table if it exists
DROP TABLE IF EXISTS cognito_clean;

-- Deduplication & cleaning
CREATE TABLE cognito_clean AS
WITH ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY user_id
            ORDER BY UserLastModifiedDate DESC NULLS LAST
        ) AS rn
    FROM cognito_raw
)
SELECT
    user_id,
    LOWER(TRIM(email)) AS email,  -- standardize email casing and remove spaces
    INITCAP(TRIM(gender)) AS gender, -- format gender as "Male"/"Female"
    UserCreateDate,
    UserLastModifiedDate,
    birthdate,
    INITCAP(TRIM(city)) AS city, -- capitalize city
    zip,
    UPPER(TRIM(state)) AS state -- uppercase state code
FROM ranked
WHERE rn = 1; -- keep only the latest record per user_id

-- Check for uniqueness of user_id:
SELECT COUNT(DISTINCT user_id) AS distinct_users,
       COUNT(*) AS total_rows
FROM cognito_clean;

-- Null check after cleaning:
SELECT
    COUNT(*) FILTER (WHERE email IS NULL) AS email_nulls,
    COUNT(*) FILTER (WHERE gender IS NULL) AS gender_nulls,
    COUNT(*) FILTER (WHERE birthdate IS NULL) AS birthdate_nulls,
    COUNT(*) FILTER (WHERE city IS NULL) AS city_nulls,
    COUNT(*) FILTER (WHERE zip IS NULL) AS zip_nulls,
    COUNT(*) FILTER (WHERE state IS NULL) AS state_nulls
FROM cognito_clean;



-- IQR Outlier Flagging for Birthdate
-- Add an age column + flag outliers based on IQR
-- Run this if you want your table withh an added flag 
DROP TABLE IF EXISTS cognito_clean;

CREATE TABLE cognito_clean AS
WITH ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY user_id
            ORDER BY UserLastModifiedDate DESC NULLS LAST
        ) AS rn
    FROM cognito_raw
),
with_age AS (
    SELECT
        user_id,
        LOWER(TRIM(email)) AS email,
        INITCAP(TRIM(gender)) AS gender,
        UserCreateDate,
        UserLastModifiedDate,
        birthdate,
        DATE_PART('year', AGE(CURRENT_DATE, birthdate)) AS age,
        INITCAP(TRIM(city)) AS city,
        zip,
        UPPER(TRIM(state)) AS state
    FROM ranked
    WHERE rn = 1
),
iqr_calc AS (
    SELECT
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY age) AS Q1,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY age) AS Q3
    FROM with_age
    WHERE age IS NOT NULL
),
flagged AS (
    SELECT
        w.*,
        CASE 
            WHEN w.age IS NULL THEN 'No Birthdate'
            WHEN w.age < (i.Q1 - 1.5 * (i.Q3 - i.Q1)) THEN 'Low Outlier'
            WHEN w.age > (i.Q3 + 1.5 * (i.Q3 - i.Q1)) THEN 'High Outlier'
            ELSE 'Normal'
        END AS age_outlier_flag
    FROM with_age w
    CROSS JOIN iqr_calc i
)
SELECT * FROM flagged;

SELECT * FROM cognito_clean LIMIT 10;

-- OUTlier Counts
SELECT age_outlier_flag, COUNT(*) 
FROM cognito_clean
GROUP BY age_outlier_flag;

-- *Note to self to add data_quality_metrics
SELECT COUNT(*) FROM cognito_clean; --129178
SELECT COUNT(*) FROM cognito_raw; --129178


SELECT age_outlier_flag, COUNT(*) 
FROM cognito_clean
GROUP BY age_outlier_flag;

/*
"No Birthdate"	42862
"Low Outlier"	3
"Normal"	83795
"High Outlier"	2518
*/


ALTER TABLE cognito_clean
ADD CONSTRAINT pk_cognito PRIMARY KEY (user_id);









-- ================================================================
-- COGNITO USER DATA ETL PROCEDURE
-- Purpose: Extract, Transform, and Load user demographic data
-- Dataset: Cognito User Authentication & Demographics
-- Raw Records: 129,178 | Clean Records: 129,178 | Data Retention: 100%
-- ================================================================

-- STEP 1: DATA PROFILING AND INITIAL VALIDATION
SELECT 'COGNITO ETL - STARTING PROCESS...' AS status;
SELECT CURRENT_TIMESTAMP AS start_time;

-- Verify raw data exists
SELECT 'Raw Data Count' AS metric, COUNT(*) AS value FROM cognito_raw;

-- Check for data existence
SELECT CASE 
    WHEN EXISTS (SELECT 1 FROM cognito_raw) 
    THEN 'Raw data table exists and contains data'
    ELSE 'ERROR: Raw data table is empty or missing'
END AS validation_check;

-- STEP 2: DATA PROFILING - MISSING VALUES ANALYSIS
SELECT 'DATA PROFILING - NULL COUNTS' AS analysis_type;
SELECT
    'user_id' AS column_name, COUNT(*) FILTER (WHERE user_id IS NULL) AS null_count, 
    ROUND((COUNT(*) FILTER (WHERE user_id IS NULL)::NUMERIC / COUNT(*)) * 100, 2) AS null_percentage
FROM cognito_raw
UNION ALL SELECT 'email', COUNT(*) FILTER (WHERE email IS NULL), 
    ROUND((COUNT(*) FILTER (WHERE email IS NULL)::NUMERIC / COUNT(*)) * 100, 2) FROM cognito_raw
UNION ALL SELECT 'gender', COUNT(*) FILTER (WHERE gender IS NULL), 
    ROUND((COUNT(*) FILTER (WHERE gender IS NULL)::NUMERIC / COUNT(*)) * 100, 2) FROM cognito_raw
UNION ALL SELECT 'UserCreateDate', COUNT(*) FILTER (WHERE UserCreateDate IS NULL), 
    ROUND((COUNT(*) FILTER (WHERE UserCreateDate IS NULL)::NUMERIC / COUNT(*)) * 100, 2) FROM cognito_raw
UNION ALL SELECT 'UserLastModifiedDate', COUNT(*) FILTER (WHERE UserLastModifiedDate IS NULL), 
    ROUND((COUNT(*) FILTER (WHERE UserLastModifiedDate IS NULL)::NUMERIC / COUNT(*)) * 100, 2) FROM cognito_raw
UNION ALL SELECT 'birthdate', COUNT(*) FILTER (WHERE birthdate IS NULL), 
    ROUND((COUNT(*) FILTER (WHERE birthdate IS NULL)::NUMERIC / COUNT(*)) * 100, 2) FROM cognito_raw
UNION ALL SELECT 'city', COUNT(*) FILTER (WHERE city IS NULL), 
    ROUND((COUNT(*) FILTER (WHERE city IS NULL)::NUMERIC / COUNT(*)) * 100, 2) FROM cognito_raw
UNION ALL SELECT 'zip', COUNT(*) FILTER (WHERE zip IS NULL), 
    ROUND((COUNT(*) FILTER (WHERE zip IS NULL)::NUMERIC / COUNT(*)) * 100, 2) FROM cognito_raw
UNION ALL SELECT 'state', COUNT(*) FILTER (WHERE state IS NULL), 
    ROUND((COUNT(*) FILTER (WHERE state IS NULL)::NUMERIC / COUNT(*)) * 100, 2) FROM cognito_raw;

-- STEP 3: DUPLICATE ANALYSIS
SELECT 'DUPLICATE ANALYSIS' AS analysis_type;
SELECT user_id, COUNT(*) AS duplicate_count
FROM cognito_raw
GROUP BY user_id
HAVING COUNT(*) > 1
ORDER BY duplicate_count DESC;

-- STEP 4: DATE RANGE VALIDATION
SELECT 'DATE RANGE ANALYSIS' AS analysis_type;
SELECT 
    'UserCreateDate' AS date_field,
    MIN(UserCreateDate) AS min_date,
    MAX(UserCreateDate) AS max_date,
    COUNT(*) FILTER (WHERE UserCreateDate > CURRENT_TIMESTAMP) AS future_dates
FROM cognito_raw
UNION ALL
SELECT 
    'UserLastModifiedDate',
    MIN(UserLastModifiedDate),
    MAX(UserLastModifiedDate),
    COUNT(*) FILTER (WHERE UserLastModifiedDate > CURRENT_TIMESTAMP)
FROM cognito_raw
UNION ALL
SELECT 
    'birthdate',
    MIN(birthdate),
    MAX(birthdate),
    COUNT(*) FILTER (WHERE birthdate > CURRENT_DATE)
FROM cognito_raw;

-- STEP 5: CREATE CLEANED TABLE WITH COMPREHENSIVE TRANSFORMATIONS
SELECT 'CREATING CLEANED TABLE...' AS status;

DROP TABLE IF EXISTS cognito_clean;

CREATE TABLE cognito_clean AS
WITH ranked AS (
    -- Handle potential duplicates by user_id (though none found)
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY user_id
            ORDER BY UserLastModifiedDate DESC NULLS LAST
        ) AS rn
    FROM cognito_raw
),
with_age AS (
    SELECT
        user_id,
        
        -- EMAIL CLEANING AND VALIDATION
        CASE 
            WHEN email IS NULL OR TRIM(email) = '' THEN 'UNKNOWN@UNKNOWN.COM'
            ELSE LOWER(TRIM(email))
        END AS email,
        
        -- GENDER STANDARDIZATION WITH MISSING VALUE HANDLING
        CASE 
            WHEN gender IS NULL OR TRIM(gender) = '' THEN 'UNKNOWN'
            ELSE INITCAP(TRIM(gender))
        END AS gender,
        
        -- TIMESTAMP FIELDS (NO NULLS EXPECTED)
        UserCreateDate,
        UserLastModifiedDate,
        
        -- BIRTHDATE WITH VALIDATION
        CASE 
            WHEN birthdate IS NULL THEN NULL
            WHEN birthdate > CURRENT_DATE THEN NULL  -- Flag future births as invalid
            ELSE birthdate
        END AS birthdate,
        
        -- CALCULATE AGE FROM VALID BIRTHDATE
        CASE 
            WHEN birthdate IS NULL OR birthdate > CURRENT_DATE THEN NULL
            ELSE DATE_PART('year', AGE(CURRENT_DATE, birthdate))
        END AS age,
        
        -- LOCATION FIELDS WITH MISSING VALUE HANDLING
        CASE 
            WHEN city IS NULL OR TRIM(city) = '' THEN 'UNKNOWN'
            ELSE INITCAP(TRIM(city))
        END AS city,
        
        CASE 
            WHEN zip IS NULL OR TRIM(zip) = '' THEN 'UNKNOWN'
            ELSE TRIM(zip)
        END AS zip,
        
        CASE 
            WHEN state IS NULL OR TRIM(state) = '' THEN 'UNKNOWN'
            ELSE UPPER(TRIM(state))
        END AS state
    FROM ranked
    WHERE rn = 1
),
iqr_calc AS (
    -- Calculate age outlier boundaries using IQR method
    SELECT
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY age) AS Q1,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY age) AS Q3
    FROM with_age
    WHERE age IS NOT NULL
)
SELECT
    w.*,
    
    -- CALCULATED FIELDS
    CASE 
        WHEN w.age IS NOT NULL 
        THEN DATE_PART('year', w.UserCreateDate) - w.age 
        ELSE NULL 
    END AS birth_year_calculated,
    
    CASE 
        WHEN w.UserLastModifiedDate > w.UserCreateDate 
        THEN DATE_PART('day', w.UserLastModifiedDate - w.UserCreateDate)
        ELSE 0 
    END AS days_since_creation,
    
    -- DATA QUALITY FLAGS - ORIGINAL MISSING VALUES
    CASE WHEN r.email IS NULL OR TRIM(r.email) = '' THEN 1 ELSE 0 END AS flag_null_email,
    CASE WHEN r.gender IS NULL OR TRIM(r.gender) = '' THEN 1 ELSE 0 END AS flag_null_gender,
    CASE WHEN r.birthdate IS NULL THEN 1 ELSE 0 END AS flag_null_birthdate,
    CASE WHEN r.city IS NULL OR TRIM(r.city) = '' THEN 1 ELSE 0 END AS flag_null_city,
    CASE WHEN r.zip IS NULL OR TRIM(r.zip) = '' THEN 1 ELSE 0 END AS flag_null_zip,
    CASE WHEN r.state IS NULL OR TRIM(r.state) = '' THEN 1 ELSE 0 END AS flag_null_state,
    
    -- DATA VALIDATION FLAGS
    CASE WHEN r.birthdate > CURRENT_DATE THEN 1 ELSE 0 END AS flag_future_birth,
    CASE WHEN w.age IS NOT NULL AND w.age < 13 THEN 1 ELSE 0 END AS flag_underage_user,
    CASE WHEN w.age IS NOT NULL AND w.age > 120 THEN 1 ELSE 0 END AS flag_extreme_age,
    
    -- EMAIL VALIDATION FLAGS
    CASE WHEN w.email LIKE '%@%' AND w.email LIKE '%.%' THEN 0 ELSE 1 END AS flag_invalid_email_format,
    
    -- AGE OUTLIER CLASSIFICATION
    CASE 
        WHEN w.age IS NULL THEN 'No Birthdate'
        WHEN r.birthdate > CURRENT_DATE THEN 'Future Birth'
        WHEN w.age < (i.Q1 - 1.5 * (i.Q3 - i.Q1)) THEN 'Low Outlier'
        WHEN w.age > (i.Q3 + 1.5 * (i.Q3 - i.Q1)) THEN 'High Outlier'
        ELSE 'Normal'
    END AS age_outlier_flag,
    
    -- ACCOUNT ACTIVITY FLAGS
    CASE WHEN w.UserCreateDate = w.UserLastModifiedDate THEN 1 ELSE 0 END AS flag_no_activity_since_creation,
    CASE WHEN w.UserLastModifiedDate < (CURRENT_TIMESTAMP - INTERVAL '1 year') THEN 1 ELSE 0 END AS flag_inactive_1year,
    
    -- LOCATION COMPLETENESS SCORE
    CASE 
        WHEN r.city IS NOT NULL AND r.zip IS NOT NULL AND r.state IS NOT NULL THEN 'Complete'
        WHEN (r.city IS NOT NULL OR r.zip IS NOT NULL OR r.state IS NOT NULL) THEN 'Partial'
        ELSE 'Missing'
    END AS location_completeness,
    
    -- METADATA
    CURRENT_TIMESTAMP AS etl_processed_at,
    'cognito_v1.0' AS etl_version
    
FROM with_age w
CROSS JOIN iqr_calc i
JOIN ranked r ON w.user_id = r.user_id AND r.rn = 1;

-- STEP 6: ETL COMPLETION SUMMARY
SELECT 'ETL PROCESSING COMPLETED' AS status;
SELECT CURRENT_TIMESTAMP AS completion_time;

-- Record count comparison
SELECT 'RECORD COUNT SUMMARY' AS summary_type;
SELECT 
    'Raw Records' AS record_type, COUNT(*) AS count FROM cognito_raw
UNION ALL
SELECT 'Clean Records', COUNT(*) FROM cognito_clean
UNION ALL
SELECT 'Records Removed', 
    (SELECT COUNT(*) FROM cognito_raw) - (SELECT COUNT(*) FROM cognito_clean);

-- STEP 7: DATA QUALITY VALIDATION TESTS

-- Test 1: User ID uniqueness (should return 129,178)
SELECT 'TEST 1: USER ID UNIQUENESS' AS test_name;
SELECT COUNT(DISTINCT user_id) AS unique_users, COUNT(*) AS total_records
FROM cognito_clean;

-- Test 2: Missing value imputation verification
SELECT 'TEST 2: MISSING VALUE HANDLING' AS test_name;
SELECT 
    COUNT(*) FILTER (WHERE email = 'UNKNOWN@UNKNOWN.COM') AS unknown_emails,
    COUNT(*) FILTER (WHERE gender = 'UNKNOWN') AS unknown_gender,
    COUNT(*) FILTER (WHERE city = 'UNKNOWN') AS unknown_cities,
    COUNT(*) FILTER (WHERE zip = 'UNKNOWN') AS unknown_zips,
    COUNT(*) FILTER (WHERE state = 'UNKNOWN') AS unknown_states
FROM cognito_clean;

-- Test 3: Data validation checks
SELECT 'TEST 3: DATA VALIDATION' AS test_name;
SELECT 
    SUM(flag_future_birth) AS future_birth_violations,
    SUM(flag_underage_user) AS underage_users,
    SUM(flag_extreme_age) AS extreme_age_users,
    SUM(flag_invalid_email_format) AS invalid_email_formats
FROM cognito_clean;

-- Test 4: Age outlier distribution
SELECT 'TEST 4: AGE OUTLIER ANALYSIS' AS test_name;
SELECT age_outlier_flag, COUNT(*) AS count,
    ROUND((COUNT(*)::NUMERIC / (SELECT COUNT(*) FROM cognito_clean)) * 100, 2) AS percentage
FROM cognito_clean
GROUP BY age_outlier_flag
ORDER BY count DESC;

-- STEP 8: DATA QUALITY FLAGS SUMMARY
SELECT 'DATA QUALITY FLAGS SUMMARY' AS summary_type;
SELECT 
    SUM(flag_null_email) AS originally_null_emails,
    SUM(flag_null_gender) AS originally_null_gender,
    SUM(flag_null_birthdate) AS originally_null_birthdate,
    SUM(flag_null_city) AS originally_null_cities,
    SUM(flag_null_zip) AS originally_null_zips,
    SUM(flag_null_state) AS originally_null_states,
    SUM(flag_future_birth) AS future_births_flagged,
    SUM(flag_underage_user) AS underage_flagged,
    SUM(flag_extreme_age) AS extreme_age_flagged
FROM cognito_clean;

-- STEP 9: STATISTICAL ANALYSIS
SELECT 'STATISTICAL ANALYSIS' AS summary_type;
SELECT
    'Age Distribution' AS metric,
    MIN(age) AS min_age,
    ROUND(AVG(age), 1) AS avg_age,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY age) AS median_age,
    MAX(age) AS max_age,
    COUNT(*) FILTER (WHERE age IS NOT NULL) AS valid_ages
FROM cognito_clean;

-- STEP 10: LOCATION COMPLETENESS ANALYSIS
SELECT 'LOCATION COMPLETENESS ANALYSIS' AS summary_type;
SELECT 
    location_completeness,
    COUNT(*) AS count,
    ROUND((COUNT(*)::NUMERIC / (SELECT COUNT(*) FROM cognito_clean)) * 100, 2) AS percentage
FROM cognito_clean
GROUP BY location_completeness
ORDER BY count DESC;

-- STEP 11: ACCOUNT ACTIVITY ANALYSIS
SELECT 'ACCOUNT ACTIVITY ANALYSIS' AS summary_type;
SELECT 
    'No Activity Since Creation' AS activity_type,
    SUM(flag_no_activity_since_creation) AS count
FROM cognito_clean
UNION ALL
SELECT 
    'Inactive > 1 Year',
    SUM(flag_inactive_1year)
FROM cognito_clean;

-- STEP 12: SAMPLE DATA VERIFICATION
SELECT 'SAMPLE CLEANED DATA (First 10 Records)' AS verification_type;
SELECT 
    user_id,
    email,
    gender,
    age,
    city,
    state,
    age_outlier_flag,
    location_completeness,
    flag_future_birth,
    etl_processed_at
FROM cognito_clean 
ORDER BY UserCreateDate DESC 
LIMIT 10;

SELECT 'COGNITO ETL PROCEDURE COMPLETED SUCCESSFULLY' AS final_status;
SELECT CURRENT_TIMESTAMP AS final_completion_time;