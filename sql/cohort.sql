-- Create staging table with TEXT columns
DROP TABLE IF EXISTS cohort_staging;
CREATE TABLE cohort_staging(
    Cohort_ID TEXT,
    Cohort_Code VARCHAR(50),
    Start_Date_Raw TEXT,
    End_Date_Raw TEXT,
    Size INT
);

-- Import to staging table
COPY cohort_staging 
FROM 'C:/temp/CohortRaw.csv'
DELIMITER ',' 
CSV HEADER
NULL 'NULL';

-- Create final table and insert converted data
DROP TABLE IF EXISTS cohort_raw;
CREATE TABLE cohort_raw(
    Cohort_ID TEXT,
    Cohort_Code VARCHAR(50) PRIMARY KEY,
    Start_Date TIMESTAMP,
    End_Date TIMESTAMP,
    Size INT
);

-- Convert: TEXT -> FLOAT -> BIGINT -> TIMESTAMP
INSERT INTO cohort_raw
SELECT 
    Cohort_ID,
    Cohort_Code,
    to_timestamp((Start_Date_Raw::FLOAT)::BIGINT / 1000) AS Start_Date,
    to_timestamp((End_Date_Raw::FLOAT)::BIGINT / 1000) AS End_Date,
    Size
FROM cohort_staging
WHERE Start_Date_Raw IS NOT NULL AND End_Date_Raw IS NOT NULL;

-- Clean up
DROP TABLE cohort_staging;

/*-----------------------------------------------------------------------------------------------------------------------------
 [OVERVIEW OF THE TABLE]
-----------------------------------------------------------------------------------------------------------------------------*/

select * from cohort_raw LIMIT 10;

-- [ROW COUNT]
SELECT COUNT(*) FROM cohort_raw;


/*-----------------------------------------------------------------------------------------------------------------------------
 [CHECKING DATA TYPES & MISSING VALUES]
-----------------------------------------------------------------------------------------------------------------------------*/

-- DATA TYPES (from information_schema)
select *, data_type
from information_schema.columns
where table_name = 'cohort_raw';

-- MISSING VALUES PER COLUMN
select
    count(*) filter (where Cohort_ID is null) as Cohort_ID_nulls,
    count(*) filter (where Cohort_Code is null) as Cohort_Code_nulls,
	count(*) filter (where Start_Date is null) as Start_Date_nulls,
    count(*) filter (where End_Date is null) as End_Date_nulls,
	count(*) filter (where Size is null) as Size_nulls
from cohort_raw;

-- Cohort_ID has "0" null values
-- Cohort_Code has "0" null values
-- Start_Date has "0" null values
-- End_Date has "0" null values
-- Size has "0" null values


/*-----------------------------------------------------------------------------------------------------------------------------
 [CHECKING DUPLICATES PER COLUMN]
-----------------------------------------------------------------------------------------------------------------------------*/

select Cohort_ID, Cohort_Code, Start_Date, End_Date, Size, count(*)
from cohort_raw
group by Cohort_ID, Cohort_Code, Start_Date, End_Date, Size
having count(*)> 1;

-- There are no duplicate values in the columns


SELECT Cohort_ID, COUNT(*) AS duplicate_count
FROM cohort_raw
GROUP BY Cohort_ID
HAVING COUNT(*) > 1;

-- There are 639 duplicate values in the columns but it won’t be necessary to handle them

SELECT Cohort_Code, COUNT(*) AS duplicate_count
FROM cohort_raw
GROUP BY Cohort_Code
HAVING COUNT(*) > 1;




/*------------------------------------------------------------------------------------------------------------------------------- [CATEGARICAL VALUE DISTRIBUTION/ FREQUENCY BASED OUTLIERS: Cohort_ID, Cohort_Code, Start_Date & End_Date]
-------------------------------------------------------------------------------------------------------------------------------*/

select Cohort_ID, count(*) as freq
from cohort_raw
group by Cohort_ID
order by freq DESC;

select Cohort_Code, count(*) as freq
from cohort_raw
group by Cohort_Code
order by freq DESC;

