# 变更日志 — RL E2E Traffic_Dashboard

> 本文件记录 RL E2E Traffic_Dashboard 看板的代码创建与修改历史。
> 看板模块：KPI Progress · Category Growth · New Acquisition
> 口径文档：[KPI Progress.md](./口径文档/KPI%20Progress.md) · [Category Growth.md](./口径文档/Category%20Growth.md) · [New Acquisition.md](./口径文档/New%20Acquisition.md)

---

## 模块索引

| 模块                      | 说明                       | 子板块                                                                                                                                                                                                   |
| ------------------------- | -------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **KPI Progress**          | KPI 进度矩阵模块           | KPIs · Performance Indicators · New Acquisition KPI Trend · Category Growth KPI Trend · KPI by Platform                                                                                                  |
| **Category Growth**       | 品类增长分析模块           | KPI Breakdown                                                                                                                                                                                             |
| **New Acquisition**       | 新用户 acquisition 分析模块 | KPIs · Ads Format Cost% · Controllable Ads Format Cost% Trend · Controllable Ads format breakdown（引力魔方 / 直通车）                                                                                   |

---

## [KPI Progress] 模块

### 子板块：KPIs

## [2026-12-25 00:00] 修改 — KPIs 矩阵子模块一 #1~#4 Cost 口径剔除红包

- **模块**: KPI Progress > KPIs
- **任务**: 子模块一 Metric_ID 1、2、3、4 的 Cost 实际值与 Cost Target 改为剔除红包口径
- **操作**: 修改
- **变更内容**:
  - `KPIs Current Base Value`：`__Cost_ALL` 由 `SUM(cost_amt)` 改为 `SUM(cost_amt) - SUM(red_packet) - SUM(rebate)`（a05_e2e_paid_media_summary_d），影响 #1 Media Cost Rate、#2 Media Cost、#3 Cost ACH% 分子；#4 Cost vs SLS ACH% 由 #3 派生，同步生效
  - `KPIs Target Base Value`：`__Target_CostAmt`（#3 Cost Target 分母）Month/Quarter 由 `cost_amt` 改为 `media_cost_amt`，Year 由 `year_cost_amt` 改为 `year_media_cost_amt`（a05_e2e_paid_media_fcst_data_m）
  - 同步更新 `KPIs_matrix_solution.md` 中 #1~#3 的计算公式说明、8.1 卡片值结构表及数据源字段清单
  - `KPIs vsLP Base Value`：去年同期 `__Cost_ALL` 仅改名为 `__LP_Cost_ALL` 以作区分，计算逻辑不变（仍为 `SUM(cost_amt)`，#1~#4 无 vs LY 指标引用）；未改动 `Dim_ColMetric_KPIs`（仅名称/格式，无计算逻辑）、#13/#15 的 product_data 表 cost_amt
- **关联文件**: `KPI Progress/KPIS/KPIs_matrix_solution.md`、`KPI Progress/KPIS/Dim_ColMetric_KPIs`
- **备注**: 数据字典 `a05_e2e_paid_media_fcst_data_m_数据字典.md` 中 `media_cost_amt` / `year_media_cost_amt` 已回填并同步更新字段说明

---

### 子板块：Performance Indicators

---

### 子板块：New Acquisition KPI Trend

---

### 子板块：Category Growth KPI Trend

---

### 子板块：KPI by Platform

## [2026-07-14 17:30] 新建 — KPI by Platform 矩阵解决方案文件

