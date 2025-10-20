DROP TABLE IF EXISTS learner_raw;


CREATE TABLE learner_raw (
    learner_id   TEXT,  -- likely unique identifier
    country      Varchar(50),
    degree      Varchar(100),
    institution  TEXT,
    major        TEXT
);

COPY learner_raw
FROM 'C:/temp/Learner_Raw.csv'
DELIMITER ','
CSV HEADER;



SELECT COUNT(*) FROM learner_raw;
SELECT * FROM learner_raw LIMIT 10;
-- returns 129259

-- Missing Values per Column
SELECT
    COUNT(*) FILTER (WHERE learner_id IS NULL) AS missing_learner_id,
    COUNT(*) FILTER (WHERE country IS NULL)    AS missing_country,
    COUNT(*) FILTER (WHERE degree IS NULL)     AS missing_degree,
    COUNT(*) FILTER (WHERE institution IS NULL) AS missing_institution,
    COUNT(*) FILTER (WHERE major IS NULL)      AS missing_major
FROM learner_raw;

-- catch fake nulls
SELECT
    COUNT(*) FILTER (WHERE learner_id ILIKE 'null' OR learner_id IS NULL) AS missing_learner_id,
    COUNT(*) FILTER (WHERE country ILIKE 'null' OR country IS NULL) AS missing_country,
    COUNT(*) FILTER (WHERE degree ILIKE 'null' OR degree IS NULL) AS missing_degree,
    COUNT(*) FILTER (WHERE institution ILIKE 'null' OR institution IS NULL) AS missing_institution,
    COUNT(*) FILTER (WHERE major ILIKE 'null' OR major IS NULL) AS missing_major
FROM learner_raw;

SELECT DISTINCT country FROM learner_raw ORDER BY country;
SELECT DISTINCT degree FROM learner_raw ORDER BY degree;

-- Cleaning + Loading
-- 1️ Create the clean table

DROP TABLE IF EXISTS learner_clean;
CREATE TABLE learner_clean AS
SELECT DISTINCT ON (learner_id)
    NULLIF(TRIM(learner_id), 'NULL') AS learner_id,

    COALESCE(INITCAP(NULLIF(TRIM(country), 'NULL')), 'Unknown') AS country,
    COALESCE(INITCAP(NULLIF(TRIM(degree), 'NULL')), 'Unknown') AS degree,
    COALESCE(INITCAP(NULLIF(TRIM(institution), 'NULL')), 'Unknown') AS institution,
    COALESCE(INITCAP(NULLIF(TRIM(major), 'NULL')), 'Unknown') AS major

FROM learner_raw;

-- 2️ Remove duplicates by keeping only the first occurrence
DELETE FROM learner_clean a
USING learner_clean b
WHERE a.ctid < b.ctid
  AND a.learner_id = b.learner_id;

-- 2️ Duplicate check
SELECT learner_id, COUNT(*) AS duplicate_count
FROM learner_clean
GROUP BY learner_id
HAVING COUNT(*) > 1;
-- 3️ (Optional) Validate country names against an ISO country list
-- Example: Remove entries with invalid country names
-- DELETE FROM learner_clean
-- WHERE country IS NOT NULL AND country NOT IN (SELECT country_name FROM country_reference);

-- 4️ Add Primary Key Constraint
ALTER TABLE learner_clean
ADD CONSTRAINT pk_learner PRIMARY KEY (learner_id);

-- Post-Clean Data Quality Report
-- 1️ Missing values count per column

SELECT COUNT(*) FROM learner_clean;
SELECT COUNT(*) FROM learner_raw;
SELECT * FROM learner_clean LIMIT 10;



-- 3️ Country format check (should be title case, no all-caps or all-lowercase)
SELECT country
FROM learner_clean
WHERE country <> INITCAP(country)
  AND country IS NOT NULL;

-- 4️ Row count comparison before vs. after cleaning
SELECT 
    (SELECT COUNT(*) FROM learner_raw) AS raw_count,
    (SELECT COUNT(*) FROM learner_clean) AS clean_count;

-- 5️ Unique learner_id check
SELECT COUNT(DISTINCT learner_id) AS unique_ids,
       COUNT(*) AS total_rows
FROM learner_clean;

-- Categorical Value Distribution / Frequency Outliers
-- 1️ learner_id distribution (should ideally be unique)
SELECT learner_id, COUNT(*) AS freq
FROM learner_raw
GROUP BY learner_id
ORDER BY freq DESC;

-- 2️ country distribution
SELECT country, COUNT(*) AS freq
FROM learner_raw
GROUP BY country
ORDER BY freq DESC;

-- 3️ degree distribution
SELECT degree, COUNT(*) AS freq
FROM learner_raw
GROUP BY degree
ORDER BY freq DESC;

-- 4️ institution distribution
SELECT institution, COUNT(*) AS freq
FROM learner_raw
GROUP BY institution
ORDER BY freq DESC;

-- 5 major distribution
SELECT major, COUNT(*) AS freq
FROM learner_raw
GROUP BY major
ORDER BY freq DESC;



-- Categorical Distributions in One Table
SELECT 'learner_id' AS column_name, learner_id AS value, COUNT(*) AS freq
FROM learner_raw
GROUP BY learner_id

UNION ALL

SELECT 'country' AS column_name, country AS value, COUNT(*) AS freq
FROM learner_raw
GROUP BY country

UNION ALL

SELECT 'degree' AS column_name, degree AS value, COUNT(*) AS freq
FROM learner_raw
GROUP BY degree

UNION ALL

SELECT 'institution' AS column_name, institution AS value, COUNT(*) AS freq
FROM learner_raw
GROUP BY institution

UNION ALL

SELECT 'major' AS column_name, major AS value, COUNT(*) AS freq
FROM learner_raw
GROUP BY major

ORDER BY column_name, freq DESC;



SELECT 
    (SELECT COUNT(*) FROM learner_raw) AS raw_count,
    (SELECT COUNT(*) FROM learner_clean) AS clean_count;

SELECT * FROM learner_clean LIMIT 30;