# Sales Performance Details by Channel 矩阵解决方案

> **版本**: v1.7
> **功能说明**: 按渠道展开的销售明细矩阵：列 = ChannelGroup > Label > ColName 三层（86 列），行 = 商品维度六选一；SLS Unit / SLS Amt / vs LP / 占比（SLS Amt% / Vert. Amt% / Horiz. Amt%）/ LTD ST%（全渠道）/ EOH Unit / AUR / MD 十种指标由 ColType 路由；期末时点取 end period 最后一天；LY 商品维度按 product_type 上年同季映射；矩阵视觉对象级别筛选 [Sales Performance Details Row IsVisible] = 1 隐藏 TTL 本期 / 上期均无销售且期末无库存的行，保留行内的空值由 Cell Display 按列格式显示 0 文本（金额 币种符号 & 0 / 整数 0 / 百分比 0%，不带小数位与正号），极小负值补负号
> **模块**: RL E2E Merch Dashboard - Merchandise Performance Overview Tab - Sales Performance Details by Channel
> **关联口径**: 口径文档/口径Markdown格式/Merchandise Performance Overview.md - 子模块六：Sales Performance Details by Channel（§33-§41）
> **数据底表（销售类）**: a02_e2e_product_performance_sales_summary_d
> **数据底表（库存类）**: a02_e2e_product_performance_inv_summary_d
> **关联维度**: Dim_ColMetric_Sales_Performance_Details（列，三层 ChannelGroup > Label > ColName）、Slicer_Time_Frame_Min_This / Max_This / Min_Last / Max_Last（时间）、Slicer_Currency_Selection（币种）、Slicer_Product_Type（商品维度，行字段来源 + LY 上年同季映射）

---

## 1. 需求理解

### 1.1 模块定位

Sales Performance Details by Channel 是按渠道展开的销售明细矩阵：

- **列**：三层结构 ChannelGroup（Platform / Store）> Label（页面显示标签）> ColName（指标列），共 86 列
  - Platform 组：TTL（8 列）+ Tmall / JD / RLE / DY（各 7 列）
  - Store 组：TTL（8 列）+ Tmall / JD / RLE / DY_Family / DY_W / DY_MN（各 7 列）
  - TTL 列组合：SLS Unit、SLS Amt、vs LP、SLS Amt%、LTD ST%、EOH Unit、AUR、MD
  - 非 TTL 列组合：SLS Unit、SLS Amt、vs LP、Vert. Amt%、Horiz. Amt%、AUR、MD
  - MD（本次新增，12 列每组末位）：1 - sum(net_sales_amt) / sum(msrp_net_sales_amt)（分子为 net_sales_amt，业务确认），percent_0dp；口径来源为业务新增指令（原口径文档 §33-§41 未含 MD）
- **行**：商品维度字段六选一拉到矩阵（`Slicer_Label[brand]` / `Slicer_Super_Season[super_season]` / `Slicer_Product_Type[product_type]` / `Slicer_AX_Class[ax_class]` / `Slicer_Md_Type[md_type]` / `Slicer_Division[division]`，六张维度表与两张事实表一对多关联）

### 1.2 路由维度

| 路由维度 | 来源                                                                  | 类型       | 说明                                                                                                        |
| -------- | --------------------------------------------------------------------- | ---------- | ----------------------------------------------------------------------------------------------------------- |
| 渠道     | Dim_ColMetric_Sales_Performance_Details 的 ChannelGroup + Label_Value | 断开列维度 | Platform 组过滤事实表 [platform]，Store 组过滤 [shop_name]；Label_Value = "TTL" 时走 ALLSELECTED 全渠道合计 |
| 指标     | Dim_ColMetric_Sales_Performance_Details 的 ColType                    | 断开列维度 | 10 种：SLS Unit / SLS Amt / vs LP / SLS Amt% / Vert. Amt% / Horiz. Amt% / LTD ST% / EOH Unit / AUR / MD     |
| 行维度   | Slicer_ 商品维度表字段六选一                                          | 维度表字段 | 一次只使用一个字段；占比分母类别总计用 ALLSELECTED 移除该行维度筛选                                         |

**Label → 事实表实际值映射**（已核对 Slicer_Platform_Selection / Slicer_Store_Name）：

| ChannelGroup | Label                                       | Label_Value                                | 说明                                                                   |
| ------------ | ------------------------------------------- | ------------------------------------------ | ---------------------------------------------------------------------- |
| Platform     | TTL                                         | TTL（特殊标记）                            | ALLSELECTED 移除视觉对象内部 platform / shop_name 筛选，保留外部切片器 |
| Platform     | Tmall / JD / RLE / DY                       | TM / JD / RLE / DY                         | 过滤 [platform]                                                        |
| Store        | TTL                                         | TTL（特殊标记）                            | 同上，全店铺合计                                                       |
| Store        | Tmall / JD / RLE / DY_Family / DY_W / DY_MN | TM / JD / RLE_CN / DY_Family / DY_W / DY_M | 过滤 [shop_name]                                                       |

**TTL 特殊处理**：度量值中对 [platform] / [shop_name] 应用 ALLSELECTED——移除视觉对象内部的渠道筛选，保留外部切片器（Slicer_Platform_Selection / Slicer_Store_Name 等）的筛选，即 TTL = 外部筛选上下文下的全渠道合计。
**LTD ST% 例外**：LTD ST% 不走 TTL 渠道上下文，分子整表 REMOVEFILTERS 两张渠道维度表 = 全渠道（不受外部渠道切片器影响），与分母库存口径对齐，详见 §3.6。

**占比分母类别总计**：分母需要移除视觉对象内部的行形维度筛选、保留外部切片器。由于行维度六字段一次只用一个，度量值中同时 ALLSELECTED 这六个维度表【整表】（其余未上行的维度表整表 ALLSELECTED 为无操作），实现对所有商品维度的统计。

**ALLSELECTED 清单**：本模块 ALLSELECTED 分两类。① 六个商品维度表（Slicer_Label / Slicer_Super_Season / Slicer_Product_Type / Slicer_AX_Class / Slicer_Md_Type / Slicer_Division）——均为【整表】写法（按列排序隐藏筛选的原因见注意事项 5）。② 其余为事实表列级 `ALLSELECTED(sales[platform])` / `ALLSELECTED(sales[shop_name])`（渠道上下文构造、Horiz. Amt% 分母）——事实表这两列未配置按列排序、无排序列隐藏筛选，无需改整表；且不能写 `ALLSELECTED(sales)` 整表：整表写法会把行维度（商品字段）筛选一并移除，破坏渠道路由。

### 1.3 时间口径

| 口径                      | 时间范围                                                                                                       | 适用指标                                                                  |
| ------------------------- | -------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------- |
| This Period（区间类）     | data_date ∈ [Slicer_Time_Frame_Min_This[TimeFrame_Min], Slicer_Time_Frame_Max_This[TimeFrame_Max]]            | SLS Unit、SLS Amt、vs LP 分子、SLS Amt%、Vert. Amt%、Horiz. Amt%、AUR、MD |
| Last Period（vs LP 基线） | data_date ∈ [Slicer_Time_Frame_Min_Last[TimeFrame_Min], Slicer_Time_Frame_Max_Last[TimeFrame_Max]] **且 事实表[product_type_prev] ∈ 切片器选中值（上年同季）**            | vs LP 分母                                                                |
| End Period（期末时点类）  | **end period 最后一天** = Slicer_Time_Frame_Max_This[TimeFrame_Max]（单日时点，直接单日过滤）            | EOH Unit、LTD ST% 分母库存                                                |
| LTD 区间                  | data_date ∈ [Slicer_Time_Frame_Max_This[Fiscal_Year_First_Day]（end period 所在财年第一天）, This Period end] | LTD ST% 分子销售（全渠道）                                                         |

说明：

- vs LP 是 this period 和 last period 对比，受 last period 时间筛选器影响
- vs LP 分母的商品维度为上年同季：product_type 切片器选 FA26 时，Last Period 取 product_type_prev = FA26 的销售（即去年 FA25 的数据）；行维度为 product_type 时，每一行取该行季度的上一季（行 FA26 → 去年 FA25）；切片器未选时见注意事项 19
- LTD ST% 销售区间 = end period 所在财年第一天起算至 This Period end（起点读 Slicer_Time_Frame_Max_This[Fiscal_Year_First_Day] 财年日历字段，非固定日期）
- LTD ST% 为全渠道口径：分子不受 Slicer_Platform_Selection / Slicer_Store_Name 渠道切片器影响，与无渠道维度的分母库存对齐
- 期末时点类实现为「end period 最后一天」：= Max_This 表 TimeFrame_Max，inv[data_date] = TimeFrame_Max 直接单日过滤——原「范围内最后一个有数据的快照日」回退模式已移除；快照表按日存储只取单日，整段区间求和会重复计数库存；边界：进行中的时间单位（TimeFrame_Max 在未来）或该日快照未产出时，EOH Unit / LTD ST% 分母返回 BLANK（口径忠实：期末未到无期末值）

---

## 2. 现状分析

