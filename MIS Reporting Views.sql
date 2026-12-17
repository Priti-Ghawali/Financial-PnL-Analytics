/* ============================================================================
   PROJECT: Enterprise Financial & MIS Analytics (Indian Fiscal Year: Apr - Mar)
   AUTHOR:  [Tumche Naav]
   DESCRIPTION: End-to-end SQL reporting layer for P&L, Budget Variance, 
                Pending Liabilities, and Month-over-Month (MoM) Growth.
   ============================================================================ */

-- ----------------------------------------------------------------------------
-- 1. EXECUTIVE KPI SUMMARY
-- Business Question: What is the annual Revenue, Total Expense, Net Profit, and Margin %?
-- Concept Used: CREATE VIEW, Conditional Aggregation (CASE WHEN), NULLIF
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_KPI_Summary AS
SELECT 
    dd.financial_year,
    SUM(CASE WHEN c.account_type = 'Revenue' THEN vw.actual_amount ELSE 0 END) AS total_revenue,
    SUM(CASE WHEN c.account_type IN ('COGS', 'Operating Expense', 'Tax') THEN vw.actual_amount ELSE 0 END) AS total_expense,
    (
        SUM(CASE WHEN c.account_type = 'Revenue' THEN vw.actual_amount ELSE 0 END) - 
        SUM(CASE WHEN c.account_type IN ('COGS', 'Operating Expense', 'Tax') THEN vw.actual_amount ELSE 0 END)
    ) AS net_profit,
    ROUND(
        (
            (SUM(CASE WHEN c.account_type = 'Revenue' THEN vw.actual_amount ELSE 0 END) - 
             SUM(CASE WHEN c.account_type IN ('COGS', 'Operating Expense', 'Tax') THEN vw.actual_amount ELSE 0 END))
            / NULLIF(SUM(CASE WHEN c.account_type = 'Revenue' THEN vw.actual_amount ELSE 0 END), 0)
        ) * 100, 2
    ) AS net_profit_margin_pct
FROM vw_Clean_Transactions vw
JOIN Chart_of_Accounts c ON vw.account_id = c.account_id
JOIN Dim_Date dd ON vw.transaction_date = dd.date_key
WHERE vw.status = 'Approved'
GROUP BY dd.financial_year
ORDER BY dd.financial_year ASC;

-- 2. REVENUE MIX: PRODUCT SALES VS SERVICE & AMC CONTRIBUTION
-- Business Question: How much does each revenue stream contribute to total revenue?
-- Concept Used: CREATE VIEW, Window Function (SUM OVER PARTITION BY), NULLIF
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_Revenue_Mix AS
SELECT 
    dd.financial_year,
    c.account_id,
    c.account_name,
    SUM(vw.actual_amount) AS revenue_amount,
    ROUND(
        (SUM(vw.actual_amount) / 
        NULLIF(SUM(SUM(vw.actual_amount)) OVER (PARTITION BY dd.financial_year), 0)) * 100, 2
    ) AS contribution_pct
FROM vw_Clean_Transactions vw
JOIN Dim_Date dd ON vw.transaction_date = dd.date_key
JOIN Chart_of_Accounts c ON vw.account_id = c.account_id
WHERE vw.status = 'Approved'
  AND c.account_type = 'Revenue'
GROUP BY dd.financial_year, c.account_id, c.account_name
ORDER BY dd.financial_year ASC, revenue_amount DESC;

-- ----------------------------------------------------------------------------
-- 3. DEPARTMENT-WISE PENDING LIABILITIES
-- Business Question: How much money and how many bills are stuck in 'Pending' status per department?
-- Concept Used: Status Filtering, GROUP BY, Aggregation
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_Pending_Liabilities AS
SELECT 
    dd.financial_year,
    d.dept_id, 
	d.dept_name,
    SUM(vw.actual_amount) AS total_pending_amount,
    COUNT(vw.transaction_id) AS pending_count
FROM vw_Clean_Transactions vw 
JOIN Departments d 
	ON vw.dept_id = d.dept_id
JOIN Dim_Date dd 
	ON vw.transaction_date = dd.date_key
WHERE vw.status = 'Pending'
GROUP BY dd.financial_year, vw.dept_id, d.dept_name
ORDER BY dd.financial_year, total_pending_amount DESC;


-- ----------------------------------------------------------------------------
-- 4. QUARTERLY REVENUE VS EXPENSE TREND
-- Business Question: How do Revenue, Expenses, and Net Profit compare across quarters (Q1-Q4)?
-- Concept Used: CREATE VIEW, CASE WHEN Pivoting, GROUP BY
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_Quarterly_Trend AS
SELECT 
    dd.financial_year,
    dd.quarter,
    COUNT(vw.transaction_id) AS total_transactions,
    SUM(CASE WHEN c.account_type = 'Revenue' THEN vw.actual_amount ELSE 0 END) AS total_revenue,
    SUM(CASE WHEN c.account_type IN ('COGS', 'Operating Expense', 'Tax') THEN vw.actual_amount ELSE 0 END) AS total_expenses,
    (
        SUM(CASE WHEN c.account_type = 'Revenue' THEN vw.actual_amount ELSE 0 END) - 
        SUM(CASE WHEN c.account_type IN ('COGS', 'Operating Expense', 'Tax') THEN vw.actual_amount ELSE 0 END)
    ) AS net_profit