- **模块**: KPI Progress > KPI by Platform
- **任务**: 子模块五 KPI by Platform 矩阵 Power BI 解决方案
- **操作**: 新建
- **变更内容**:
  - 新建文件 `KPI Progress/KPI by Platform_matrix_solution.md`
  - 度量值 [KPI by Platform Current Base Value] — 本期基础值（Metric_ID 1/4/13/16/19）
  - 度量值 [KPI by Platform vsLP Base Value] — 同期基础值（Metric_ID 2/5/14/17/20），EDATE(-12) 推算
  - 度量值 [KPI by Platform Base Value] — 总路由，含 YOY% 计算（Metric_ID 3/6/15/18/21）
  - 度量值 [KPI by Platform Cell Value] — 对外值 = Base Value
  - 度量值 [KPI by Platform Cell Display] — 格式化显示（currency / percent_1dp / delta_pct_1dp）
  - 度量值 [KPI by Platform Cell Font Color] — 总计行#252423，其他行#5F6165
  - 度量值 [KPI by Platform Cell Background Color] — 总计行#E6D9C7，其他行#FFFFFF
  - 度量值 [KPI by Platform Cell SVG Icon] — 仅 YOY% 行显示 SVG 圆形图标
- **关联文件**: `KPI Progress/KPI by Platform_matrix_solution.md`、`KPI Progress/Dim_ColMetric_KPI by Platform`、`口径文档/KPI Progress.md` 子模块五
- **备注**: Base Value 按用户建议拆分为 Current / vsLP 两个子度量值，便于维护与复用；15 个指标全部按子模块五口径实现；trans_cycle 字段位置待确认（假设在事实表 a05_e2e_paid_media_summary_d 中）

---

## [2026-07-14 17:50] 新建 — KPI by Platform SQL 验证脚本

- **模块**: KPI Progress > KPI by Platform
- **任务**: 子模块五 KPI by Platform 矩阵 DAX 计算结果的 SQL 验证
- **操作**: 新建
- **变更内容**:
  - 新建文件 `KPI Progress/KPI by Platform_SQL验证.sql`
  - 第1组: Media Cost Rate（费比）— customer_type='ALL'，本期/同期/YOY%
  - 第2组: Media Cost（媒体花费）— customer_type='ALL'，本期/同期/YOY %
  - 第3组: ± Accel cost MOB% vs. store SLS MOB% — customer_type='ALL'，framework 区分，本期/同期/YOY  %
  - 第4组: Media Contribution to New Customer Acquisition% — customer_type='NEW'，本期/同期/YOY   %
  - 第5组: Cost Per New Acquisition — customer_type='NEW'，本期/同期/YOY    %
  - 第6组: Total 行专项验证（全表汇总，无 GROUP BY store_name）
- **关联文件**: `KPI Progress/KPI by Platform_SQL验证.sql`、`KPI Progress/KPI by Platform_matrix_solution.md`、`口径文档/KPI Progress.md` 子模块五
- **备注**: 测试参数本期 2026-01-01~2026-07-14，同期 2025-01-01~2025-07-14；trans_cycle='T+1'；分组维度 store_name（含 Total 汇总行）

---

## [2026-12-25 00:00] 修改 — KPI by Platform 矩阵新增 Media Cost Rate (Exclude Refund) 三列

- **模块**: KPI Progress > KPI by Platform
- **任务**: 矩阵新增 Media Cost Rate (Exclude Refund)、Media Cost Rate (Exclude Refund) LP、YOY% 三个指标，口径为剔除红包费比
- **操作**: 修改
- **变更内容**:
  - `Dim_ColMetric_KPI by Platform`：新增 Metric_ID 16（Media Cost Rate (Exclude Refund)，percent_1dp）、17（Media Cost Rate (Exclude Refund) LP，percent_1dp）、18（YOY     %，integer_bp，5 个空格），Metric_Sort 为 35/36/37，排在 ID 3 与 4 之间；已有 Metric_ID 1~15 不变
  - `KPI by Platform Current Base Value`：新增变量 `__Cost_ExRefund`（SUM(cost_amt) - SUM(red_packet) - SUM(rebate)，customer_type='ALL'，page_type="1"）和 `__MediaCostRate_ExRefund`（Cost (Exclude Refund) / SLS × 1.13 / 1.06），路由新增 16
  - `KPI by Platform vsLP Base Value`：同上（去年同期），路由新增 17
  - `KPI by Platform Base Value`：18 加入 YOY 差值类判断；本期/同期仍按 ID-2 / ID-1 取值（18 → 16 / 17）；路由新增 16、17、18
  - `KPI by Platform Cell SVG Icon`：YOY 行判断加入 18
  - `KPI by Platform_matrix_solution.md` 同步：需求理解、字段清单、内嵌维度表、模型设计说明、度量值清单、口径对照表（16~18 的口径文档出处待补充）、血缘图、验证方法、性能说明
  - `KPI by Platform_SQL验证.sql`：新增第1-2组（剔除红包费比，本期/同期/YOY 差值），第6组 Total 验证补充该指标