- 数据底表 `a02_e2e_product_performance_sales_summary_d`（日粒度）：net_sales_amt / net_sales_qty / md_net_sales_amt / msrp_net_sales_amt 及全部商品维度字段（brand、super_season、product_type、ax_class、md_type、division、framework、category_summary、special_supply、predictive_buy、computed_product_tag）+ platform / shop_name 渠道字段；platform 已在数据源层过滤 IN ('JD','TM','RLE','DY')
- 数据底表 `a02_e2e_product_performance_inv_summary_d`（日快照）：msrp_inv_amt / inv_qty，商品维度字段与 sales 表同名同构；**无 platform / shop_name 字段**，渠道筛选不影响库存侧；LTD ST% 分子为全渠道
- 事实表 `product_type_prev`（数据源加载层生成）：product_type 以两位数字结尾时末两位 +1（FA25 行的 prev = FA26，即充当哪位季度的上年同季），其余原值；Slicer_Product_Type 与两张事实表 `product_type` 一对多关联，筛选只传导到 product_type、不传导到 product_type_prev，LY 需在度量内显式处理
- 商品维度字段为 `brand`（品牌标签：W Polo、FJ、CL、PL、CW、M Polo、RRL、HM、Lauren；数据字典已由 label 统一更新为 brand），口径中的 "Label / Brand" 维度即该字段，本方案按 `brand` 实现
- 列维度表 `Dim_ColMetric_Sales_Performance_Details` 已存在（本目录），含 ChannelGroup / Label / Label_Value / ColName / ColType / Metric_Format / Metric_IsCurrencyAmount / 颜色字段
- 行维度六个字段取自六张 `Slicer_` 商品维度表，维度表与 sales、inv 两张事实表均一对多关联，行筛选经模型关系同时传导到两张表，度量内无需 TREATAS 或显式传递
- Slicer_Platform_Selection、Slicer_Store_Name、Slicer_AX_Class 等筛选器与事实表一对多关联，筛选自动传递，DAX 无需显式处理；例外：LTD ST% 分子整表 REMOVEFILTERS Slicer_Platform_Selection / Slicer_Store_Name 切断该传递
- Slicer_Time_Frame_Max_This 含 Fiscal_Year_First_Day 字段（按 TimeFrame_Min 落入的财年区间自关联财年日历生成），LTD ST% 区间起点直接读取（end period 所在财年第一天，非固定日期）
- 字段名已逐一核对数据字典

---

## 3. 方案设计

### 3.1 度量值分层

```
Act Base Value / LY Base Value
    ←  渠道上下文路由（ChannelGroup + Label_Value，TTL 走 ALLSELECTED；LTD ST% 例外 → 全渠道）
       + ColType 指标路由 + 行维度自然筛选，保留 RMB 原始值
       LY 商品维度：REMOVEFILTERS('Slicer_Product_Type') + 事实表 product_type_prev 命中选中值
       （行维度为 product_type 时，行上下文中的选中值即当前行值）
    ↓
Base Value（总路由）
    ←  vs LP = SLS Amt This / SLS Amt Last - 1（整表 REMOVEFILTERS + 渠道三条件重路由取分子）
       其余 9 种 ColType 直接取 Act Base Value
    ↓
Cell Value
    ←  金额类（Metric_IsCurrencyAmount = TRUE）汇率换算（÷ Currency_ExchangeRate）
    ↓
Cell Display
    ←  按 Metric_Format 格式化（integer / currency / delta_pct_0dp / percent_0dp）
    ←  空值按格式显示固定文本：金额 → 币种符号 & 0；整数 → 0；百分比 → 0%（不带小数位 / 正号）
    ←  极小负值：负数四舍五入后不带负号时在文本前补负号；Cell Value 保持返回空
    ↓
Cell Font Color / Cell Background Color
    ←  按 Metric_ColorRule 调度颜色 / ColName 层与上层背景区分

Row IsVisible（矩阵行过滤，视觉对象级别筛选 = 1）
←  固定到 Platform / TTL 列：SLS Amt TY / SLS Amt LY 任一 <> 0，或 EOH Unit TY > 0 → 1，其余行整行不显示
   （引用 Act Base Value / LY Base Value，渠道、时间、LY 上年同季口径自动继承）
```

### 3.2 渠道上下文构造（度量值内统一模式）

| 列位置            | platform 上下文                                           | shop_name 上下文                                |
| ----------------- | --------------------------------------------------------- | ----------------------------------------------- |
| TTL（两组）       | ALLSELECTED([platform])：移除视觉内部筛选，保留外部切片器 | ALLSELECTED([shop_name])：同左                  |
| Platform 组非 TTL | [platform] = Label_Value（与外部切片器取交集）            | ALLSELECTED([shop_name])（外部切片器自然生效）  |
| Store 组非 TTL    | ALLSELECTED([platform])（外部切片器自然生效）             | [shop_name] = Label_Value（与外部切片器取交集） |

实现为两个表变量 `__PlatformCtx` / `__ShopNameCtx`（UNION+FILTER 构造，保证表类型稳定），作为 CALCULATE 过滤器统一传入 sales 侧聚合（**LTD ST% 分子除外**，见 §3.6）。

**LTD ST%（仅 TTL 列）不走渠道上下文**：原写法沿用 TTL 分支（`ALLSELECTED([platform])`，保留外部渠道切片器），外部选了 Platform / Store 切片器时分子被收窄，而分母库存表无渠道字段不受影响，比率失真。分子整表 REMOVEFILTERS 两张渠道维度表 = 全渠道。

### 3.3 指标口径（ColType 路由）

| ColType     | 数据底表    | 时间口径                | 公式                                                                                           | 格式          |
| ----------- | ----------- | ----------------------- | ---------------------------------------------------------------------------------------------- | ------------- |
| SLS Unit    | sales       | This Period 区间        | sum(net_sales_qty)                                                                             | integer       |
| SLS Amt     | sales       | This Period 区间        | sum(net_sales_amt)                                                                             | currency      |
| vs LP       | sales       | This / Last 区间        | SLS Amt This / SLS Amt Last - 1（Last 侧按 product_type 上年同季取数）                        | delta_pct_0dp |
| SLS Amt%    | sales       | This Period 区间        | 单元格 SLS Amt / 该列渠道全部商品维度合计                                                      | percent_0dp   |
| Vert. Amt%  | sales       | This Period 区间        | 单元格 SLS Amt / 该列渠道全部商品维度合计（与 SLS Amt% 公式结构相同，渠道上下文为对应 Label）  | percent_0dp   |
| Horiz. Amt% | sales       | This Period 区间        | 单元格 SLS Amt / 该行商品维度全渠道合计                                                        | percent_0dp   |
| LTD ST%     | sales + inv | LTD 区间 / 期末最后一天 | LTD 销售金额（全渠道）/（LTD 销售金额 + 期末库存金额）                                                  | percent_0dp   |
| EOH Unit    | inv         | 期末最后一天（单日）    | sum(inv_qty)（口径 §40 原文写作 sum(msrp_inv_amt)，按「数量」定义实现为 inv_qty，需业务确认） | integer       |
| AUR         | sales       | This Period 区间        | sum(net_sales_amt) / sum(net_sales_qty)                                                        | currency      |
| MD          | sales       | This Period 区间        | 1 - sum(net_sales_amt) / sum(msrp_net_sales_amt)（分母空或 0 → BLANK）          | percent_0dp   |

### 3.4 占比指标分子分母

| 指标                     | 分子                                                | 分母                                                                              |
| ------------------------ | --------------------------------------------------- | --------------------------------------------------------------------------------- |
| SLS Amt%（TTL 列）       | 当前单元格 SLS Amt（TTL 渠道上下文 + 当前行商品）   | TTL 渠道上下文 + ALLSELECTED 六商品维度表【整表】（全部行合计）                       |
| Vert. Amt%（非 TTL 列）  | 当前单元格 SLS Amt（Label_Value 渠道 + 当前行商品） | 同渠道上下文 + ALLSELECTED 六商品维度表【整表】（该渠道列全部行合计）                 |
| Horiz. Amt%（非 TTL 列） | 当前单元格 SLS Amt（Label_Value 渠道 + 当前行商品） | 当前行商品 + ALLSELECTED([platform]) + ALLSELECTED([shop_name])（该行全渠道合计） |

ALLSELECTED 六商品维度表【整表】：`Slicer_Label` / `Slicer_Super_Season` / `Slicer_Product_Type` / `Slicer_AX_Class` / `Slicer_Md_Type` / `Slicer_Division` 同时 ALLSELECTED 整表——一次只有一个维度表在矩阵行上，其余维度表为无操作；移除视觉对象内部的行维度筛选（含按列排序隐式带入的排序列筛选），保留外部切片器。

### 3.5 inv 侧行维度筛选传递

EOH Unit 与 LTD ST% 分母取数 inv 表。行维度字段取自六张 `Slicer_` 商品维度表（`Slicer_Label` / `Slicer_Super_Season` / `Slicer_Product_Type` / `Slicer_AX_Class` / `Slicer_Md_Type` / `Slicer_Division`），六张维度表与 sales、inv 两张事实表均一对多关联：行筛选沿关系同时传导到两张事实表，sales 侧与 inv 侧指标口径自然一致，度量内无需 TREATAS 或任何显式传递。inv 表无渠道字段，渠道上下文只作用于 sales 侧。

---

## 4. 度量值实现

### 4.1 Sales Performance Details Act Base Value（This Period 基础值）

