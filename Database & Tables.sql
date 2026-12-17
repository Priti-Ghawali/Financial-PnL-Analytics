/* ============================================================================
   PROJECT: Enterprise Financial & MIS Analytics (Indian Fiscal Year: Apr - Mar)
   STEP 1:  Database & Star Schema Creation
   ============================================================================ */

CREATE DATABASE IF NOT EXISTS pnl_mis_project;
USE pnl_mis_project;

-- 1. Departments Dimension Table
CREATE TABLE Departments (
    dept_id VARCHAR(20) PRIMARY KEY,
    dept_name VARCHAR(100) NOT NULL,
    cost_center_type VARCHAR(30) -- 'Profit Center' or 'Cost Center'
);

-- 2. Chart of Accounts Dimension Table
CREATE TABLE Chart_of_Accounts (
    account_id INT PRIMARY KEY,
    account_name VARCHAR(100) NOT NULL,
    account_type VARCHAR(50) NOT NULL, -- 'Revenue', 'COGS', 'Operating Expense', 'Tax'
    sub_category VARCHAR(50)
);

-- 3. Date Dimension Table (Indian Financial Year: April to March)
CREATE TABLE Dim_Date (
    date_key DATE PRIMARY KEY,
    day_name VARCHAR(20),
    week_number INT,
    month_num INT,
    month_name VARCHAR(20),
    quarter VARCHAR(10),
    calender_year INT,
    financial_year VARCHAR(15) -- e.g., 'FY 2025-26'
);

-- Update Indian Fiscal Quarters (Q1: Apr-Jun, Q2: Jul-Sep, Q3: Oct-Dec, Q4: Jan-Mar)
SET SQL_SAFE_UPDATES = 0;

UPDATE Dim_Date
SET quarter = CASE 
    WHEN month_num BETWEEN 4 AND 6 THEN 'Q1'
    WHEN month_num BETWEEN 7 AND 9 THEN 'Q2'
    WHEN month_num BETWEEN 10 AND 12 THEN 'Q3'
    ELSE 'Q4'
END;

SET SQL_SAFE_UPDATES = 1;

-- Verify Quarter Distribution
SELECT financial_year, quarter, COUNT(*) AS total_days
FROM Dim_Date
GROUP BY financial_year, quarter
ORDER BY financial_year, quarter;

-- 4. Budget Targets Fact Table
CREATE TABLE Budget_Target (
    budget_id VARCHAR(20) PRIMARY KEY,
    month_start_date DATE NOT NULL,
    dept_id VARCHAR(20) NOT NULL,
    account_id INT NOT NULL,
    budget_amount DECIMAL(15, 2) NOT NULL,
    FOREIGN KEY (dept_id) REFERENCES Departments(dept_id),
    FOREIGN KEY (account_id) REFERENCES Chart_of_Accounts(account_id)
);

-- 5. Raw Transactions Fact Table
CREATE TABLE Raw_Transactions (
    transaction_id VARCHAR(50) PRIMARY KEY,
    transaction_date DATE NOT NULL,
    dept_id VARCHAR(20) NOT NULL,
    account_id INT NOT NULL,
    actual_amount DECIMAL(15, 2) NOT NULL,
    payment_mode VARCHAR(30),
    status VARCHAR(30), -- 'Approved', 'Pending', 'Cancelled'
    FOREIGN KEY (dept_id) REFERENCES Departments(dept_id),
    FOREIGN KEY (account_id) REFERENCES Chart_of_Accounts(account_id),
    FOREIGN KEY (transaction_date) REFERENCES Dim_Date(date_key)
);
