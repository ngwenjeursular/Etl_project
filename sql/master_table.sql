DROP TABLE IF EXISTS master_table;

CREATE EXTENSION IF NOT EXISTS pg_trgm;

SELECT *
FROM opportunity_clean o
JOIN marketing_campaign_clean m
  ON similarity(o.opportunity_name, m.campaign_name) > 0.8;
  

CREATE TABLE master_table AS
SELECT 
    l.learner_id,
    l.country,
    l.degree AS learner_degree,
    l.institution AS learner_institution,
    cg.user_id,
    cg.email,
    cg.gender,
    cg.user_create_date,
    cg.user_last_modified_date,
    cg.birthdate,
    cg.city,
    cg.zip,
    cg.state,
    lo.enrollment_id,
    lo.assigned_cohort,
    lo.apply_date,
    lo.status,
    co.cohort_id,
    co.cohort_code,
    co.start_date,
    co.end_date,
    co.size AS cohort_size,
    o.opportunity_id,
    o.opportunity_name,
    o.category,
    o.opportunity_code,
    o.tracking_questions,
    m.ad_account_name,
    m.campaign_name,
    m.delivery_status,
    m.delivery_level,
    m.reach,
    m.outbound_clicks,
    m.outbond_type as outbound_type, -- assuming it to be a typo
    m.result_type,
    m.results,
    m.cost_per_result,
    m.amount_spent_aed,
    m.cpc_cost_per_link_click,
    m.reporting_starts
FROM learner_clean l

-- strip 'Learner#' prefix and cast to uuid
LEFT JOIN cognito_clean cg
  ON SUBSTRING(l.learner_id FROM 9)::uuid = cg.user_id

LEFT JOIN learner_opportunity_clean lo
    ON l.learner_id::text = lo.learner_id


LEFT JOIN cohort_etl_clean co
    ON lo.assigned_cohort = co.cohort_code
    AND co.end_date::date >= CURRENT_DATE

    
LEFT JOIN opportunity_clean o
    ON lo.enrollment_id::text = o.opportunity_id
LEFT JOIN marketing_campaign_clean m
    ON SIMILARITY(o.opportunity_name, m.campaign_name) > 0.8;


-- overview of the table
select * from master_table

-- master table schema
SELECT column_name
FROM information_schema.columns
WHERE table_name = 'master_table';


-- detecting orphan records in the table

--Learners without Cohorts
SELECT l.*
FROM learner_clean l
LEFT JOIN learner_opportunity_clean lo 
       ON l.learner_id = lo.learner_id
WHERE lo.learner_id IS NULL;
-- Found 0 orphan records here.


--Cohorts not linked to any Learner
SELECT c.*
FROM cohort_etl_clean c
LEFT JOIN learner_opportunity_clean lo 
       ON c.cohort_code = lo.assigned_cohort
WHERE lo.assigned_cohort IS NULL;
-- Found 96 orphan records here

-- Opportunities with no Learner Enrollment
SELECT o.*
FROM opportunity_clean o
LEFT JOIN learner_opportunity_clean lo 
       ON lo.enrollment_id= o.opportunity_id 
WHERE lo.enrollment_id IS NULL;
-- Found 188 orphan records here

-- Learners in Master Table with missing Cognito account
SELECT l.*
FROM learner_clean l
LEFT JOIN cognito_clean cg 
       ON l.learner_id::text = cg.user_id::text
WHERE cg.user_id IS NULL;
-- Found 85 orphan records here (increased to 58051)

SELECT cg.user_id
FROM master_table l
LEFT JOIN cognito_clean cg ON l.learner_id::text = cg.user_id::text
WHERE cg.user_id IS NULL
  AND (l.country IS NOT NULL OR l.learner_degree IS NOT NULL OR l.learner_institution IS NOT NULL); -- 85 nulls in user_id

-- analysisng the nulls
SELECT l.learner_id, l.country, l.learner_degree, l.learner_institution
FROM master_table l
LEFT JOIN cognito_clean cg ON l.learner_id::text = cg.user_id::text
WHERE cg.user_id IS NULL
  AND (l.country IS NOT NULL OR l.learner_degree IS NOT NULL OR l.learner_institution IS NOT NULL);


SELECT l.learner_id, l.country, l.learner_degree, l.learner_institution, l.email
FROM master_table l
LEFT JOIN cognito_clean cg ON l.learner_id::text = cg.user_id::text
WHERE cg.user_id IS NULL
  AND (l.country IS NOT NULL OR l.learner_degree IS NOT NULL OR l.learner_institution IS NOT NULL OR l.email IS NOT NULL); -- found 85 null emails


-- counting reoccurances
SELECT 
    l.country,
    l.learner_degree,
    l.learner_institution,
    COUNT(*) as count
FROM master_table l
LEFT JOIN cognito_clean cg ON l.learner_id::text = cg.user_id::text
WHERE cg.user_id IS NULL
  AND (l.country IS NOT NULL OR l.learner_degree IS NOT NULL OR l.learner_institution IS NOT NULL)
GROUP BY 
    l.country,
    l.learner_degree,
    l.learner_institution
ORDER BY count DESC; -- 54 records reoccured


-- Opportunities with no matching Marketing Campaign
SELECT o.*
FROM opportunity_clean o
LEFT JOIN marketing_campaign_clean m
       ON o.opportunity_name = m.campaign_name
WHERE m.campaign_name IS NULL;
-- Found 187 orphan records here