- **关联文件**: `KPI Progress/KPI by Platform/KPI by Platform_matrix_solution.md`、`KPI Progress/KPI by Platform/Dim_ColMetric_KPI by Platform`、`KPI Progress/KPI by Platform/KPI by Platform_SQL验证.sql`
- **备注**: 度量值名称未改动；Media Cost Rate、Media Cost 的 `__Cost_ALL` 口径不变；口径文档 KPI Progress.md 子模块五尚未包含这三个指标

---

---

## [Category Growth] 模块

### 子板块：KPI Breakdown

## [2026-07-10 14:30] 新建 — KPI Breakdown 矩阵解决方案文件

- **模块**: Category Growth > KPI Breakdown
- **任务**: 以 Category Growth.md 口径文档为 SPEC，新增 KPI Breakdown 矩阵解决方案，实现 14 指标 × 4 平台 = 56 列动态矩阵
- **操作**: 新建
- **变更内容**:
  - 新增文件 `KPI Breakdown/KPI_Breakdown_matrix_solution.md`
  - 度量值 `KPI Breakdown Base Value`：列头 SWITCH 分发器，14 指标统一聚合分发
    * 行维度 TREATAS 动态筛选：根据 `Brand-Category-Framework[Scenario_Type]` 动态映射 Level 1/2/3 到事实表 brand/category/framework 字段
    * ISINSCOPE 层级判断：Total 行 / Level 1 / Level 2 / Level 3 四级层级
    * Total 行自定义口径：Cost% vs SLS%=0pt、SLS%=100%、Cost MOB% Total=100%
    * Total 行渠道列口径：Cost MOB% 渠道 = 渠道 cost / 三渠道总 cost；ROI/New Customer Cost% Total 列 = 三渠道汇总、渠道列 = 单渠道自身比值
    * channel 动态映射：TM/RLE/DY → 直通车/引力魔方/全站推；JD → 快车/触点/海投
  - 度量值 `KPI Breakdown Cell Value`：行路由度量值，直接调用 Base Value
  - 度量值 `KPI Breakdown Cell Display`：格式化显示
    * decimal_pt_1（Cost% vs SLS%）→ #,##0.0'pt';-#,##0.0'pt';0.0'pt'
    * percent_1dp（SLS% / Cost MOB%）→ #,##0.0%;#,##0.0%;0.0%
    * decimal_1dp（ROI / New Customer Cost%）→ #,##0.0
  - 度量值 `KPI Breakdown Cell Font Color`：Total 指标列和总计行 #252423，其余 #5F6165
  - 度量值 `KPI Breakdown Cell SVG Icon`：仅 Cost% vs SLS% 显示 SVG 圆形图标（绿/红/黄）
  - 度量值 `KPI Breakdown Cell Background Color`：
    * 明细行（Level 3）→ #F5F5F5
    * 总计行 → #E6D9C7（Total 指标列 #FAF6F1）
    * 其余行 → #FFFFFF（Total 指标列 #FAF6F1）
