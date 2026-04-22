-- ============================================================
-- FINANCIAL FRAUD DETECTION & RISK ANALYSIS
-- Author: Yuvraj
-- Tool: PostgreSQL
-- Dataset: Kaggle Financial Transactions Dataset
-- Tables: tr_clean, cards_clean, users_clean
-- ============================================================


-- ============================================================
-- SECTION 1: DATABASE & TABLE SETUP
-- Creating the database and raw tables for data ingestion
-- ============================================================

-- 1.1 Create project database
CREATE DATABASE fraud_detection_project;

-- 1.2 Create raw transactions table (all columns as TEXT for safe import)
CREATE TABLE trn_raw (
    id TEXT,
    date TEXT,
    client_id TEXT,
    card_id TEXT,
    amount TEXT,
    use_chip TEXT,
    merchant_id TEXT,
    merchant_city TEXT,
    merchant_state TEXT,
    zip TEXT,
    mcc TEXT,
    errors TEXT
);

-- 1.3 Create raw users table
CREATE TABLE users_raw (
    id TEXT,
    current_age INT,
    retirement_age INT,
    birth_year INT,
    gender TEXT,
    address TEXT,
    latitude FLOAT,
    longitude FLOAT,
    per_capita_income TEXT,
    yearly_income TEXT,
    total_debt TEXT,
    credit_score INT,
    num_credit_cards INT
);

-- 1.4 Create raw cards table
CREATE TABLE cards_raw (
    id TEXT,
    client_id TEXT,
    card_brand TEXT,
    card_type TEXT,
    card_number TEXT,
    expires TEXT,
    cvv TEXT,
    has_chip TEXT,
    num_cards_issued TEXT,
    credit_limit TEXT,
    acct_open_date TEXT,
    year_pin_last_changed TEXT,
    card_on_dark_web TEXT
);


-- ============================================================
-- SECTION 2: DATA IMPORT
-- Loading CSVs into raw tables
-- ============================================================

COPY trn_raw FROM 'C:\Portfolio projects\fraud_detection\transactions_data.csv' DELIMITER ',' CSV HEADER;
COPY users_raw FROM 'C:\Portfolio projects\fraud_detection\users_data.csv' DELIMITER ',' CSV HEADER;
COPY cards_raw FROM 'C:\Portfolio projects\fraud_detection\cards_data.csv' DELIMITER ',' CSV HEADER;


-- ============================================================
-- SECTION 3: DATA VALIDATION
-- Checking for nulls, data types, and error distributions
-- ============================================================

-- 3.1 Row counts per table
SELECT COUNT(*) FROM trn_raw;
SELECT COUNT(*) FROM users_raw;
SELECT COUNT(*) FROM cards_raw;

-- 3.2 Check for non-numeric IDs in transactions
SELECT id FROM trn_raw WHERE id !~ '^[0-9]+$' LIMIT 10;

-- 3.3 Check for missing merchant city and state
SELECT 
    COUNT(*) FILTER (WHERE merchant_city IS NULL OR merchant_city = '') AS missing_city,
    COUNT(*) FILTER (WHERE merchant_state IS NULL OR merchant_state = '') AS missing_state
FROM trn_raw;

-- 3.4 Check error type distribution
SELECT errors, COUNT(*) AS frequency
FROM trn_raw
GROUP BY errors
ORDER BY frequency DESC;


-- ============================================================
-- SECTION 4: DATA CLEANING
-- Casting columns to correct data types and creating clean tables
-- ============================================================

-- 4.1 Create clean transactions table
CREATE TABLE tr_clean AS
SELECT
    CAST(id AS BIGINT) AS transaction_id,
    CAST(client_id AS INT) AS client_id,
    CAST(card_id AS INT) AS card_id,
    CAST(merchant_id AS INT) AS merchant_id,
    TO_TIMESTAMP(date, 'YYYY-MM-DD HH24:MI:SS') AS txn_dt_time,
    CAST(REPLACE(REPLACE(amount, '$', ''), ',', '') AS FLOAT) AS amount,
    use_chip,
    merchant_city,
    merchant_state,
    zip,
    CAST(mcc AS INT) AS mcc,
    CASE 
        WHEN errors IS NULL OR errors = '' THEN 0
        ELSE 1
    END AS has_error,
    errors
