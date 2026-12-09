-- ========================================
-- 文件: Merchandising_Core_KPI_TAR_test_MySQL.sql
-- 模块: RL E2E Merch Dashboard - Merchandise Performance Overview - Merchandising Core KPI
-- 用途: TAR 类三指标 Power BI 度量值对照测试（MySQL 语法）
--       段 1 TAR ACH%（Metric_ID 21）/ 段 2 MTD TAR Progress（Metric_ID 3）
--       段 3 YTD TAR Progress（Metric_ID 4）；均含【Amt】/【Unit】双模式
-- 底表: indep_rl_ads.a02_e2e_product_performance_sales_summary_d（actual）
--       indep_rl_ads.a05_e2e_product_fcst_data_d（target）
-- 口径: 见 Merchandising_Core_KPI_ms.md §4.3 TAR Base Value
--
-- 测试筛选条件（与 Power BI 状态一致）:
--   时间粒度    : Month（单选一个财月）
--   This Period : data_date ∈ ['2026-10-25', '2026-11-28']（FY2708 财月）
--   财月区间    : Fiscal_Month_First_Day = '2026-10-25'，Fiscal_Month_Last_Day = '2026-11-28'
--                 （= This Period，单财月）
--   财年区间    : Fiscal_Year_First_Day = '2026-03-29'，Fiscal_Year_Last_Day = '2027-04-03'（FY27）
--   跨期判定    : This Period 在单个财月内 → 不跨财月；在 FY27 内 → 不跨财年
--                 → MTD / YTD 均正常计算
--   商品标签    : IsProductTagFilter = "ALL"
--                 → computed_product_tag IN ('hero model', 'slow mover', 'normal')
--   product_type 切片器: 未选（全选）→ actual 段不附加 product_type 条件
--                 若页面选择了 product_type，actual 段（sales）加 product_type IN (...)
--                 target 侧 a05 无 product_type 字段，切片器对其不生效，不加（与 PBI 一致）
--   渠道 / 商品维度切片器: 未选（全选）→ 不附加 platform / shop_name / brand 等条件
--   其余筛选器  : 全选
--   sales 表额外对齐 PBI 数据源加载过滤: platform IN ('JD', 'TM', 'RLE', 'DY')
--   a05 无数据源加载过滤（Power Query 为 select *），SQL 不附加 platform 条件
--
-- 段落与 PBI 列（Dim_ColMetric_Merchandising_Core_KPI[Metric_ID]）对应关系:
--   段 1 TAR ACH%         → 21（percent_0dp，如 0.6234 → 62%）
--   段 2 MTD TAR Progress → 3（percent_1dp，如 0.6234 → 62.3%）
--   段 3 YTD TAR Progress → 4（percent_1dp）
--
-- 三指标口径（Month 粒度）:
--   TAR ACH%    = This actual / This target              （date to date，区间均为 This Period）
--   MTD         = This actual / This target              （Month 粒度分子分母始终与 This Period 一致
--                                                        → 数值与段 1 相同，这是口径设计，不是重复计算）
--   YTD         = This actual / 财年 target              （FY27：2026-03-29 ~ 2027-04-03，
--                                                        分母为整财年目标，含 This Period 之后的月份）
--
-- 对比说明:
--   1. data_date 在表中为字符串格式，ISO 格式字符串比较与日期比较等价，直接字符串比较；
--      a05 的 data_date 为 date 类型，与字符串字面量比较由 MySQL 隐式转换，结果一致
--   2. actual / target 同为底表 RMB 原值相除，比率不受币种切片器影响（Cell Value 层仅 currency 格式换算）
--   3. 除法分母为 0 或 NULL 时 MySQL 返回 NULL，对应 Power BI 的 BLANK（显示 "-"）
--   4. target 侧 a05 无 computed_product_tag 字段，不施加商品标签过滤（口径已知的不对称，见 ms.md 注意事项 19）
--   5. 若 PBI 页面渠道切片器有选择，actual 段与 a05 段各自加对应条件（如 shop_name = '...'）；
--      当前 SQL 按未选（全选）编写
-- ========================================


-- ════════════════════════════════════════════════════════════════
-- 段 1：TAR ACH% — 达成率（Metric_ID=21）
-- 口径: This actual / This target（分子分母均为 This Period 区间，全粒度 date to date）
-- Amt : sum(net_sales_amt) / sum(fcst_sales_amt)
-- Unit: sum(net_sales_qty) / sum(fcst_sales_qty)
-- 页面格式: percent_0dp
-- ════════════════════════════════════════════════════════════════
WITH actual AS (
    SELECT
        SUM(net_sales_amt) AS actual_amt,
        SUM(net_sales_qty) AS actual_unit
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE computed_product_tag IN ('hero model', 'slow mover', 'normal')   -- IsProductTagFilter = ALL
      AND platform IN ('JD', 'TM', 'RLE', 'DY')                            -- 对齐 PBI 数据源加载过滤
      AND data_date BETWEEN '2026-10-25' AND '2026-11-28'                  -- This Period（FY2708 财月）
      -- product_type IN ('...')                                         -- 【product_type 切片器】页面有选择时取消注释并填值；未选不加
),
fcst AS (
    SELECT
        SUM(fcst_sales_amt) AS target_amt,
        SUM(fcst_sales_qty) AS target_unit
    FROM indep_rl_ads.a05_e2e_product_fcst_data_d
    WHERE data_date BETWEEN '2026-10-25' AND '2026-11-28'                  -- This Period（同 actual 区间）
      -- AND shop_name = '...'                                           -- 页面渠道切片器有选择时按需追加
)
SELECT
    a.actual_amt,                                                          -- actual Amt（RMB 原值，对比用）
    f.target_amt,                                                          -- target Amt（RMB 原值，对比用）
    a.actual_amt  / f.target_amt  AS tar_ach_pct_amt,                      -- Metric_ID=21 TAR ACH% Amt（0.6234 → PBI 显示 62%）
    a.actual_unit,                                                         -- actual Unit（对比用）
    f.target_unit,                                                         -- target Unit（对比用）
    a.actual_unit / f.target_unit AS tar_ach_pct_unit                      -- Metric_ID=21 TAR ACH% Unit
