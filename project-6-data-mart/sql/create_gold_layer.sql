-- Project 6: Self-Service Stars Analytics Data Mart
-- Script: create_gold_layer.sql
-- Description: Creates the "Gold" layer views for business analysts
-- Security: Implements Authorized Views and Row-Level Security (RLS)

-- 1. Create Fact Table: Measure Performance
-- Granularity: Member-Month-Measure
CREATE OR REPLACE TABLE `project_6_mart.fact_measure_performance`
PARTITION BY DATE(measurement_date)
CLUSTER BY plan_id, measure_id
AS
SELECT
    m.member_id,
    m.plan_id,
    m.provider_id,
    s.measure_id,
    s.measurement_date,
    s.numerator_flag,   -- 1 = Compliant, 0 = Non-Compliant
    s.denominator_flag, -- 1 = Eligible
    s.exclusion_flag    -- 1 = Excluded (Hospice, etc.)
FROM `project_1_stars.members` m
JOIN `project_1_stars.measure_scores` s ON m.member_id = s.member_id;

-- 2. Create Dimension: Members (De-identified for Analysts)
CREATE OR REPLACE VIEW `project_6_mart.dim_members_analyst` AS
SELECT
    member_id, -- Tokenized ID
    plan_id,
    gender,
    -- Age Banding (Privacy)
    CASE 
        WHEN DATE_DIFF(CURRENT_DATE(), dob, YEAR) BETWEEN 65 AND 69 THEN '65-69'
        WHEN DATE_DIFF(CURRENT_DATE(), dob, YEAR) BETWEEN 70 AND 74 THEN '70-74'
        ELSE '75+' 
    END as age_band,
    enrollment_start_date,
    status
FROM `project_1_stars.members`;

-- 3. Row-Level Security (RLS) Policy
-- Scenario: Analysts can only see data for Plans they are assigned to.
-- Create a mapping table for access control
CREATE OR REPLACE TABLE `project_6_mart.access_control` (
    user_email STRING,
    allowed_plan_id STRING
);

-- Insert mock access rules
INSERT INTO `project_6_mart.access_control` VALUES 
('analyst_a@cvshealth.com', 'H1001'),
('analyst_b@cvshealth.com', 'H1002');

-- Create the Secured View
CREATE OR REPLACE VIEW `project_6_mart.fact_performance_secured` AS
SELECT f.*
FROM `project_6_mart.fact_measure_performance` f
JOIN `project_6_mart.access_control` ac 
  ON f.plan_id = ac.allowed_plan_id
WHERE ac.user_email = SESSION_USER(); -- Filters based on who is running the query

-- 4. Analyst "Cheat Sheet" Query
-- Example: "What is the current PDC rate for Plan H1001?"
/*
SELECT 
    measure_id,
    COUNTIF(numerator_flag = 1) / COUNTIF(denominator_flag = 1) as current_rate
FROM `project_6_mart.fact_performance_secured`
WHERE plan_id = 'H1001'
AND measurement_date = '2023-10-01'
GROUP BY measure_id;
*/
