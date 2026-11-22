
-- ============================================================
-- PROJECT: INDIA FOREIGN TRADE ANALYTICS
-- DATABASE: india_foreign_trade
-- DATA: FY 2021-22 to FY 2025-26
-- SOURCE: Government of India Trade Statistics (EIDB)
-- ============================================================


-- ============================================================
-- SECTION 1: DATABASE AND TABLE SETUP
-- ============================================================

-- NOTE:
-- The processed CSV has already been imported into this table.
-- Do not re-import the data when running this analysis script.

CREATE DATABASE IF NOT EXISTS india_foreign_trade;

USE india_foreign_trade;

CREATE TABLE IF NOT EXISTS commodity_exports (
    hs_code VARCHAR(2) NOT NULL,
    commodity VARCHAR(255) NOT NULL,
    export_value_usd_mn DECIMAL(15,3) NOT NULL,
    financial_year VARCHAR(7) NOT NULL,
    share_pct DECIMAL(12,4),
    growth_pct DECIMAL(12,4),

    PRIMARY KEY (hs_code, financial_year)
);


-- ============================================================
-- SECTION 2: DATA VALIDATION
-- ============================================================

-- Check table structure
DESCRIBE commodity_exports;

-- Total records
SELECT COUNT(*) AS total_records
FROM commodity_exports;

-- Preview imported data
SELECT *
FROM commodity_exports
LIMIT 10;

-- Check commodity count and annual export totals
SELECT
    financial_year,
    COUNT(*) AS commodity_groups,
    ROUND(SUM(export_value_usd_mn), 3) AS total_exports_usd_mn
FROM commodity_exports
GROUP BY financial_year
ORDER BY financial_year;


-- ============================================================
-- SECTION 3: ANNUAL EXPORT PERFORMANCE
-- ============================================================

-- Annual exports and year-on-year growth

WITH yearly_exports AS (
    SELECT
        financial_year,
        SUM(export_value_usd_mn) AS total_exports
    FROM commodity_exports
    GROUP BY financial_year
)
SELECT
    financial_year,
    ROUND(total_exports, 3) AS exports_usd_mn,
    ROUND(
        (
            total_exports - LAG(total_exports) OVER (
                ORDER BY financial_year
            )
        ) /
        LAG(total_exports) OVER (
            ORDER BY financial_year
        ) * 100,
        2
    ) AS yoy_growth_pct
FROM yearly_exports
ORDER BY financial_year;


-- Overall export growth: 2021-22 to 2025-26

SELECT
    ROUND(
        (
            MAX(CASE WHEN financial_year = '2025-26'
                THEN total_exports END)
            -
            MAX(CASE WHEN financial_year = '2021-22'
                THEN total_exports END)
        )
        /
        MAX(CASE WHEN financial_year = '2021-22'
            THEN total_exports END) * 100,
        2
    ) AS overall_growth_pct
FROM (
    SELECT
        financial_year,
        SUM(export_value_usd_mn) AS total_exports
    FROM commodity_exports
    GROUP BY financial_year
) AS yearly_data;


-- ============================================================
-- SECTION 4: TOP EXPORT COMMODITIES
-- ============================================================

-- Top 10 commodities by cumulative exports across five years

SELECT
    hs_code,
    commodity,
    ROUND(SUM(export_value_usd_mn), 3) AS total_exports_usd_mn
FROM commodity_exports
GROUP BY hs_code, commodity
ORDER BY total_exports_usd_mn DESC
LIMIT 10;


-- Top 10 commodities and their contribution to total exports

WITH commodity_totals AS (
    SELECT
        hs_code,
        commodity,
        SUM(export_value_usd_mn) AS total_exports
    FROM commodity_exports
    GROUP BY hs_code, commodity
),
overall_total AS (
    SELECT SUM(total_exports) AS grand_total
    FROM commodity_totals
)
SELECT
    c.hs_code,
    c.commodity,
    ROUND(c.total_exports, 3) AS total_exports_usd_mn,
    ROUND(
        (c.total_exports / o.grand_total) * 100,
        2
    ) AS export_share_pct
FROM commodity_totals c
CROSS JOIN overall_total o
ORDER BY c.total_exports DESC
LIMIT 10;


-- ============================================================
-- SECTION 5: ANNUAL COMMODITY RANKINGS
-- ============================================================

-- Top five commodities for each financial year