FROM vw_Clean_Transactions vw 
JOIN Dim_Date dd ON vw.transaction_date = dd.date_key
JOIN Chart_of_Accounts c ON vw.account_id = c.account_id
WHERE vw.status = 'Approved' 
GROUP BY dd.financial_year, dd.quarter
ORDER BY dd.financial_year, dd.quarter ASC;

-- ----------------------------------------------------------------------------
-- 5. Quarterly Trend
-- Business Question: How do Revenue, Expenses, and Net Profit compare across quarters (Q1–Q4)?
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_Quarterly_PnL_Detailed AS
SELECT 
    dd.financial_year,
    dd.quarter,
    SUM(CASE WHEN c.account_type = 'Revenue' THEN vw.actual_amount ELSE 0 END) AS total_revenue,
    SUM(CASE WHEN c.account_type = 'COGS' THEN vw.actual_amount ELSE 0 END) AS total_cogs,
    (
        SUM(CASE WHEN c.account_type = 'Revenue' THEN vw.actual_amount ELSE 0 END) - 
        SUM(CASE WHEN c.account_type = 'COGS' THEN vw.actual_amount ELSE 0 END)
    ) AS gross_profit,
    SUM(CASE WHEN c.account_type = 'Operating Expense' THEN vw.actual_amount ELSE 0 END) AS operating_expense,
    (
        SUM(CASE WHEN c.account_type = 'Revenue' THEN vw.actual_amount ELSE 0 END) - 
        SUM(CASE WHEN c.account_type IN ('COGS', 'Operating Expense') THEN vw.actual_amount ELSE 0 END)
    ) AS net_profit_before_tax
FROM vw_Clean_Transactions vw
JOIN Chart_of_Accounts c ON vw.account_id = c.account_id
JOIN Dim_Date dd ON vw.transaction_date = dd.date_key
WHERE vw.status = 'Approved' 
GROUP BY dd.financial_year, dd.quarter
ORDER BY dd.financial_year, dd.quarter;


-- ----------------------------------------------------------------------------
-- 6. DEPARTMENT-WISE EXPENSE VARIANCE (BUDGET VS ACTUAL)
-- Business Question: Which departments stayed within budget and which ones overspent?
-- Concept Used: CTE Pre-aggregation (to prevent Many-to-Many join duplication), COALESCE
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_Dept_Variance AS
WITH Actual AS (
    SELECT 
        dd.financial_year,
        vw.dept_id,
        SUM(vw.actual_amount) AS actual_amount
    FROM vw_Clean_Transactions vw
    JOIN Dim_Date dd ON vw.transaction_date = dd.date_key
    JOIN Chart_of_Accounts c ON vw.account_id = c.account_id
    WHERE vw.status = 'Approved'
      AND c.account_type IN ('COGS', 'Operating Expense')
    GROUP BY dd.financial_year, vw.dept_id
),
Budget AS (
    SELECT 
        dd.financial_year,
        bt.dept_id, 
        SUM(bt.budget_amount) AS total_budget
    FROM Budget_Target bt
    JOIN Dim_Date dd ON bt.month_start_date = dd.date_key
    JOIN Chart_of_Accounts c ON bt.account_id = c.account_id
    WHERE c.account_type IN ('COGS', 'Operating Expense')
    GROUP BY dd.financial_year, bt.dept_id
)
SELECT 
    COALESCE(b.financial_year, a.financial_year) AS financial_year,
    d.dept_id, 
    d.dept_name, 
    COALESCE(b.total_budget, 0) AS budget_amount,
    COALESCE(a.actual_amount, 0) AS actual_amount,
    COALESCE(b.total_budget, 0) - COALESCE(a.actual_amount, 0) AS variance,
    CASE
        WHEN COALESCE(a.actual_amount, 0) <= COALESCE(b.total_budget, 0) THEN 'FAVORABLE'
        ELSE 'UNFAVORABLE'
    END AS variance_status
FROM Budget b 
LEFT JOIN Actual a 
    ON b.financial_year = a.financial_year 
    AND b.dept_id = a.dept_id
JOIN Departments d 
    ON COALESCE(b.dept_id, a.dept_id) = d.dept_id
ORDER BY financial_year, d.dept_id;

-- 7. COMPLETE P&L MIS STATEMENT (LINE-ITEM WISE)
-- Business Question: What is the complete line-by-line Profit & Loss breakdown by Financial Year and Quarter?
-- Concept Used: CREATE VIEW, CASE WHEN Sorting, Multi-table JOIN
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_Complete_PnL_Statement AS
SELECT 
    dd.financial_year,
    dd.quarter,
    CASE 
        WHEN c.account_type = 'Revenue' THEN 1
        WHEN c.account_type = 'COGS' THEN 2
        WHEN c.account_type = 'Operating Expense' THEN 3
        WHEN c.account_type = 'Tax' THEN 4
    END AS sort_order,
    c.account_type,
    c.sub_category,
    c.account_id,
    c.account_name,
    SUM(vw.actual_amount) AS actual_amount
FROM vw_Clean_Transactions vw
JOIN Dim_Date dd ON vw.transaction_date = dd.date_key
JOIN Chart_of_Accounts c ON vw.account_id = c.account_id
WHERE vw.status = 'Approved'
GROUP BY 
    dd.financial_year, 
    dd.quarter, 
    sort_order, 
    c.account_type, 
    c.sub_category, 
    c.account_id, 
    c.account_name
ORDER BY dd.financial_year, dd.quarter, sort_order, c.account_id;