```dax
Sales Performance Details Act Base Value =
// ========================================
// 度量值: Sales Performance Details Act Base Value
// Display Folder: Base Metrics
// 用途: This Period 基础值，按渠道上下文（ChannelGroup + Label_Value）+ ColType 路由，
//       覆盖 9 种基础指标列（SLS Unit / SLS Amt / SLS Amt% / Vert. Amt% / Horiz. Amt% /
//       LTD ST% / EOH Unit / AUR / MD），保留 RMB 原始值
//       vs LP 为跨期派生指标，在 Base Value 总路由中处理，本度量值不涉及
// 依赖: 'Dim_ColMetric_Sales_Performance_Details'[ChannelGroup, Label_Value, ColType]
//       Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       Slicer_Time_Frame_Max_This[Fiscal_Year_First_Day]（LTD 起算日 = end period 所在财年第一天）
// 数据底表: a02_e2e_product_performance_sales_summary_d（销售类）
//           a02_e2e_product_performance_inv_summary_d（库存类：EOH Unit / LTD ST% 分母）
// 口径备注: LTD ST% 分子全渠道——整表 REMOVEFILTERS 两张渠道维度表，不传渠道上下文，与无渠道维度的分母对齐
// 汇率换算: 不在此度量值处理，保持原始 RMB，由 Cell Value 层统一换算
// ========================================

// ── 渠道路由 ──
VAR __ChannelGroup = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[ChannelGroup], "Platform")
VAR __LabelValue = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[Label_Value], "TTL")
VAR __IsTTL = (__LabelValue = "TTL")

// ── 指标路由 ──
VAR __ColType = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[ColType])

// ── This Period 时间区间（区间类指标）──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── LTD 起算日 = end period 所在财年第一天（财年日历字段，非固定日期）──
VAR __LTDStartDate = SELECTEDVALUE(Slicer_Time_Frame_Max_This[Fiscal_Year_First_Day])

// ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 渠道上下文过滤器（platform 侧；UNION+FILTER 保证表类型稳定）──
//   TTL 列      → ALLSELECTED([platform])：移除视觉对象内部 platform 筛选，保留外部切片器
//   Platform 列 → [platform] = Label_Value（基于 ALLSELECTED 集，与外部切片器取交集）
//   Store 列    → 不限定 platform（ALLSELECTED 集，外部切片器自然生效）
VAR __PlatformCtx =
    UNION(
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
            __IsTTL
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
            (NOT __IsTTL) && __ChannelGroup = "Store"
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
            (NOT __IsTTL) && __ChannelGroup = "Platform"
                && 'a02_e2e_product_performance_sales_summary_d'[platform] = __LabelValue
        )
    )

// ── 渠道上下文过滤器（shop_name 侧）──
//   TTL 列   → ALLSELECTED([shop_name])：移除视觉对象内部 shop_name 筛选，保留外部切片器
//   Store 列 → [shop_name] = Label_Value（基于 ALLSELECTED 集，与外部切片器取交集）
//   Platform 列 → 不限定 shop_name（ALLSELECTED 集，外部切片器自然生效）
VAR __ShopNameCtx =
    UNION(
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
            __IsTTL
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
            (NOT __IsTTL) && __ChannelGroup = "Platform"
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
            (NOT __IsTTL) && __ChannelGroup = "Store"
                && 'a02_e2e_product_performance_sales_summary_d'[shop_name] = __LabelValue
        )
    )

// ═══ 基础聚合：SLS Amt / SLS Unit（This Period 区间 + 渠道上下文，行维度自然筛选）═══
VAR __SLSAmt_This =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        __PlatformCtx,
        __ShopNameCtx,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )
VAR __SLSUnit_This =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_qty]),
        __PlatformCtx,
        __ShopNameCtx,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )

// ═══ AUR（件单价 = SLS Amt / SLS Unit；金额类，双模式无关，汇率换算在 Cell Value 层）═══
VAR __AUR = DIVIDE(__SLSAmt_This, __SLSUnit_This)

// ═══ MD（平均折扣 = 1 - sum(net_sales_amt) / sum(msrp_net_sales_amt)；12 列，每组末位）═══
// 边界: 分母（吊牌金额）空或 0 时返回 BLANK，避免 1 - BLANK() = 1（即 100% 折扣）失真；
//       分子分母为同表金额字段（底表 RMB），折扣率不受币种选择影响
VAR __MdAmt =
    //（与 __SLSAmt_This 同源；保留独立变量便于 MD 口径独立调整）
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        __PlatformCtx,
        __ShopNameCtx,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )
VAR __MsrpAmt =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[msrp_net_sales_amt]),
        __PlatformCtx,
        __ShopNameCtx,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )
VAR __MD =
    IF(
        ISBLANK(__MsrpAmt) || __MsrpAmt = 0,
        BLANK(),
        1 - DIVIDE(__MdAmt, __MsrpAmt)
    )

// ═══ SLS Amt% / Vert. Amt%（占比 = 单元格 SLS Amt / 该列渠道全部商品维度合计）═══
// 两者公式结构相同，渠道上下文由列位置自动区分：
//   SLS Amt%（TTL 列）  → 渠道上下文 = TTL（ALLSELECTED platform / shop_name）
//   Vert. Amt%（非 TTL）→ 渠道上下文 = 对应 Label_Value
// 分母 ALLSELECTED 六个商品维度表【整表】（Slicer_Label / Slicer_Super_Season / Slicer_Product_Type / Slicer_AX_Class / Slicer_Md_Type / Slicer_Division）：
// 一次只有一个维度表在矩阵行上，其余维度表整表 ALLSELECTED 为无操作；移除视觉对象内部的行维度筛选（含按列排序隐式带入的排序列筛选），
// 保留外部切片器，实现对所有商品维度的统计。必须整表移除而不能只移除值列：值列配置「按列排序」后，视觉对象查询经 auto-existence（同表共存）
// 把排序列隐式并入 GroupBy 并合并为表粒度组合筛选（绑定发生在查询生成阶段）；只移除值列时排序列筛选独自存活——排序键与业务值 1:1（Sort 表内唯一），
// 1:1 反推等价于原值筛选，维度表仍被钉在当前行，分母与分子聚合范围重合，占比恒 100%（1:1 的指纹；Sort 不唯一则占比异常但非恒 100%）。
// 整表移除同时清掉值列与排序列筛选，分母恢复外部筛选下的全量
VAR __SLSAmt_Total_Channel =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        __PlatformCtx,
        __ShopNameCtx,
        ALLSELECTED('Slicer_Label'),
        ALLSELECTED('Slicer_Super_Season'),
        ALLSELECTED('Slicer_Product_Type'),
        ALLSELECTED('Slicer_AX_Class'),
        ALLSELECTED('Slicer_Md_Type'),
        ALLSELECTED('Slicer_Division'),
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )
VAR __SLSAmtPct = DIVIDE(__SLSAmt_This, __SLSAmt_Total_Channel)

// ═══ Horiz. Amt%（占比 = 单元格 SLS Amt / 该行商品维度全渠道合计）═══
// 分母移除渠道限定（ALLSELECTED platform / shop_name），保留行维度筛选与外部切片器
VAR __SLSAmt_Total_Row =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
        ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )
VAR __HorizAmtPct = DIVIDE(__SLSAmt_This, __SLSAmt_Total_Row)

// ═══ LTD ST%（LTD 售罄率%金额，仅 TTL 列；跨 sales + inv 双表；全渠道口径）═══
// 分子: LTD 销售金额 = 财年第一天（Fiscal_Year_First_Day）至 This Period end 的 net_sales_amt 合计（全渠道）
// 分母: LTD 销售金额 + 期末库存金额（inv 表期末快照日单日时点）
// 全渠道实现：分子不传 __PlatformCtx / __ShopNameCtx，改为 REMOVEFILTERS 渠道两张维度表【整表】——
//   inv 表无 platform / shop_name，分母天然全渠道，
//   分子同步全渠道才与分母口径对齐。切片器筛选落在维度表上，经 1:N 关系传播到 sales；移除维度表整表即无
//   渠道筛选可传播。整表而非列级：维度表有按列排序字段，只移除值列时排序列隐藏筛选独自存活，渠道切不干净。
//   不要写 REMOVEFILTERS(sales)：会把行字段 / 商品切片器经关系传播过来的筛选一并清掉。
//   Platform TTL 与 Store TTL 两列同值；切换 Platform / Store 切片器，LTD ST% 不变
// 行维度筛选通过六张商品维度表与 sales / inv 的 1:N 关系同时传导到两张事实表，
// 商品上下文（行字段与商品切片器）在度量内无需显式传递
VAR __LTDSalesAmt =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        REMOVEFILTERS('Slicer_Platform_Selection'),
        REMOVEFILTERS('Slicer_Store_Name'),
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __LTDStartDate,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )
VAR __InvAmt_End =
    CALCULATE(
        SUM('a02_e2e_product_performance_inv_summary_d'[msrp_inv_amt]),
        'a02_e2e_product_performance_inv_summary_d'[data_date] = __EndPeriodDate
    )
VAR __LTDSTPct = DIVIDE(__LTDSalesAmt, __LTDSalesAmt + __InvAmt_End)

// ═══ EOH Unit（期末库存数量，仅 TTL 列；inv 表期末快照日单日时点）═══
// 口径注意：原始口径 §40 公式写作 sum(msrp_inv_amt)（金额字段），与「期末库存数量」定义存在差异，
// 此处按数量口径 sum(inv_qty) 实现，需业务确认
VAR __EOHUnit =
    CALCULATE(
        SUM('a02_e2e_product_performance_inv_summary_d'[inv_qty]),
        'a02_e2e_product_performance_inv_summary_d'[data_date] = __EndPeriodDate
    )

RETURN
    SWITCH(
        __ColType,
        "SLS Unit",    __SLSUnit_This,   // SLS Unit Act
        "SLS Amt",     __SLSAmt_This,    // SLS Amt Act
        "SLS Amt%",    __SLSAmtPct,      // SLS Amt% Act（仅 TTL 列）
        "Vert. Amt%",  __SLSAmtPct,      // Vert. Amt% Act（非 TTL 列，渠道上下文自动区分）
        "Horiz. Amt%", __HorizAmtPct,    // Horiz. Amt% Act（非 TTL 列）
        "LTD ST%",     __LTDSTPct,       // LTD ST% Act（仅 TTL 列；全渠道）
        "EOH Unit",    __EOHUnit,        // EOH Unit Act（仅 TTL 列）
        "AUR",         __AUR,            // AUR Act
        "MD",          __MD,             // MD Act（12 列，每组末位）
        BLANK()
    )
```