FROM trn_raw;

-- 4.2 Create clean users table
CREATE TABLE users_clean AS
SELECT
    CAST(id AS INT) AS client_id,
    current_age,
    retirement_age,
    birth_year,
    gender,
    address,
    latitude,
    longitude,
    CAST(REPLACE(REPLACE(per_capita_income, '$', ''), ',', '') AS FLOAT) AS per_capita_income,
    CAST(REPLACE(REPLACE(yearly_income, '$', ''), ',', '') AS FLOAT) AS yearly_income,
    CAST(REPLACE(REPLACE(total_debt, '$', ''), ',', '') AS FLOAT) AS total_debt,
    credit_score,
    num_credit_cards
FROM users_raw;

-- 4.3 Create clean cards table
CREATE TABLE cards_clean AS
SELECT
    CAST(id AS INT) AS card_id,
    CAST(client_id AS INT) AS client_id,
    card_brand,
    card_type,
    card_number,
    expires,
    CAST(cvv AS INT) AS cvv,
    has_chip,
    CAST(num_cards_issued AS INT) AS num_cards_issued,
    CAST(REPLACE(REPLACE(credit_limit, '$', ''), ',', '') AS FLOAT) AS credit_limit,
    acct_open_date,
    year_pin_last_changed,
    CASE 
        WHEN card_on_dark_web = 'Yes' THEN 1
        ELSE 0
    END AS is_compromised
FROM cards_raw;


-- ============================================================
-- SECTION 5: DATABASE EXPLORATION
-- Understanding the dataset before analysis
-- ============================================================

-- 5.1 Check distinct error types in transactions
SELECT errors, COUNT(*) 
FROM tr_clean 
GROUP BY errors 
ORDER BY COUNT(*) DESC;

-- 5.2 Check credit score range in users table
SELECT 
    MIN(credit_score) AS min_score,
    MAX(credit_score) AS max_score,
    AVG(credit_score) AS avg_score
FROM users_clean;

-- 5.3 Check if any cards are marked as compromised
SELECT is_compromised, COUNT(*) 
FROM cards_clean 
GROUP BY is_compromised;

-- 5.4 Check amount range in transactions
SELECT 
    MIN(amount) AS min_amt,
    MAX(amount) AS max_amt,
    AVG(amount) AS avg_amt
FROM tr_clean;

-- 5.5 Check sample address format in users table
SELECT address FROM users_clean LIMIT 5;


-- ============================================================
-- SECTION 6: FRAUD FLAG ENGINEERING
-- Creating the is_fraud column and applying detection signals
-- ============================================================

-- 6.1 Add is_fraud column to tr_clean (default = 0)
ALTER TABLE tr_clean ADD COLUMN is_fraud INTEGER DEFAULT 0;


-- ============================================================
-- SECTION 7: FRAUD DETECTION LOGIC
-- Multi-signal rule-based fraud flagging
--
-- Signal 1: Credential Mismatch Errors
--           Bad PIN, Bad CVV, Bad Card Number,
--           Bad Expiration, Bad Zipcode
--           (Excludes: Insufficient Balance, Technical Glitch)
--
-- Signal 2: Odd Hours + Any Error
--           Transactions between 12AM-5AM with any error
--
-- Signal 3: Behavioral Anomaly (User-Level Amount)
--           Amount > user's personal AVG + 3 * STDDEV (standalone)
--           Amount > user's personal AVG + 2 * STDDEV + late night
--
-- Note: is_compromised signal was evaluated but contributed
--       zero cases — no compromised cards in dataset
-- ============================================================

-- 7.1 Reset all fraud flags (use before rerunning logic)
UPDATE tr_clean SET is_fraud = 0;

-- 7.2 Apply Signal 1 & Signal 2: Credential errors + Odd hours
UPDATE tr_clean t
SET is_fraud = 1
FROM cards_clean c
WHERE t.card_id = c.card_id
AND (
    -- Signal 1a: Compromised card (evaluated — zero cases in dataset)
    c.is_compromised = 1

    -- Signal 1b: Credential mismatch errors only
    OR (
        t.has_error = 1
        AND (
            t.errors ILIKE '%Bad Card Number%'
            OR t.errors ILIKE '%Bad CVV%'
            OR t.errors ILIKE '%Bad Expiration%'
            OR t.errors ILIKE '%Bad PIN%'
            OR t.errors ILIKE '%Bad Zipcode%'
        )
    )

    -- Signal 2: Odd hours (12AM-5AM) + any error (not standalone)
    OR (
        EXTRACT(HOUR FROM t.txn_dt_time) BETWEEN 0 AND 5
        AND (
            c.is_compromised = 1
            OR t.has_error = 1
        )
    )
);