select Start_Date, count(*) as freq
from cohort_raw
group by Start_Date
order by freq DESC;

select End_Date, count(*) as freq
from cohort_raw
group by End_Date
order by freq DESC;


/*-------------------------------------------------------------------------------------------------------------------------------
 [CLEANING, DEDUPLICATION, OUTLIER DETECTION AND VALIDATION OF THE TABLE]
-------------------------------------------------------------------------------------------------------------------------------*/
Drop table if exists Cohort_clean;
create table Cohort_clean as
WITH ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY Cohort_Code
            ORDER BY Start_Date DESC NULLS LAST
        ) AS rn
    FROM Cohort_raw
),
cleaned AS (
    SELECT
        TRIM(Cohort_ID) AS Cohort_ID,
        TRIM(Cohort_Code) AS Cohort_Code,
        Start_Date,
        End_Date,
        Size
    FROM ranked
    WHERE rn = 1
),
flagged AS (
    SELECT
        c.*,
        CASE
            WHEN Cohort_ID IS NULL THEN 'Missing Cohort_ID'
            WHEN Cohort_Code IS NULL THEN 'Missing Cohort_Code'
            WHEN Start_Date IS NULL THEN 'Missing Start_Date'
            WHEN End_Date IS NULL THEN 'Missing End_Date'
            WHEN End_Date < Start_Date THEN 'End_Date before Start_Date'
            ELSE 'OK'
        END AS data_quality_flag,
        CASE
            WHEN Size < (p.Q1 - 1.5 * (p.Q3 - p.Q1)) THEN 'Low Outlier'
            WHEN Size > (p.Q3 + 1.5 * (p.Q3 - p.Q1)) THEN 'High Outlier'
            ELSE 'Normal'
        END AS size_outlier_flag
    FROM cleaned c
    CROSS JOIN (
        SELECT
            PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY Size) AS Q1,
            PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY Size) AS Q3
        FROM cleaned
    ) p
)
SELECT * FROM flagged;

-- Table overview after cleaning, deduplication, outlier detection and validation
select * from Cohort_clean;



/*=================================================================
COHORT DATA TESTING METHODOLOGY - BUILDING ON YOUR EXISTING CODE
=================================================================*/

/*---------------------------------------------------------------
PHASE 1: PRE-CLEANING BASELINE (Run after cohort_raw creation)
---------------------------------------------------------------*/

-- 1.1 Capture baseline metrics from raw data
CREATE OR REPLACE VIEW baseline_metrics AS
SELECT 
    'cohort_raw' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT cohort_code) as unique_cohort_codes,
    COUNT(DISTINCT cohort_id) as unique_cohort_ids,
    
    -- Null counts (should be 0 based on your filtering)
    COUNT(*) FILTER (WHERE cohort_id IS NULL) as cohort_id_nulls,
    COUNT(*) FILTER (WHERE cohort_code IS NULL) as cohort_code_nulls,
    COUNT(*) FILTER (WHERE start_date IS NULL) as start_date_nulls,
    COUNT(*) FILTER (WHERE end_date IS NULL) as end_date_nulls,
    COUNT(*) FILTER (WHERE size IS NULL) as size_nulls,
    
    -- Date range analysis
    MIN(start_date) as earliest_start,
    MAX(start_date) as latest_start,
    MIN(end_date) as earliest_end,
    MAX(end_date) as latest_end,
    
    -- Size statistics
    MIN(size) as min_size,
    MAX(size) as max_size,
    AVG(size) as avg_size,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY size) as median_size
FROM cohort_raw;

SELECT * FROM baseline_metrics;
/*
"cohort_raw"	639	639	1	0	0	0	0  0	"2022-06-09 00:33:20"	"2025-08-06 21:13:20"	"2022-06-10 04:20:00"	"2026-03-06 04:26:40"	3  100000	5741.4241001564945227	800

*/
-- 1.2 Identify data quality issues in raw data
CREATE OR REPLACE VIEW raw_data_issues AS
SELECT
    'Duplicate Cohort_Codes' as issue_type,
    COUNT(*) as issue_count,
    'Expected: Handled in cleaning' as notes