### 4.2 Sales Performance Details LY Base Value（Last Period 基线）

```dax
Sales Performance Details LY Base Value =
// ========================================
// 度量值: Sales Performance Details LY Base Value
// Display Folder: Base Metrics
// 用途: vs LP 对比基线 = SLS Amt Last Period（受 last period 时间筛选器影响）
//       渠道上下文与 Act Base Value 完全一致（同列同渠道对比）
// 商品维度: 上年同季——Last Period 按事实表 product_type_prev 取数，不用 product_type；
//       行维度为 product_type（Slicer_Product_Type 字段）时选中值即当前行值，
//       该行 LY = 去年同季（行 FA26 的 LY = 去年 FA25 的销售）；其余行维度按切片器选中值取数
// 说明: 仅在 Base Value 总路由的 vs LP 分支中被调用（ColType = "vs LP" 时有效）；
//       Last Period 直接读 Slicer_Time_Frame_Min_Last / Max_Last 筛选器，
//       依赖模型中 Last 表与主时间筛选器的既有关系配置
// 汇率换算: 不在此度量值处理，保持原始 RMB
// ========================================

// ── 渠道路由 ──
VAR __ChannelGroup = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[ChannelGroup], "Platform")
VAR __LabelValue = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[Label_Value], "TTL")
VAR __IsTTL = (__LabelValue = "TTL")

// ── 指标路由（仅 vs LP 列有效）──
VAR __ColType = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[ColType])

// ── Last Period 时间区间 ──
VAR __PeriodMin_LY = SELECTEDVALUE(Slicer_Time_Frame_Min_Last[TimeFrame_Min])
VAR __PeriodMax_LY = SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Max])

// ── 商品维度（上年同季）：切片器选中值 ──
// 必须在移除筛选【之前】的上下文捕获：下方 CALCULATE 内已 REMOVEFILTERS('Slicer_Product_Type')，
// 在其内部取 VALUES 会还原成全表值，等于没有过滤。未选时 VALUES 即全表值 = 全选；
// 行维度使用 Slicer_Product_Type[product_type] 时，行上下文中的 VALUES 即当前行值，
// 该行自动按「上一季」取数（行 FA26 → 去年 FA25）
VAR __SelectedProductType = VALUES('Slicer_Product_Type'[product_type])

// ── 上期商品过滤器 ──
VAR __PrevFilter_Sales =
    FILTER(
        ALL('a02_e2e_product_performance_sales_summary_d'[product_type_prev]),
        'a02_e2e_product_performance_sales_summary_d'[product_type_prev] IN __SelectedProductType
    )

// ── 渠道上下文过滤器（platform 侧，构造逻辑同 Act Base Value）──
VAR __PlatformCtx =
    UNION(
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
            __IsTTL
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
            (NOT __IsTTL) && __ChannelGroup = "Store"
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
            (NOT __IsTTL) && __ChannelGroup = "Platform"
                && 'a02_e2e_product_performance_sales_summary_d'[platform] = __LabelValue
        )
    )

// ── 渠道上下文过滤器（shop_name 侧）──
VAR __ShopNameCtx =
    UNION(
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
            __IsTTL
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
            (NOT __IsTTL) && __ChannelGroup = "Platform"
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
            (NOT __IsTTL) && __ChannelGroup = "Store"
                && 'a02_e2e_product_performance_sales_summary_d'[shop_name] = __LabelValue
        )
    )

RETURN
    IF(
        __ColType = "vs LP",
        CALCULATE(
            SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
            __PlatformCtx,
            __ShopNameCtx,
            REMOVEFILTERS('Slicer_Product_Type'),
            __PrevFilter_Sales,
            'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin_LY,
            'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax_LY
        )
    )
```

### 4.3 Sales Performance Details Base Value（总路由）

```dax
Sales Performance Details Base Value =
// ========================================
// 度量值: Sales Performance Details Base Value
// Display Folder: Base Metrics
// 用途: 总路由，按 ColType 分发
//       - vs LP → SLS Amt This Period / SLS Amt Last Period - 1
//       - 其余 9 种 ColType → 直接取 Act Base Value
//
// vs LP 分子重路由机制（整表 REMOVEFILTERS + 三条件重建）:
//   矩阵列头三层（ChannelGroup > Label > ColName）在视觉对象查询（SUMMARIZECOLUMNS）中
//   以 GroupBy 组合筛选形式存在，REMOVEFILTERS(Dim[ColName]) 单列写法无法从组合筛选中
//   剥离 ColName 部分——ColName（vs LP 列）筛选残留，与新加的 ColType = "SLS Amt" 互斥
//   → Dim 表空集 → 分子始终 BLANK
//   正确做法：CALCULATE 外先捕获当前列 ChannelGroup / Label_Value 标量值，
//   REMOVEFILTERS(整表) 清除断开维度全部筛选，再以 ChannelGroup + Label_Value +
//   ColType = "SLS Amt" 三条件重建，唯一定位同渠道的 SLS Amt 列取分子
//
// 空值规则: Last Period 值为空或 0 时 vs LP 返回 BLANK
// ========================================
    VAR __ColType = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[ColType])

    // ── vs LP 分子：当前列渠道上下文下的 This Period SLS Amt ──
    // 先捕获标量再清筛选：整表 REMOVEFILTERS 后按三条件重建，避免组合筛选残留互斥
    VAR __ChannelGroup = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[ChannelGroup])
    VAR __LabelValue = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[Label_Value])
    VAR __SLSAmt_This =
        IF(
            __ColType = "vs LP",
            CALCULATE(
                [Sales Performance Details Act Base Value],
                REMOVEFILTERS('Dim_ColMetric_Sales_Performance_Details'),
                'Dim_ColMetric_Sales_Performance_Details'[ChannelGroup] = __ChannelGroup,
                'Dim_ColMetric_Sales_Performance_Details'[Label_Value] = __LabelValue,
                'Dim_ColMetric_Sales_Performance_Details'[ColType] = "SLS Amt"
            )
        )

    // ── vs LP 分母：当前列渠道上下文下的 Last Period SLS Amt ──
    VAR __SLSAmt_Last =
        IF(
            __ColType = "vs LP",
            [Sales Performance Details LY Base Value]
        )

    // ── vs LP = This / Last - 1 ──
    VAR __vsLPResult =
        IF(
            __ColType = "vs LP",
            IF(
                ISBLANK(__SLSAmt_Last) || __SLSAmt_Last = 0,
                BLANK(),
                DIVIDE(__SLSAmt_This, __SLSAmt_Last) - 1
            )
        )

    RETURN
        SWITCH(
            __ColType,
            "vs LP", __vsLPResult,                          // vs LP（12 列，每组各 Label 下 1 列）
            [Sales Performance Details Act Base Value]   // 其余 8 种 ColType 直接取 Act
        )
```

### 4.4 Sales Performance Details Cell Value（对外值，含汇率换算）

```dax
Sales Performance Details Cell Value =
// ========================================
// 度量值: Sales Performance Details Cell Value
// Display Folder: Cell Values
// 用途: 对外暴露的单元格值
//       - 金额类（Metric_IsCurrencyAmount = TRUE：SLS Amt / AUR）→ 按汇率换算
//       - 其余（数量类 / 比率类 / vs LP 派生）→ 直接返回 Base Value，不换算
// 依赖: [Sales Performance Details Base Value],
//       'Dim_ColMetric_Sales_Performance_Details'[Metric_IsCurrencyAmount],
//       Slicer_Currency_Selection[Currency_ExchangeRate]
//
// 汇率换算规则:
//   - 数据底表存储 RMB 原始值，USD 时通过 ÷ Currency_ExchangeRate 换算
//   - RMB 时 Currency_ExchangeRate = 1，换算前后值相同
//   - Base Value 层始终保留 RMB 原始值，确保派生计算口径一致；换算集中在展示层，便于管理
// ========================================
    VAR __BaseValue = [Sales Performance Details Base Value]
    VAR __IsCurrencyAmount = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[Metric_IsCurrencyAmount], FALSE)
    VAR __ExchangeRate = SELECTEDVALUE(Slicer_Currency_Selection[Currency_ExchangeRate], 1)

    RETURN
        IF(
            ISBLANK(__BaseValue),
            BLANK(),
            IF(
                __IsCurrencyAmount,
                DIVIDE(__BaseValue, __ExchangeRate),   // 金额类: 汇率换算
                __BaseValue                            // 其他: 不换算
            )
        )
```

