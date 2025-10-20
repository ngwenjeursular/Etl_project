DROP TABLE IF EXISTS marketing_campaign_raw;
CREATE TABLE marketing_campaign_raw (
ad_account_name TEXT,
campaign_name TEXT,
delivery_status TEXT,
delivery_level TEXT,
reach BIGINT,
outbound_clicks BIGINT,
outbond_type BIGINT, -- typo from file, numeric values
result_type TEXT,
results BIGINT,
cost_per_result NUMERIC(12,2),
amount_spent_aed NUMERIC(12,2),
cpc_cost_per_link_click NUMERIC(12,2),
reporting_starts DATE
);

COPY marketing_campaign_raw
FROM 'C:/temp/marketing_campaign.csv'
DELIMITER ','
CSV HEADER;
/* ============================================================
[OVERVIEW OF THE TABLE]
============================================================ */

SELECT COUNT(*) FROM marketing_campaign_raw; -- 141 RECORDS
SELECT * FROM marketing_campaign_raw;
/* ==========================================================
STEP 1- DATA PROFILING (PostgreSQL)
Checks: Row count, Nulls per column, Duplicates, Basic stats
========================================================== */
-- 1. Row count
SELECT COUNT(*) AS total_rows
FROM marketing_campaign_raw; -- 141 RECORDS
-- 2. Null counts per column (cast to text to avoid type mismatch)
SELECT
column_name,
COUNT(*) FILTER (WHERE t.column_val IS NULL OR t.column_val = '') AS null_count
FROM marketing_campaign_raw
CROSS JOIN LATERAL (VALUES
('ad_account_name', ad_account_name::TEXT),
('campaign_name', campaign_name::TEXT),
('delivery_status', delivery_status::TEXT),
('delivery_level', delivery_level::TEXT),
('reach', reach::TEXT),
('outbound_clicks', outbound_clicks::TEXT),
('outbond_type', outbond_type::TEXT),
('result_type', result_type::TEXT),
('results', results::TEXT),
('cost_per_result', cost_per_result::TEXT),
('amount_spent_aed', amount_spent_aed::TEXT),
('cpc_cost_per_link_click', cpc_cost_per_link_click::TEXT),
('reporting_starts', reporting_starts::TEXT)
) AS t(column_name, column_val)
GROUP BY column_name
ORDER BY null_count DESC;

-- 3. Duplicate check
-- Assuming ad_account_name + campaign_name + reporting_starts should be unique
SELECT
ad_account_name, campaign_name, reporting_starts,
COUNT(*) AS dup_count
FROM marketing_campaign_raw
GROUP BY ad_account_name, campaign_name, reporting_starts
HAVING COUNT(*) > 1;


SELECT
ad_account_name,
COUNT(*) AS dup_count
FROM marketing_campaign_raw
GROUP BY ad_account_name
HAVING COUNT(*) > 1;
-- "Brand Awareness" FOUND 26 Duplicates
-- "SLU" FOUND 91 Duplicates
-- "RIT" FOUND 24 Duplicates
SELECT
campaign_name,
COUNT(*) AS dup_count
FROM marketing_campaign_raw
GROUP BY campaign_name
HAVING COUNT(*) > 1;


-- [null] found 2 duplicates -- "EVENT: Social Impact Initiative" found 2 duplicates -- "Digital Marketing Intern " found 2 duplicates -- "Dec | Materclasses | Block Chain Essentials Masterclass" -- "AeroFlow Challenge" -- "Project Management Associate Intern " found 2 duplicates 
SELECT 
reporting_starts, 
COUNT(*) AS dup_count 
FROM marketing_campaign_raw 
GROUP BY reporting_starts 
HAVING COUNT(*) > 1; -- had 141 duplicates for "2023-01-01" -- Basic descriptive statistics for numeric columns 