FROM (
    SELECT cohort_code 
    FROM cohort_raw 
    GROUP BY cohort_code 
    HAVING COUNT(*) > 1
) dup_codes

UNION ALL

SELECT
    'Invalid Date Ranges' as issue_type,
    COUNT(*) as issue_count,
    'End_Date before Start_Date' as notes
FROM cohort_raw 
WHERE end_date < start_date

UNION ALL

SELECT
    'Zero or Negative Sizes' as issue_type,
    COUNT(*) as issue_count,
    'Business logic violation' as notes
FROM cohort_raw 
WHERE size <= 0

UNION ALL

SELECT
    'Future Start Dates' as issue_type,
    COUNT(*) as issue_count,
    'Start dates beyond current date' as notes
FROM cohort_raw 
WHERE start_date > CURRENT_TIMESTAMP;

SELECT * FROM raw_data_issues ORDER BY issue_count DESC;
/*
"Duplicate Cohort_Codes"	0	"Expected: Handled in cleaning"
"Invalid Date Ranges"	0	"End_Date before Start_Date"
"Zero or Negative Sizes"	0	"Business logic violation"
"Future Start Dates"	0	"Start dates beyond current date"
*/

/*---------------------------------------------------------------
PHASE 2: POST-CLEANING VALIDATION (Run after Cohort_clean creation)
---------------------------------------------------------------*/

-- 2.1 Compare pre/post cleaning record counts
CREATE OR REPLACE VIEW cleaning_impact AS
SELECT 
    (SELECT total_records FROM baseline_metrics) as original_count,
    (SELECT COUNT(*) FROM cohort_clean) as cleaned_count,
    (SELECT COUNT(*) FROM cohort_clean) - (SELECT total_records FROM baseline_metrics) as records_removed,
    ROUND(100.0 * (SELECT COUNT(*) FROM cohort_clean) / (SELECT total_records FROM baseline_metrics), 2) as retention_percentage,
    
    -- Unique values comparison
    (SELECT unique_cohort_codes FROM baseline_metrics) as original_unique_codes,
    (SELECT COUNT(DISTINCT cohort_code) FROM cohort_clean) as cleaned_unique_codes,
    (SELECT COUNT(DISTINCT cohort_code) FROM cohort_clean) - (SELECT unique_cohort_codes FROM baseline_metrics) as unique_codes_change;

SELECT * FROM cleaning_impact;
/*
639	639	0	100.00	639	639	0
*/

-- 2.2 Validate your deduplication logic worked correctly
SELECT 
    'Deduplication Validation' as test_name,
    CASE 
        WHEN COUNT(*) = COUNT(DISTINCT cohort_code) THEN 'PASS - No duplicate Cohort_Codes'
        ELSE 'FAIL - Duplicates still exist'
    END as result,
    COUNT(*) as total_records,
    COUNT(DISTINCT cohort_code) as unique_codes,
    COUNT(*) - COUNT(DISTINCT cohort_code) as remaining_duplicates
FROM cohort_clean;

/*
"Deduplication Validation"	"PASS - No duplicate Cohort_Codes"	639	639	0
*/

-- 2.3 Validate data quality flags are working
SELECT 
    data_quality_flag,
    COUNT(*) as record_count,
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM cohort_clean), 2) as percentage
FROM cohort_clean
GROUP BY data_quality_flag
ORDER BY record_count DESC;
/*
"OK"	639	100.00
*/

-- 2.4 Validate size outlier detection
SELECT 
    size_outlier_flag,
    COUNT(*) as record_count,
    MIN(size) as min_size,
    MAX(size) as max_size,
    AVG(size) as avg_size,
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM cohort_clean), 2) as percentage
FROM cohort_clean
GROUP BY size_outlier_flag
ORDER BY record_count DESC;
/*
"Normal"	592	3	2500	842.5168918918918919	92.64
"High Outlier"	47	10000	100000	67446.808510638298	7.36
*/
/*---------------------------------------------------------------
PHASE 3: BUSINESS RULE VALIDATION
---------------------------------------------------------------*/