### 4.5 Sales Performance Details Cell Display（格式化显示）

```dax
Sales Performance Details Cell Display =
// ========================================
// 度量值: Sales Performance Details Cell Display
// Display Folder: Formatting
// 用途: 按 Metric_Format 单字段格式化显示
// 依赖: [Sales Performance Details Cell Value],
//       'Dim_ColMetric_Sales_Performance_Details'[Metric_Format],
//       Slicer_Currency_Selection[Currency_Symbol]
//
// 格式类型（口径文档未定义本模块数据格式，按页面设计 + 模版复用/数据类型和格式总览.md 推定，
// 业务确认后可调整）:
//   integer       → FORMAT(__Value, "#,##0") 整数千分位（SLS Unit / EOH Unit）
//   currency      → __CurrencySymbol & FORMAT(__Value, "#,##0")（SLS Amt / AUR，符号由币种切片器决定）
//   delta_pct_0dp → IF(__Value>0,"+","") & FORMAT(__Value,"#,##0%") 百分比整数变化，含正号（vs LP）
//   percent_0dp   → FORMAT(__Value, "#,##0%") 百分比整数（SLS Amt% / Vert. Amt% / Horiz. Amt% / LTD ST% / MD）
// 说明: Cell Value 层已完成汇率换算，Display 层只负责符号拼接
// 空值规则（两套写法二选一，见 RETURN；数值层 Cell Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值按列格式显示固定文本——金额 → 币种符号 & "0"，
//            整数 → "0"，百分比（含 vs LP 变化率）→ "0%"（不带小数位、不带正号）；
//            计算得到的 0 按原格式显示
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号（显示 -0% / -0）
// 全空行由 [Sales Performance Details Row IsVisible] 视觉筛选隐藏
// ========================================
    VAR __Value = [Sales Performance Details Cell Value]
    VAR __Format = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[Metric_Format])
    VAR __CurrencySymbol = SELECTEDVALUE(Slicer_Currency_Selection[Currency_Symbol], "¥")
    VAR __IsEmpty = ISBLANK(__Value)

    // ── 有值时的格式化文本 ──
    VAR __Text =
        SWITCH(
            __Format,
                // ─── 金额类（货币符号 + 千分位整数）───
                "currency",
                    __CurrencySymbol & FORMAT(__Value, "#,##0"),                                    // ¥640,299
                // ─── 整数千分位（数量类）───
                "integer",
                    FORMAT(__Value, "#,##0"),                                                       // 3,160
                // ─── 百分比整数，不含正号（占比 / LTD ST%）───
                "percent_0dp",
                    FORMAT(__Value, "#,##0%"),                                                      // 26%
                // ─── 百分比整数变化，含正号（vs LP）───
                "delta_pct_0dp",
                    IF(__Value > 0, "+", "") & FORMAT(__Value, "#,##0%"),                           // +26% / -3%
                // ─── 扩展格式（便于后续快速调整）───
                "currency_M_K_Int_0db",
                    IF(
                        __Value < 1000,
                        __CurrencySymbol & FORMAT(__Value, "#,##0"),                                // ¥999
                        IF(
                            __Value < 1000000,
                            __CurrencySymbol & FORMAT(__Value / 1000, "#,##0.0") & "K",             // ¥1.5K
                            __CurrencySymbol & FORMAT(__Value / 1000000, "#,##0.0") & "M"           // ¥1.5M
                        )
                    ),
                "integer_M_K_Int_0db",
                    IF(
                        __Value < 1000,
                        FORMAT(__Value, "#,##0"),                                                   // 999
                        IF(
                            __Value < 1000000,
                            FORMAT(__Value / 1000, "#,##0.0") & "K",                                // 1.5K
                            FORMAT(__Value / 1000000, "#,##0.0") & "M"                              // 1.5M
                        )
                    ),
                "percent_1dp",
                    FORMAT(__Value, "#,##0.0%"),                                                    // 26.5%
                "delta_pct_1dp",
                    IF(__Value > 0, "+", "") & FORMAT(__Value, "#,##0.0%"),                         // +14.5%
                "decimal_1dp",
                    FORMAT(__Value, "#,##0.0"),                                                     // 203.5
                // ─── 默认 ─────────────────────────────────
                FORMAT(__Value, "#,##0.00")
        )

    // ── 空值时的固定文本（按格式，不带小数位 / 正号）──
    VAR __EmptyText =
        SWITCH(
            __Format,
            "currency", __CurrencySymbol & "0",
            "currency_M_K_Int_0db", __CurrencySymbol & "0",
            "integer", "0",
            "integer_M_K_Int_0db", "0",
            "decimal_1dp", "0",
            "0%"
        )

    VAR __SignedText =
        IF(
            ISNUMBER(__Value) && __Value < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )

    RETURN
        // ── 方案一（启用）：空值按格式显示 0 ──
        IF(
            __IsEmpty,
            __EmptyText,
            __SignedText
        )
        // ── 方案二（停用）：空值显示 "-" ──
        // IF(
        //     __IsEmpty,
        //     "-",
        //     __SignedText
        // )
```

### 4.6 Sales Performance Details Cell Font Color（字体颜色）

```dax
Sales Performance Details Cell Font Color =
// ========================================
// 度量值: Sales Performance Details Cell Font Color
// Display Folder: Formatting
// 用途: 按 Metric_ColorRule 字段分发字体颜色
// 依赖: [Sales Performance Details Cell Value],
//       'Dim_ColMetric_Sales_Performance_Details'[Metric_ColorRule, Metric_ColorPositive/Negative/Zero/Default]
//
// 颜色规则:
//   1. 全部基础指标列（SLS Unit / SLS Amt / SLS Amt% / Vert. Amt% / Horiz. Amt% /
//      LTD ST% / EOH Unit / AUR）固定 #252423 → "fixed_black"
//   2. vs LP（比率为正/负/零三色）→ "pos_neg_zero"
// ========================================
    VAR __Value = [Sales Performance Details Cell Value]
    VAR __ColorRule = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[Metric_ColorRule], "fixed_default")
    VAR __ColorPositive = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[Metric_ColorPositive], "#1A9018")
    VAR __ColorNegative = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[Metric_ColorNegative], "#D64550")
    VAR __ColorZero = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[Metric_ColorZero], "#E1C233")
    VAR __ColorDefault = SELECTEDVALUE('Dim_ColMetric_Sales_Performance_Details'[Metric_ColorDefault], "#5F6165")

    RETURN
        SWITCH(
            __ColorRule,
            "fixed_black",   "#252423",
            "pos_neg_zero",
                SWITCH(
                    TRUE(),
                    ISBLANK(__Value), __ColorDefault,
                    __Value > 0,      __ColorPositive,
                    __Value < 0,      __ColorNegative,
                    __Value = 0,      __ColorZero,
                    __ColorDefault
                ),
            "fixed_default", __ColorDefault,
            __ColorDefault
        )
```

### 4.7 Sales Performance Details Cell Background Color（背景色）

```dax
Sales Performance Details Cell Background Color =
// ========================================
// 度量值: Sales Performance Details Cell Background Color
// Display Folder: Formatting
// 用途: 区分 ColName 层（指标列）与上层（Label / ChannelGroup）的背景色
// 依赖: ISINSCOPE('Dim_ColMetric_Sales_Performance_Details'[ColName])
// ========================================
    VAR __IsMetricCol = ISINSCOPE('Dim_ColMetric_Sales_Performance_Details'[ColName])
    RETURN
        IF(
            __IsMetricCol,
            "#FFFFFF",   // ColName 层（指标列）: 白色
            "#E6D9C7"    // Label / ChannelGroup 层: 中米色
        )
```

### 4.8 Sales Performance Details Row IsVisible（矩阵行过滤度量，视觉对象筛选）