-- 7.3 Apply Signal 3: User-level behavioral anomaly
-- Calculate each user's personal spending average and stddev
-- Flag transactions far above their own normal pattern
WITH user_stats AS (
    SELECT 
        client_id,
        AVG(amount) AS avg_amount,
        STDDEV(amount) AS std_amount
    FROM tr_clean
    GROUP BY client_id
)
UPDATE tr_clean t
SET is_fraud = 1
FROM user_stats u
WHERE t.client_id = u.client_id
AND (
    -- Amount > personal AVG + 3 standard deviations (standalone fraud)
    t.amount > u.avg_amount + 3 * u.std_amount

    -- Amount > personal AVG + 2 standard deviations + late night (compounded)
    OR (
        t.amount > u.avg_amount + 2 * u.std_amount
        AND EXTRACT(HOUR FROM t.txn_dt_time) BETWEEN 0 AND 5
    )
);


-- ============================================================
-- SECTION 8: FRAUD FLAG VALIDATION
-- Verifying fraud counts and signal distribution
-- ============================================================

-- 8.1 Check total fraud vs non-fraud transaction counts
SELECT is_fraud, COUNT(*) 
FROM tr_clean 
GROUP BY is_fraud;

-- 8.2 Signal breakdown — which signal contributed how many fraud cases
SELECT 
    CASE 
        WHEN c.is_compromised = 1 
            AND EXTRACT(HOUR FROM t.txn_dt_time) BETWEEN 0 AND 5 
            THEN 'Compromised + Odd Hours'
        WHEN t.has_error = 1 
            AND EXTRACT(HOUR FROM t.txn_dt_time) BETWEEN 0 AND 5 
            THEN 'Error + Odd Hours'
        WHEN c.is_compromised = 1 
            THEN 'Compromised Card'
        WHEN t.has_error = 1 AND (
            t.errors ILIKE '%Bad CVV%' 
            OR t.errors ILIKE '%Bad PIN%' 
            OR t.errors ILIKE '%Bad Card Number%' 
            OR t.errors ILIKE '%Bad Expiration%'
            OR t.errors ILIKE '%Bad Zipcode%'
        ) THEN 'Credential Error'
        ELSE 'High Amount / Behavioral'
    END AS fraud_signal,
    COUNT(*) AS count
FROM tr_clean t
JOIN cards_clean c ON t.card_id = c.card_id
WHERE t.is_fraud = 1
GROUP BY fraud_signal
ORDER BY count DESC;

-- 8.3 Calculate global fraud threshold (for reference)
SELECT 
    AVG(amount) AS avg_amount,
    STDDEV(amount) AS std_amount,
    AVG(amount) + 3 * STDDEV(amount) AS fraud_threshold
FROM tr_clean;

-- 8.4 Fraud amount stats
SELECT 
    MIN(amount) AS min_fraud_amt,
    MAX(amount) AS max_fraud_amt,
    AVG(amount) AS avg_fraud_amt,
    SUM(amount) AS total_fraud_amt
FROM tr_clean
WHERE is_fraud = 1;


-- ============================================================
-- SECTION 9: EXPLORATORY ANALYSIS QUERIES
-- Supporting queries for Power BI dashboard insights
-- ============================================================

-- 9.1 Fraud cases by hour of day
SELECT 
    EXTRACT(HOUR FROM txn_dt_time) AS hour_of_day,
    COUNT(*) AS fraud_cases
FROM tr_clean
WHERE is_fraud = 1
GROUP BY hour_of_day
ORDER BY hour_of_day;

-- 9.2 Fraud cases by merchant state
SELECT 
    merchant_state,
    COUNT(*) AS fraud_cases
FROM tr_clean
WHERE is_fraud = 1
GROUP BY merchant_state
ORDER BY fraud_cases DESC;

