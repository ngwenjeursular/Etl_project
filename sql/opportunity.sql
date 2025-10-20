DROP TABLE IF EXISTS opportunity_raw; 

/*------------------------------------------------------------------------------------------------------------------------------- 
[TABLE CREATION BASED ON CSV STRUCTURE] ------------------------------------------------------------------------------------------------------------------------------
*/ 
CREATE TABLE opportunity_raw( 
opportunity_id TEXT, 
opportunity_name TEXT, 
category VARCHAR(50), 
opportunity_code VARCHAR(50), 
tracking_questions TEXT 
); 

COPY opportunity_raw
FROM 'C:/temp/Opportunity_Raw.csv'
DELIMITER ','
CSV HEADER;


/*------------------------------------------------------------------------------------------------------------------------------- 
[OVERVIEW OF THE TABLE] 
------------------------------------------------------------------------------------------------------------------------------
*/ 
SELECT * FROM opportunity_raw; -- Row count 
SELECT COUNT(*) FROM opportunity_raw; 
/*------------------------------------------------------------------------------------------------------------------------------- 
[CHECKING DATA TYPES & MISSING/NULL VALUES] ------------------------------------------------------------------------------------------------------------------------------
*/ -- Check data types from system catalog 
SELECT *, data_type 
FROM information_schema.columns 
WHERE table_name = 'opportunity_raw'; -- Missing values per column 
SELECT 
COUNT(*) AS total_rows, 
COUNT(*) FILTER (WHERE opportunity_id IS NULL) AS opportunity_id_nulls, 
COUNT(*) FILTER (WHERE opportunity_id = ') AS opportunity_id_empty, 
COUNT(*) FILTER (WHERE opportunity_id ILIKE 'NULL') AS opportunity_id_literal_null, 
COUNT(*) FILTER (WHERE opportunity_name IS NULL) AS opportunity_name_nulls, 
COUNT(*) FILTER (WHERE opportunity_name = ') AS opportunity_name_empty, 
COUNT(*) FILTER (WHERE opportunity_name ILIKE 'NULL') AS opportunity_name_literal_null 
, 
COUNT(*) FILTER (WHERE category IS NULL) AS category_nulls, 
COUNT(*) FILTER (WHERE category = ') AS category_empty, 
COUNT(*) FILTER (WHERE category ILIKE 'NULL') AS category_literal_null, 
COUNT(*) FILTER (WHERE opportunity_code IS NULL) AS opportunity_code_nulls, 
COUNT(*) FILTER (WHERE opportunity_code = ') AS opportunity_code_empty, 
COUNT(*) FILTER (WHERE opportunity_code ILIKE 'NULL') AS opportunity_code_literal_null , 
COUNT(*) FILTER (WHERE tracking_questions IS NULL) AS tracking_questions_nulls, 
COUNT(*) FILTER (WHERE tracking_questions = ILIKE 'NULL') AS tracking_questions_empty, 
COUNT(*) FILTER (WHERE tracking_questions ILIKE 'NULL') AS 
tracking_questions_literal_null 
FROM opportunity_raw;

-- MISSING VALUES PER COLUMN
SELECT
    COUNT(*) AS total_rows,

    -- opportunity_id
    COUNT(*) FILTER (WHERE opportunity_id IS NULL) AS opportunity_id_nulls,
    COUNT(*) FILTER (WHERE opportunity_id = '') AS opportunity_id_empty,
    COUNT(*) FILTER (WHERE opportunity_id ILIKE 'NULL') AS opportunity_id_literal_null,

    -- opportunity_name
    COUNT(*) FILTER (WHERE opportunity_name IS NULL) AS opportunity_name_nulls,
    COUNT(*) FILTER (WHERE opportunity_name = '') AS opportunity_name_empty,
    COUNT(*) FILTER (WHERE opportunity_name ILIKE 'NULL') AS opportunity_name_literal_null,

    -- category
    COUNT(*) FILTER (WHERE category IS NULL) AS category_nulls,
    COUNT(*) FILTER (WHERE category = '') AS category_empty,
    COUNT(*) FILTER (WHERE category ILIKE 'NULL') AS category_literal_null,

    -- opportunity_code
    COUNT(*) FILTER (WHERE opportunity_code IS NULL) AS opportunity_code_nulls,
    COUNT(*) FILTER (WHERE opportunity_code = '') AS opportunity_code_empty,
    COUNT(*) FILTER (WHERE opportunity_code ILIKE 'NULL') AS opportunity_code_literal_null,

    -- tracking_questions
    COUNT(*) FILTER (WHERE tracking_questions IS NULL) AS tracking_questions_nulls,
    COUNT(*) FILTER (WHERE tracking_questions = '') AS tracking_questions_empty,
    COUNT(*) FILTER (WHERE tracking_questions ILIKE 'NULL') AS tracking_questions_literal_null

FROM opportunity_raw;

/*------------------------------------------------------------------------------------------------------------------------------- 
[CHECKING DUPLICATES] ------------------------------------------------------------------------------------------------------------------------------
*/ -- Check duplicates per row 
SELECT opportunity_id, opportunity_name, category, opportunity_code, tracking_questions, 
COUNT(*) 
FROM opportunity_raw 
GROUP BY opportunity_id, opportunity_name, category, opportunity_code, tracking_questions 
HAVING COUNT(*) > 1; -- Duplicates by opportunity_id 
SELECT opportunity_id, COUNT(*) 
FROM opportunity_raw 
GROUP BY opportunity_id 
HAVING COUNT(*) > 1; 
/*------------------------------------------------------------------------------------------------------------------------------- 
[CREATING A CLEAN TABLE] ------------------------------------------------------------------------------------------------------------------------------
*/ 
DROP TABLE IF EXISTS opportunity_clean;

CREATE TABLE opportunity_clean AS 
WITH ranked AS ( 
SELECT *, 
ROW_NUMBER() OVER ( 
PARTITION BY opportunity_id 
ORDER BY opportunity_name NULLS LAST 
) AS rn 
FROM opportunity_raw 
) 
SELECT 
opportunity_id, 
COALESCE(opportunity_name, 'Unknown') AS 
opportunity_name, 
COALESCE(category, 'Unknown') AS category, opportunity_code, 
CASE 
WHEN tracking_questions ILIKE 'NULL' OR 
tracking_questions = '' THEN NULL 
ELSE tracking_questions 
END AS tracking_questions 
FROM ranked 
WHERE rn = 1; 

-- ADDING PRIMARY KEY 
ALTER TABLE opportunity_clean 
ADD CONSTRAINT pk_opportunity PRIMARY KEY (opportunity_id);

/*------------------------------------------------------------------------------------------------------------------------------- 
[CHECKING CLEAN TABLE] ------------------------------------------------------------------------------------------------------------------------------
*/ -- Missing values in clean table 
SELECT 
COUNT(*) FILTER (WHERE opportunity_id IS NULL) AS opportunity_id_nulls, 
COUNT(*) FILTER (WHERE opportunity_name IS NULL) AS opportunity_name_nulls, 
COUNT(*) FILTER (WHERE category IS NULL) AS category_nulls, 
COUNT(*) FILTER (WHERE opportunity_code IS NULL) AS opportunity_code_nulls, 
COUNT(*) FILTER (WHERE tracking_questions IS NULL) AS tracking_questions_nulls, 
COUNT(*) AS total_rows 
FROM opportunity_clean; -- Percentage of missing values 
SELECT 
ROUND(100.0 * COUNT(*) FILTER (WHERE opportunity_id IS NULL) / COUNT(*), 2) AS 
pct_opportunity_id_nulls, 
ROUND(100.0 * COUNT(*) FILTER (WHERE opportunity_name IS NULL) / COUNT(*), 2) AS 
pct_opportunity_name_nulls, 
ROUND(100.0 * COUNT(*) FILTER (WHERE category IS NULL) / COUNT(*), 2) AS 
pct_category_nulls, 
ROUND(100.0 * COUNT(*) FILTER (WHERE opportunity_code IS NULL) / COUNT(*), 2) AS 
pct_opportunity_code_nulls, 
ROUND(100.0 * COUNT(*) FILTER (WHERE tracking_questions IS NULL) / COUNT(*), 2) AS 
pct_tracking_questions_nulls --36.90% nulls 
FROM opportunity_clean;


-- Preview tables raw and clean 
SELECT * FROM opportunity_raw; 
SELECT * FROM opportunity_clean; -- Frequency distribution for categorical columns 
SELECT opportunity_id, COUNT(*) AS freq 
FROM opportunity_raw 
GROUP BY opportunity_id 
ORDER BY freq DESC; 
SELECT opportunity_name, COUNT(*) AS freq 
FROM opportunity_raw 
GROUP BY opportunity_name 
ORDER BY freq DESC; 
SELECT category, COUNT(*) AS freq 
FROM opportunity_raw 
GROUP BY category 
ORDER BY freq DESC; 
SELECT opportunity_code, COUNT(*) AS freq 
FROM opportunity_raw 
GROUP BY opportunity_code 
ORDER BY freq DESC; 
SELECT tracking_questions, COUNT(*) AS freq 
FROM opportunity_raw 
GROUP BY tracking_questions 
ORDER BY freq DESC;