- **关联文件**: KPI Breakdown/KPI_Breakdown_matrix_solution.md、口径文档/Category Growth.md、KPI Breakdown/Brand-Category-Framework排列组合.sql、KPI Breakdown/Dim_ColMetric_KpiBreakdown、维度复用/Slicer_Time_Frame.sql、维度复用/Slicer_Platform_Selection、维度复用/Slicer_Store_Name、维度复用/Slicer_DataCaliber_Selection、维度复用/Slicer_Currency_Selection
- **备注**: 行维度表 `Brand-Category-Framework` 与事实表断开，通过 DAX 内 TREATAS 动态筛选；列维度表 `Dim_ColMetric_KpiBreakdown` 通过 Platform_ID 一对多关联 Slicer_Platform_Selection；Time_Frame 断开维度通过 TimeFrame_Min/Max 筛选 data_date；Currency 筛选器对本板块不生效（全为比率类指标）

---

## [2026-07-07 16:00] 修改 — Dim_ColMetric_KpiBreakdown 多平台扩展

- **模块**: Category Growth > KPI Breakdown
- **任务**: 新增 JD / RLE / DY 平台指标，对齐口径文档格式与颜色配置
- **操作**: 修改
- **变更内容**:
  - 指标行数 14 → 56（新增 JD 14 行、RLE 14 行、DY 14 行）
  - 平台区分：MetricGroup/MetricName 追加空格（TM 0 / JD 1 / RLE 2 / DY 3）
  - 排序倍数：MetricGroup_Sort/MetricName_Sort（TM ×1 / JD ×10 / RLE ×100 / DY ×1000）
  - JD 渠道映射：直通车→快车、引力魔方→触点、全站推→海投
  - 格式类型对齐 Category Growth.md 口径：Cost% vs SLS% → delta_pt_1dp；SLS%/Cost MOB% → percent_1dp；ROI/New Customer Cost% → decimal_1dp（原 integer/percent）
  - 新增列：Metric_ColorPositive / Metric_ColorNegative / Metric_ColorZero / Metric_ColorDefault（参考 DIM_ColMetric_Keyword_Crowd）
- **关联文件**: KPI Breakdown/Dim_ColMetric_KpiBreakdown、口径文档/Category Growth.md
- **备注**: 未新增 Metric_IsCurrencyAmount（KPI Breakdown 无金额绝对值指标）；RLE/DY 渠道名称与 TM 一致

---

---

## [New Acquisition] 模块

### 子板块：KPIs

---

### 子板块：Ads Format Cost%

---

### 子板块：Controllable Ads Format Cost% Trend

---

### 子板块：Controllable Ads format breakdown — 引力魔方

---

### 子板块：Controllable Ads format breakdown — 直通车

---

### 子板块：KPIs Measure — 引力魔方 / 直通车

## [2026-11-09 17:44] 新增 — 层级矩阵 Parent% 直接父级花费占比

- **模块**: New Acquisition > KPIs Measure
- **任务**: 为引力魔方及直通车矩阵新增子项占直接父类的 Parent%
- **操作**: 修改
- **变更内容**:
  - 新增 `Parent% 引力魔方 Value`、`Parent% 引力魔方 Display`，适配 `Total → customer_type → crowed_layer → crowed_type` 四级矩阵。
  - 新增 `Parent% 直通车 Value`、`Parent% 直通车 Display`，适配 `Total → customer_type → category → keyword_type → keyword_name` 五级矩阵。
  - 最深层优先 `ISINSCOPE` 判定；分母通过 `ALLSELECTED` 恢复当前层及下级的外部选择，保留祖先分组、平台、店铺、日期及转化周期。
  - 保留已有常量 Total 首层，不新增字段；Total 与原生总计均约定非零 Cost 时为 100%，分母为零或空时为空。
  - 补充逐层分母对照、示例、矩阵配置与验收清单；纠正文档中直通车 Cost% 仍写为旧 `plan_name / REMOVEFILTERS` 的说明。
  - 既有 28 个 DAX 定义保持不变，包括 Cost%、IsZero 及分组 Top10 度量。
- **关联文件**: `New Acquisition/KPIs Measure/KPIs_Measure_solution.md`
- **备注**: 静态检查及 20 条层级规则模拟通过；未连接 Power BI DAX 引擎执行，Top10 对实际矩阵父级小计及外层集合的影响仍需报表验收。

---