SELECT 
'reach' AS column_name, 
MIN(reach) AS min_val, 
MAX(reach) AS max_val, 
AVG(reach) AS avg_val, 
found 2 duplicates 
found 2 duplicates 
reporting_starts 
PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY reach) AS median_val, 
STDDEV_POP(reach) AS stddev_val 
FROM marketing_campaign_raw 
UNION ALL
SELECT 
'outbound_clicks',  
MIN(outbound_clicks),  
MAX(outbound_clicks),  
AVG(outbound_clicks), 
PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY outbound_clicks), 
STDDEV_POP(outbound_clicks) 
FROM marketing_campaign_raw 
UNION ALL 
SELECT 
'outbond_type',  
MIN(outbond_type),  
MAX(outbond_type),  
AVG(outbond_type), 
PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY outbond_type), 
STDDEV_POP(outbond_type) 
FROM marketing_campaign_raw 
UNION ALL 
SELECT 
'results',  
MIN(results),  
MAX(results),  
AVG(results), 
PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY results), 
STDDEV_POP(results) 
FROM marketing_campaign_raw 
UNION ALL 
SELECT 
'cost_per_result',  
MIN(cost_per_result),  
MAX(cost_per_result),  
AVG(cost_per_result), 
PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY cost_per_result), 
STDDEV_POP(cost_per_result) 
FROM marketing_campaign_raw 
UNION ALL 
SELECT 
'cpc_cost_per_link_click',  
MIN(cpc_cost_per_link_click),  
MAX(cpc_cost_per_link_click),  
AVG(cpc_cost_per_link_click), 
PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY cpc_cost_per_link_click), 
STDDEV_POP(cpc_cost_per_link_click) 
FROM marketing_campaign_raw;



-- IQR-based outlier detection 
WITH stats AS ( 
SELECT 
PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY reach) AS q1_reach, 
PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY reach) AS q3_reach, 
PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY outbound_clicks) AS 
q1_outbound_clicks, 
PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY outbound_clicks) AS 
q3_outbound_clicks, 
PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY results) AS q1_results, 
PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY results) AS q3_results, 
PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY cost_per_result) AS q1_cpr, 
PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY cost_per_result) AS q3_cpr, 
PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY cpc_cost_per_link_click) AS q1_cpc, 
PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY cpc_cost_per_link_click) AS q3_cpc 
FROM marketing_campaign_raw 
) 
SELECT 
SUM(CASE WHEN reach < q1_reach- 1.5 * (q3_reach- q1_reach) THEN 1 
WHEN reach > q3_reach + 1.5 * (q3_reach- q1_reach) THEN 1 ELSE 0 END) AS 
reach_outliers, 
SUM(CASE WHEN outbound_clicks < q1_outbound_clicks- 1.5 * (q3_outbound_clicks- 
q1_outbound_clicks) THEN 1 
WHEN outbound_clicks > q3_outbound_clicks + 1.5 * (q3_outbound_clicks- 
q1_outbound_clicks) THEN 1 ELSE 0 END) AS outbound_clicks_outliers, 
SUM(CASE WHEN results < q1_results- 1.5 * (q3_results- q1_results) THEN 1 
WHEN results > q3_results + 1.5 * (q3_results- q1_results) THEN 1 ELSE 0 END) AS 
results_outliers, 
SUM(CASE WHEN cost_per_result < q1_cpr- 1.5 * (q3_cpr- q1_cpr) THEN 1 
WHEN cost_per_result > q3_cpr + 1.5 * (q3_cpr- q1_cpr) THEN 1 ELSE 0 END) AS 
cost_per_result_outliers, 
SUM(CASE WHEN cpc_cost_per_link_click < q1_cpc- 1.5 * (q3_cpc- q1_cpc) THEN 1 
WHEN cpc_cost_per_link_click > q3_cpc + 1.5 * (q3_cpc- q1_cpc) THEN 1 ELSE 0 END) AS 
cpc_outliers 
FROM marketing_campaign_raw, stats;


-- reach has 26 outliers -- coutbound_clicks had 19 outliers -- resuts has 24 outliers -- cost_per_result has 5 -- cpc has 9 
 
  
 /* ========================================================== 
 STEP 2- CLEANING & TRANSFORMATION 
 Create marketing_campaign_clean from marketing_campaign_raw 
 ========================================================== */

 DROP TABLE IF EXISTS marketing_campaign_clean; 
  