FROM actual a
CROSS JOIN fcst f;


-- ════════════════════════════════════════════════════════════════
-- 段 2：MTD TAR Progress — 月度进度（Metric_ID=3）
-- 口径（Month 粒度）: This actual / This target
--   Month 粒度下分子分母始终与 This Period 区间一致 → 数值与段 1 相同（口径设计如此）
--   其他粒度的分支（Day/Week 取财月 target、Quarter/Year 不计算）在 Month 粒度不涉及
-- Amt : sum(net_sales_amt) / sum(fcst_sales_amt)
-- Unit: sum(net_sales_qty) / sum(fcst_sales_qty)
-- 页面格式: percent_1dp
-- 说明: 财月 target 区间 = [Fiscal_Month_First_Day, Fiscal_Month_Last_Day]
--       = ['2026-10-25', '2026-11-28']，与 This Period 完全相同
-- ════════════════════════════════════════════════════════════════
WITH actual AS (
    SELECT
        SUM(net_sales_amt) AS actual_amt,
        SUM(net_sales_qty) AS actual_unit
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE computed_product_tag IN ('hero model', 'slow mover', 'normal')   -- IsProductTagFilter = ALL
      AND platform IN ('JD', 'TM', 'RLE', 'DY')                            -- 对齐 PBI 数据源加载过滤
      AND data_date BETWEEN '2026-10-25' AND '2026-11-28'                  -- This Period（FY2708 财月）
      -- product_type IN ('...')                                         -- 【product_type 切片器】页面有选择时取消注释并填值；未选不加
),
fcst_month AS (
    SELECT
        SUM(fcst_sales_amt) AS target_amt,
        SUM(fcst_sales_qty) AS target_unit
    FROM indep_rl_ads.a05_e2e_product_fcst_data_d
    WHERE data_date BETWEEN '2026-10-25' AND '2026-11-28'                  -- 财月 target 区间（Fiscal_Month_First_Day ~ Last_Day）
      -- AND shop_name = '...'                                           -- 页面渠道切片器有选择时按需追加
)
SELECT
    a.actual_amt,                                                          -- actual Amt（对比用）
    f.target_amt,                                                          -- 财月 target Amt（对比用）
    a.actual_amt  / f.target_amt  AS mtd_tar_progress_amt,                 -- Metric_ID=3 MTD TAR Progress Amt（0.6234 → PBI 显示 62.3%）
    a.actual_unit,                                                         -- actual Unit（对比用）
    f.target_unit,                                                         -- 财月 target Unit（对比用）
    a.actual_unit / f.target_unit AS mtd_tar_progress_unit                 -- Metric_ID=3 MTD TAR Progress Unit
FROM actual a
CROSS JOIN fcst_month f;


-- ════════════════════════════════════════════════════════════════
-- 段 3：YTD TAR Progress — 年度进度（Metric_ID=4）
-- 口径（Month 粒度，不跨财年）: This actual / 财年 target
--   分子: This Period 区间 actual
--   分母: 财年 target 区间 = [Fiscal_Year_First_Day, Fiscal_Year_Last_Day]
--         = ['2026-03-29', '2027-04-03']（FY27，整财年目标，含 This Period 之后的月份）
-- Amt : sum(net_sales_amt) / sum(fcst_sales_amt)
-- Unit: sum(net_sales_qty) / sum(fcst_sales_qty)
-- 页面格式: percent_1dp
-- ════════════════════════════════════════════════════════════════
WITH actual AS (
    SELECT
        SUM(net_sales_amt) AS actual_amt,
        SUM(net_sales_qty) AS actual_unit
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE computed_product_tag IN ('hero model', 'slow mover', 'normal')   -- IsProductTagFilter = ALL
      AND platform IN ('JD', 'TM', 'RLE', 'DY')                            -- 对齐 PBI 数据源加载过滤
      AND data_date BETWEEN '2026-10-25' AND '2026-11-28'                  -- This Period（FY2708 财月）
      -- product_type IN ('...')                                         -- 【product_type 切片器】页面有选择时取消注释并填值；未选不加
),
fcst_year AS (
    SELECT
        SUM(fcst_sales_amt) AS target_amt,
        SUM(fcst_sales_qty) AS target_unit
    FROM indep_rl_ads.a05_e2e_product_fcst_data_d
    WHERE data_date BETWEEN '2026-03-29' AND '2027-04-03'                  -- 财年 target 区间（FY27，Fiscal_Year_First_Day ~ Last_Day）
      -- AND shop_name = '...'                                           -- 页面渠道切片器有选择时按需追加
)
SELECT
    a.actual_amt,                                                          -- actual Amt（This Period，对比用）
    f.target_amt,                                                          -- 财年 target Amt（FY27，对比用）
    a.actual_amt  / f.target_amt  AS ytd_tar_progress_amt,                 -- Metric_ID=4 YTD TAR Progress Amt（0.6234 → PBI 显示 62.3%）
    a.actual_unit,                                                         -- actual Unit（对比用）
    f.target_unit,                                                         -- 财年 target Unit（对比用）
    a.actual_unit / f.target_unit AS ytd_tar_progress_unit                 -- Metric_ID=4 YTD TAR Progress Unit
FROM actual a
CROSS JOIN fcst_year f;
