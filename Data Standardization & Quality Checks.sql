/* ============================================================================
   STEP 2: Data Standardization, Quality Checks & Clean Base View
   ============================================================================ */

-- 1. Standardize Date Formats across Fact & Dimension Tables
SET SQL_SAFE_UPDATES = 0;

UPDATE Dim_Date
SET date_key = STR_TO_DATE(date_key, '%Y-%m-%d');
ALTER TABLE Dim_Date MODIFY COLUMN date_key DATE;

UPDATE Budget_Target
SET month_start_date = STR_TO_DATE(month_start_date, '%Y-%m-%d');
ALTER TABLE Budget_Target MODIFY COLUMN month_start_date DATE;

UPDATE Raw_Transactions
SET transaction_date = STR_TO_DATE(transaction_date, '%Y-%m-%d');
ALTER TABLE Raw_Transactions MODIFY COLUMN transaction_date DATE;

SET SQL_SAFE_UPDATES = 1;

-- 2. Data Quality & Sanity Checks
-- Check Duplicate Transactions
SELECT transaction_id, COUNT(*) AS duplicate_count
FROM Raw_Transactions
GROUP BY transaction_id
HAVING COUNT(*) > 1;

-- Check NULL Values
SELECT * FROM Raw_Transactions
WHERE transaction_id IS NULL OR transaction_date IS NULL OR dept_id IS NULL 
   OR account_id IS NULL OR status IS NULL OR payment_mode IS NULL OR actual_amount IS NULL;

-- Check Blank Strings & Leading/Trailing Spaces
SELECT * FROM Raw_Transactions
WHERE TRIM(payment_mode) = '' OR TRIM(status) = ''
   OR payment_mode <> TRIM(payment_mode) OR status <> TRIM(status);

-- Check Zero or Negative Amounts
SELECT * FROM Raw_Transactions 
WHERE actual_amount <= 0;

-- Check Case Inconsistencies in Payment Mode
SELECT LOWER(TRIM(payment_mode)) AS clean_type 	
FROM Raw_Transactions 
GROUP BY LOWER(TRIM(payment_mode));

-- 3. Create Cleaned Base View (Deduplication & Standardization)
CREATE OR REPLACE VIEW vw_Clean_Transactions AS
WITH Cleaned_CTE AS (
    SELECT 
        TRIM(transaction_id) AS transaction_id,
        transaction_date,
        COALESCE(NULLIF(TRIM(dept_id), ''), 'UNASSIGNED') AS dept_id,
        account_id,
        COALESCE(actual_amount, 0) AS actual_amount,
        COALESCE(NULLIF(TRIM(UPPER(payment_mode)), ''), 'OTHER') AS payment_mode,
        TRIM(status) AS status,
        ROW_NUMBER() OVER(
            PARTITION BY TRIM(transaction_id) 
            ORDER BY transaction_date DESC
        ) AS rn
    FROM Raw_Transactions
)
SELECT 
    transaction_id,
    transaction_date,
    dept_id,
    account_id,
    actual_amount,
    payment_mode,
    status
FROM Cleaned_CTE
WHERE rn = 1                     -- Removes duplicate transaction IDs
  AND actual_amount > 0          -- Excludes zero, negative, and NULL amounts
  AND dept_id != 'UNASSIGNED';   -- Excludes transactions without valid departments