CREATE TABLE marketing_campaign_clean AS 
WITH ranked AS ( 
    SELECT 
        *, 
        ROW_NUMBER() OVER ( 
            PARTITION BY ad_account_name, campaign_name, reporting_starts 
            ORDER BY reporting_starts DESC 
        ) AS rn 
    FROM marketing_campaign_raw 
) 
SELECT 
    ad_account_name, 
    campaign_name, 
    INITCAP(TRIM(delivery_status)) AS delivery_status, 
    INITCAP(TRIM(delivery_level)) AS delivery_level, 
    COALESCE(reach, 0) AS reach, 
    COALESCE(outbound_clicks, 0) AS outbound_clicks, 
    outbond_type, 
    INITCAP(TRIM(result_type)) AS result_type, 
    COALESCE(results, 0) AS results, 
    cost_per_result, 
    amount_spent_aed, 
    cpc_cost_per_link_click, 
    reporting_starts, 
 
    -- Null flags 
    CASE WHEN reach IS NULL THEN 1 ELSE 0 END AS flag_null_reach, 
    CASE WHEN outbound_clicks IS NULL THEN 1 ELSE 0 END AS flag_null_outbound_clicks, 
    CASE WHEN results IS NULL THEN 1 ELSE 0 END AS flag_null_results, 
 
    -- Outlier flags (IQR method) 
    CASE 
        WHEN reach < q_reach.q1 - 1.5 * (q_reach.q3 - q_reach.q1) 
          OR reach > q_reach.q3 + 1.5 * (q_reach.q3 - q_reach.q1) 
        THEN 1 ELSE 0 
    END AS flag_outlier_reach, 
 
    CASE 
        WHEN outbound_clicks < q_clicks.q1 - 1.5 * (q_clicks.q3 - q_clicks.q1) 
          OR outbound_clicks > q_clicks.q3 + 1.5 * (q_clicks.q3 - q_clicks.q1) 
        THEN 1 ELSE 0 
    END AS flag_outlier_outbound_clicks 
FROM ranked 
 -- Join IQR stats for outlier detection 
CROSS JOIN ( 
    SELECT 
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY reach) AS q1, 
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY reach) AS q3 
    FROM marketing_campaign_raw 
) q_reach 
CROSS JOIN ( 
    SELECT 
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY outbound_clicks) AS q1, 
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY outbound_clicks) AS q3 
    FROM marketing_campaign_raw 
) q_clicks 
 
WHERE rn = 1;  -- keep only latest per group if want to keep all records in the clean table then 
--we can just remove 'WHERE rn = 1' from the query. 
 
 -- Preview cleaned dataset 
 SELECT * FROM marketing_campaign_clean;



  /* ========================================================== 
 STEP 3- DATA QUALITY REPORT 
 ========================================================== */ 
 -- 1. Row Counts 
  
 SELECT 
 (SELECT COUNT(*) FROM marketing_campaign_raw) AS raw_count, 
 (SELECT COUNT(*) FROM marketing_campaign_clean) AS clean_count; 
 
 -- raw_count is 141 where clean count is 137 as it contains only latest records per group 
 
 
  
 -- 2. Duplicates check (should be zero after cleaning) 
  
 SELECT ad_account_name, campaign_name, reporting_starts, COUNT(*) 
 FROM marketing_campaign_clean 
 GROUP BY ad_account_name, campaign_name, reporting_starts 
 HAVING COUNT(*) > 1; 
 -- 0 duplicates found after cleaning


 -- 3. Missing values by column 
  
 SELECT 
 SUM(CASE WHEN reach IS NULL THEN 1 ELSE 0 END) AS null_reach, 
 SUM(CASE WHEN outbound_clicks IS NULL THEN 1 ELSE 0 END) AS null_outbound_clicks, 
 SUM(CASE WHEN results IS NULL THEN 1 ELSE 0 END) AS null_results, 
 SUM(CASE WHEN cost_per_result IS NULL THEN 1 ELSE 0 END) AS null_cost_per_result 
 FROM marketing_campaign_clean; 
 -- found 0 missing values 
  
 -- 4. Outlier counts (based on flags created in cleaning step) 
  
 SELECT 
 SUM(flag_outlier_reach) AS outliers_reach, 
 SUM(flag_outlier_outbound_clicks) AS outliers_outbound_clicks 
 FROM marketing_campaign_clean; 
 
  
 -- 5. Summary statistics for key numeric fields 
  
 SELECT 
 'reach' AS metric, 
 MIN(reach) AS min_val, 
 MAX(reach) AS max_val, 
 AVG(reach) AS avg_val, 
 PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY reach) AS median_val 
 FROM marketing_campaign_clean 
 UNION ALL 
 SELECT 
 'outbound_clicks', 
 MIN(outbound_clicks), 
 MAX(outbound_clicks), 
 AVG(outbound_clicks), 
PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY outbound_clicks) 
FROM marketing_campaign_clean 
UNION ALL 
SELECT 
'results', 
MIN(results), 
MAX(results), 
AVG(results), 
PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY results) 
FROM marketing_campaign_clean;



SELECT * FROM marketing_campaign_clean;
 