/*---------------------------------------------------------------
PHASE 4: STATISTICAL VALIDATION & OUTLIER ANALYSIS
---------------------------------------------------------------*/

-- 4.1 Validate your outlier detection methodology
WITH size_stats AS (
    SELECT 
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY size) AS Q1,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY size) AS Q3
    FROM cohort_clean
),
outlier_bounds AS (
    SELECT 
        Q1,
        Q3,
        Q1 - 1.5 * (Q3 - Q1) AS lower_bound,
        Q3 + 1.5 * (Q3 - Q1) AS upper_bound
    FROM size_stats
)
SELECT 
    'Outlier Detection Validation' as analysis_type,
    ob.Q1,
    ob.Q3,
    ob.lower_bound,
    ob.upper_bound,
    COUNT(*) FILTER (WHERE cc.size < ob.lower_bound) as actual_low_outliers,
    COUNT(*) FILTER (WHERE cc.size > ob.upper_bound) as actual_high_outliers,
    COUNT(*) FILTER (WHERE cc.size_outlier_flag = 'Low Outlier') as flagged_low_outliers,
    COUNT(*) FILTER (WHERE cc.size_outlier_flag = 'High Outlier') as flagged_high_outliers
FROM cohort_clean cc
CROSS JOIN outlier_bounds ob
GROUP BY ob.Q1, ob.Q3, ob.lower_bound, ob.upper_bound;
/*
"Outlier Detection Validation"	500	1500	-1000	3000	0	47	0 47
*/
-- 4.2 Size distribution analysis
SELECT 
    'Size Distribution' as metric,
    COUNT(*) as total_records,
    MIN(size) as minimum,
    PERCENTILE_CONT(0.10) WITHIN GROUP (ORDER BY size) as p10,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY size) as q1,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY size) as median,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY size) as q3,
    PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY size) as p90,
    MAX(size) as maximum,
    ROUND(AVG(size), 2) as mean,
    ROUND(STDDEV(size), 2) as std_dev
FROM cohort_clean;

/*
"Size Distribution"	639	3	200	500	800	1500	1600	100000 5741.42	20994.27
*/


/*---------------------------------------------------------------
PHASE 5: TEMPORAL ANALYSIS
---------------------------------------------------------------*/

-- 5.1 Cohort starts by year/month
SELECT 
    EXTRACT(YEAR FROM start_date) as start_year,
    EXTRACT(MONTH FROM start_date) as start_month,
    COUNT(*) as cohort_count,
    AVG(size) as avg_size,
    COUNT(*) FILTER (WHERE size_outlier_flag != 'Normal') as outlier_count
FROM cohort_clean
GROUP BY EXTRACT(YEAR FROM start_date), EXTRACT(MONTH FROM start_date)
ORDER BY start_year, start_month;
/* 
"start_year"	"start_month"	"cohort_count"	"avg_size"	"outlier_count"
2022	6	9	902.3333333333333333	0
2022	7	7	623.7142857142857143	0
2022	8	1	2500.0000000000000000	0
2022	9	10	963.0000000000000000	0
2022	10	20	55457.500000000000	11
2022	11	14	36478.857142857143	5
2022	12	1	100000.000000000000	1
2023	1	33	36518.303030303030	20
2023	2	10	200.0000000000000000	0
2023	3	26	710.7692307692307692	0
2023	4	29	665.5172413793103448	0
2023	5	13	338.4615384615384615	0
2023	6	33	361.6060606060606061	0
2023	7	20	447.5000000000000000	0
2023	8	16	11600.000000000000	9
2023	9	3	34000.000000000000	1
2023	10	4	315.0000000000000000	0
2023	11	4	800.0000000000000000	0
2023	12	11	668.0909090909090909	0
2024	1	29	852.1724137931034483	0
2024	2	24	825.0000000000000000	0
2024	3	24	845.9166666666666667	0
2024	4	23	521.6956521739130435	0
2024	5	11	1169.0909090909090909	0
2024	6	26	733.3846153846153846	0
2024	7	13	799.6153846153846154	0
2024	8	28	925.0000000000000000	0
2024	9	19	1205.2631578947368421	0
2024	10	25	1262.9600000000000000	0
2024	11	29	1000.0000000000000000	0
2024	12	23	1069.3478260869565217	0
2025	1	30	897.1000000000000000	0
2025	2	23	1039.2173913043478261	0
2025	3	20	1225.0000000000000000	0
2025	4	14	950.0000000000000000	0
2025	5	13	884.7692307692307692	0
2025	8	1	1500.0000000000000000	0
*/