```dax
Sales Performance Details Row IsVisible =
// ========================================
// 度量值: Sales Performance Details Row IsVisible
// 中文名: 矩阵行可见性（TTL 有销售或有库存）
// Display Folder: Visual Filters
// 用途: 矩阵的视觉对象级别筛选——保留 TTL 列 SLS Amt TY / SLS Amt LY 任一 <> 0，
//       或 EOH Unit TY > 0 的商品行；其余行整行不显示
// 返回: 1（行显示）或 0（行隐藏）
// 判定: TTL [SLS Amt TY] <> 0 OR TTL [EOH Unit TY] > 0 OR TTL [SLS Amt LY] <> 0
// 依赖: [Sales Performance Details Act Base Value]（§4.1）、[Sales Performance Details LY Base Value]（§4.2）
// 使用方式: 矩阵视觉对象级别筛选 → [Sales Performance Details Row IsVisible] = 1
// 设计说明:
//   1. 固定到 Platform / TTL 列判断：先 REMOVEFILTERS 整张列维度表，再以
//      ChannelGroup + Label_Value + ColType 三条件重建（同 §4.3 vs LP 分子重路由模式）——
//      不移除当前列筛选时，结果会随所在列变化。Platform TTL 与 Store TTL 的渠道上下文
//      相同（对 platform / shop_name 均 ALLSELECTED），用哪一组结果一致
//   2. 三个值直接引用已有度量值：渠道上下文、This Period / Last Period 时间口径、
//      LY 上年同季（product_type_prev）自动继承；LY Base Value 仅在 ColType = "vs LP"
//      时有值，故按 vs LP 列重路由取 TTL 的 Last Period SLS Amt
//   3. 比较前先用 ISNUMBER 判断，非数字（BLANK 或计算组改写出的文本 "-"）按无数据处理
//   4. 本模块无 EOH Unit LY 指标，行过滤不涉及库存的上期值
//   5. 视觉对象级别筛选按「行 × 列」单元格逐个求值，本度量值的结果与列无关，
//      同一行各单元格结果一致 → 整行保留或整行隐藏
// ========================================

// ── TTL 列的 SLS Amt TY（This Period，移除当前列筛选后重建 Platform / TTL 上下文）──
VAR __SlsAmtTY =
    CALCULATE(
        [Sales Performance Details Act Base Value],
        REMOVEFILTERS('Dim_ColMetric_Sales_Performance_Details'),
        'Dim_ColMetric_Sales_Performance_Details'[ChannelGroup] = "Platform",
        'Dim_ColMetric_Sales_Performance_Details'[Label_Value] = "TTL",
        'Dim_ColMetric_Sales_Performance_Details'[ColType] = "SLS Amt"
    )

// ── TTL 列的 EOH Unit TY（期末最后一天库存数量）──
VAR __EohUnitTY =
    CALCULATE(
        [Sales Performance Details Act Base Value],
        REMOVEFILTERS('Dim_ColMetric_Sales_Performance_Details'),
        'Dim_ColMetric_Sales_Performance_Details'[ChannelGroup] = "Platform",
        'Dim_ColMetric_Sales_Performance_Details'[Label_Value] = "TTL",
        'Dim_ColMetric_Sales_Performance_Details'[ColType] = "EOH Unit"
    )

// ── TTL 列的 SLS Amt LY（Last Period，商品按上年同季取数；LY Base Value 仅 vs LP 列有值）──
VAR __SlsAmtLY =
    CALCULATE(
        [Sales Performance Details LY Base Value],
        REMOVEFILTERS('Dim_ColMetric_Sales_Performance_Details'),
        'Dim_ColMetric_Sales_Performance_Details'[ChannelGroup] = "Platform",
        'Dim_ColMetric_Sales_Performance_Details'[Label_Value] = "TTL",
        'Dim_ColMetric_Sales_Performance_Details'[ColType] = "vs LP"
    )

// ── 非数字（BLANK 或计算组改写后的文本 "-"）按无数据处理 ──
VAR __HasSlsAmtTY = IF(ISNUMBER(__SlsAmtTY), __SlsAmtTY <> 0, FALSE)
VAR __HasEohUnitTY = IF(ISNUMBER(__EohUnitTY), __EohUnitTY > 0, FALSE)
VAR __HasSlsAmtLY = IF(ISNUMBER(__SlsAmtLY), __SlsAmtLY <> 0, FALSE)

RETURN
    IF(
        __HasSlsAmtTY
            || __HasEohUnitTY
            || __HasSlsAmtLY,
        1,   // 任一条件成立：保留该行
        0    // TTL 本期 / 上期均无销售且期末无库存：该行不显示
    )
```

---

## 5. 度量值清单与 Display Folder

| 序号 | 度量值名称                                      | Display Folder | 用途                                                                                      |
| ---- | ----------------------------------------------- | -------------- | ----------------------------------------------------------------------------------------- |
| 1    | Sales Performance Details Act Base Value        | Base Metrics   | This Period 基础值（9 种基础 ColType）；渠道上下文 + ColType 路由（LTD ST% 分子全渠道）；RMB 原值               |
| 2    | Sales Performance Details LY Base Value         | Base Metrics   | Last Period SLS Amt 基线（vs LP 分母）；商品维度按 product_type 上年同季（行维度为 product_type 时取该行上一季）                                                    |
| 3    | Sales Performance Details Base Value            | Base Metrics   | 总路由（vs LP 派生 + 整表 REMOVEFILTERS + 渠道三条件重路由；其余直接取 Act）；86 列全覆盖 |
| 4    | Sales Performance Details Cell Value            | Cell Values    | 对外值：金额类（SLS Amt / AUR）汇率换算（÷ Currency_ExchangeRate）                       |
| 5    | Sales Performance Details Cell Display          | Formatting     | 格式化显示文本（integer / currency / delta_pct_0dp / percent_0dp + 扩展格式）；空值显示 "-" |
| 6    | Sales Performance Details Cell Font Color       | Formatting     | 字体颜色（基础指标=fixed_black；vs LP=pos_neg_zero 三色）                                 |
| 7    | Sales Performance Details Cell Background Color | Formatting     | 背景色（ColName 层#FFFFFF vs 上层 #E6D9C7）                                               |
| 8    | Sales Performance Details Row IsVisible          | Visual Filters | 矩阵行过滤：TTL 的 SLS Amt TY / SLS Amt LY 任一 <> 0 或 EOH Unit TY > 0 → 1；矩阵视觉对象级别筛选 `= 1` |

---

## 6. 血缘关系图

```
┌─────────────────────────────────────────────────────────────────────┐
│                        数据源层                                      │
│  a02_e2e_product_performance_sales_summary_d（销售类，日粒度）       │
│  字段: data_date, platform, shop_name,                              │
│        brand, super_season, product_type, ax_class,                 │
│        md_type, division, framework, ...                            │
│        net_sales_amt, net_sales_qty, md_net_sales_amt,              │
│        msrp_net_sales_amt                                           │
│  a02_e2e_product_performance_inv_summary_d（库存类，日快照）        │
│  字段: data_date + 商品维度（与 sales 同名同构，无渠道字段）,        │
│        msrp_inv_amt, inv_qty                                        │
└──────────────────────────────┬──────────────────────────────────────┘
                               │ 渠道/商品切片器 1:N 自动传递
                               ▼
┌─────────────────────────────────────────────────────────────────────┐
│                        度量值层                                      │
│                                                                     │
│  ┌───────────────────────────┐   ┌───────────────────────────┐      │
│  │ Sales Performance Details │   │ Sales Performance Details │      │
│  │ Act Base Value            │   │ LY Base Value             │      │
│  │ (This Period + 期末快照   │   │ (Last Period SLS Amt)     │      │
│  │  + LTD 区间)              │   └────────────┬──────────────┘      │
│  └────────────┬──────────────┘                │                     │
│               │        ┌──────────────────────────────┐             │
│               │◄───────│ Dim_ColMetric_Sales_         │             │
│               │        │ Performance_Details          │             │
│               │        │ (ChannelGroup/Label/         │             │
│               │        │  Label_Value/ColType)        │             │
│               │        ├──────────────────────────────┤             │
│               │◄───────│ Slicer_Time_Frame_Min/Max_   │             │
│               │        │ This / Min/Max_Last          │             │
│               │        ├──────────────────────────────┤             │
│               │◄───────│ Slicer_Product_Type          │             │
│               │        │ (LY 按 product_type_prev)    │             │
│               │        └──────────────────────────────┘             │
│               ▼                                                     │
│  ┌──────────────────────────────────────────────────────┐           │
│  │ Sales Performance Details Base Value                 │           │
│  │ (总路由: vs LP = This/Last - 1，整表 REMOVEFILTERS +   │           │
│  │  渠道三条件重路由取分子；其余 8 种直接取 Act)         │           │
│  └───────────────────────┬──────────────────────────────┘           │
│                          ▼                                          │
│  ┌──────────────────────────────────────────────────────┐           │
│  │ Sales Performance Details Cell Value                 │           │
│  │ (金额类汇率换算 ÷ Currency_ExchangeRate)             │           │
│  │          ▲ Slicer_Currency_Selection                 │           │
│  └───────────────────────┬──────────────────────────────┘           │
│                          ▼                                          │
│  ┌──────────────────────────────────────────────────────┐           │
│  │ Sales Performance Details Cell Display               │           │
│  │ (按 Metric_Format 格式化 + Currency_Symbol 拼接)      │           │
│  └───────────────────────┬──────────────────────────────┘           │
│                          ▼                                          │
│  ┌──────────────────────────────────────────────────────┐           │
│  │ Cell Font Color / Cell Background Color               │           │
│  └──────────────────────────────────────────────────────┘           │
└─────────────────────────────────────────────────────────────────────┘
                               │
                               ▼
┌─────────────────────────────────────────────────────────────────────┐
│                        可视化层（矩阵）                              │
│  列: 'Dim_ColMetric_Sales_Performance_Details'[ChannelGroup]        │
│      > [Label] > [ColName]（ChannelGroup_Sort / Label_Sort /        │
│      ColName_Sort 排序）                                             │
│  行: Slicer_ 商品维度表字段六选一                                    │
│      (Slicer_Label[brand] / Slicer_Super_Season[super_season] /     │
│       Slicer_Product_Type[product_type] / Slicer_AX_Class[ax_class] /│
│       Slicer_Md_Type[md_type] / Slicer_Division[division])，        │
│      一次只用一个字段                                                │
│  值: [Sales Performance Details Cell Display]                       │
│  条件格式: 字体颜色 → Cell Font Color；背景色 → Cell Background     │
│  视觉对象级别筛选: [Sales Performance Details Row IsVisible] = 1    │
│      （TTL 有销售或有库存的行保留，其余整行不显示）                  │
│  空值显示: Cell Display 按格式返回 0 文本（¥0 / 0 / 0%）        │
└─────────────────────────────────────────────────────────────────────┘
```