WITH annual_exports AS (
    SELECT
        financial_year,
        hs_code,
        commodity,
        SUM(export_value_usd_mn) AS total_exports
    FROM commodity_exports
    GROUP BY financial_year, hs_code, commodity
),
ranked_exports AS (
    SELECT
        financial_year,
        hs_code,
        commodity,
        total_exports,
        ROW_NUMBER() OVER (
            PARTITION BY financial_year
            ORDER BY total_exports DESC
        ) AS commodity_rank
    FROM annual_exports
)
SELECT
    financial_year,
    commodity_rank,
    hs_code,
    commodity,
    ROUND(total_exports, 3) AS export_value_usd_mn
FROM ranked_exports
WHERE commodity_rank <= 5
ORDER BY financial_year, commodity_rank;


-- ============================================================
-- SECTION 6: COMMODITY GROWTH ANALYSIS
-- ============================================================

-- Top 10 fastest-growing commodities in 2025-26
-- compared with 2024-25

WITH annual_exports AS (
    SELECT
        hs_code,
        commodity,
        financial_year,
        SUM(export_value_usd_mn) AS export_value
    FROM commodity_exports
    GROUP BY hs_code, commodity, financial_year
),
growth_analysis AS (
    SELECT
        hs_code,
        commodity,
        financial_year,
        export_value,
        LAG(export_value) OVER (
            PARTITION BY hs_code
            ORDER BY financial_year
        ) AS previous_year_exports
    FROM annual_exports
)
SELECT
    hs_code,
    commodity,
    ROUND(previous_year_exports, 3) AS exports_2024_25,
    ROUND(export_value, 3) AS exports_2025_26,
    ROUND(
        (
            (export_value - previous_year_exports)
            / NULLIF(previous_year_exports, 0)
        ) * 100,
        2
    ) AS growth_pct
FROM growth_analysis
WHERE financial_year = '2025-26'
  AND previous_year_exports > 0
ORDER BY growth_pct DESC
LIMIT 10;


-- ============================================================
-- SECTION 7: EXPORT CONCENTRATION ANALYSIS (HHI)
-- ============================================================

WITH annual_totals AS (
    SELECT
        financial_year,
        SUM(export_value_usd_mn) AS total_exports
    FROM commodity_exports
    GROUP BY financial_year
),
commodity_shares AS (
    SELECT
        c.financial_year,
        c.hs_code,
        (c.export_value_usd_mn / a.total_exports) * 100
            AS share_pct
    FROM commodity_exports c
    JOIN annual_totals a
        ON c.financial_year = a.financial_year
),
annual_hhi AS (
    SELECT
        financial_year,
        SUM(POWER(share_pct, 2)) AS hhi
    FROM commodity_shares
    GROUP BY financial_year
)
SELECT
    financial_year,
    ROUND(hhi, 2) AS hhi
FROM annual_hhi
ORDER BY financial_year;


-- ============================================================
-- SECTION 8: CREATE ANALYTICAL VIEW FOR POWER BI
-- ============================================================

CREATE OR REPLACE VIEW vw_export_analysis AS

SELECT
    hs_code,
    commodity,
    financial_year,
    export_value_usd_mn,
    share_pct,
    growth_pct
FROM commodity_exports;


-- Preview analytical view

SELECT *
FROM vw_export_analysis
LIMIT 10;


-- ============================================================
-- SECTION 9: FINAL DATA VALIDATION
-- ============================================================

-- Independently verify imported export share and growth values

WITH annual_totals AS (
    SELECT
        financial_year,
        SUM(export_value_usd_mn) AS total_exports
    FROM commodity_exports
    GROUP BY financial_year
),
calculated_data AS (
    SELECT
        c.hs_code,
        c.financial_year,
        c.share_pct,
        c.growth_pct,

        (c.export_value_usd_mn / a.total_exports) * 100
            AS calculated_share,

        LAG(c.export_value_usd_mn) OVER (
            PARTITION BY c.hs_code
            ORDER BY c.financial_year
        ) AS previous_exports,

        c.export_value_usd_mn

    FROM commodity_exports c
    JOIN annual_totals a
        ON c.financial_year = a.financial_year
)
SELECT
    COUNT(*) AS total_records,

    SUM(
        CASE
            WHEN ROUND(share_pct, 4)
                <> ROUND(calculated_share, 4)
            THEN 1 ELSE 0
        END
    ) AS share_mismatches,

    SUM(
        CASE
            WHEN previous_exports IS NOT NULL
             AND ROUND(growth_pct, 4)
                <> ROUND(
                    (
                        (export_value_usd_mn - previous_exports)
                        / NULLIF(previous_exports, 0)
                    ) * 100,
                    4
                )
            THEN 1 ELSE 0
        END
    ) AS growth_mismatches

FROM calculated_data;


-- ============================================================
-- END OF INDIA FOREIGN TRADE ANALYTICS SQL SCRIPT
-- ============================================================