-- 5.2 Check for seasonal patterns
SELECT 
    EXTRACT(MONTH FROM start_date) as month,
    TO_CHAR(start_date, 'Month') as month_name,
    COUNT(*) as cohort_count,
    AVG(size) as avg_size,
    AVG(EXTRACT(EPOCH FROM (end_date - start_date))/86400) as avg_duration_days
FROM cohort_clean
GROUP BY EXTRACT(MONTH FROM start_date), TO_CHAR(start_date, 'Month')
ORDER BY month;

/*1	"January  "	92	13660.108695652174	72.185940016103059576529783
2	"February "	57	801.7894736842105263	27.946312540610786231578947
3	"March    "	70	904.0285714285714286	50.8644179894179894
4	"April    "	66	675.7424242424242424	35.0238496071829405
5	"May      "	37	777.3513513513513514	92.4089089089089089
6	"June     "	68	575.3235294117647059	78.6574754901960784
7	"July     "	40	592.7750000000000000	32.916666666666666664074000
8	"August   "	46	4684.7826086956521739	77.2869363929146538
9	"September"	32	4204.0625000000000000	32.315393518518518531250000
10	"October  "	49	23305.795918367347	65.81490929705215419433
11	"November "	47	11551.148936170213	51.79186367218282111663
12	"December "	35	3769.8285714285714286	45.8609788359788360

*/
/*---------------------------------------------------------------
PHASE 6: SAMPLE VALIDATION (Quality Spot Checks)
---------------------------------------------------------------*/

-- 6.1 Random sample of cleaned data for manual review
SELECT 
    'Sample for Manual Review' as purpose,
    cohort_id,
    cohort_code,
    start_date,
    end_date,
    size,
    end_date - start_date as duration,
    data_quality_flag,
    size_outlier_flag
FROM cohort_clean
WHERE data_quality_flag = 'OK'  -- Focus on clean records
ORDER BY RANDOM()
LIMIT 20;

-- 6.2 Show examples of each data quality flag
SELECT 
    data_quality_flag,
    COUNT(*) as total_count,
    cohort_id,
    cohort_code,
    start_date,
    end_date,
    size
FROM (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY data_quality_flag ORDER BY cohort_code) as rn
    FROM cohort_clean
) ranked
WHERE rn <= 3  -- Show up to 3 examples of each flag
GROUP BY data_quality_flag, cohort_id, cohort_code, start_date, end_date, size
ORDER BY data_quality_flag, cohort_code;
-- "OK"	1	"Cohort#"	"B009549"	"2023-03-26 18:20:00"	"2023-04-30 20:00:00"	200
--"OK"	1	"Cohort#"	"B022097"	"2023-02-05 18:20:00"	"2023-03-05 18:33:20"	200
--"OK"	1	"Cohort#"	"B044U2W"	"2024-08-12 12:13:20"	"2024-09-12 12:40:00"	500

-- 6.3 Show examples of outliers
SELECT 
    size_outlier_flag,
    cohort_code,
    size,
    start_date,
    end_date,
    end_date - start_date as duration
FROM cohort_clean
WHERE size_outlier_flag != 'Normal'
ORDER BY size_outlier_flag, size
LIMIT 10;
-- "size_outlier_flag"	"cohort_code"	"size"	"start_date"	"end_date"	"duration"
--"High Outlier"	"B606140"	10000	"2023-01-08 20:53:20"	"2023-02-13 09:40:00"	"35 days 12:46:40"
--"High Outlier"	"B782342"	10000	"2023-01-15 22:20:00"	"2023-02-20 08:20:00"	"35 days 10:00:00"
--"High Outlier"	"B506731"	10000	"2023-01-15 22:20:00"	"2023-02-20 08:20:00"	"35 days 10:00:00"
--"High Outlier"	"B552375"	10000	"2023-01-08 20:53:20"	"2023-02-13 09:40:00"	"35 days 12:46:40"
--"High Outlier"	"B253018"	10000	"2023-01-15 22:20:00"	"2023-02-20 08:20:00"	"35 days 10:00:00"