---

## 7. 注意事项

1. **Brand 字段说明**：商品维度字段为 `brand`（品牌标签：W Polo、FJ、CL、PL、CW、M Polo、RRL、HM、Lauren），数据字典已由 label 统一更新为 brand，口径中的 "Label / Brand" 维度即 `Slicer_Label[brand]`，全部 ALLSELECTED 按该字段实现。
2. **行维度与双事实表的传导**：六个商品维度行字段均取自六张 `Slicer_` 维度表，六张维度表与 sales、inv 两张事实表分别建立一对多关系。矩阵行筛选与商品切片器筛选都落在维度表上，经 1:N 关系同时传播到两张事实表——sales 侧指标（SLS / vs LP / 占比 / AUR）与 inv 侧指标（EOH Unit、LTD ST% 分母）口径自然一致，度量内无需 TREATAS 或任何显式传递。

### 3.6 LTD ST% 全渠道口径

| 指标    | 分子                                       | 分母                                  |
| ------- | ------------------------------------------ | ------------------------------------- |
| LTD ST% | LTD 区间净销售金额（sales，**全渠道**） | LTD 销售金额 + 期末库存金额（inv，期末单日） |

- **实现**：`__LTDSalesAmt` 不再传入 `__PlatformCtx` / `__ShopNameCtx`，改为 `REMOVEFILTERS('Slicer_Platform_Selection')` + `REMOVEFILTERS('Slicer_Store_Name')`（渠道两张维度表【整表】）；行维度字段与商品切片器的筛选经关系照常保留。分母 `__InvAmt_End` 不变。
- **为什么只移除维度表就够**：渠道切片器的筛选落在维度表上，事实表 sales 的渠道过滤是它经 1:N 关系传播的结果；移除维度表整表后没有渠道筛选可传播，等价于全渠道。
- **为什么整表而非列级**：维度表有按列排序字段，只移除值列（如 Platform_ID）时排序列的隐藏筛选独自存活，渠道筛选切不干净。
- **为什么不加 `REMOVEFILTERS(sales)`**：sales 表上还承载行字段 / 商品切片器经关系传播过来的筛选，整表移除会一并清掉（分子 = 全部商品、分母 = 当前行商品，比率错误）。
- **成立前提**：渠道筛选只来自这两张维度表、维度表到 sales 的关系为单向。若有筛选器直接使用事实表 `platform` / `shop_name` 字段，需补事实表**列级** REMOVEFILTERS（仍不可整表）。
- **预期表现**：切换 Platform / Store 切片器，SLS Amt / vs LP / 占比等随之变化，LTD ST% 不变；Platform TTL 与 Store TTL 两列的 LTD ST% 同值（均为全渠道）。
3. **TTL 的 ALLSELECTED 语义**：TTL 列对 [platform] / [shop_name] 应用 ALLSELECTED——移除视觉对象内部的渠道筛选，保留外部切片器，即外部筛选上下文下的全渠道合计；**LTD ST% 例外**：分子不走 TTL 渠道上下文，整表 REMOVEFILTERS 两张渠道维度表，不受外部渠道切片器影响（见注意事项 18）；不选或多选 Label 时 SELECTEDVALUE 默认 "TTL"。
4. **非 TTL 列与外部渠道切片器的交集关系**：Platform / Store 列的渠道过滤基于 ALLSELECTED 集与 Label_Value 取交集。如外部 platform 切片器仅选 TM，则 JD 列返回空（外部切片器限定数据范围）。若业务期望明细列不受外部渠道切片器限制，需将 `__PlatformCtx` / `__ShopNameCtx` 中对应分支的 ALLSELECTED 基表改为 ALL——待业务确认。
5. **占比分母的 ALLSELECTED（整表写法）**：SLS Amt% / Vert. Amt% 分母同时 ALLSELECTED 六个商品维度表【整表】（一次只有一个维度表在行上，其余为无操作），移除视觉对象内部行维度筛选（含按列排序隐式带入的排序列筛选）、保留外部切片器；Horiz. Amt% 分母不 ALLSELECTED 商品字段（保留行筛选），改为 ALLSELECTED [platform] / [shop_name]（该行全渠道合计）。**必须整表移除而不能只移除值列**：值列配置「按列排序」后，视觉对象查询经 auto-existence（同表共存）把排序列隐式并入 GroupBy 并合并为表粒度组合筛选；只移除值列时排序列筛选独自存活，排序键与业务值 1:1（Sort 表内唯一），1:1 反推等价于原值筛选，维度表仍被钉在当前行，分母与分子聚合范围重合 → 占比恒 100%（1:1 的指纹；Sort 不唯一则占比异常但非恒 100%）。
6. **SLS Amt% 与 Vert. Amt% 公式同构**：两者均为「单元格 SLS Amt / 该列渠道全部商品合计」，渠道上下文由列位置（TTL / 非 TTL）自动区分，Act Base Value 中共用同一组变量。
7. **vs LP 口径**：this period / last period 对比，受 last period 时间筛选器影响；分子通过 `REMOVEFILTERS(Dim 整表) + ChannelGroup = 当前值 + Label_Value = 当前值 + ColType = "SLS Amt"` 三条件重路由取得（同渠道对比，ChannelGroup / Label_Value 标量在 CALCULATE 外捕获后重建筛选）；Last Period 值空或 0 时返回 BLANK。
8. **LTD ST% 区间起点**：销售区间 = end period 所在财年第一天至 This Period end，起点读 Slicer_Time_Frame_Max_This[Fiscal_Year_First_Day] 财年日历字段（按 TimeFrame_Min 落入的财年区间自关联生成，非固定日期）；分母期末库存金额取 end period 最后一天（Max_This[TimeFrame_Max]）单日值，LTD ST% 仅存在于 TTL 列；为全渠道口径（分子整表 REMOVEFILTERS Slicer_Platform_Selection / Slicer_Store_Name），Platform TTL 与 Store TTL 两列同值。
9. **EOH Unit 口径差异**：原始口径 §40 公式写作 `sum(msrp_inv_amt)`（金额字段），与「期末库存数量」定义存在差异，本方案按数量口径 `sum(inv_qty)` 实现，需业务确认；确认若为金额口径，仅调整 `__EOHUnit` 的聚合字段。
10. **inv 表无渠道字段与 LTD ST% 全渠道**：a02_e2e_product_performance_inv_summary_d 无 platform / shop_name，渠道上下文不作用于 inv 侧；EOH Unit 不受渠道筛选影响（仅 TTL 列，需业务知悉该口径影响）。LTD ST% 分母同样天然全渠道，分子为全渠道，与之对齐——原写法沿用 TTL 渠道上下文，外部选了渠道切片器时分子被收窄而分母不变，比率失真（详见注意事项 18）。
11. **期末日期口径（调整：直接取 end period 最后一天）**：`__EndPeriodDate` = `Slicer_Time_Frame_Max_This[TimeFrame_Max]`（end period 最后一天），`inv[data_date] = __EndPeriodDate` 直接单日过滤——原「范围内最后一个有数据的快照日」回退模式已移除（免 REMOVEFILTERS(inv) 全表扫描）；边界：进行中的时间单位（TimeFrame_Max 在未来，如未结束的当月）或该日快照未产出时，EOH Unit / LTD ST% 分母返回 BLANK（口径忠实：期末未到无期末值）；LTD ST% 在分母缺失而分子有值时会失真为 100%（DIVIDE(SLS, SLS + BLANK)），建议比照 Sales & Inventory 表格方案 §4.5 加空值保护（__InvAmt_End 为 BLANK 时 LTD ST% 返回 BLANK），待业务确认是否统一补上；如业务需展示最近可得快照，可改回 `CALCULATE(MAX(inv[data_date]), REMOVEFILTERS(inv), 区间谓词)` 回退模式，需业务确认。
12. **vs LP 分子重路由必须整表 REMOVEFILTERS 的原因**：矩阵列头三层（ChannelGroup > Label > ColName）在视觉对象查询（SUMMARIZECOLUMNS）中以 GroupBy 组合筛选形式存在，`REMOVEFILTERS(Dim[ColName])` 单列写法无法从组合筛选中剥离 ColName 部分，残留的 ColName（vs LP 列）筛选与新加的 `ColType = "SLS Amt"` 互斥 → Dim 表空集 → 分子始终 BLANK（同坑在 Merchandising Core KPI 已实证沉淀，其注释：矩阵行/列标题保留的筛选器会导致冲突返回 BLANK）；正确模式 = CALCULATE 外捕获 ChannelGroup / Label_Value 标量 + `REMOVEFILTERS(整表)` + 三条件重建（ChannelGroup + Label_Value + ColType 唯一定位单行）。ChannelGroup / Label 层汇总单元格无唯一 ColType → BLANK → 显示 "-"。
13. **汇率换算分层**：Base Value 层始终保留 RMB 原始值（vs LP 派生计算口径一致）；换算集中在 Cell Value（÷ Currency_ExchangeRate，RMB 时汇率 = 1）；Cell Display 只拼接 Currency_Symbol。金额类判定用 Metric_IsCurrencyAmount（本模块无双模式，该字段直接生效）。
14. **渠道上下文过滤器构造**：`__PlatformCtx` / `__ShopNameCtx` 用 UNION+FILTER 构造（避免 IF/SWITCH 分支退化表变量），作为 CALCULATE 表过滤器传入 sales 侧聚合：SLS Amt / SLS Unit / MD 双字段 / 渠道合计共用同一渠道上下文；行合计（Horiz. Amt% 分母）单独用 ALLSELECTED([platform]) / ([shop_name])；**LTD 销售不传渠道上下文**，改为整表 REMOVEFILTERS 两张渠道维度表（§3.6）。
15. **字段名已核对数据字典**：net_sales_amt / net_sales_qty / platform / shop_name / brand / super_season / product_type / ax_class / md_type / division（sales 表）；msrp_inv_amt / inv_qty + 同名商品维度（inv 表）；日期字段统一为 data_date（date 类型）。
16. **DAX 语法规范**：文本常量使用双引号（如 [md_type] = "FP"），单引号仅用于表名，列名使用方括号；与解决方案存在争议时一切以口径文档为准。
17. **MD 指标（本次新增，12 列，每组末位 ColName_Sort=600）**：1 - sum(net_sales_amt) / sum(msrp_net_sales_amt)（分子为 net_sales_amt（业务确认），底表字段 md_net_sales_amt 保留但不再使用），This Period 区间，渠道上下文随列位置（TTL = ALLSELECTED 全渠道；非 TTL = 对应 Label_Value 渠道）；percent_0dp 不含正号；分母（吊牌金额）空或 0 时返回 BLANK（避免 1 - BLANK() = 1 即 100% 折扣伪值，与 Label & Product Type 板块 MD 同款保护）；分子分母同表同币种，折扣率不受币种选择影响（Metric_IsCurrencyAmount = FALSE 不换算）。口径来源为业务新增指令，原口径文档 §33-§41 未含 MD，待口径文档同步补录。
18. **LTD ST% 全渠道**：LTD ST% 分子（sales 侧 LTD 区间净销售金额）不再传入 `__PlatformCtx` / `__ShopNameCtx`，改为 `REMOVEFILTERS('Slicer_Platform_Selection')` + `REMOVEFILTERS('Slicer_Store_Name')`（渠道两张维度表【整表】）；分母 `__InvAmt_End` 不变；度量名称不变，与 Sales & Inventory 表格、Merchandising Core KPI 的 ST% 全渠道口径一致。三条结论：① `REMOVEFILTERS` 渠道维度表整表即可切断切片器对事实表的筛选（事实表的渠道过滤是维度表筛选经 1:N 关系传播的结果），**不需要也不应该加 `REMOVEFILTERS(sales)`**——整表移除会误删行字段 / 商品切片器经关系传播的筛选；② 必须整表而非列级（维度表有按列排序字段，排序列隐藏筛选会独自存活）；③ 前提是渠道筛选只来自这两张维度表且关系单向，若有筛选器直接使用事实表 platform / shop_name 字段，需补事实表列级 REMOVEFILTERS。**ALLSELECTED 核对**：本模块六个商品维度表的 ALLSELECTED 已是整表写法；其余 `ALLSELECTED(sales[platform])` / `ALLSELECTED(sales[shop_name])` 为事实表列级，事实表这两列无按列排序、无排序列隐藏筛选，保持不变，且不可改成 `ALLSELECTED(sales)` 整表（会连行维度筛选一并移除，破坏渠道路由）。与注意事项 11 的关系：LTD ST% 空值保护（分母缺失返回 BLANK）仍待业务确认，本次未改动。
19. **LY 商品维度 = 上年同季（product_type_prev 映射）**：vs LP 分母 `Sales Performance Details LY Base Value` 把 Last Period 的商品条件由 product_type 改为事实表 product_type_prev：
    - **两步缺一不可**：CALCULATE 之外捕获 `__SelectedProductType = VALUES('Slicer_Product_Type'[product_type])`；CALCULATE 内加 `REMOVEFILTERS('Slicer_Product_Type')` + `__PrevFilter_Sales`。只加第二步不加第一步：product_type 与 product_type_prev 两个条件同时生效，vs LP 几乎无数据；只加第一步不加第二步：Last Period 变成全部商品合计。选中值必须在移除筛选之前捕获，写进 CALCULATE 内会被还原成全表值。
    - **行维度为 product_type**：行字段为 `Slicer_Product_Type[product_type]`，行上下文中的 `VALUES` 即当前行值，每行 LY 自动取该行季度的上一季（行 FA26 → 去年 FA25）；行 / 列汇总单元格回退切片器选中值。
    - **未选 / 全选切片器**：LY 只统计 product_type_prev 落在切片器表值域内的行，product_type 为空的行、最新一季在 Last Period 已有销售的行（prev = 下一季名称，不在切片器表内）不计入 LY；差异与备选方案见 `待业务确认事项_product_type上年同季口径.md`。
    - **不受影响的指标**：Act / 占比 / LTD ST% / EOH Unit / AUR / MD 仍按 product_type 经关系自动筛选；LTD ST% 为 TY 口径，无 LY，不涉及本次映射。度量名称不变。