-- 9.3 Fraud cases by merchant (top 10)
SELECT 
    merchant_id,
    COUNT(*) AS fraud_cases
FROM tr_clean
WHERE is_fraud = 1
GROUP BY merchant_id
ORDER BY fraud_cases DESC
LIMIT 10;

-- 9.4 Fraud cases by error type
SELECT 
    errors,
    COUNT(*) AS fraud_cases
FROM tr_clean
WHERE is_fraud = 1
AND errors IS NOT NULL
GROUP BY errors
ORDER BY fraud_cases DESC;

-- 9.5 Fraud cases by MCC (merchant category code) - top 10
SELECT 
    mcc,
    COUNT(*) AS fraud_cases
FROM tr_clean
WHERE is_fraud = 1
GROUP BY mcc
ORDER BY fraud_cases DESC
LIMIT 10;

-- 9.6 Fraud cases by month
SELECT 
    EXTRACT(MONTH FROM txn_dt_time) AS month,
    COUNT(*) AS fraud_cases
FROM tr_clean
WHERE is_fraud = 1
GROUP BY month
ORDER BY month;

-- 9.7 Fraud rate overall
SELECT 
    COUNT(*) AS total_transactions,
    SUM(is_fraud) AS fraud_cases,
    ROUND(SUM(is_fraud) * 100.0 / COUNT(*), 2) AS fraud_rate_pct
FROM tr_clean;

-- 9.8 Average credit score of fraud victims
SELECT AVG(u.credit_score) AS avg_credit_score_fraud_victims
FROM tr_clean t
JOIN users_clean u ON t.client_id = u.client_id
WHERE t.is_fraud = 1;

-- 9.9 Fraud cases by card brand
SELECT 
    c.card_brand,
    COUNT(*) AS fraud_cases
FROM tr_clean t
JOIN cards_clean c ON t.card_id = c.card_id
WHERE t.is_fraud = 1
GROUP BY c.card_brand
ORDER BY fraud_cases DESC;

-- 9.10 Fraud cases by chip usage type
SELECT 
    use_chip,
    COUNT(*) AS fraud_cases
FROM tr_clean
WHERE is_fraud = 1
GROUP BY use_chip
ORDER BY fraud_cases DESC;

-- 9.11 Verify join completeness (check for unmatched records)
SELECT COUNT(*) AS unmatched_records
FROM tr_clean t
LEFT JOIN users_clean u ON t.client_id = u.client_id
WHERE u.client_id IS NULL;


-- ============================================================
-- SECTION 10: DATA EXPORT
-- Exporting tables to CSV for Power BI
-- ============================================================

-- 10.1 Export main transactions table (with is_fraud column)
COPY tr_clean 
TO 'C:\Portfolio projects\fraud_detection\sql tables final\tr_clean.csv' 
DELIMITER ',' CSV HEADER;

-- 10.2 Export cards table
COPY cards_clean 
TO 'C:\Portfolio projects\fraud_detection\sql tables final\cards_clean.csv' 
DELIMITER ',' CSV HEADER;

-- 10.3 Export users table
COPY users_clean 
TO 'C:\Portfolio projects\fraud_detection\sql tables final\users_clean.csv' 
DELIMITER ',' CSV HEADER;

-- 10.4 Export fraud sample for scatter plot visualization (100K rows)
COPY (
    SELECT 
        t.client_id,
        t.amount,
        t.is_fraud,
        EXTRACT(HOUR FROM t.txn_dt_time) AS hour_of_day,
        u_avg.avg_amount AS user_avg_amount,
        u_avg.avg_amount + 3 * u_avg.std_amount AS fraud_threshold
    FROM tr_clean t
    JOIN (
        SELECT 
            client_id,
            AVG(amount) AS avg_amount,
            STDDEV(amount) AS std_amount
        FROM tr_clean
        GROUP BY client_id
    ) u_avg ON t.client_id = u_avg.client_id
    ORDER BY RANDOM()
    LIMIT 100000
) TO 'C:\Portfolio projects\fraud_detection\sql tables final\fraud_sample.csv' 
DELIMITER ',' CSV HEADER;

-- ============================================================
-- END OF SCRIPT
-- ============================================================