/*---------------------------------------------------------------
PHASE 7: COMPREHENSIVE TEST SUITE
---------------------------------------------------------------*/

-- 7.1 Create comprehensive test results table
CREATE TABLE IF NOT EXISTS cohort_test_results (
    test_id SERIAL PRIMARY KEY,
    test_category VARCHAR(50),
    test_name VARCHAR(100),
    test_result VARCHAR(10),
    expected_result VARCHAR(10),
    actual_value INTEGER,
    expected_value INTEGER,
    pass_fail VARCHAR(4),
    test_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    notes TEXT
);



/*---------------------------------------------------------------
PHASE 8: FINAL VALIDATION REPORT
---------------------------------------------------------------*/

-- 8.1 Executive Summary
CREATE OR REPLACE VIEW final_validation_report AS
SELECT 
    'COHORT DATA VALIDATION SUMMARY' as report_title,
    (SELECT total_records FROM baseline_metrics) as original_records,
    (SELECT COUNT(*) FROM cohort_clean) as final_records,
    (SELECT COUNT(*) FROM cohort_clean WHERE data_quality_flag = 'OK') as clean_records,
    (SELECT COUNT(*) FROM cohort_clean WHERE size_outlier_flag != 'Normal') as outlier_records,
    ROUND(100.0 * (SELECT COUNT(*) FROM cohort_clean WHERE data_quality_flag = 'OK') / 
          (SELECT COUNT(*) FROM cohort_clean), 2) as clean_record_percentage,
    (SELECT COUNT(*) FROM cohort_test_results WHERE pass_fail = 'PASS') as tests_passed,
    (SELECT COUNT(*) FROM cohort_test_results WHERE pass_fail = 'FAIL') as tests_failed,
    CURRENT_TIMESTAMP as report_generated;

SELECT * FROM final_validation_report;
--"COHORT DATA VALIDATION SUMMARY"	639	639	639	47	100.00	0	0

-- 8.2 Detailed findings
SELECT 
    'Data Quality Flags' as finding_category,
    data_quality_flag as finding_detail,
    COUNT(*) as record_count,
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM cohort_clean), 2) as percentage
FROM cohort_clean
GROUP BY data_quality_flag

UNION ALL

SELECT 
    'Size Outliers' as finding_category,
    size_outlier_flag as finding_detail,
    COUNT(*) as record_count,
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM cohort_clean), 2) as percentage
FROM cohort_clean
GROUP BY size_outlier_flag

ORDER BY finding_category, record_count DESC;

-- "finding_category"	"finding_detail"	"record_count"	"percentage"
"Data Quality Flags"	"OK"	639	100.00
"Size Outliers"	"Normal"	592	92.64
"Size Outliers"	"High Outlier"	47	7.36



-- 8.3 Test Results Summary


/*---------------------------------------------------------------
USAGE NOTES
---------------------------------------------------------------*/
/*
EXECUTION ORDER:
1. Run your existing cohort data import and cleaning code first
2. Execute PHASE 1 (baseline metrics) - run once after cohort_raw creation
3. Execute PHASE 2-8 (validation) - run after cohort_clean creation

KEY VALIDATIONS:
- Confirms your deduplication worked (unique cohort_codes)
- Validates your data quality flags are working correctly  
- Confirms your outlier detection methodology
- Provides statistical validation of the cleaned dataset
- Tracks the impact of your cleaning process

CUSTOMIZATION:
- Adjust outlier detection thresholds if needed
- Add domain-specific business rules
- Modify date range validations based on your business context
*/

ALTER TABLE cohort_clean
ADD CONSTRAINT pk_cohort PRIMARY KEY (cohort_code);