20. **矩阵行过滤与空值显示（业务指令）**：新增 `Sales Performance Details Row IsVisible`（§4.8），用于矩阵的视觉对象级别筛选 `= 1`，同时 Cell Display 的空值分支不再返回 BLANK（§4.5，v1.7 起按格式显示 0 文本，见注意事项 21）。要点：
    - **两者必须配套**：Cell Display 返回 "-" 后，全空的行不再被矩阵自动隐藏，而是显示为整行 "-"，所以全空行要靠行过滤度量隐藏；条件为 TTL 列的 `[SLS Amt TY] <> 0 OR [EOH Unit TY] > 0 OR [SLS Amt LY] <> 0`（任一成立即保留该行）。本模块没有 EOH Unit LY 指标，行过滤不涉及库存的上期值。
    - **整列为空时照常显示整列 0 文本**（业务确认做法 A）：整列为空时不再被矩阵自动隐藏，按该列格式显示 0 文本（如 ¥0 / 0 / 0%）。
    - **保留行内的空值显示 0 文本**：某行在 TTL 列满足条件即整行保留，该行在其他渠道列没有数据的单元格按该列格式显示 0 文本。
    - **固定到 Platform / TTL 列判断**：度量值内先 `REMOVEFILTERS` 整张列维度表，再以 ChannelGroup + Label_Value + ColType 三条件重建（同 vs LP 分子重路由模式）。Platform TTL 与 Store TTL 的渠道上下文相同，两者结果一致。
    - **三个值的口径**：SLS Amt TY = This Period TTL 销售额；EOH Unit TY = 期末最后一天 TTL 库存数量；SLS Amt LY = Last Period TTL 销售额（复用 LY Base Value，商品按 product_type_prev 上年同季取数，与 vs LP 分母口径一致）。
    - **比较前先判断是否为数字**：与 Sales & Inventory 表格的行过滤度量同理，矩阵若挂了「空值变横杠」计算组，度量值内部引用的度量在空值时会返回文本 "-"，而文本与数字比较恒为「不相等」且文本恒大于数字，空值行会被错误保留；`ISNUMBER` 判断在有无计算组时均正确。Cell Display 已自行返回 "-"，本矩阵不需要再挂计算组。
    - **总计行需实测**：视觉对象级别筛选按「行 × 列」单元格逐个判断，总计行是另一次查询，是否只统计保留下来的行尚未在模型中验证。上线后核对 EOH Unit、MD、LTD ST% 三列的总计与明细是否一致（这三类的合计或分母可能包含被隐藏的行，如已售罄的商品行）；若总计包含被隐藏的行且业务要求只统计保留的行，可在度量值中为总计层级补同样的筛选条件。
    - **性能**：行过滤度量在每个单元格上多计算三个基础值，矩阵共 86 列，打开速度可能变慢，上线后观察。
21. **空值按数据格式显示 0（v1.7）**：`Sales Performance Details Cell Display`（§4.5）的空值分支按 `Metric_Format` 返回固定文本——金额类（currency / currency_M_K_Int_0db）返回 币种符号 & "0"，整数类（integer / integer_M_K_Int_0db / decimal_1dp）返回 "0"，百分比类（percent_0dp / percent_1dp / delta_pct_0dp / delta_pct_1dp 及默认）返回 "0%"（不带小数位、不带正号）；计算得到的 0 仍按原格式显示。负数四舍五入后不带负号时在文本前补负号（如 -0.3% 显示 "-0%"）。`Cell Value` 与 Base Value 层保持返回空，不补 0；`Row IsVisible` 逻辑不变，仍按 `[SLS Amt TY] <> 0 OR [EOH Unit TY] > 0 OR [SLS Amt LY] <> 0` 过滤整行。原「空值显示 "-"」写法保留为 RETURN 内注释，仅启用一套。
