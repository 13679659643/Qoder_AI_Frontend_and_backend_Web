# Sales & Inventory Penetration Trend 表格解决方案

> **版本**: v2.0
> **功能说明**: Sales / Inventory 两张表格 + 单选时间切片器 A（按钮切片器 B 控制粒度）；每个指标输出独立 Value 度量（currency 4 个与 MD 2 个另有 Display 度量）；全部指标叠加全局 This Period 区间框定，LY 读日期表预计算的同期区间且商品维度按 product_type 上年同季映射；ST% 为全渠道口径；占比分母 ALLSELECTED 六个商品维度表整表；切片器 A 视觉对象级别筛选 [S&I TimeFrame Slicer IsVisible] = 1；两表视觉对象级别筛选 [S&I Row IsVisible] = 1 隐藏 TY / LY 均无销售且无库存的行（比较前用 ISNUMBER 判断）；页面金额类 4 列绑定 Display（空值显示 币种符号 & 0、极小负值补负号），其余 17 列绑定数值 Value（空值返回 0，列格式用三段数字格式）
> **模块**: RL E2E Merch Dashboard - Merchandise Performance Overview Tab - Sales & Inventory Penetration Trend
> **关联口径**: 口径文档/口径Markdown格式/Sales & Inventory Penetration Trend.md - 子模块一【Sales】（§1-§9）+ 子模块二【Inventory】（§10-§20）
> **数据底表（销售类）**: a02_e2e_product_performance_sales_summary_d
> **数据底表（库存类）**: a02_e2e_product_performance_inv_summary_d
> **关联维度**: Slicer_Time_Frame（全局时间主筛选器）；Slicer_Time_Frame_Min_This / Max_This（**全局 This Period 区间：全部指标范围框定 + 切片器 A 框定**）；Slicer_Time_Frame_Sales_Trend（切片器 A 单选 TimeFrame_Value + 按钮 B 控制粒度，断开维度，表内预计算 LY 区间与期末日期）；Slicer_Currency_Selection（币种，断开维度）；Slicer_Label / Slicer_Super_Season / Slicer_Product_Type / Slicer_AX_Class / Slicer_Md_Type / Slicer_Division（商品维度，行字段来源，与双事实表一对多关联）
> **参考方案**: Label_&_Product_Type_table.md（Value/Display 度量写法、ALLSELECTED 分母机制、验证 SQL 结构参考——**日期表不同，本模块单选 + 全局框定双机制**）；Sales_&_Inventory_Trend.md（同板块柱形图方案，全局框定同款模式）
> **筛选影响范围**: 时间（全局区间框定 + 单选行区间交集，DAX 显式筛选 data_date）+ 渠道（Platform + Store Name，仅销售侧；**ST% 除外——全渠道，分子移除渠道筛选**）+ 商品维度切片器（与双表已建关系，自动传递）；**LY 指标中的 product_type 按上年同季取数**（度量内移除 Slicer_Product_Type 筛选，改按事实表 product_type_prev 过滤）

---

## 1. 需求理解

### 1.1 模块定位与视觉对象结构

本板块由**两张表格**（非矩阵）+ **单选时间切片器 A**（受按钮切片器 B 控制粒度）构成：

| 视觉对象 | 覆盖口径 | 结构 |
| --- | --- | --- |
| Sales 表格 | 子模块一【Sales】（§1-§9） | 行维度六选一 + 12 列指标 |
| Inventory 表格 | 子模块二【Inventory】（§10-§20） | 行维度六选一 + 11 列指标 |
| 切片器 A | 时间单选 | `Slicer_Time_Frame_Sales_Trend[TimeFrame_Value]`，视觉对象级别筛选 `[S&I TimeFrame Slicer IsVisible] = 1`（仅保留与全局 This Period **重叠**的时间值，见 §4.25） |
| 按钮切片器 B | 切片器 A 粒度 | `Slicer_Time_Frame_Sales_Trend[TimeFrame_ID]`（Week / Month / Year），同表筛选天然限制切片器 A 的粒度 |

- **行**：商品维度字段六选一拉到表格（`Slicer_Label[label]` / `Slicer_Super_Season[super_season]` / `Slicer_Product_Type[product_type]` / `Slicer_AX_Class[ax_class]` / `Slicer_Md_Type[md_type]` / `Slicer_Division[division]`，切换时替换视觉对象行区域字段，度量值层无感知）
- **ST%（TY）/ ST%（LY）两表口径完全一致**（公式、时间口径、数据格式无差异，唯一差异是所在表格），按 Label & Product Type 模块的共享模式：**同一套度量值，两表各引用一次**
- 行字段全部取自 Slicer_ 维度表（非事实表字段）：维度表与两张事实表一对多关联，行维度筛选经模型关系自动传导到 sales 与 inv，**库存类指标无需 TREATAS 桥接**
- **两表共用行过滤度量**：视觉对象级别筛选 `[S&I Row IsVisible] = 1`——所选期间 TY / LY 任一有销售金额，或 TY / LY 期末有库存数量时保留该行，否则隐藏（见 §4.31）

**与矩阵方案（Merchandising Core KPI）的关键差异**：

1. 本次为**表格**而非矩阵：无 Dim_ColMetric 列路由维度、无 Amt/Unit 按钮路由、无商品标签按钮路由，**每个指标独立输出单独的 Value 度量**
2. **Display 度量覆盖 currency 类 + MD 特例**：currency 类 4 个（SLS Amt TY / SLS Amt LY / EOH Amt TY / EOH Amt LY，货币符号由币种切片器决定，千分位整数，Value 层换算汇率 / Display 层拼符号）+ **MD（TY、LY）为 percent 类 Display 特例**（业务明确要求 Value + Display 成对输出，Display 层做 percent_0dp 格式化与 BLANK→"-"），其余指标（percent / integer）直接使用 Value 度量 + 度量值静态格式
3. 时间筛选器使用**单选模式** `Slicer_Time_Frame_Sales_Trend`（单选 TimeFrame_Value），LY 读**表内预计算的 `TimeFrame_Min_LY` / `TimeFrame_Max_LY`**（区别于 Merchandising Core KPI / Label & PT 的 Min_Last / Max_Last 独立筛选器模式，本模块无 last period 筛选器）
4. **全部指标叠加全局 This Period 区间框定**：与所选行区间取交集——全局筛选器在单选切片器之外二次约束所有指标的数据范围
5. 六个商品维度表与两张事实表均一对多关联，行维度筛选经模型关系自动传递，无需任何 TREATAS

### 1.2 时间筛选器（单选模式 + 全局区间框定）

| 项目 | 内容 |
| --- | --- |
| 切片器 A | `Slicer_Time_Frame_Sales_Trend[TimeFrame_Value]` **单选**（如 Month 粒度下选 `2027-04`）；与事实表断开维度，DAX 内以 data_date 谓词显式过滤；视觉对象级别筛选 `[S&I TimeFrame Slicer IsVisible] = 1`（仅显示与全局区间**重叠**的时间值，含部分覆盖月份） |
| 按钮切片器 B | `Slicer_Time_Frame_Sales_Trend[TimeFrame_ID]`（Week / Month / Year），同表筛选限制切片器 A 的粒度 |
| 支持粒度 | Week / Month / Year（Day / Quarter 已在 Power Query 层过滤） |
| 全局 This Period | 全局切片器粒度可为 Day / Week / Month / Year / Quarter，`data_date ∈ [Slicer_Time_Frame_Min_This[TimeFrame_Min], Slicer_Time_Frame_Max_This[TimeFrame_Max]]`——两表共同构成一个时间区间，**全部指标叠加该范围**（与所选行区间取交集） |
| TY 区间 | 所选行 `TimeFrame_Min` / `TimeFrame_Max` **∩ 全局** [Min_This[TimeFrame_Min], Max_This[TimeFrame_Max]] |
| LY 区间 | 所选行 `TimeFrame_Min_LY` / `TimeFrame_Max_LY` **∩ 全局 LY** [Min_This[TimeFrame_Min_LY], Max_This[TimeFrame_Max_LY]]（全局区间的去年同期——LY 数据位于去年，直接套当前区间会清空） |
| 期末日期 | **所选时间范围 ∩ 全局区间的最后一天** = MIN(所选行 TimeFrame_Max, Max_This[TimeFrame_Max])；LY 库存类 = MIN(TimeFrame_Max_LY, Max_This[TimeFrame_Max_LY])；所选行完全落在全局区间内时即所选行 TimeFrame_Max（口径「end period 最后一天」） |
| YOY 基准 | 今年 / 去年 - 1，即框定后 TY / LY 同期对比（引用 Value 度量自动继承框定） |
| 单选语义 | Min / Max / LY 字段同属所选行，同现同缺；未选择时 SELECTEDVALUE 返回 BLANK，度量返回 BLANK（显示空 / "-"） |

**部分覆盖示例**（切片器 A 框定 + 指标交集的核心场景）：全局筛选器粒度 Day、范围 2027-03-28 ~ 2027-04-04，切片器 A 粒度 Month——切片器 A 应显示 **2027-03 与 2027-04**（均与全局区间重叠，虽非整月）；选择 2027-04 后各指标统计 [2027-04-01, 2027-04-04] 交集部分、期末取 2027-04-04 当天快照；Week / Year 粒度同理。

### 1.3 时间口径

| 口径 | 时间范围 | 适用指标 |
| --- | --- | --- |
| This Period 区间（TY） | data_date ∈ 所选行 [TimeFrame_Min, TimeFrame_Max] **∩ 全局** [Min_This[TimeFrame_Min], Max_This[TimeFrame_Max]] | SLS Unit（TY）、SLS Amt（TY）、SLS Amt%（TY）分子分母、MD（TY）分子分母、ST%（TY）分子 |
| LY 区间 | data_date ∈ 所选行 [TimeFrame_Min_LY, TimeFrame_Max_LY] **∩ 全局 LY** [Min_This[TimeFrame_Min_LY], Max_This[TimeFrame_Max_LY]] | SLS Unit（LY）、SLS Amt（LY）、SLS Amt%（LY）分子分母、MD（LY）分子分母、ST%（LY）分子 |
| End Period 期末时点（TY） | **所选时间范围 ∩ 全局区间的最后一天** = MIN(所选行 TimeFrame_Max, Max_This[TimeFrame_Max])（单日时点） | EOH Amt%（分子分母）、EOH Unit / Amt（TY）、In-transit Unit（TY）、ST%（TY）分母 |
| End Period 期末时点（LY） | MIN(所选行 TimeFrame_Max_LY, Max_This[TimeFrame_Max_LY])（LY 交集最后一天，单日时点） | EOH Unit（LY）、EOH Amt（LY）、In-transit Unit（LY） |
| LY 商品维度口径（product_type 上年同季） | 事实表 `product_type_prev` ∈ product_type 切片器选中值（日期范围仍为上两行的 LY 区间 / LY 期末） | 全部 LY 指标的分子与分母；**例外**：ST%（LY）的分母为【当前】期末库存，不适用 |
| ST%（LY）分母 | **当前**交集最后一天 MIN(所选行 TimeFrame_Max, Max_This[TimeFrame_Max])（非 LY 期末，口径原文如此） | ST%（LY）期末库存金额 |
| YOY | 框定后 TY 值 / LY 值 - 1（引用 Value 度量自动继承） | SLS Amt YOY、SLS Unit YOY、EOH Amt YOY、EOH Unit YOY |
| 切片器 A 框定 | 切片器项与全局区间**重叠**即保留（行 TimeFrame_Min <= 全局 ThisMax && 行 TimeFrame_Max >= 全局 ThisMin，含部分覆盖） | 切片器 A 视觉对象级别筛选（§4.25） |

说明：

- **全局 This Period 区间框定**：全局切片器（粒度可为 Day / Week / Month / Year / Quarter）确定 data_date ∈ [Slicer_Time_Frame_Min_This[TimeFrame_Min], Slicer_Time_Frame_Max_This[TimeFrame_Max]]，全部指标叠加该范围（与单选行区间取交集）——所选行完全落在全局区间内时与原口径完全一致；部分覆盖时只统计交集部分
- **期末 = 交集最后一天**：MIN(所选行 TimeFrame_Max, 全局 Max_This[TimeFrame_Max])——部分覆盖且所选时间单位延伸超出全局末日时取全局末日当天快照（如全局 Day 至 2027-04-04、所选月 2027-04 → 期末 = 2027-04-04）；全局未选择时不框定（直接取所选行 TimeFrame_Max）
- **LY 框定用全局区间的去年同期**（Min_This[TimeFrame_Min_LY] / Max_This[TimeFrame_Max_LY]，两表均含该预计算字段）——LY 数据位于去年，直接套当前 this period 区间会把 LY 值全部清空
- 快照表按日存储，期末时点**只取单日**，对整段区间求和会重复计数库存
- ST%（LY）为**混合口径**：分子（LY 销售）取 LY 交集区间，分母（期末库存金额）取**当前**交集最后一天——原始口径明文如此定义（口径文档 §7 / §18 已标注"需业务确认"）
- **LY 商品维度 = product_type 上年同季**：LY 不再按事实表 `product_type` 被切片器直接过滤，而是移除该筛选后改用切片器选中值过滤事实表 `product_type_prev`（实现见 §3.4）——FA26 的 LY 是去年 FA26 这一季的货（上期数据中 product_type = FA25 的行），而不是去年名为 FA26 的货；BSR 这类不带季份的值上年同季就是它自己

### 1.4 币种口径

- 占比 / 比率 / 数量类指标（SLS Amt%（TY / LY）/ EOH Amt% / ST% / MD / YOY / SLS Unit / EOH Unit / In-transit Unit）不涉及金额展示，无需币种换算：占比分子分母为同表同币种金额字段（底表金额均存储 CNY），换算与否比值不变
- currency 类 4 个指标（SLS Amt TY / LY、EOH Amt TY / LY）：货币符号由币种切片器（Slicer_Currency_Selection）决定，千分位整数；数据底表金额仅存储 CNY，**Value 层完成汇率换算**（原始值 ÷ Currency_ExchangeRate，RMB 汇率 = 1 时换算前后值相同），**Display 层仅拼接币种符号**

### 1.5 指标清单

**Sales 表（12 列）**：SLS Amt%（TY）、SLS Unit（TY）、SLS Amt（TY）、ST%（TY）、SLS Amt%（LY）、SLS Unit（LY）、SLS Amt（LY）、ST%（LY）、MD（TY）、MD（LY）、SLS Amt YOY、SLS Unit YOY

**Inventory 表（11 列）**：EOH Amt%、EOH Unit（TY）、EOH Amt（TY）、In-transit Unit（TY）、ST%（TY）、EOH Unit（LY）、EOH Amt（LY）、In-transit Unit（LY）、ST%（LY）、EOH Amt YOY、EOH Unit YOY

---

## 2. 现状分析

- 数据底表 `a02_e2e_product_performance_sales_summary_d`（日粒度）：net_sales_amt（净销售金额）、net_sales_qty（净销售数量）、msrp_net_sales_amt（吊牌价净销售金额，MD 分母使用）；维度含 platform、shop_name 及 brand / super_season / product_type / md_type / division / framework / ax_class 等全部商品维度；日期字段为 data_date（date 类型）；platform 已在数据源层过滤 IN ('JD','TM','RLE','DY')
- 数据底表 `a02_e2e_product_performance_inv_summary_d`（日快照）：msrp_inv_amt（库存吊牌价金额，期末库存金额口径）、inv_qty（库存数量）、msrp_in_trans_inv_amt（在途库存吊牌价金额）、in_trans_inv_qty（在途库存数量）；商品维度字段与 sales 表同名同构；**无 platform / shop_name 字段**（渠道筛选不影响库存侧指标）；日期字段为 data_date（date 类型）
- 全局日期体系：`Slicer_Time_Frame`（主时间筛选器，粒度含 Day / Week / Month / Year / Quarter）、`Slicer_Time_Frame_Min_This` / `Max_This`（this period 区间端点表，经模型关系由主筛选器驱动，**两表均含 TimeFrame_Min / TimeFrame_Max / TimeFrame_Min_LY / TimeFrame_Max_LY 字段**）——全局 This Period = [Min_This[TimeFrame_Min], Max_This[TimeFrame_Max]]，其去年同期 = [Min_This[TimeFrame_Min_LY], Max_This[TimeFrame_Max_LY]]
- 模型关系：Slicer_Label（值域 = sales 表 brand distinct，label 字段）/ Slicer_Super_Season / Slicer_Product_Type / Slicer_AX_Class / Slicer_Md_Type / Slicer_Division 商品维度表与两张事实表均一对多关联，筛选自动传递双表；Slicer_Platform_Selection、Slicer_Store_Name 与 sales 表一对多关联；**切片器 A / B（Slicer_Time_Frame_Sales_Trend）与事实表断开维度，时间范围在 DAX 中显式筛选**；Slicer_Currency_Selection 为断开维度
- Slicer_Time_Frame_Sales_Trend（单选日期表）：TimeFrame_ID / TimeFrame_Value（单选字段）/ TimeFrame_Min / TimeFrame_Max（TY 区间与期末日期）/ TimeFrame_Min_LY / TimeFrame_Max_LY（LY 区间与 LY 期末日期，表内预计算）等字段齐全
- 口径中 "label" 维度对应事实表字段 `brand`（Slicer_Label 表 [label] 字段由 `select distinct brand as label` 生成，数据字典已由 label 统一更新为 brand）
- 字段名已逐一核对数据字典（msrp_inv_amt / inv_qty / msrp_in_trans_inv_amt / in_trans_inv_qty 等）
- 两张事实表均在数据源加载层生成 `product_type_prev` 字段：product_type 以两位数字结尾 → 前缀不变、末两位 +1（product_type = FA25 的行 prev = FA26，即该行商品在「今年」对应的季名）；其余值原样（BSR）；product_type 为空的行 prev 也为空
- `Slicer_Product_Type` 的值域 = sales 表非空 distinct product_type（`product_type` + `product_type_prev` 两列）；该表与双事实表一对多关联，筛选只作用于事实表 `product_type`，不影响 `product_type_prev`

---

## 3. 方案设计

### 3.1 度量值分层

```
Value（口径计算）
←  单选时间筛选器日期范围（TY 区间 / LY 区间 / 期末日期）显式筛选 data_date
←  全局 this period 区间框定：与所选行区间取交集
   - TY 指标：data_date ∈ 所选行区间 ∩ [Min_This[TimeFrame_Min], Max_This[TimeFrame_Max]]
   - LY 指标：data_date ∈ 所选行 LY 区间 ∩ [Min_This[TimeFrame_Min_LY], Max_This[TimeFrame_Max_LY]]
   - 期末类：交集最后一天 MIN(行 TimeFrame_Max[_LY], Max_This[TimeFrame_Max[_LY]])
   - LY 指标商品维度 = 上年同季：REMOVEFILTERS('Slicer_Product_Type') + 事实表 product_type_prev ∈ 切片器选中值
←  维度表 1:N 关系自然传递行 / 切片器筛选（无需 TREATAS）
←  SLS Amt%（TY / LY）/ EOH Amt% 分母：ALLSELECTED 六个商品维度表【整表】（移除行维度筛选——含按列排序隐式带入的排序列筛选，保留外部切片器）
   ——LY 占比分母例外：Slicer_Product_Type 改为 REMOVEFILTERS + product_type_prev ∈ 外部选中值
←  ST%（TY / LY）分子（sales 侧）：REMOVEFILTERS 渠道两张维度表（Platform + Store，全渠道口径）
   ——分母（inv 表无渠道字段）天然全渠道；不可写成 REMOVEFILTERS(事实表)，见 §3.4
←  currency 4 个 Value 层完成币种汇率换算（原始 CNY ÷ Currency_ExchangeRate）
←  页面绑定数值列的 17 个 Value（占比 / 数量 / ST% / MD / YOY）空值返回 0（COALESCE(__Result, 0)），列格式用三段数字格式；
   金额类 4 个 Value 页面经 Display 展示，保持返回空
↓
YOY Value（比率）
←  框定后 TY Value / LY Value - 1；LY 空或 0 时计算结果为空，页面绑定时空值返回 0（自动继承框定，无需改动）
↓
Display（currency 类 4 个，页面金额列绑定；MD percent 特例 2 个页面未使用）
←  币种符号 & FORMAT(#,##0)；空值显示 币种符号 & 0，极小负值补负号（引用层自动继承框定）

其余（percent_0dp / integer）不建 Display 度量，直接使用 Value 度量 + 度量值静态格式（`#,##0%` / `#,##0`）。
（MD 为 percent 类特例：业务明确要求 Value + Display 成对，Display 层做 percent_0dp 格式化与 BLANK→"-"，见 §4.28 / §4.30）

↓
切片器 A 框定度量（S&I TimeFrame Slicer IsVisible，视觉对象筛选）
←  切片器项与全局 This Period 区间【重叠】即保留（含部分覆盖月份）

↓
表格行过滤度量（S&I Row IsVisible，视觉对象筛选，Sales / Inventory 两表共用）
←  引用框定后的 4 个 Value 度量：SLS Amt TY / LY 任一 <> 0，或 EOH Unit TY / LY 任一 > 0 → 1（保留该行），否则 0
   ——比较前用 ISNUMBER 判断，非数字（BLANK 或计算组改写出的文本 "-"）按无数据处理
```

### 3.2 指标口径清单

| # | 表格 | 指标（口径§） | 度量值名称 | 数据底表 | 时间口径 | 计算公式 | 数据类型 | 数据格式 | 输出 |
| - | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Sales | SLS Amt%（TY）（§1） | S&I Sales SLS Amt% TY Value | sales | TY 区间 ∩ 全局 TY 区间 | 分子 sum(net_sales_amt) / 分母 ALLSELECTED 六维度 sum(net_sales_amt) | percent_0dp | `#,##0%` | Value |
| 2 | Sales | SLS Unit（TY）（§2） | S&I Sales SLS Unit TY Value | sales | TY 区间 ∩ 全局 TY 区间 | sum(net_sales_qty) | integer | `#,##0` | Value |
| 3 | Sales | SLS Amt（TY）（§3） | S&I Sales SLS Amt TY Value | sales | TY 区间 ∩ 全局 TY 区间 | sum(net_sales_amt) | currency | 币种符号 + `#,##0` | Value + Display |
| 4 | 两表共享 | ST%（TY）（§4 / §14） | S&I ST% TY Value | sales + inv | 分子 TY 区间 ∩ 全局 TY / 分母当前交集最后一天 | **全渠道** sales.net_sales_amt / (全渠道 sales.net_sales_amt + inv.msrp_inv_amt) | percent_0dp | `#,##0%` | Value |
| 5 | Sales | SLS Amt%（LY）（§1） | S&I Sales SLS Amt% LY Value | sales | LY 区间 ∩ 全局 LY 区间 | 分子 sum(net_sales_amt) / 分母 ALLSELECTED 六维度 sum(net_sales_amt)（同 TY 版换 LY 区间） | percent_0dp | `#,##0%` | Value |
| 6 | Sales | SLS Unit（LY）（§5） | S&I Sales SLS Unit LY Value | sales | LY 区间 ∩ 全局 LY 区间 | sum(net_sales_qty) | integer | `#,##0` | Value |
| 7 | Sales | SLS Amt（LY）（§6） | S&I Sales SLS Amt LY Value | sales | LY 区间 ∩ 全局 LY 区间 | sum(net_sales_amt) | currency | 币种符号 + `#,##0` | Value + Display |
| 8 | 两表共享 | ST%（LY）（§7 / §18） | S&I ST% LY Value | sales + inv | 分子 LY 区间 ∩ 全局 LY / 分母**当前**交集最后一天 | LY **全渠道** sales.net_sales_amt / (LY 全渠道 sales.net_sales_amt + inv.msrp_inv_amt) | percent_0dp | `#,##0%` | Value |
| 9 | Sales | MD（TY）（业务新增） | S&I Sales MD TY Value | sales | TY 区间 ∩ 全局 TY 区间 | 1 - sum(net_sales_amt) / sum(msrp_net_sales_amt)（分母空或 0 → BLANK） | percent_0dp | `#,##0%` | Value + Display（percent 类 Display 特例） |
| 10 | Sales | MD（LY）（业务新增） | S&I Sales MD LY Value | sales | LY 区间 ∩ 全局 LY 区间 | 1 - sum(net_sales_amt) / sum(msrp_net_sales_amt)（同 TY 版换 LY 区间；分母空或 0 → BLANK） | percent_0dp | `#,##0%` | Value + Display（percent 类 Display 特例） |
| 11 | Sales | SLS Amt YOY（§8） | S&I Sales SLS Amt YOY Value | sales | 框定后 TY / LY | TY / LY - 1 | percent_0dp | `#,##0%` | Value |
| 12 | Sales | SLS Unit YOY（§9） | S&I Sales SLS Unit YOY Value | sales | 框定后 TY / LY | TY / LY - 1 | percent_0dp | `#,##0%` | Value |
| 13 | Inventory | EOH Amt%（§10） | S&I Inventory EOH Amt% Value | inv | 当前交集最后一天 | 分子 sum(msrp_inv_amt) / 分母 ALLSELECTED 六维度 sum(msrp_inv_amt) | percent_0dp | `#,##0%` | Value |
| 14 | Inventory | EOH Unit（TY）（§11） | S&I Inventory EOH Unit TY Value | inv | 当前交集最后一天 | sum(inv_qty) | integer | `#,##0` | Value |
| 15 | Inventory | EOH Amt（TY）（§12） | S&I Inventory EOH Amt TY Value | inv | 当前交集最后一天 | sum(msrp_inv_amt) | currency | 币种符号 + `#,##0` | Value + Display |
| 16 | Inventory | In-transit Unit（TY）（§13） | S&I Inventory In-transit Unit TY Value | inv | 当前交集最后一天 | sum(in_trans_inv_qty) | integer | `#,##0` | Value |
| 17 | Inventory | EOH Unit（LY）（§15） | S&I Inventory EOH Unit LY Value | inv | LY 交集最后一天 | sum(inv_qty) | integer | `#,##0` | Value |
| 18 | Inventory | EOH Amt（LY）（§16） | S&I Inventory EOH Amt LY Value | inv | LY 交集最后一天 | sum(msrp_inv_amt) | currency | 币种符号 + `#,##0` | Value + Display |
| 19 | Inventory | In-transit Unit（LY）（§17） | S&I Inventory In-transit Unit LY Value | inv | LY 交集最后一天 | sum(in_trans_inv_qty) | integer | `#,##0` | Value |
| 20 | Inventory | EOH Amt YOY（§19） | S&I Inventory EOH Amt YOY Value | inv | 框定后 TY / LY | TY / LY - 1（金额口径） | percent_0dp | `#,##0%` | Value |
| 21 | Inventory | EOH Unit YOY（§20） | S&I Inventory EOH Unit YOY Value | inv | 框定后 TY / LY | TY / LY - 1（数量口径） | percent_0dp | `#,##0%` | Value |
| 22 | 切片器 | 切片器可见性 | S&I TimeFrame Slicer IsVisible | — | 全局 This Period | 切片器项与全局区间重叠 → 1 | integer（0/1） | 不展示 | 切片器 A 视觉筛选 |
| 23 | 两表共享 | 行可见性（TY / LY 有销售或有库存） | S&I Row IsVisible | — | 引用 Value 度量（自动继承框定） | [SLS Amt TY] <> 0 OR [EOH Unit TY] > 0 OR [SLS Amt LY] <> 0 OR [EOH Unit LY] > 0 → 1，否则 0 | integer（0/1） | 不展示 | Sales / Inventory 表视觉筛选 |

注：ST%（TY）/ ST%（LY）为两表共享度量（§4 与 §14、§7 与 §18 口径完全一致，Label & Product Type 模块同款共享模式）；共享度量不带 Sales / Inventory 子模块前缀。指标度量合计 21 Value + 6 Display = 27 个（SLS Amt% 拆分 TY / LY、新增 MD（TY）Value + Display；新增 MD（LY）Value + Display）；辅助文本度量 2 个（§4.23 / §4.24，**不加全局框定**）；切片器框定度量 1 个（§4.25），表格行过滤度量 1 个（§4.31），合计 31 个。LY 类指标（#5 / #6 / #7 / #8 分子 / #10 / #17 / #18 / #19 及 #5 的分母）的商品维度按 product_type 上年同季取数，见 §3.4。

### 3.3 占比分母机制（ALLSELECTED 六维度整表移除，SLS Amt% TY / LY / EOH Amt%）

口径「单品类占总品类的比例」的分母 = 外部筛选上下文下的全量合计：

- 分母对六个商品维度表**整表**应用 `ALLSELECTED('Slicer_XXX')`（整表写法）：行维度当前维度表（六选一）的视觉对象内部行筛选被移除，恢复为外部切片器筛选状态；其余五个未上行维度表的整表 ALLSELECTED 为无操作（其上仅有外部切片器筛选，保留不变）
- **必须整表移除而不能只移除值列（按列排序的隐藏筛选传播）**：值列配置「按列排序（Sort by Column）」后，视觉对象查询经 auto-existence（同表共存）把排序列隐式并入 GroupBy，同表两列合并为表粒度的组合筛选——绑定发生在查询生成阶段，不是计算阶段。只 `ALLSELECTED('表'[值列])` 时排序列筛选独自存活，而排序键与业务值 1:1（sort-by-column 的配置前提即 Sort 在表内唯一），1:1 反推等价于原值筛选——维度表仍被钉在当前行那一行，经一对多关系向事实表传导，分母与分子的聚合范围完全重合 → **占比恒 100%（1:1 的指纹）**；若 Sort 不唯一则仅部分钉死，现象为「占比异常但不是恒 100%」。整表 ALLSELECTED 同时移除值列与排序列筛选，分母才能恢复全量
- **ALLSELECTED 与 REMOVEFILTERS 的差异是本方案的关键**：REMOVEFILTERS 会移除该表全部筛选（含外部切片器），导致分母脱离业务筛选条件；ALLSELECTED 仅移除视觉对象内部的行筛选，保留外部切片器筛选，分母始终是「外部筛选下」的全量合计
- 行字段从 Slicer_ 维度表拉取，行筛选直接落在维度表上，ALLSELECTED 作用于维度表整表即可正确移除；移除后经一对多关系向双事实表正向传导，分母聚合范围自动恢复全量（外部筛选下）
- **一次只有一个维度表在表格行上，其余五个维度表的整表 ALLSELECTED 为无操作**——无论行字段切换到哪个维度，**一个度量即可实现对所有商品维度的统计**，无需按维度各建一套占比度量
- 分母时间范围与分子同为「所选行区间 ∩ 全局区间」（区间类）/「交集最后一天」（期末类）——占比两端口径一致
- **LY 占比（SLS Amt% LY，§4.26）分母中的 Slicer_Product_Type 不用 ALLSELECTED**，改为 `REMOVEFILTERS('Slicer_Product_Type')` + `product_type_prev ∈ 外部选中值`，原因两点：
  - 保留 `ALLSELECTED('Slicer_Product_Type')` 会让切片器选中值继续过滤事实表 `product_type`，与上年同季的 `product_type_prev` 条件同时生效，分母几乎无数据
  - 分母用的选中值集合取「外部选中值」`CALCULATETABLE(VALUES(Slicer_Product_Type[product_type]), ALLSELECTED('Slicer_Product_Type'))`（整表 ALLSELECTED：移除行上的 product_type 自身筛选，只保留外部切片器筛选）；**不能沿用分子用的 `VALUES`**——当行字段就是 product_type 时，`VALUES` 只含当前行那一个值，分母会与分子重合，占比恒 100%
- 语义：行字段 = product_type 时，FA26 行的 LY 占比 = FA26 行的 LY 销售 / 全部行的 LY 销售之和，各行 LY 占比之和 = 100%；其余五个维度上行时，分母 = 切片器选中值对应的上年同季全量

```dax
ALLSELECTED('Slicer_Label'),
ALLSELECTED('Slicer_Super_Season'),
ALLSELECTED('Slicer_Product_Type'),
ALLSELECTED('Slicer_AX_Class'),
ALLSELECTED('Slicer_Md_Type'),
ALLSELECTED('Slicer_Division')
```

### 3.4 时间口径实现（单选模式 + 全局区间框定）

- TY 区间 / LY 区间：`SELECTEDVALUE` 取所选行日期值，以 `data_date >= __Min && data_date <= __Max` 谓词显式过滤事实表；同时叠加全局区间谓词（交集）：
  - TY：`data_date >= __ThisMin && data_date <= __ThisMax`（__ThisMin / __ThisMax = SELECTEDVALUE(Min_This[TimeFrame_Min] / Max_This[TimeFrame_Max])）
  - LY：`data_date >= __ThisMinLY && data_date <= __ThisMaxLY`（全局区间的去年同期字段 TimeFrame_Min_LY / TimeFrame_Max_LY）
- 期末日期（end period 最后一天）= **所选时间范围 ∩ 全局区间的最后一天**：
  - TY：`__EndPeriodDate = IF(ISBLANK(__ThisMax), 所选行 TimeFrame_Max, MIN(所选行 TimeFrame_Max, __ThisMax))`
  - LY 库存类：`__EndPeriodDateLY = IF(ISBLANK(__ThisMaxLY), 所选行 TimeFrame_Max_LY, MIN(所选行 TimeFrame_Max_LY, __ThisMaxLY))`
  - 所选行完全落在全局区间内时 = 所选行 TimeFrame_Max（与口径「end period 最后一天」一致）；部分覆盖超出全局末日时取全局末日（如全局 Day 至 2027-04-04、所选月 2027-04 → 期末 = 2027-04-04）；全局未选择时不框定
  - inv 聚合并附 `data_date >= __ThisMin` 防御谓词（所选时间单位整体在全局区间之前时返回空；__ThisMin 为 BLANK 时谓词放行）
- ST%（LY）分母：分子（LY 销售）读 LY 交集区间，分母（期末库存）读**当前**交集最后一天（口径原文如此，需业务确认）
- ST%（TY / LY）全渠道口径：分子（sales 侧）的 CALCULATE 内追加 `REMOVEFILTERS('Slicer_Platform_Selection')` 与 `REMOVEFILTERS('Slicer_Store_Name')`（**维度表整表**），分母（inv 侧）不变：
  - **移除维度表整表即可切断对事实表的筛选，无需再加 `REMOVEFILTERS(事实表)`**：渠道切片器的筛选落在维度表的列上，事实表本身并不持有渠道筛选——事实表对渠道的过滤是维度表筛选在求值时经 1:N 关系传播过去的（筛选上下文展开）。把维度表整表从筛选上下文中移除后，没有任何渠道筛选可再向事实表传播，等价于全渠道
  - **不能加 `REMOVEFILTERS(事实表)`**：事实表上除渠道外还承载商品维度表（行字段 + 外部切片器）经 1:N 关系传播过来的筛选，整表移除会把商品维度筛选一并清掉——分子变成全部商品、分母（inv 侧）仍是当前行商品，比率失真
  - **必须整表而非列级**：维度表值列配置「按列排序」后，切片器查询会隐式带入排序列筛选，只移除值列时排序列筛选独自存活，渠道筛选切不干净；整表移除同时清掉值列与排序列筛选（与 §3.3 ALLSELECTED 整表同理）
  - 生效前提（三条均不成立时整表移除才充分）：① 渠道筛选只来自这两张维度表（没有切片器 / 视觉对象级别 / 页面级别筛选器直接使用事实表的 platform / shop 字段）；② 两张渠道维度表到 sales 表的关系为单向（维度 → 事实），没有经其他表的双向关系绕道传导；③ 没有其他视觉对象按事实表 platform / shop 字段分组后对本表做交叉突出显示。若将来出现 ①，应补 `REMOVEFILTERS(sales[platform])` 这类**事实表列级**移除，仍不能用整表移除
  - 口径结果：切换 Platform / Store 切片器时，SLS 系列指标随之变化，ST%（TY / LY）不变（分子分母同为全渠道）
- 全部 LY 聚合的商品维度 = product_type 上年同季（§1.3、注意事项 24）：10 处 LY CALCULATE（sales 区间 7 处：SLS Unit LY、SLS Amt LY、SLS Amt% LY 分子与分母、MD LY 两个金额、ST% LY 分子；inv 期末 3 处：EOH Unit / EOH Amt / In-transit Unit LY）的写法一致，均在 CALCULATE 内追加下面两条筛选参数，日期条件不变：
  - `REMOVEFILTERS('Slicer_Product_Type')`：维度表整表，解除切片器 / 行字段对事实表 `product_type` 的筛选
  - `__PrevFilter_Sales` / `__PrevFilter_Inv`：`FILTER(ALL(事实表[product_type_prev]), 事实表[product_type_prev] IN 选中值)`，sales 与 inv 两张事实表各建一个
- 不适用的位置：ST%（LY）的分母（当期期末库存金额，属当期值）仍按 product_type 正常筛选；全部 TY 指标不受影响；YOY / Display 为引用层，自动继承
- 全局框定为叠加机制：单选切片器 A 所选行是指标计算的「当前值」来源，全局区间是其外层边界

### 3.5 度量值命名与组织

- 命名规则：模块前缀 `S&I`（Sales & Inventory）+ 子模块前缀 `Sales` / `Inventory`（两表共享的 ST% 不带子模块前缀）+ 指标名 + 层次后缀（Value / Display）；切片器框定度量为 `S&I TimeFrame Slicer IsVisible`；表格行过滤度量为 `S&I Row IsVisible`（两表共享，不带子模块前缀）
- Display Folder：`Sales & Inventory Penetration Trend\Base Metrics`（Value 层）与 `Sales & Inventory Penetration Trend\Formatting`（Display 层）与 `Sales & Inventory Penetration Trend\Visual Filters`（框定度量 + 行过滤度量）
- 度量值统一存放于 `_Measures` 隐藏表

---

## 4. 度量值实现

### 4.1 S&I Sales SLS Amt% TY Value（销售金额占比 TY）

```dax
S&I Sales SLS Amt% TY Value =
// ========================================
// 度量值: S&I Sales SLS Amt% TY Value
// 中文名: 销售金额占比（TY）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 当前行商品维度值占 total 的销售金额比例（单品类占总品类的比例，本期），
//       Sales 表六维度行切换共享
// 说明: 原 `S&I Sales SLS Amt% Value` 更名为本度量（TY 版，逻辑不变），
//       同步新增 LY 版 `S&I Sales SLS Amt% LY Value`（§4.26）；视觉对象值列需重拖
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Min] / [TimeFrame_Max]（单选 TimeFrame_Value 所选行）；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       （全局 this period 区间范围框定）
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §1；时间范围看 this period；
//       分子：各维度值下 sum(net_sales_amt)；分母：sum(net_sales_amt)（占 total 比例）
// 全局框定: data_date 同时尚 ∈ [Min_This[TimeFrame_Min], Max_This[TimeFrame_Max]]
//       （与所选行区间取交集）——所选行完全落在全局区间内时与原口径一致；
//       部分覆盖（如全局 Day 2027-03-28~04-04、所选月 2027-04）时仅统计交集部分
// 数据底表: a02_e2e_product_performance_sales_summary_d
// 分母机制: ALLSELECTED 六个商品维度表【整表】——移除视觉对象内部的行维度筛选
//       （含按列排序隐式带入的排序列筛选），保留外部切片器筛选；一次只有一个
//       维度表在行上，其余五个表的整表 ALLSELECTED 为无操作，实现六维度切换
//       一套逻辑通吃；行字段来自维度表，移除后经一对多关系向事实表正向传导，
//       分母恢复全量（外部筛选下）；分母时间范围与分子同为交集
// 币种: 分子分母为同表同币种金额（底表 CNY），占比不受币种选择影响
// 数据类型: percent_0dp；数据格式: #,##0%（不含正号，度量值静态格式）
// ========================================

// ── This Period 时间区间（单选 TimeFrame_Value 所选行）──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max])

// ── 全局 this period 区间（全局时间筛选器范围框定）──
VAR __ThisMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __ThisMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 分子：当前行维度值 This Period 净销售金额（所选行区间 ∩ 全局区间）──
VAR __Numerator =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __ThisMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __ThisMax
    )

// ── 分母：外部筛选上下文下的全量 This Period 净销售金额 ──
// ALLSELECTED 六维度【整表移除】：移除行维度视觉对象内部筛选，保留外部切片器筛选。
// 必须整表而不能只移除值列：值列配置「按列排序」后，视觉对象查询经 auto-existence
// （同表共存）把排序列隐式并入 GroupBy 并合并为表粒度组合筛选（绑定发生在查询生成
// 阶段，不是计算阶段）；只 ALLSELECTED 值列时排序列筛选独自存活——排序键与业务值
// 1:1（Sort 在表内唯一），1:1 反推等价于原值筛选，维度表仍被钉在当前行，经 1:N 关系
// 向事实表传导，分母与分子聚合范围重合，占比恒 100%（1:1 的指纹；Sort 不唯一则占比
// 异常但非恒 100%）。整表移除同时清掉值列与排序列筛选，分母恢复外部筛选下的全量
VAR __Denominator =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        ALLSELECTED('Slicer_Label'),
        ALLSELECTED('Slicer_Super_Season'),
        ALLSELECTED('Slicer_Product_Type'),
        ALLSELECTED('Slicer_AX_Class'),
        ALLSELECTED('Slicer_Md_Type'),
        ALLSELECTED('Slicer_Division'),
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __ThisMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __ThisMax
    )

// ── 占比结果：分母为空 / 0 时 DIVIDE 返回空 ──
VAR __Result = DIVIDE(__Numerator, __Denominator)

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0%;-#,##0%;0%
```

### 4.2 S&I Sales SLS Unit TY Value（净销售数量 TY）

```dax
S&I Sales SLS Unit TY Value =
// ========================================
// 度量值: S&I Sales SLS Unit TY Value
// 中文名: DCom净销售数量（TY）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 统计周期内 DCom净销售数量 = DCom销售订单总销售数量 - 退货数量，Sales 表六维度行切换共享
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Min] / [TimeFrame_Max]；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       （全局 this period 区间范围框定）
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §2；时间范围看 this period；
//       sum(net_sales_qty)
// 数据底表: a02_e2e_product_performance_sales_summary_d
// 说明: 数量类指标，不涉及币种换算；受渠道筛选影响（sales 侧）
// 数据类型: integer；数据格式: #,##0（千分位整数，度量值静态格式）
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max])

// ── 全局 this period 区间（全局时间筛选器范围框定）──
VAR __ThisMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __ThisMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 该行粒度净销售数量（无记录时 SUM 返回空）──
VAR __Result =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_qty]),
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __ThisMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __ThisMax
    )

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0;-#,##0;0
```

### 4.3 S&I Sales SLS Amt TY Value（净销售额 TY，当前币种）

```dax
S&I Sales SLS Amt TY Value =
// ========================================
// 度量值: S&I Sales SLS Amt TY Value
// 中文名: DCom净销售额（TY，当前币种）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 统计周期内 DCom净销售额 = DCom销售订单总销售额 - 退货额，Sales 表六维度行切换共享
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Min] / [TimeFrame_Max]；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       （全局 this period 区间范围框定）；
//       Slicer_Currency_Selection[Currency_ExchangeRate]
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §3；时间范围看 this period；
//       sum(net_sales_amt)
// 数据底表: a02_e2e_product_performance_sales_summary_d
// 币种: 数据底表仅存 CNY，Value 层换算为当前币种金额（原始值 ÷ 汇率）；
//       RMB 汇率 = 1 时换算前后值相同；Display 层仅拼接币种符号
// 数据类型: currency；数据格式: #,##0（货币符号由币种切片器决定）
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max])

// ── 全局 this period 区间（全局时间筛选器范围框定）──
VAR __ThisMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __ThisMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 币种汇率（RMB = 1；USD 动态取自数仓汇率表）──
VAR __ExchangeRate = SELECTEDVALUE(Slicer_Currency_Selection[Currency_ExchangeRate], 1)

// ── This Period 净销售金额（原始 CNY，所选行区间 ∩ 全局区间）──
VAR __BaseValue =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __ThisMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __ThisMax
    )

RETURN
    DIVIDE(__BaseValue, __ExchangeRate)   // BLANK ÷ 汇率 = BLANK（当期无销售数据返回空）
```

### 4.4 S&I Sales SLS Amt TY Display（净销售额 TY 显示）

```dax
S&I Sales SLS Amt TY Display =
// ========================================
// 度量值: S&I Sales SLS Amt TY Display
// 中文名: DCom净销售额（TY）显示
// Display Folder: Sales & Inventory Penetration Trend\Formatting
// 用途: currency 格式化（币种符号 + 千分位整数，符号由币种切片器决定）；页面 SLS Amt（TY）列绑定本度量
// 依赖: [S&I Sales SLS Amt TY Value]（已完成汇率换算与全局框定）、
//       Slicer_Currency_Selection[Currency_Symbol]
// 数据格式: 币种符号 & #,##0（如 ¥1,000 / $1,000）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 币种符号 & "0"，计算得到的 0 同样显示 币种符号 & "0"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号
// ========================================
    VAR __RawValue = [S&I Sales SLS Amt TY Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __CurrencySymbol = SELECTEDVALUE(Slicer_Currency_Selection[Currency_Symbol], "¥")
    VAR __Text = __CurrencySymbol & FORMAT(__RawValue, "#,##0")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 币种符号 & 0 ──
    IF(
        __IsEmpty,
        __CurrencySymbol & "0",
        __SignedText
    )
    // ── 方案二（停用）：空值显示 "-" ──
    // IF(
    //     __IsEmpty,
    //     "-",
    //     __SignedText
    // )
```

### 4.5 S&I ST% TY Value（售罄率%金额 TY，两表共享）

```dax
S&I ST% TY Value =
// ========================================
// 度量值: S&I ST% TY Value
// 中文名: 售罄率%（金额，TY）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 统计周期内销售金额 /（销售金额 + 期末库存金额）× 100%，
//       Sales 表与 Inventory 表共享（§4 与 §14 口径完全一致，两表各引用一次）
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Min / TimeFrame_Max]；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       （全局 this period 区间范围框定）
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §4 / §14；
//       销售金额：看所选时间范围销售金额之和（交集）；期末库存金额：看所选时间范围
//       end period 最后一天（= 所选时间范围 ∩ 全局区间的最后一天）；
//       sales.net_sales_amt / (sales.net_sales_amt + inv.msrp_inv_amt)
// 数据底表: a02_e2e_product_performance_sales_summary_d（sales）；
//           a02_e2e_product_performance_inv_summary_d（inv）
// 说明: 跨双表时间口径不同——分子为区间汇总（交集），分母为期末单日值，不可混用；
//       行维度经维度表关系自动传导双表
// 全渠道口径: ST% 只计算全渠道——分子（sales 侧）移除渠道维度表筛选
//       （REMOVEFILTERS Platform / Store 维度表整表），分母（inv 表无渠道字段）天然全渠道，
//       分子分母渠道口径对齐；不加 REMOVEFILTERS(事实表)，原因见 §3.4 / 注意事项 23
// 边界保护: 期末库存缺失（交集最后一天无快照数据）时返回 BLANK，
//           避免 DIVIDE(SLS, SLS + BLANK) = 100% 失真
// 数据类型: percent_0dp；数据格式: #,##0%（不含正号，度量值静态格式）
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max])

// ── 全局 this period 区间（全局时间筛选器范围框定）──
VAR __ThisMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __ThisMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期：所选时间范围 ∩ 全局区间 的最后一天 ──
// 正常（所选行完全落在全局区间内）= 所选行 TimeFrame_Max（口径「end period 最后一天」）；
// 部分覆盖（所选时间单位延伸超出全局末日）时取全局末日，如全局 Day 至 2027-04-04、
// 所选月 2027-04 → 期末 = 2027-04-04；全局未选择时不框定
VAR __EndPeriodDate =
    IF(
        ISBLANK(__ThisMax),
        SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]),
        MIN(
            SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]),
            __ThisMax
        )
    )

// ── 分子：This Period 区间净销售金额（sales 表，所选行区间 ∩ 全局区间，全渠道）──
// REMOVEFILTERS 渠道两张维度表【整表】：渠道切片器的筛选落在维度表上，经 1:N 关系传播到
// sales；移除维度表整表即无渠道筛选可传播，等价于全渠道。整表而非列级：维度表有按列排序
// 字段，只移除值列时排序列隐藏筛选独自存活，渠道筛选切不干净。
// 不要写 REMOVEFILTERS(sales)：会把行字段 / 商品切片器经关系传播过来的筛选一并清掉
VAR __SLSAmt =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        REMOVEFILTERS('Slicer_Platform_Selection'),
        REMOVEFILTERS('Slicer_Store_Name'),
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __ThisMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __ThisMax
    )

// ── 库存加项：期末库存金额（交集最后一天单日值，inv 表，天然全渠道）──
VAR __InvAmt =
    CALCULATE(
        SUM('a02_e2e_product_performance_inv_summary_d'[msrp_inv_amt]),
        'a02_e2e_product_performance_inv_summary_d'[data_date] = __EndPeriodDate,
        'a02_e2e_product_performance_inv_summary_d'[data_date] >= __ThisMin
    )

// ── ST% 结果：期末库存金额为空时返回空 ──
VAR __Result =
    IF(
        ISBLANK(__InvAmt),
        BLANK(),
        DIVIDE(__SLSAmt, __SLSAmt + __InvAmt)
    )

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0%;-#,##0%;0%
```

### 4.6 S&I Sales SLS Unit LY Value（净销售数量 LY）

```dax
S&I Sales SLS Unit LY Value =
// ========================================
// 度量值: S&I Sales SLS Unit LY Value
// 中文名: DCom净销售数量（LY）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 去年同期 DCom净销售数量，Sales 表六维度行切换共享
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Min_LY] / [TimeFrame_Max_LY]
//       （单选所选行表内预计算 LY 区间）；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min_LY] / Slicer_Time_Frame_Max_This[TimeFrame_Max_LY]
//       （全局 this period 区间的去年同期，LY 指标范围框定）
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §5；看所选时间范围去年同期；
//       sum(net_sales_qty)
// 全局框定说明: LY 数据位于去年，取全局 this period 区间的去年同期框定
//       （直接套当前区间会把 LY 值全部清空）；与所选行 LY 区间取交集
// 数据底表: a02_e2e_product_performance_sales_summary_d
// 上年同季: LY 销售按事实表 product_type_prev ∈ 切片器选中值取数（移除 Slicer_Product_Type
//       对事实表的 product_type 筛选），日期范围仍为 LY 区间
// 说明: 数量类指标，不涉及币种换算；受渠道筛选影响（sales 侧）
// 数据类型: integer；数据格式: #,##0（千分位整数，度量值静态格式）
// ========================================

// ── LY 时间区间（日期表预计算去年同期）──
VAR __PeriodMinLY = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Min_LY])
VAR __PeriodMaxLY = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max_LY])

// ── 全局 LY 区间（全局 this period 的去年同期，LY 指标范围框定）──
VAR __ThisMinLY = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min_LY])
VAR __ThisMaxLY = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max_LY])

// ── product_type 切片器选中值（上年同季口径）──
// 必须在移除筛选【之前】的上下文捕获：下方 CALCULATE 内已 REMOVEFILTERS('Slicer_Product_Type')，
// 在其内部取 VALUES 会还原成全表值，等于没有过滤。未选时 VALUES 即全表值 = 全选
VAR __SelectedProductType = VALUES('Slicer_Product_Type'[product_type])
VAR __PrevFilter_Sales =
    FILTER(
        ALL('a02_e2e_product_performance_sales_summary_d'[product_type_prev]),
        'a02_e2e_product_performance_sales_summary_d'[product_type_prev] IN __SelectedProductType
    )

// ── 该行粒度净销售数量 LY（无记录时 SUM 返回空）──
VAR __Result =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_qty]),
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilter_Sales,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMinLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMaxLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __ThisMinLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __ThisMaxLY
    )

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0;-#,##0;0
```

### 4.7 S&I Sales SLS Amt LY Value（净销售额 LY，当前币种）

```dax
S&I Sales SLS Amt LY Value =
// ========================================
// 度量值: S&I Sales SLS Amt LY Value
// 中文名: DCom净销售额（LY，当前币种）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 去年同期 DCom净销售额，Sales 表六维度行切换共享
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Min_LY] / [TimeFrame_Max_LY]；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min_LY] / Slicer_Time_Frame_Max_This[TimeFrame_Max_LY]
//       （全局 LY 区间范围框定）；
//       Slicer_Currency_Selection[Currency_ExchangeRate]
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §6；看所选时间范围去年同期；
//       sum(net_sales_amt)
// 数据底表: a02_e2e_product_performance_sales_summary_d
// 上年同季: LY 销售按事实表 product_type_prev ∈ 切片器选中值取数（移除 Slicer_Product_Type
//       对事实表的 product_type 筛选），日期范围仍为 LY 区间
// 币种: 数据底表仅存 CNY，Value 层换算为当前币种金额（原始值 ÷ 汇率）
// 数据类型: currency；数据格式: #,##0（货币符号由币种切片器决定）
// ========================================

// ── LY 时间区间（日期表预计算去年同期）──
VAR __PeriodMinLY = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Min_LY])
VAR __PeriodMaxLY = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max_LY])

// ── 全局 LY 区间（全局 this period 的去年同期，LY 指标范围框定）──
VAR __ThisMinLY = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min_LY])
VAR __ThisMaxLY = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max_LY])

// ── 币种汇率（RMB = 1；USD 动态取自数仓汇率表）──
VAR __ExchangeRate = SELECTEDVALUE(Slicer_Currency_Selection[Currency_ExchangeRate], 1)

// ── product_type 切片器选中值（上年同季口径）──
// 必须在移除筛选【之前】的上下文捕获：下方 CALCULATE 内已 REMOVEFILTERS('Slicer_Product_Type')，
// 在其内部取 VALUES 会还原成全表值，等于没有过滤。未选时 VALUES 即全表值 = 全选
VAR __SelectedProductType = VALUES('Slicer_Product_Type'[product_type])
VAR __PrevFilter_Sales =
    FILTER(
        ALL('a02_e2e_product_performance_sales_summary_d'[product_type_prev]),
        'a02_e2e_product_performance_sales_summary_d'[product_type_prev] IN __SelectedProductType
    )

// ── LY 区间净销售金额（原始 CNY，所选行 LY 区间 ∩ 全局 LY 区间）──
VAR __BaseValue =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilter_Sales,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMinLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMaxLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __ThisMinLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __ThisMaxLY
    )

RETURN
    DIVIDE(__BaseValue, __ExchangeRate)   // BLANK ÷ 汇率 = BLANK（LY 无销售数据返回空）
```

### 4.8 S&I Sales SLS Amt LY Display（净销售额 LY 显示）

```dax
S&I Sales SLS Amt LY Display =
// ========================================
// 度量值: S&I Sales SLS Amt LY Display
// 中文名: DCom净销售额（LY）显示
// Display Folder: Sales & Inventory Penetration Trend\Formatting
// 用途: currency 格式化（币种符号 + 千分位整数，符号由币种切片器决定）；页面 SLS Amt（LY）列绑定本度量
// 依赖: [S&I Sales SLS Amt LY Value]（已完成汇率换算与全局框定）、
//       Slicer_Currency_Selection[Currency_Symbol]
// 数据格式: 币种符号 & #,##0（如 ¥1,000 / $1,000）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 币种符号 & "0"，计算得到的 0 同样显示 币种符号 & "0"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号
// ========================================
    VAR __RawValue = [S&I Sales SLS Amt LY Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __CurrencySymbol = SELECTEDVALUE(Slicer_Currency_Selection[Currency_Symbol], "¥")
    VAR __Text = __CurrencySymbol & FORMAT(__RawValue, "#,##0")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 币种符号 & 0 ──
    IF(
        __IsEmpty,
        __CurrencySymbol & "0",
        __SignedText
    )
    // ── 方案二（停用）：空值显示 "-" ──
    // IF(
    //     __IsEmpty,
    //     "-",
    //     __SignedText
    // )
```

### 4.9 S&I ST% LY Value（售罄率%金额 LY，两表共享）

```dax
S&I ST% LY Value =
// ========================================
// 度量值: S&I ST% LY Value
// 中文名: 售罄率%（金额，LY）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 去年同期售罄率，Sales 表与 Inventory 表共享（§7 与 §18 口径完全一致）
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Min_LY / TimeFrame_Max_LY / TimeFrame_Max]；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min / TimeFrame_Min_LY] /
//       Slicer_Time_Frame_Max_This[TimeFrame_Max / TimeFrame_Max_LY]
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §7 / §18；
//       销售金额：看所选时间范围去年同期销售金额之和（LY 交集）；
//       期末库存金额：看所选时间范围 end period 最后一天（【当前】交集最后一天
//       = MIN(所选行 TimeFrame_Max, Max_This[TimeFrame_Max])，非 LY 期末）；
//       sales.net_sales_amt / (sales.net_sales_amt + inv.msrp_inv_amt)
// 特殊说明: 分子分母时间基准不对称为原始口径明文定义（口径文档已标注需业务确认），
//           DAX 按口径原文实现；若业务确认应为 LY 期末，仅需将 __InvAmt 的
//           __EndPeriodDate 换为 LY 交集最后一天
// 全渠道口径: 分子（sales 侧）移除渠道维度表筛选，分母（inv 侧）天然全渠道
// 边界保护: 期末库存缺失时返回 BLANK，避免 DIVIDE(SLS, SLS + BLANK) = 100% 失真
// 全渠道口径: 同 TY 版——分子（sales 侧）移除渠道维度表筛选，分母（inv 表）
//       天然全渠道；不加 REMOVEFILTERS(事实表)，原因见 §3.4 / 注意事项 23
// 数据底表: a02_e2e_product_performance_sales_summary_d（sales）；
//           a02_e2e_product_performance_inv_summary_d（inv）
// 上年同季: 仅分子（LY 销售）按事实表 product_type_prev ∈ 切片器选中值取数；分母为【当前】
//           期末库存，属当期值，仍按 product_type 正常筛选
// 数据类型: percent_0dp；数据格式: #,##0%（不含正号，度量值静态格式）
// ========================================

// ── LY 时间区间（日期表预计算去年同期）──
VAR __PeriodMinLY = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Min_LY])
VAR __PeriodMaxLY = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max_LY])

// ── 全局 LY 区间（LY 指标范围框定）──
VAR __ThisMinLY = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min_LY])
VAR __ThisMaxLY = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max_LY])

// ── 当前全局区间（用于当前期末日期）──
VAR __ThisMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __ThisMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── product_type 切片器选中值（上年同季口径）──
// 必须在移除筛选【之前】的上下文捕获：下方 CALCULATE 内已 REMOVEFILTERS('Slicer_Product_Type')，
// 在其内部取 VALUES 会还原成全表值，等于没有过滤。未选时 VALUES 即全表值 = 全选
VAR __SelectedProductType = VALUES('Slicer_Product_Type'[product_type])
VAR __PrevFilter_Sales =
    FILTER(
        ALL('a02_e2e_product_performance_sales_summary_d'[product_type_prev]),
        'a02_e2e_product_performance_sales_summary_d'[product_type_prev] IN __SelectedProductType
    )

// ── 期末日期：当前所选时间范围 ∩ 全局区间 的最后一天（非 LY 期末，口径原文如此）──
VAR __EndPeriodDate =
    IF(
        ISBLANK(__ThisMax),
        SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]),
        MIN(
            SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]),
            __ThisMax
        )
    )

// ── 分子：LY 区间净销售金额（去年同期，sales 表，LY 交集，全渠道）──
// REMOVEFILTERS 渠道两张维度表【整表】（全渠道口径，机制同 §4.5）；
// 不要写 REMOVEFILTERS(sales)，会误删商品维度筛选
VAR __SLSAmtLY =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        REMOVEFILTERS('Slicer_Platform_Selection'),
        REMOVEFILTERS('Slicer_Store_Name'),
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilter_Sales,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMinLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMaxLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __ThisMinLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __ThisMaxLY
    )

// ── 库存加项：期末库存金额（当前交集最后一天单日值，inv 表）──
VAR __InvAmt =
    CALCULATE(
        SUM('a02_e2e_product_performance_inv_summary_d'[msrp_inv_amt]),
        'a02_e2e_product_performance_inv_summary_d'[data_date] = __EndPeriodDate,
        'a02_e2e_product_performance_inv_summary_d'[data_date] >= __ThisMin
    )

// ── ST% 结果：期末库存金额为空时返回空 ──
VAR __Result =
    IF(
        ISBLANK(__InvAmt),
        BLANK(),
        DIVIDE(__SLSAmtLY, __SLSAmtLY + __InvAmt)
    )

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0%;-#,##0%;0%
```

### 4.10 S&I Sales SLS Amt YOY Value（净销售额 YOY）

```dax
S&I Sales SLS Amt YOY Value =
// ========================================
// 度量值: S&I Sales SLS Amt YOY Value
// 中文名: DCom净销售额 YOY
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 今年 / 去年 - 1（净销售额同比）
// 依赖: [S&I Sales SLS Amt TY Value]、[S&I Sales SLS Amt LY Value]
//       （两 Value 均已完成全局框定，YOY 自动继承，无需重复叠加）
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §8（今年/去年-1）；
//       「去年」按日期表预计算 LY 区间（去年同期，LY 侧叠加全局 LY 框定）
// 边界: LY 空或 0 时返回 BLANK（避免 DIVIDE 结果 BLANK - 1 = -100% 失真）
// 币种: TY / LY 均为同汇率换算后数值，比率不受币种选择影响
// 数据类型: percent_0dp；数据格式: #,##0%（不含正号，负值自动带负号）
// ========================================
    VAR __TY = [S&I Sales SLS Amt TY Value]
    VAR __LY = [S&I Sales SLS Amt LY Value]

    // ── YOY 结果：LY 为空 / 0 时返回空 ──
VAR __Result =
    IF(
        ISBLANK(__LY) || __LY = 0,
        BLANK(),
        DIVIDE(__TY, __LY) - 1
    )

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0%;-#,##0%;0%
```

### 4.11 S&I Sales SLS Unit YOY Value（净销售数量 YOY）

```dax
S&I Sales SLS Unit YOY Value =
// ========================================
// 度量值: S&I Sales SLS Unit YOY Value
// 中文名: DCom净销售数量 YOY
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 今年 / 去年 - 1（净销售数量同比）
// 依赖: [S&I Sales SLS Unit TY Value]、[S&I Sales SLS Unit LY Value]（框定自动继承）
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §9（今年/去年-1）
// 边界: LY 空或 0 时返回 BLANK
// 数据类型: percent_0dp；数据格式: #,##0%（不含正号，负值自动带负号）
// ========================================
    VAR __TY = [S&I Sales SLS Unit TY Value]
    VAR __LY = [S&I Sales SLS Unit LY Value]

    // ── YOY 结果：LY 为空 / 0 时返回空 ──
VAR __Result =
    IF(
        ISBLANK(__LY) || __LY = 0,
        BLANK(),
        DIVIDE(__TY, __LY) - 1
    )

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0%;-#,##0%;0%
```

### 4.12 S&I Inventory EOH Amt% Value（期末库存金额占比）

```dax
S&I Inventory EOH Amt% Value =
// ========================================
// 度量值: S&I Inventory EOH Amt% Value
// 中文名: 期末库存金额占比
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 根据所筛选维度统计对应 EOH amt 占比（当前行维度值占 total），
//       Inventory 表六维度行切换共享
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       （全局 this period 区间范围框定）
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §10；时间范围看 this period
//       end period 最后一天（= 所选时间范围 ∩ 全局区间的最后一天）；
//       分子：各维度值下 sum(msrp_inv_amt)；分母：sum(msrp_inv_amt)（占 total 比例）
// 数据底表: a02_e2e_product_performance_inv_summary_d
// 期末机制: 交集最后一天（部分覆盖时取全局末日）；无快照日回退；
//       附 >= __ThisMin 防御谓词（所选时间单位整体在全局区间之前时返回空）
// 分母机制: ALLSELECTED 六个商品维度表【整表】（同 SLS Amt%，含按列排序隐式带入的
//       排序列筛选），行筛选经维度表关系自动传导 inv 表，移除后分母恢复全量（外部筛选下）
// 说明: inv 表无 platform / shop_name 字段，本指标分子分母均不受渠道筛选影响；
//       期末时点只取单日，对区间求和会重复计数库存
// 数据类型: percent_0dp；数据格式: #,##0%（不含正号，度量值静态格式）
// ========================================

// ── 全局 this period 区间（全局时间筛选器范围框定）──
VAR __ThisMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __ThisMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期：所选时间范围 ∩ 全局区间 的最后一天 ──
VAR __EndPeriodDate =
    IF(
        ISBLANK(__ThisMax),
        SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]),
        MIN(
            SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]),
            __ThisMax
        )
    )

// ── 分子：当前行维度值期末库存金额（交集最后一天单日值）──
VAR __Numerator =
    CALCULATE(
        SUM('a02_e2e_product_performance_inv_summary_d'[msrp_inv_amt]),
        'a02_e2e_product_performance_inv_summary_d'[data_date] = __EndPeriodDate,
        'a02_e2e_product_performance_inv_summary_d'[data_date] >= __ThisMin
    )

// ── 分母：外部筛选上下文下的全量期末库存金额（ALLSELECTED 六维度整表，同一期末单日）──
// ALLSELECTED 必须整表移除（不能只移除值列）：值列配置「按列排序」后，视觉对象查询经
// auto-existence（同表共存）把排序列隐式并入 GroupBy 并合并为表粒度组合筛选（绑定发生
// 在查询生成阶段）；只 ALLSELECTED 值列时排序列筛选独自存活——排序键与业务值 1:1（Sort
// 在表内唯一），1:1 反推等价于原值筛选，维度表仍被钉在当前行，分母与分子聚合范围重合，
// 占比恒 100%（1:1 的指纹；Sort 不唯一则占比异常但非恒 100%）。整表移除同时清掉值列与
// 排序列筛选，分母恢复外部筛选下的全量
VAR __Denominator =
    CALCULATE(
        SUM('a02_e2e_product_performance_inv_summary_d'[msrp_inv_amt]),
        ALLSELECTED('Slicer_Label'),
        ALLSELECTED('Slicer_Super_Season'),
        ALLSELECTED('Slicer_Product_Type'),
        ALLSELECTED('Slicer_AX_Class'),
        ALLSELECTED('Slicer_Md_Type'),
        ALLSELECTED('Slicer_Division'),
        'a02_e2e_product_performance_inv_summary_d'[data_date] = __EndPeriodDate,
        'a02_e2e_product_performance_inv_summary_d'[data_date] >= __ThisMin
    )

// ── 占比结果：分母为空 / 0 时 DIVIDE 返回空 ──
VAR __Result = DIVIDE(__Numerator, __Denominator)

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0%;-#,##0%;0%
```

### 4.13 S&I Inventory EOH Unit TY Value（期末库存数量 TY）

```dax
S&I Inventory EOH Unit TY Value =
// ========================================
// 度量值: S&I Inventory EOH Unit TY Value
// 中文名: 期末库存数量（TY）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 选定日期业务周期结束时点的期末库存总数量，Inventory 表六维度行切换共享
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       （全局框定）
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §11；时间范围看 this period
//       end period 最后一天（= 所选时间范围 ∩ 全局区间的最后一天）；sum(inv_qty)
// 数据底表: a02_e2e_product_performance_inv_summary_d
// 说明: 行筛选经维度表关系自动传导 inv 表；inv 表无渠道字段，不受渠道筛选影响
// 数据类型: integer；数据格式: #,##0（千分位整数，度量值静态格式）
// ========================================

// ── 全局 this period 区间（全局时间筛选器范围框定）──
VAR __ThisMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __ThisMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期：所选时间范围 ∩ 全局区间 的最后一天 ──
VAR __EndPeriodDate =
    IF(
        ISBLANK(__ThisMax),
        SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]),
        MIN(
            SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]),
            __ThisMax
        )
    )

// ── 该行粒度期末库存数量（快照日无记录时 SUM 返回空）──
VAR __Result =
    CALCULATE(
        SUM('a02_e2e_product_performance_inv_summary_d'[inv_qty]),
        'a02_e2e_product_performance_inv_summary_d'[data_date] = __EndPeriodDate,
        'a02_e2e_product_performance_inv_summary_d'[data_date] >= __ThisMin
    )

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0;-#,##0;0
```

### 4.14 S&I Inventory EOH Amt TY Value（期末库存金额 TY，当前币种）

```dax
S&I Inventory EOH Amt TY Value =
// ========================================
// 度量值: S&I Inventory EOH Amt TY Value
// 中文名: 期末库存金额（TY，当前币种）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: EOH Units × msrp（期末库存金额），Inventory 表六维度行切换共享
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       （全局框定）；
//       Slicer_Currency_Selection[Currency_ExchangeRate]
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §12；时间范围看 this period
//       end period 最后一天（= 所选时间范围 ∩ 全局区间的最后一天）；sum(msrp_inv_amt)
// 数据底表: a02_e2e_product_performance_inv_summary_d
// 币种: 数据底表仅存 CNY，Value 层换算为当前币种金额（原始值 ÷ 汇率）；
//       RMB 汇率 = 1 时换算前后值相同；Display 层仅拼接币种符号
// 说明: inv 表无渠道字段，本指标不受渠道筛选影响
// 数据类型: currency；数据格式: #,##0（货币符号由币种切片器决定）
// ========================================

// ── 全局 this period 区间（全局时间筛选器范围框定）──
VAR __ThisMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __ThisMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期：所选时间范围 ∩ 全局区间 的最后一天 ──
VAR __EndPeriodDate =
    IF(
        ISBLANK(__ThisMax),
        SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]),
        MIN(
            SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]),
            __ThisMax
        )
    )

// ── 币种汇率（RMB = 1；USD 动态取自数仓汇率表）──
VAR __ExchangeRate = SELECTEDVALUE(Slicer_Currency_Selection[Currency_ExchangeRate], 1)

// ── 期末库存金额（原始 CNY，交集最后一天单日值）──
VAR __BaseValue =
    CALCULATE(
        SUM('a02_e2e_product_performance_inv_summary_d'[msrp_inv_amt]),
        'a02_e2e_product_performance_inv_summary_d'[data_date] = __EndPeriodDate,
        'a02_e2e_product_performance_inv_summary_d'[data_date] >= __ThisMin
    )

RETURN
    DIVIDE(__BaseValue, __ExchangeRate)   // BLANK ÷ 汇率 = BLANK（期末无库存数据返回空）
```

### 4.15 S&I Inventory EOH Amt TY Display（期末库存金额 TY 显示）

```dax
S&I Inventory EOH Amt TY Display =
// ========================================
// 度量值: S&I Inventory EOH Amt TY Display
// 中文名: 期末库存金额（TY）显示
// Display Folder: Sales & Inventory Penetration Trend\Formatting
// 用途: currency 格式化（币种符号 + 千分位整数，符号由币种切片器决定）；页面 EOH Amt（TY）列绑定本度量
// 依赖: [S&I Inventory EOH Amt TY Value]（已完成汇率换算与全局框定）、
//       Slicer_Currency_Selection[Currency_Symbol]
// 数据格式: 币种符号 & #,##0（如 ¥1,000 / $1,000）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 币种符号 & "0"，计算得到的 0 同样显示 币种符号 & "0"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号
// ========================================
    VAR __RawValue = [S&I Inventory EOH Amt TY Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __CurrencySymbol = SELECTEDVALUE(Slicer_Currency_Selection[Currency_Symbol], "¥")
    VAR __Text = __CurrencySymbol & FORMAT(__RawValue, "#,##0")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 币种符号 & 0 ──
    IF(
        __IsEmpty,
        __CurrencySymbol & "0",
        __SignedText
    )
    // ── 方案二（停用）：空值显示 "-" ──
    // IF(
    //     __IsEmpty,
    //     "-",
    //     __SignedText
    // )
```

### 4.16 S&I Inventory In-transit Unit TY Value（在途库存数量 TY）

```dax
S&I Inventory In-transit Unit TY Value =
// ========================================
// 度量值: S&I Inventory In-transit Unit TY Value
// 中文名: 在途库存数量（TY）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 已出库尚未入库到仓的货品总件数，Inventory 表六维度行切换共享
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       （全局框定）
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §13；时间范围看 this period
//       end period 最后一天（= 所选时间范围 ∩ 全局区间的最后一天）；sum(in_trans_inv_qty)
// 数据底表: a02_e2e_product_performance_inv_summary_d
// 说明: 行筛选经维度表关系自动传导 inv 表；inv 表无渠道字段，不受渠道筛选影响
// 数据类型: integer；数据格式: #,##0（千分位整数，度量值静态格式）
// ========================================

// ── 全局 this period 区间（全局时间筛选器范围框定）──
VAR __ThisMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __ThisMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期：所选时间范围 ∩ 全局区间 的最后一天 ──
VAR __EndPeriodDate =
    IF(
        ISBLANK(__ThisMax),
        SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]),
        MIN(
            SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max]),
            __ThisMax
        )
    )

// ── 该行粒度在途库存数量（快照日无记录时 SUM 返回空）──
VAR __Result =
    CALCULATE(
        SUM('a02_e2e_product_performance_inv_summary_d'[in_trans_inv_qty]),
        'a02_e2e_product_performance_inv_summary_d'[data_date] = __EndPeriodDate,
        'a02_e2e_product_performance_inv_summary_d'[data_date] >= __ThisMin
    )

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0;-#,##0;0
```

### 4.17 S&I Inventory EOH Unit LY Value（期末库存数量 LY）

```dax
S&I Inventory EOH Unit LY Value =
// ========================================
// 度量值: S&I Inventory EOH Unit LY Value
// 中文名: 期末库存数量（LY）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 去年同期业务周期结束时点的期末库存总数量，Inventory 表六维度行切换共享
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Max_LY]；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min_LY] / Slicer_Time_Frame_Max_This[TimeFrame_Max_LY]
//       （全局 LY 区间范围框定）
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §15；看所选时间范围
//       去年同期 end period 最后一天（= 所选 LY 时间范围 ∩ 全局 LY 区间的最后一天）；sum(inv_qty)
// 数据底表: a02_e2e_product_performance_inv_summary_d
// 上年同季: LY 库存按事实表 product_type_prev ∈ 切片器选中值取数（移除 Slicer_Product_Type
//       对事实表的 product_type 筛选），期末日期仍为 LY 交集最后一天
// 说明: inv 表无渠道字段，不受渠道筛选影响
// 数据类型: integer；数据格式: #,##0（千分位整数，度量值静态格式）
// ========================================

// ── 全局 LY 区间（全局 this period 的去年同期，LY 指标范围框定）──
VAR __ThisMinLY = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min_LY])
VAR __ThisMaxLY = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max_LY])

// ── LY 期末日期：所选 LY 时间范围 ∩ 全局 LY 区间 的最后一天 ──
VAR __EndPeriodDateLY =
    IF(
        ISBLANK(__ThisMaxLY),
        SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max_LY]),
        MIN(
            SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max_LY]),
            __ThisMaxLY
        )
    )

// ── product_type 切片器选中值（上年同季口径）──
// 必须在移除筛选【之前】的上下文捕获：下方 CALCULATE 内已 REMOVEFILTERS('Slicer_Product_Type')，
// 在其内部取 VALUES 会还原成全表值，等于没有过滤。未选时 VALUES 即全表值 = 全选
VAR __SelectedProductType = VALUES('Slicer_Product_Type'[product_type])
VAR __PrevFilter_Inv =
    FILTER(
        ALL('a02_e2e_product_performance_inv_summary_d'[product_type_prev]),
        'a02_e2e_product_performance_inv_summary_d'[product_type_prev] IN __SelectedProductType
    )

// ── 该行粒度期末库存数量 LY（快照日无记录时 SUM 返回空）──
VAR __Result =
    CALCULATE(
        SUM('a02_e2e_product_performance_inv_summary_d'[inv_qty]),
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilter_Inv,
        'a02_e2e_product_performance_inv_summary_d'[data_date] = __EndPeriodDateLY,
        'a02_e2e_product_performance_inv_summary_d'[data_date] >= __ThisMinLY
    )

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0;-#,##0;0
```

### 4.18 S&I Inventory EOH Amt LY Value（期末库存金额 LY，当前币种）

```dax
S&I Inventory EOH Amt LY Value =
// ========================================
// 度量值: S&I Inventory EOH Amt LY Value
// 中文名: 期末库存金额（LY，当前币种）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 去年同期 EOH Units × msrp，Inventory 表六维度行切换共享
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Max_LY]；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min_LY] / Slicer_Time_Frame_Max_This[TimeFrame_Max_LY]
//       （全局 LY 区间范围框定）；
//       Slicer_Currency_Selection[Currency_ExchangeRate]
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §16；看所选时间范围
//       去年同期 end period 最后一天（= 所选 LY 时间范围 ∩ 全局 LY 区间的最后一天）；sum(msrp_inv_amt)
// 数据底表: a02_e2e_product_performance_inv_summary_d
// 上年同季: LY 库存按事实表 product_type_prev ∈ 切片器选中值取数（移除 Slicer_Product_Type
//       对事实表的 product_type 筛选），期末日期仍为 LY 交集最后一天
// 币种: 数据底表仅存 CNY，Value 层换算为当前币种金额（原始值 ÷ 汇率）
// 说明: inv 表无渠道字段，本指标不受渠道筛选影响
// 数据类型: currency；数据格式: #,##0（货币符号由币种切片器决定）
// ========================================

// ── 全局 LY 区间（全局 this period 的去年同期，LY 指标范围框定）──
VAR __ThisMinLY = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min_LY])
VAR __ThisMaxLY = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max_LY])

// ── LY 期末日期：所选 LY 时间范围 ∩ 全局 LY 区间 的最后一天 ──
VAR __EndPeriodDateLY =
    IF(
        ISBLANK(__ThisMaxLY),
        SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max_LY]),
        MIN(
            SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max_LY]),
            __ThisMaxLY
        )
    )

// ── 币种汇率（RMB = 1；USD 动态取自数仓汇率表）──
VAR __ExchangeRate = SELECTEDVALUE(Slicer_Currency_Selection[Currency_ExchangeRate], 1)

// ── product_type 切片器选中值（上年同季口径）──
// 必须在移除筛选【之前】的上下文捕获：下方 CALCULATE 内已 REMOVEFILTERS('Slicer_Product_Type')，
// 在其内部取 VALUES 会还原成全表值，等于没有过滤。未选时 VALUES 即全表值 = 全选
VAR __SelectedProductType = VALUES('Slicer_Product_Type'[product_type])
VAR __PrevFilter_Inv =
    FILTER(
        ALL('a02_e2e_product_performance_inv_summary_d'[product_type_prev]),
        'a02_e2e_product_performance_inv_summary_d'[product_type_prev] IN __SelectedProductType
    )

// ── LY 期末库存金额（原始 CNY，LY 交集最后一天单日值）──
VAR __BaseValue =
    CALCULATE(
        SUM('a02_e2e_product_performance_inv_summary_d'[msrp_inv_amt]),
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilter_Inv,
        'a02_e2e_product_performance_inv_summary_d'[data_date] = __EndPeriodDateLY,
        'a02_e2e_product_performance_inv_summary_d'[data_date] >= __ThisMinLY
    )

RETURN
    DIVIDE(__BaseValue, __ExchangeRate)   // BLANK ÷ 汇率 = BLANK（LY 期末无库存数据返回空）
```

### 4.19 S&I Inventory EOH Amt LY Display（期末库存金额 LY 显示）

```dax
S&I Inventory EOH Amt LY Display =
// ========================================
// 度量值: S&I Inventory EOH Amt LY Display
// 中文名: 期末库存金额（LY）显示
// Display Folder: Sales & Inventory Penetration Trend\Formatting
// 用途: currency 格式化（币种符号 + 千分位整数，符号由币种切片器决定）；页面 EOH Amt（LY）列绑定本度量
// 依赖: [S&I Inventory EOH Amt LY Value]（已完成汇率换算与全局框定）、
//       Slicer_Currency_Selection[Currency_Symbol]
// 数据格式: 币种符号 & #,##0（如 ¥1,000 / $1,000）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 币种符号 & "0"，计算得到的 0 同样显示 币种符号 & "0"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号
// ========================================
    VAR __RawValue = [S&I Inventory EOH Amt LY Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __CurrencySymbol = SELECTEDVALUE(Slicer_Currency_Selection[Currency_Symbol], "¥")
    VAR __Text = __CurrencySymbol & FORMAT(__RawValue, "#,##0")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 币种符号 & 0 ──
    IF(
        __IsEmpty,
        __CurrencySymbol & "0",
        __SignedText
    )
    // ── 方案二（停用）：空值显示 "-" ──
    // IF(
    //     __IsEmpty,
    //     "-",
    //     __SignedText
    // )
```

### 4.20 S&I Inventory In-transit Unit LY Value（在途库存数量 LY）

```dax
S&I Inventory In-transit Unit LY Value =
// ========================================
// 度量值: S&I Inventory In-transit Unit LY Value
// 中文名: 在途库存数量（LY）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 去年同期已出库尚未入库到仓的货品总件数，Inventory 表六维度行切换共享
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Max_LY]；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min_LY] / Slicer_Time_Frame_Max_This[TimeFrame_Max_LY]
//       （全局 LY 区间范围框定）
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §17；看所选时间范围
//       去年同期 end period 最后一天（= 所选 LY 时间范围 ∩ 全局 LY 区间的最后一天）；sum(in_trans_inv_qty)
// 数据底表: a02_e2e_product_performance_inv_summary_d
// 上年同季: LY 库存按事实表 product_type_prev ∈ 切片器选中值取数（移除 Slicer_Product_Type
//       对事实表的 product_type 筛选），期末日期仍为 LY 交集最后一天
// 说明: inv 表无渠道字段，不受渠道筛选影响
// 数据类型: integer；数据格式: #,##0（千分位整数，度量值静态格式）
// ========================================

// ── 全局 LY 区间（全局 this period 的去年同期，LY 指标范围框定）──
VAR __ThisMinLY = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min_LY])
VAR __ThisMaxLY = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max_LY])

// ── LY 期末日期：所选 LY 时间范围 ∩ 全局 LY 区间 的最后一天 ──
VAR __EndPeriodDateLY =
    IF(
        ISBLANK(__ThisMaxLY),
        SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max_LY]),
        MIN(
            SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max_LY]),
            __ThisMaxLY
        )
    )

// ── product_type 切片器选中值（上年同季口径）──
// 必须在移除筛选【之前】的上下文捕获：下方 CALCULATE 内已 REMOVEFILTERS('Slicer_Product_Type')，
// 在其内部取 VALUES 会还原成全表值，等于没有过滤。未选时 VALUES 即全表值 = 全选
VAR __SelectedProductType = VALUES('Slicer_Product_Type'[product_type])
VAR __PrevFilter_Inv =
    FILTER(
        ALL('a02_e2e_product_performance_inv_summary_d'[product_type_prev]),
        'a02_e2e_product_performance_inv_summary_d'[product_type_prev] IN __SelectedProductType
    )

// ── 该行粒度在途库存数量 LY（快照日无记录时 SUM 返回空）──
VAR __Result =
    CALCULATE(
        SUM('a02_e2e_product_performance_inv_summary_d'[in_trans_inv_qty]),
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilter_Inv,
        'a02_e2e_product_performance_inv_summary_d'[data_date] = __EndPeriodDateLY,
        'a02_e2e_product_performance_inv_summary_d'[data_date] >= __ThisMinLY
    )

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0;-#,##0;0
```

### 4.21 S&I Inventory EOH Amt YOY Value（期末库存金额 YOY）

```dax
S&I Inventory EOH Amt YOY Value =
// ========================================
// 度量值: S&I Inventory EOH Amt YOY Value
// 中文名: 期末库存金额 YOY
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 今年 / 去年 - 1（期末库存金额同比）
// 依赖: [S&I Inventory EOH Amt TY Value]、[S&I Inventory EOH Amt LY Value]（框定自动继承）
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §19（今年/去年-1）；
//       原始口径该行 EN/CN 名称交叉错位（Name_EN = EOH Amt YOY / Name_CN = 期末库存数量YOY），
//       本方案按 EN 名称实现金额 YOY = EOH Amt（TY）/ EOH Amt（LY）- 1，需业务确认
// 边界: LY 空或 0 时返回 BLANK
// 币种: TY / LY 均为同汇率换算后数值，比率不受币种选择影响
// 数据类型: percent_0dp；数据格式: #,##0%（不含正号，负值自动带负号）
// ========================================
    VAR __TY = [S&I Inventory EOH Amt TY Value]
    VAR __LY = [S&I Inventory EOH Amt LY Value]

    // ── YOY 结果：LY 为空 / 0 时返回空 ──
VAR __Result =
    IF(
        ISBLANK(__LY) || __LY = 0,
        BLANK(),
        DIVIDE(__TY, __LY) - 1
    )

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0%;-#,##0%;0%
```

### 4.22 S&I Inventory EOH Unit YOY Value（期末库存数量 YOY）

```dax
S&I Inventory EOH Unit YOY Value =
// ========================================
// 度量值: S&I Inventory EOH Unit YOY Value
// 中文名: 期末库存数量 YOY
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 今年 / 去年 - 1（期末库存数量同比）
// 依赖: [S&I Inventory EOH Unit TY Value]、[S&I Inventory EOH Unit LY Value]（框定自动继承）
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §20（今年/去年-1）；
//       原始口径该行 EN/CN 名称交叉错位（Name_EN = EOH Unit YOY / Name_CN = 期末库存金额YOY），
//       本方案按 EN 名称实现数量 YOY = EOH Unit（TY）/ EOH Unit（LY）- 1，需业务确认
// 边界: LY 空或 0 时返回 BLANK
// 数据类型: percent_0dp；数据格式: #,##0%（不含正号，负值自动带负号）
// ========================================
    VAR __TY = [S&I Inventory EOH Unit TY Value]
    VAR __LY = [S&I Inventory EOH Unit LY Value]

    // ── YOY 结果：LY 为空 / 0 时返回空 ──
VAR __Result =
    IF(
        ISBLANK(__LY) || __LY = 0,
        BLANK(),
        DIVIDE(__TY, __LY) - 1
    )

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0%;-#,##0%;0%
```

### 4.23 S&I TimeFrame Value TY（当前所选时间值 TY）

```dax
S&I TimeFrame Value TY =
// ========================================
// 度量值: S&I TimeFrame Value TY
// 中文名: 当前所选时间值（TY）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 返回当前单选的 TimeFrame_Value 显示值（如 Month 粒度 "2027-04"），
//       可用于卡片 / 视觉对象标题 / 表头展示当前 TY 期间
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Value]（单选字段）
// 说明: 辅助文本度量，不聚合数据，**不叠加全局区间框定**（按需求明确排除）
// 边界: 未选择 / 多选时返回 BLANK
// 数据类型: text（原始口径未定义，按日期表字段类型输出）
// ========================================
    SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Value])
```

### 4.24 S&I TimeFrame Value LY（当前所选时间值 LY）

```dax
S&I TimeFrame Value LY =
// ========================================
// 度量值: S&I TimeFrame Value LY
// 中文名: 当前所选时间值（LY）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 返回当前所选行的 TimeFrame_Value_LY 显示值（日期表预计算的去年同期），
//       可用于卡片 / 视觉对象标题 / 表头展示 LY 期间
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Value_LY]（表内预计算去年同期值）
// 说明: 辅助文本度量，不聚合数据，**不叠加全局区间框定**（按需求明确排除）
// 边界: 未选择 / 多选时返回 BLANK；日期表该行 LY 值为空时返回 BLANK
// 数据类型: text（原始口径未定义，按日期表字段类型输出）
// ========================================
    SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Value_LY])
```

### 4.25 S&I TimeFrame Slicer IsVisible（切片器 A 框定度量，视觉对象筛选）

```dax
S&I TimeFrame Slicer IsVisible =
// ========================================
// 度量值: S&I TimeFrame Slicer IsVisible
// 中文名: 切片器时间值可见性（是否与全局 this period 区间重叠）
// Display Folder: Sales & Inventory Penetration Trend\Visual Filters
// 用途: 切片器 A（Slicer_Time_Frame_Sales_Trend[TimeFrame_Value]，单选，受按钮
//       切片器 B [TimeFrame_ID] 控制粒度）的视觉对象级别筛选——仅保留与全局
//       This Period 区间【重叠】的时间值
// 返回: 1（切片器项显示）或 0（隐藏）
// 判定: 重叠 = 行 TimeFrame_Min <= 全局 ThisMax && 行 TimeFrame_Max >= 全局 ThisMin
//       （含部分覆盖：如全局 Day 2027-03-28~2027-04-04、切片器 A 粒度 Month 时，
//        2027-03 与 2027-04 均保留——虽非整月，但均与全局区间有交集；
//        Week / Year 粒度同理）
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       （全局 this period 区间，参照模版 §1.1 IsMonthVisible 写法）
//       Slicer_Time_Frame_Sales_Trend[TimeFrame_Min / TimeFrame_Max]
//       （切片器项行上下文，TimeFrame_Value 行唯一）
// 使用方式: 切片器 A 视觉对象级别筛选 → [S&I TimeFrame Slicer IsVisible] = 1
// 设计说明:
//   1. 粒度不做判定：切片器 A 的粒度（Week / Month / Year）由按钮切片器 B
//      （Slicer_Time_Frame_Sales_Trend[TimeFrame_ID]）同表筛选天然限制，本度量只框范围
//   2. 与柱形图 IsVisible 的语义差异：本度量用【重叠】判定（部分覆盖时间值可选，
//      服务表格交集统计）；柱形图 S&I Trend TimeFrame IsVisible 用【完全包含 + 粒度
//      一致】判定（部分覆盖时间单位不显示柱子）——两套机制服务不同视觉对象
//   3. 全局 this period 未选择时返回 1（默认全部显示，模版兜底逻辑）
//   4. 全局区间变化导致已选值不再重叠时，该选择自然失效（切片器项被隐藏），
//      表格度量返回空，需重新选择
// ========================================

// ── 全局 this period 区间（全局时间筛选器范围）──
VAR __ThisMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __ThisMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 当前切片器项的时间单位（切片器项行上下文，TimeFrame_Value 行唯一）──
VAR __ItemMin = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Min])
VAR __ItemMax = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max])

RETURN
    IF(
        // 全局 this period 未选择：默认全部显示（模版兜底逻辑）
        ISBLANK(__ThisMin) || ISBLANK(__ThisMax),
        1,
        IF(
            __ItemMin <= __ThisMax && __ItemMax >= __ThisMin,
            1,   // 与全局区间重叠（含部分覆盖）：显示
            0    // 无重叠：隐藏
        )
    )
```

### 4.26 S&I Sales SLS Amt% LY Value（销售金额占比 LY）

```dax
S&I Sales SLS Amt% LY Value =
// ========================================
// 度量值: S&I Sales SLS Amt% LY Value
// 中文名: 销售金额占比（LY）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 当前行商品维度值占 total 的销售金额比例（单品类占总品类的比例，去年同期），
//       Sales 表六维度行切换共享
// 说明: 拆分新增（原单一 SLS Amt% 度量拆为 TY / LY 两版；本度量结构与
//       §4.1 TY 版完全同构，仅时间区间整体换为 LY 交集）
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Min_LY] / [TimeFrame_Max_LY]
//       （单选所选行表内预计算 LY 区间）；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min_LY] / Slicer_Time_Frame_Max_This[TimeFrame_Max_LY]
//       （全局 this period 区间的去年同期，LY 指标范围框定）
// 口径: 口径文档 Sales & Inventory Penetration Trend.md §1（LY 版）；时间范围看
//       所选时间范围去年同期；分子：各维度值下 sum(net_sales_amt)；
//       分母：sum(net_sales_amt)（占 total 比例）
// 全局框定: LY 数据位于去年，取全局 this period 区间的去年同期框定（直接套当前
//       区间会把 LY 值全部清空）；与所选行 LY 区间取交集
// 数据底表: a02_e2e_product_performance_sales_summary_d
// 分母机制: ALLSELECTED 六个商品维度表【整表】（同 §4.1 TY 版：移除视觉对象内部
//       的行维度筛选（含按列排序隐式带入的排序列筛选），保留外部切片器筛选；
//       整表而非值列的原因见 §3.3）；分母时间范围与分子同为 LY 交集
// 上年同季: 分子分母的 LY 销售均按事实表 product_type_prev ∈ 切片器选中值取数；分母中的
//       Slicer_Product_Type 用 REMOVEFILTERS（不用 ALLSELECTED），选中值取「外部选中值」
//       ——移除行上的 product_type 自身筛选、只保留切片器筛选（行字段 = product_type 时
//       VALUES 只含当前行一个值，分母若与分子同一集合会重合，占比恒 100%）
// 币种: 分子分母为同表同币种金额（底表 CNY），占比不受币种选择影响
// 数据类型: percent_0dp；数据格式: #,##0%（不含正号，度量值静态格式）
// ========================================

// ── LY 时间区间（日期表预计算去年同期）──
VAR __PeriodMinLY = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Min_LY])
VAR __PeriodMaxLY = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max_LY])

// ── 全局 LY 区间（全局 this period 的去年同期，LY 指标范围框定）──
VAR __ThisMinLY = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min_LY])
VAR __ThisMaxLY = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max_LY])

// ── product_type 切片器选中值（上年同季口径）──
// 必须在移除筛选【之前】的上下文捕获：下方 CALCULATE 内已 REMOVEFILTERS('Slicer_Product_Type')，
// 在其内部取 VALUES 会还原成全表值，等于没有过滤。未选时 VALUES 即全表值 = 全选
VAR __SelectedProductType = VALUES('Slicer_Product_Type'[product_type])
VAR __PrevFilter_Sales =
    FILTER(
        ALL('a02_e2e_product_performance_sales_summary_d'[product_type_prev]),
        'a02_e2e_product_performance_sales_summary_d'[product_type_prev] IN __SelectedProductType
    )

// ── 分母用的「外部选中值」：移除行上的 product_type 自身筛选，只保留外部切片器筛选 ──
VAR __SelectedProductTypeTotal =
    CALCULATETABLE(
        VALUES('Slicer_Product_Type'[product_type]),
        ALLSELECTED('Slicer_Product_Type')
    )
VAR __PrevFilter_Sales_Total =
    FILTER(
        ALL('a02_e2e_product_performance_sales_summary_d'[product_type_prev]),
        'a02_e2e_product_performance_sales_summary_d'[product_type_prev] IN __SelectedProductTypeTotal
    )

// ── 分子：当前行维度值 LY 净销售金额（所选行 LY 区间 ∩ 全局 LY 区间）──
VAR __Numerator =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilter_Sales,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMinLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMaxLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __ThisMinLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __ThisMaxLY
    )

// ── 分母：外部筛选上下文下的全量 LY 净销售金额 ──
// ALLSELECTED 六维度【整表移除】：机制与原因同 §4.1 TY 版（详见 §3.3）；
// Slicer_Product_Type 例外：ALLSELECTED 会让切片器选中值继续过滤事实表 product_type，
// 与 product_type_prev 条件冲突，故改用 REMOVEFILTERS + 上年同季过滤
VAR __Denominator =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        ALLSELECTED('Slicer_Label'),
        ALLSELECTED('Slicer_Super_Season'),
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilter_Sales_Total,
        ALLSELECTED('Slicer_AX_Class'),
        ALLSELECTED('Slicer_Md_Type'),
        ALLSELECTED('Slicer_Division'),
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMinLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMaxLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __ThisMinLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __ThisMaxLY
    )

// ── 占比结果：分母为空 / 0 时 DIVIDE 返回空 ──
VAR __Result = DIVIDE(__Numerator, __Denominator)

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0%;-#,##0%;0%
```

### 4.27 S&I Sales MD TY Value（平均折扣 TY）

```dax
S&I Sales MD TY Value =
// ========================================
// 度量值: S&I Sales MD TY Value
// 中文名: 平均折扣（TY）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 当前行商品维度值 This Period 平均折扣，Sales 表六维度行切换共享
// 说明: 口径与 Label & PT / Merchandising Core KPI / Sales
//       Performance Details 板块 MD 一致（业务确认口径）
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Min] / [TimeFrame_Max]；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       （全局 this period 区间范围框定）
// 口径: 时间范围看 this period（所选行区间 ∩ 全局区间）；
//       1 - sum(net_sales_amt) / sum(msrp_net_sales_amt)
//       （业务确认口径：分子为 net_sales_amt，原 md_net_sales_amt 分子口径废止，
//        与其他板块口径变更同步）
// 数据底表: a02_e2e_product_performance_sales_summary_d
// 边界: 分母（吊牌金额）空或 0 时返回 BLANK，避免 1 - BLANK() = 1（即 100% 折扣）失真
// 币种: 分子分母为同表同币种金额（底表 CNY），折扣率不受币种选择影响（不换算）
// 数据类型: percent_0dp；数据格式: #,##0%（不含正号，Display 层同格式）
// ========================================

// ── This Period 时间区间（单选 TimeFrame_Value 所选行）──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max])

// ── 全局 this period 区间（全局时间筛选器范围框定）──
VAR __ThisMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __ThisMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 销售金额（分子）与吊牌价净销售金额（分母）：同区间交集 ──
VAR __SalesAmt =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __ThisMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __ThisMax
    )
VAR __MsrpAmt =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[msrp_net_sales_amt]),
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __ThisMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __ThisMax
    )

// ── MD 结果：吊牌金额为空 / 0 时返回空 ──
VAR __Result =
    IF(
        ISBLANK(__MsrpAmt) || __MsrpAmt = 0,
        BLANK(),
        1 - DIVIDE(__SalesAmt, __MsrpAmt)
    )

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0%;-#,##0%;0%
```

### 4.28 S&I Sales MD TY Display（平均折扣 TY 显示）

```dax
S&I Sales MD TY Display =
// ========================================
// 度量值: S&I Sales MD TY Display
// 中文名: 平均折扣（TY）显示
// Display Folder: Sales & Inventory Penetration Trend\Formatting
// 用途: percent_0dp 格式化显示（#,##0%，不含正号）；BLANK 显示 "-"
// 说明: percent 类 Display 特例（业务明确要求 MD 以 Value + Display 成对
//       输出——区别于本模块其余 percent / integer 类只用 Value + 度量值静态格式）；
//       引用 Value 层自动继承全局框定与空值保护
// 依赖: [S&I Sales MD TY Value]
// 数据格式: #,##0%（同 Value 层静态格式，Display 层用于统一 "-" 空值显示）
// ========================================
    VAR __Value = [S&I Sales MD TY Value]
    RETURN
        IF(
            ISBLANK(__Value),
            "-",
            FORMAT(__Value, "#,##0%")
        )
```

### 4.29 S&I Sales MD LY Value（平均折扣 LY）

```dax
S&I Sales MD LY Value =
// ========================================
// 度量值: S&I Sales MD LY Value
// 中文名: 平均折扣（LY）
// Display Folder: Sales & Inventory Penetration Trend\Base Metrics
// 用途: 当前行商品维度值去年同期平均折扣，Sales 表六维度行切换共享
// 说明: 口径与 TY 版（§4.27）完全一致，仅时间换 LY 区间；
//       公式仍为 1 - sum(net_sales_amt) / sum(msrp_net_sales_amt)（业务确认口径）
// 依赖: Slicer_Time_Frame_Sales_Trend[TimeFrame_Min_LY] / [TimeFrame_Max_LY]
//       （单选所选行表内预计算 LY 区间）；
//       Slicer_Time_Frame_Min_This[TimeFrame_Min_LY] / Slicer_Time_Frame_Max_This[TimeFrame_Max_LY]
//       （全局 this period 区间的去年同期，LY 指标范围框定）
// 口径: 时间范围看去年同期（所选行 LY 区间 ∩ 全局 LY 区间）；
//       1 - sum(net_sales_amt) / sum(msrp_net_sales_amt)
// 数据底表: a02_e2e_product_performance_sales_summary_d
// 上年同季: 分子分母的 LY 销售均按事实表 product_type_prev ∈ 切片器选中值取数
//       （移除 Slicer_Product_Type 对事实表的 product_type 筛选），日期范围仍为 LY 区间
// 边界: 分母（吊牌金额）空或 0 时返回 BLANK，避免 1 - BLANK() = 1（即 100% 折扣）失真
// 币种: 分子分母为同表同币种金额（底表 CNY），折扣率不受币种选择影响（不换算）
// 数据类型: percent_0dp；数据格式: #,##0%（不含正号，Display 层同格式）
// ========================================

// ── LY 时间区间（日期表预计算去年同期）──
VAR __PeriodMinLY = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Min_LY])
VAR __PeriodMaxLY = SELECTEDVALUE(Slicer_Time_Frame_Sales_Trend[TimeFrame_Max_LY])

// ── 全局 LY 区间（全局 this period 的去年同期，LY 指标范围框定）──
VAR __ThisMinLY = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min_LY])
VAR __ThisMaxLY = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max_LY])

// ── product_type 切片器选中值（上年同季口径）──
// 必须在移除筛选【之前】的上下文捕获：下方 CALCULATE 内已 REMOVEFILTERS('Slicer_Product_Type')，
// 在其内部取 VALUES 会还原成全表值，等于没有过滤。未选时 VALUES 即全表值 = 全选
VAR __SelectedProductType = VALUES('Slicer_Product_Type'[product_type])
VAR __PrevFilter_Sales =
    FILTER(
        ALL('a02_e2e_product_performance_sales_summary_d'[product_type_prev]),
        'a02_e2e_product_performance_sales_summary_d'[product_type_prev] IN __SelectedProductType
    )

// ── 销售金额（分子）与吊牌价净销售金额（分母）：同 LY 区间交集 ──
VAR __SalesAmt =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilter_Sales,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMinLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMaxLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __ThisMinLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __ThisMaxLY
    )
VAR __MsrpAmt =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[msrp_net_sales_amt]),
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilter_Sales,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMinLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMaxLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __ThisMinLY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __ThisMaxLY
    )

// ── MD 结果：吊牌金额为空 / 0 时返回空 ──
VAR __Result =
    IF(
        ISBLANK(__MsrpAmt) || __MsrpAmt = 0,
        BLANK(),
        1 - DIVIDE(__SalesAmt, __MsrpAmt)
    )

RETURN
    COALESCE(__Result, 0)   // 页面绑定本数值度量：空值返回 0，列格式用三段格式 #,##0%;-#,##0%;0%
```

### 4.30 S&I Sales MD LY Display（平均折扣 LY 显示）

```dax
S&I Sales MD LY Display =
// ========================================
// 度量值: S&I Sales MD LY Display
// 中文名: 平均折扣（LY）显示
// Display Folder: Sales & Inventory Penetration Trend\Formatting
// 用途: percent_0dp 格式化显示（#,##0%，不含正号）；BLANK 显示 "-"
// 说明: percent 类 Display 特例（与 TY 版 §4.28 成对模式一致）；
//       引用 Value 层自动继承 LY 全局框定与空值保护
// 依赖: [S&I Sales MD LY Value]
// 数据格式: #,##0%（同 Value 层静态格式，Display 层用于统一 "-" 空值显示）
// ========================================
    VAR __Value = [S&I Sales MD LY Value]
    RETURN
        IF(
            ISBLANK(__Value),
            "-",
            FORMAT(__Value, "#,##0%")
        )
```

### 4.31 S&I Row IsVisible（表格行过滤度量，视觉对象筛选）

```dax
S&I Row IsVisible =
// ========================================
// 度量值: S&I Row IsVisible
// 中文名: 表格行可见性（TY / LY 有销售或有库存）
// Display Folder: Sales & Inventory Penetration Trend\Visual Filters
// 用途: Sales / Inventory 两张表格的视觉对象级别筛选——保留所选期间
//       TY / LY 任一有销售金额、或 TY / LY 期末有库存数量的商品行，
//       隐藏 TY / LY 均无销售且无库存的行
// 返回: 1（行显示）或 0（行隐藏）
// 判定: [SLS Amt TY] <> 0 OR [EOH Unit TY] > 0 OR [SLS Amt LY] <> 0 OR [EOH Unit LY] > 0
// 依赖: [S&I Sales SLS Amt TY Value]（§4.3）、[S&I Inventory EOH Unit TY Value]（§4.13）、
//       [S&I Sales SLS Amt LY Value]（§4.7）、[S&I Inventory EOH Unit LY Value]（§4.17）
// 使用方式: Sales / Inventory 表格视觉对象级别筛选 → [S&I Row IsVisible] = 1
// 设计说明:
//   1. 直接引用 4 个 Value 度量，全局 this period 区间框定、LY 上年同季
//      （product_type_prev）口径自动继承，无需重复实现
//   2. 比较前先用 ISNUMBER 判断，非数字（BLANK 或文本）一律按「无数据」处理：
//      BLANK 参与比较时按 0 处理（BLANK <> 0 与 BLANK > 0 均为 FALSE）；
//      视觉对象上若应用了「空值变 "-"」计算组（计算项改写计算表达式：
//      IF ( ISBLANK ( SELECTEDMEASURE() ), "-", SELECTEDMEASURE() )），
//      本度量引用的 4 个 Value 度量在空值时会返回文本 "-"，而文本与数字比较
//      恒为「不相等」且文本恒大于数字（"-" <> 0 与 "-" > 0 均为 TRUE），
//      空值行会被错误保留——加 ISNUMBER 后两种情况均正确隐藏
//   3. SLS Amt TY / LY 按 <> 0 判断（负值净销售的行也保留）；
//      EOH Unit TY / LY 按 > 0 判断（库存数量为 0 或负值的行不因该项保留）
//   4. 度量在行分组粒度上求值：按各表当前行维度（六选一）逐行判定
// ========================================

// ── 引用框定后的 Value 度量 ──
VAR __SlsAmtTY = [S&I Sales SLS Amt TY Value]
VAR __EohUnitTY = [S&I Inventory EOH Unit TY Value]
VAR __SlsAmtLY = [S&I Sales SLS Amt LY Value]
VAR __EohUnitLY = [S&I Inventory EOH Unit LY Value]

// ── 非数字（BLANK 或计算组改写后的文本 "-"）按无数据处理 ──
VAR __HasSlsAmtTY = IF(ISNUMBER(__SlsAmtTY), __SlsAmtTY <> 0, FALSE)
VAR __HasEohUnitTY = IF(ISNUMBER(__EohUnitTY), __EohUnitTY > 0, FALSE)
VAR __HasSlsAmtLY = IF(ISNUMBER(__SlsAmtLY), __SlsAmtLY <> 0, FALSE)
VAR __HasEohUnitLY = IF(ISNUMBER(__EohUnitLY), __EohUnitLY > 0, FALSE)

RETURN
    IF(
        __HasSlsAmtTY
            || __HasEohUnitTY
            || __HasSlsAmtLY
            || __HasEohUnitLY,
        1,   // 任一条件成立：保留该行
        0    // TY / LY 均无销售且无库存：隐藏该行
    )
```

### 4.32 S&I Sales Row IsVisible（Sales 表整行非空过滤，视觉对象筛选）

```dax
S&I Sales Row IsVisible =
// ========================================
// 度量值: S&I Sales Row IsVisible
// 中文名: Sales 表行可见性（整行非空）
// Display Folder: Sales & Inventory Penetration Trend\Visual Filters
// 用途: Sales 表视觉对象级别筛选——该行 12 列全部为空 / 0 时返回 0（整行隐藏），
//       任一列不等于 0 返回 1
// 返回: 1（行显示）或 0（行隐藏）
// 依赖: Sales 表 12 列对应的 Value 度量（金额 2 列取 Display 背后的 Value）
// 判定: 12 个 Value 任一 <> 0 → 1；全部为 0 或空 → 0
// 空值语义: 数值 Value 空值已返回 0；金额 Value 保持返回空，DAX 比较时空按 0 处理
//       （BLANK <> 0 为 FALSE），两种情况判定一致
// 计算组兼容: 视觉对象若挂「空值变横杠」计算组，被引用的度量空值会返回文本 "-"，
//       文本与数字比较恒为「不相等」，空值行会被错误保留；故比较前用 ISNUMBER 判断，
//       非数字按无数据处理
// 与 [S&I Row IsVisible]（§4.31）的关系: 两个视觉级筛选为「并且」关系（取交集）
// ========================================

// ── Sales 表 12 列的 Value 度量（金额 2 列取 Display 背后的 Value）──
VAR __SlsAmtPctTY = IF(ISNUMBER([S&I Sales SLS Amt% TY Value]), [S&I Sales SLS Amt% TY Value] <> 0, FALSE)
VAR __SlsUnitTY = IF(ISNUMBER([S&I Sales SLS Unit TY Value]), [S&I Sales SLS Unit TY Value] <> 0, FALSE)
VAR __SlsAmtTY = IF(ISNUMBER([S&I Sales SLS Amt TY Value]), [S&I Sales SLS Amt TY Value] <> 0, FALSE)
VAR __StPctTY = IF(ISNUMBER([S&I ST% TY Value]), [S&I ST% TY Value] <> 0, FALSE)
VAR __SlsAmtPctLY = IF(ISNUMBER([S&I Sales SLS Amt% LY Value]), [S&I Sales SLS Amt% LY Value] <> 0, FALSE)
VAR __SlsUnitLY = IF(ISNUMBER([S&I Sales SLS Unit LY Value]), [S&I Sales SLS Unit LY Value] <> 0, FALSE)
VAR __SlsAmtLY = IF(ISNUMBER([S&I Sales SLS Amt LY Value]), [S&I Sales SLS Amt LY Value] <> 0, FALSE)
VAR __StPctLY = IF(ISNUMBER([S&I ST% LY Value]), [S&I ST% LY Value] <> 0, FALSE)
VAR __MdTY = IF(ISNUMBER([S&I Sales MD TY Value]), [S&I Sales MD TY Value] <> 0, FALSE)
VAR __MdLY = IF(ISNUMBER([S&I Sales MD LY Value]), [S&I Sales MD LY Value] <> 0, FALSE)
VAR __SlsAmtYOY = IF(ISNUMBER([S&I Sales SLS Amt YOY Value]), [S&I Sales SLS Amt YOY Value] <> 0, FALSE)
VAR __SlsUnitYOY = IF(ISNUMBER([S&I Sales SLS Unit YOY Value]), [S&I Sales SLS Unit YOY Value] <> 0, FALSE)

RETURN
    IF(
        __SlsAmtPctTY
            || __SlsUnitTY
            || __SlsAmtTY
            || __StPctTY
            || __SlsAmtPctLY
            || __SlsUnitLY
            || __SlsAmtLY
            || __StPctLY
            || __MdTY
            || __MdLY
            || __SlsAmtYOY
            || __SlsUnitYOY,
        1,   // 任一列不等于 0：保留该行
        0    // 12 列全部为空 / 0：整行隐藏
    )
```

### 4.33 S&I Inventory Row IsVisible（Inventory 表整行非空过滤，视觉对象筛选）

```dax
S&I Inventory Row IsVisible =
// ========================================
// 度量值: S&I Inventory Row IsVisible
// 中文名: Inventory 表行可见性（整行非空）
// Display Folder: Sales & Inventory Penetration Trend\Visual Filters
// 用途: Inventory 表视觉对象级别筛选——该行 11 列全部为空 / 0 时返回 0（整行隐藏），
//       任一列不等于 0 返回 1
// 返回: 1（行显示）或 0（行隐藏）
// 依赖: Inventory 表 11 列对应的 Value 度量（金额 2 列取 Display 背后的 Value）
// 判定: 11 个 Value 任一 <> 0 → 1；全部为 0 或空 → 0
// 空值语义: 数值 Value 空值已返回 0；金额 Value 保持返回空，DAX 比较时空按 0 处理
//       （BLANK <> 0 为 FALSE），两种情况判定一致
// 计算组兼容: 视觉对象若挂「空值变横杠」计算组，被引用的度量空值会返回文本 "-"，
//       文本与数字比较恒为「不相等」，空值行会被错误保留；故比较前用 ISNUMBER 判断，
//       非数字按无数据处理
// 与 [S&I Row IsVisible]（§4.31）的关系: 两个视觉级筛选为「并且」关系（取交集）
// ========================================

// ── Inventory 表 11 列的 Value 度量（金额 2 列取 Display 背后的 Value）──
VAR __EohAmtPct = IF(ISNUMBER([S&I Inventory EOH Amt% Value]), [S&I Inventory EOH Amt% Value] <> 0, FALSE)
VAR __EohUnitTY = IF(ISNUMBER([S&I Inventory EOH Unit TY Value]), [S&I Inventory EOH Unit TY Value] <> 0, FALSE)
VAR __EohAmtTY = IF(ISNUMBER([S&I Inventory EOH Amt TY Value]), [S&I Inventory EOH Amt TY Value] <> 0, FALSE)
VAR __InTransitTY = IF(ISNUMBER([S&I Inventory In-transit Unit TY Value]), [S&I Inventory In-transit Unit TY Value] <> 0, FALSE)
VAR __StPctTY = IF(ISNUMBER([S&I ST% TY Value]), [S&I ST% TY Value] <> 0, FALSE)
VAR __EohUnitLY = IF(ISNUMBER([S&I Inventory EOH Unit LY Value]), [S&I Inventory EOH Unit LY Value] <> 0, FALSE)
VAR __EohAmtLY = IF(ISNUMBER([S&I Inventory EOH Amt LY Value]), [S&I Inventory EOH Amt LY Value] <> 0, FALSE)
VAR __InTransitLY = IF(ISNUMBER([S&I Inventory In-transit Unit LY Value]), [S&I Inventory In-transit Unit LY Value] <> 0, FALSE)
VAR __StPctLY = IF(ISNUMBER([S&I ST% LY Value]), [S&I ST% LY Value] <> 0, FALSE)
VAR __EohAmtYOY = IF(ISNUMBER([S&I Inventory EOH Amt YOY Value]), [S&I Inventory EOH Amt YOY Value] <> 0, FALSE)
VAR __EohUnitYOY = IF(ISNUMBER([S&I Inventory EOH Unit YOY Value]), [S&I Inventory EOH Unit YOY Value] <> 0, FALSE)

RETURN
    IF(
        __EohAmtPct
            || __EohUnitTY
            || __EohAmtTY
            || __InTransitTY
            || __StPctTY
            || __EohUnitLY
            || __EohAmtLY
            || __InTransitLY
            || __StPctLY
            || __EohAmtYOY
            || __EohUnitYOY,
        1,   // 任一列不等于 0：保留该行
        0    // 11 列全部为空 / 0：整行隐藏
    )
```

---

## 5. 度量值清单

| # | 度量值 | 中文名 | 指标类型 | 度量值静态格式 | 用于视觉对象 |
| - | --- | --- | --- | --- | --- |
| 1 | S&I Sales SLS Amt% TY Value | 销售金额占比（TY） | percent_0dp | `#,##0%` | Sales 表 |
| 2 | S&I Sales SLS Unit TY Value | DCom净销售数量（TY） | integer | `#,##0` | Sales 表 |
| 3 | S&I Sales SLS Amt TY Value | DCom净销售额（TY） | currency | `#,##0` | Sales 表（经 Display） |
| 4 | S&I Sales SLS Amt TY Display | DCom净销售额（TY）显示 | currency 文本 | 文本 | Sales 表 |
| 5 | S&I ST% TY Value | 售罄率%（金额，TY） | percent_0dp | `#,##0%` | Sales 表 + Inventory 表（共享） |
| 6 | S&I Sales SLS Amt% LY Value | 销售金额占比（LY） | percent_0dp | `#,##0%` | Sales 表 |
| 7 | S&I Sales SLS Unit LY Value | DCom净销售数量（LY） | integer | `#,##0` | Sales 表 |
| 8 | S&I Sales SLS Amt LY Value | DCom净销售额（LY） | currency | `#,##0` | Sales 表（经 Display） |
| 9 | S&I Sales SLS Amt LY Display | DCom净销售额（LY）显示 | currency 文本 | 文本 | Sales 表 |
| 10 | S&I ST% LY Value | 售罄率%（金额，LY） | percent_0dp | `#,##0%` | Sales 表 + Inventory 表（共享） |
| 11 | S&I Sales MD TY Value | 平均折扣（TY） | percent_0dp | `#,##0%` | Sales 表（经 Display） |
| 12 | S&I Sales MD TY Display | 平均折扣（TY）显示 | percent 文本 | 文本 | Sales 表 |
| 13 | S&I Sales MD LY Value | 平均折扣（LY） | percent_0dp | `#,##0%` | Sales 表（经 Display） |
| 14 | S&I Sales MD LY Display | 平均折扣（LY）显示 | percent 文本 | 文本 | Sales 表 |
| 15 | S&I Sales SLS Amt YOY Value | DCom净销售额 YOY | percent_0dp | `#,##0%` | Sales 表 |
| 16 | S&I Sales SLS Unit YOY Value | DCom净销售数量 YOY | percent_0dp | `#,##0%` | Sales 表 |
| 17 | S&I Inventory EOH Amt% Value | 期末库存金额占比 | percent_0dp | `#,##0%` | Inventory 表 |
| 18 | S&I Inventory EOH Unit TY Value | 期末库存数量（TY） | integer | `#,##0` | Inventory 表 |
| 19 | S&I Inventory EOH Amt TY Value | 期末库存金额（TY） | currency | `#,##0` | Inventory 表（经 Display） |
| 20 | S&I Inventory EOH Amt TY Display | 期末库存金额（TY）显示 | currency 文本 | 文本 | Inventory 表 |
| 21 | S&I Inventory In-transit Unit TY Value | 在途库存数量（TY） | integer | `#,##0` | Inventory 表 |
| 22 | S&I Inventory EOH Unit LY Value | 期末库存数量（LY） | integer | `#,##0` | Inventory 表 |
| 23 | S&I Inventory EOH Amt LY Value | 期末库存金额（LY） | currency | `#,##0` | Inventory 表（经 Display） |
| 24 | S&I Inventory EOH Amt LY Display | 期末库存金额（LY）显示 | currency 文本 | 文本 | Inventory 表 |
| 25 | S&I Inventory In-transit Unit LY Value | 在途库存数量（LY） | integer | `#,##0` | Inventory 表 |
| 26 | S&I Inventory EOH Amt YOY Value | 期末库存金额 YOY | percent_0dp | `#,##0%` | Inventory 表 |
| 27 | S&I Inventory EOH Unit YOY Value | 期末库存数量 YOY | percent_0dp | `#,##0%` | Inventory 表 |
| 28 | S&I TimeFrame Value TY | 当前所选时间值（TY） | text（辅助） | 文本 | 卡片 / 标题 / 表头（当前期间；**不加框定**） |
| 29 | S&I TimeFrame Value LY | 当前所选时间值（LY） | text（辅助） | 文本 | 卡片 / 标题 / 表头（LY 期间；**不加框定**） |
| 30 | S&I TimeFrame Slicer IsVisible | 切片器时间值可见性 | integer（0/1） | 不展示 | 切片器 A 视觉对象级别筛选（= 1） |
| 31 | S&I Row IsVisible | 表格行可见性（TY / LY 有销售或有库存） | integer（0/1） | 不展示 | Sales 表 + Inventory 表视觉对象级别筛选（= 1） |
| 32 | S&I Sales Row IsVisible | Sales 表行可见性（12 列整行非空） | integer（0/1） | 不展示 | 备用扩展，页面未使用（页面只用序号 31） |
| 33 | S&I Inventory Row IsVisible | Inventory 表行可见性（11 列整行非空） | integer（0/1） | 不展示 | 备用扩展，页面未使用（页面只用序号 31） |

- 全部度量值存放于 `_Measures` 隐藏表；Display Folder：`Sales & Inventory Penetration Trend\Base Metrics`（Value 层 21 个 + 辅助文本度量 2 个）、`Sales & Inventory Penetration Trend\Formatting`（Display 层 6 个：currency 4 个 + MD percent 特例 2 个（TY / LY））、`Sales & Inventory Penetration Trend\Visual Filters`（切片器框定度量 1 个 + 表格行过滤度量 1 个），合计 31 个
- 21 个指标 Value 度量均已完成全局 this period 区间框定（YOY / Display 为引用层自动继承）；§4.23 / §4.24 辅助文本度量不聚合数据、不加框定（按需求排除）

---

## 6. 血缘关系图

```
┌─────────────────────────────────────────────────────────────────────┐
│                        数据源层                                      │
│  a02_e2e_product_performance_sales_summary_d（销售类，日粒度）       │
│  字段: data_date, platform, shop_name,                              │
│        brand, super_season, product_type, ax_class,                 │
│        md_type, division, framework, ...                            │
│        net_sales_amt, net_sales_qty, msrp_net_sales_amt             │
│  a02_e2e_product_performance_inv_summary_d（库存类，日快照）        │
│  字段: data_date + 同名商品维度（无 platform / shop_name）,         │
│        msrp_inv_amt, inv_qty,                                       │
│        msrp_in_trans_inv_amt, in_trans_inv_qty                      │
└──────────────────────────────┬──────────────────────────────────────┘
                               │
        ┌──────────────────────┼───────────────────────────┐
        │ 渠道/商品切片器 1:N 自动传递（无需 DAX）          │ 时间筛选（双机制）
        │ Slicer_Platform_Selection / Store_Name           │ ┌────────────────────┐
        │ （仅 sales 侧）                                   │ │ 切片器 A / B        │
        │ 六个商品维度表 1:N 双事实表                       │ │ Slicer_Time_Frame_ │
        │ Slicer_Label / Super_Season /                    │ │ Sales_Trend        │
        │ Product_Type / AX_Class /                        │ │ A: 单选 TimeFrame_ │
        │ Md_Type / Division                               │ │    Value（+视觉筛  │
        ▼                                                  │ │    选 §4.25 重叠   │
┌─────────────────────────────────────────────────────────────────────┐ │ B: 按钮控制粒度） │
│  Value 度量层（21 个：Sales 专属 10 + Inventory 专属 9 + ST% 共享 2） │ │ → 行区间 / LY 区 │
│  - 全局 this period 区间框定：与所选行区间取交集                      │ │   间 / 期末日期    │
│    TY ∩ [Min_This[TimeFrame_Min], Max_This[TimeFrame_Max]]          │ │   （当前值来源）   │
│    LY ∩ [Min_This[TimeFrame_Min_LY], Max_This[TimeFrame_Max_LY]]    │ └────────────────────┘
│  - 期末类 = 交集最后一天 MIN(行 TimeFrame_Max[_LY], Max_This[...])   │ ┌────────────────────┐
│  - SLS Amt%（TY / LY）/ EOH Amt% 分母 ALLSELECTED 六个商品维度表（整表移除） │ 全局日期体系        │
│    （移除视觉内部行维度筛选，保留外部切片器）                        │ │ Slicer_Time_Frame  │
│  - currency 4 个含汇率换算 ÷ Currency_ExchangeRate                  │
│  - LY 商品维度 = 上年同季：REMOVEFILTERS(Slicer_Product_Type)        │
│    + 事实表 product_type_prev ∈ 切片器选中值（占比 LY 分母取外部选中值）│ │ + Min_This /       │
│  - YOY 4 个 = 框定后 TY / LY - 1（引用 Value 自动继承）             │ │ Max_This（this     │
└──────────────────────────────┬──────────────────────────────────────┘ │ period：全部指标  │
                               ▼                                        │ 区间框定 + 切片器  │
┌─────────────────────────────────────────────────────────────────────┐ │ A 框定，含 LY 同  │
│  Display 度量层（4 个 currency + 2 个 percent MD 特例）+ 辅助文本度量 2 个（不加框定）│ │ 期字段）          │
└──────────────────────────────┬──────────────────────────────────────┘ └────────────────────┘
                               ▼
┌─────────────────────────────────────────────────────────────────────┐
│                     可视化层                                         │
│  切片器 A: TimeFrame_Value 单选 + 视觉筛选 [S&I TimeFrame Slicer     │
│            IsVisible] = 1（保留与全局区间重叠的时间值，含部分覆盖）  │
│  Sales 表:    行 = 商品维度六选一；12 列（currency 列 + MD 列用 Display）│
│  Inventory 表: 行 = 同一行字段；11 列（currency 列用 Display）      │
│  两表视觉筛选 [S&I Row IsVisible] = 1（SLS Amt TY / LY <> 0 或       │
│               EOH Unit TY / LY > 0 的行保留，其余隐藏，§4.31）        │
└─────────────────────────────────────────────────────────────────────┘
```

---

## 7. 视觉对象配置

### 7.1 Sales 表格（子模块一）

| 配置项 | 内容 |
| --- | --- |
| 视觉对象类型 | 表格 |
| 行 | Slicer_ 六维度字段六选一（切换时替换行区域字段，度量值层无感知） |
| 值列（按口径顺序） | S&I Sales SLS Amt% TY Value → S&I Sales SLS Unit TY Value → S&I Sales SLS Amt TY **Display** → S&I ST% TY Value → S&I Sales SLS Amt% LY Value → S&I Sales SLS Unit LY Value → S&I Sales SLS Amt LY **Display** → S&I ST% LY Value → S&I Sales MD TY **Display** → S&I Sales MD LY **Display** → S&I Sales SLS Amt YOY Value → S&I Sales SLS Unit YOY Value |
| 列标题 | 按口径指标名（SLS Amt%（TY）/ SLS Unit（TY）/ SLS Amt（TY）/ ST%（TY）/ SLS Amt%（LY）/ SLS Unit（LY）/ SLS Amt（LY）/ ST%（LY）/ MD（TY）/ MD（LY）/ SLS Amt YOY / SLS Unit YOY） |
| 视觉对象级别筛选 | `[S&I Row IsVisible] = 1`（仅保留 SLS Amt TY / LY 任一 <> 0，或 EOH Unit TY / LY 任一 > 0 的行，见 §4.31；两表共用同一度量，保留 / 隐藏的行完全一致） |
| 总计 | 若开启：占比列 = 100%（分子分母同范围）、数量类 = 全量合计、ST% / MD / YOY = 全量分子分母重算，均为汇总语义下的正确行为 |

### 7.2 Inventory 表格（子模块二）

| 配置项 | 内容 |
| --- | --- |
| 视觉对象类型 | 表格 |
| 行 | 与 Sales 表共用同一行字段（两表切换同一维度联动） |
| 值列（按口径顺序） | S&I Inventory EOH Amt% Value → S&I Inventory EOH Unit TY Value → S&I Inventory EOH Amt TY **Display** → S&I Inventory In-transit Unit TY Value → S&I ST% TY Value（共享）→ S&I Inventory EOH Unit LY Value → S&I Inventory EOH Amt LY **Display** → S&I Inventory In-transit Unit LY Value → S&I ST% LY Value（共享）→ S&I Inventory EOH Amt YOY Value → S&I Inventory EOH Unit YOY Value |
| 视觉对象级别筛选 | `[S&I Row IsVisible] = 1`（与 Sales 表共用同一度量，两表保留 / 隐藏的行完全一致，见 §4.31） |
| 总计 | 若开启：行为同 Sales 表（汇总语义正确） |

### 7.3 切片器

| 切片器 | 类型 | 作用 |
| --- | --- | --- |
| Slicer_Time_Frame（全局日期主筛选器） | 默认交互（开启） | 经 Min_This / Max_This 驱动：全部指标的全局区间框定（TY 当前区间 / LY 同期区间）+ 切片器 A 框定（重叠判定） |
| 切片器 A（Slicer_Time_Frame_Sales_Trend[TimeFrame_Value]） | 单选时间筛选器；**视觉对象级别筛选 `[S&I TimeFrame Slicer IsVisible] = 1`** | 驱动度量的 TY / LY 行区间与期末日期（读表内 TimeFrame_Min / Max / Min_LY / Max_LY 预计算字段）；视觉筛选仅保留与全局 This Period **重叠**的时间值（含部分覆盖月份，如全局 Day 2027-03-28~04-04 时 Month 粒度显示 2027-03、2027-04） |
| 按钮切片器 B（Slicer_Time_Frame_Sales_Trend[TimeFrame_ID]） | 按钮切片器（Week / Month / Year） | 同表筛选限制切片器 A 的粒度 |
| Slicer_Platform_Selection / Slicer_Store_Name | 一对多关联（仅 sales 表） | 渠道筛选自动传递销售侧指标；**ST%（TY / LY）分子除外**（度量内 `REMOVEFILTERS` 两张渠道维度表，全渠道） |
| 商品维度切片器（Slicer_Label / Slicer_Division 等） | 一对多关联（双表） | 外部筛选自动传递；占比分母经 ALLSELECTED 保留该外部筛选 |
| Slicer_Product_Type | 一对多关联（双表） | TY 指标：直接筛选事实表 product_type；LY 指标：度量内移除该筛选，改按事实表 product_type_prev 过滤（上年同季，§3.4）。未选 = 全选，与手动全选数值一致 |
| Slicer_Currency_Selection | 断开维度 | currency 4 个指标 Value 层汇率换算 + Display 层币种符号 |

---

## 8. 验证方法

验证 SQL 为 ClickHouse 语法；时间范围与外部筛选条件按页面实际选择替换附加，与 Power BI 模型值逐项对齐。示例按单选 Month 粒度 `TimeFrame_Value = '2027-04'` + 全局 This Period = 2027-04-01 ~ 2027-04-30（示例按自然月示意，实际以财月区间为准；此时所选行完全落在全局区间内，交集 = 所选行区间）。

### 8.1 SLS Amt%（TY，行维度 = label 示例）

```sql
SELECT
    label,
    __numerator / SUM(__numerator) OVER () AS sls_amt_pct
FROM (
    SELECT
        brand AS label,
        SUM(net_sales_amt) AS __numerator
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE data_date >= '2027-04-01' AND data_date <= '2027-04-30'
        -- 所选行 TimeFrame_Min / TimeFrame_Max
        AND data_date >= '2027-04-01' AND data_date <= '2027-04-30'
        -- 全局 Min_This[TimeFrame_Min] / Max_This[TimeFrame_Max]（交集框定；
        -- 所选行完全落在全局区间内时与上行重合）
        -- 外部切片器筛选条件（platform / 商品维度等）同步附加
    GROUP BY brand
)
```

- 部分覆盖示例：全局 Day 2027-03-28 ~ 2027-04-04 且所选 2027-04 → 两行条件分别取所选行区间 [2027-04-01, 2027-04-30] 与全局区间 [2027-03-28, 2027-04-04]，交集 = [2027-04-01, 2027-04-04]（SQL 即取两组条件的 AND）
- 分母窗口 `SUM(...) OVER ()` 对应 ALLSELECTED 六维度的全量合计（外部筛选下）；换行维度验证时将 brand 替换为对应维度字段
- SLS Amt%（LY）验证见 §8.4（分子与窗口分母的区间整体换 LY 交集，同法重算）
- MD（TY）：同 8.1 去掉窗口列，改为 `1 - SUM(net_sales_amt) / SUM(msrp_net_sales_amt)`——分子分母同一交集区间、同一外部筛选；分母空或 0 的行 SQL 输出 NULL（对齐 DAX 拦截显示空）；Power BI 页面对比 [S&I Sales MD TY Display] 的 `#,##0%` 格式化值
- MD（LY）：公式与 MD（TY）相同，仅两组日期条件整体换 LY 交集区间（所选行 TimeFrame_Min_LY / TimeFrame_Max_LY 与全局 Min_This[TimeFrame_Min_LY] / Max_This[TimeFrame_Max_LY]）；对比 [S&I Sales MD LY Display]

### 8.2 EOH Amt%（交集最后一天时点）

```sql
SELECT
    label,
    __numerator / SUM(__numerator) OVER () AS eoh_amt_pct
FROM (
    SELECT
        inv.brand AS label,
        SUM(inv.msrp_inv_amt) AS __numerator
    FROM indep_rl_ads.a02_e2e_product_performance_inv_summary_d inv
    INNER JOIN indep_rl_dim.dim_t00_bi_fiscal_calendar c
        ON inv.data_date = least(c.timeframe_max, toDate('2027-04-30'))
        -- 期末 = 所选行 TimeFrame_Max 与全局 Max_This[TimeFrame_Max] 的较小值（交集最后一天）
    WHERE c.timeframe_id = 'Month' AND c.timeframe_value = '2027-04'
        AND inv.data_date >= '2027-04-01'
        -- 全局 Min_This[TimeFrame_Min]（防御：期末必须不早于全局起点）
        -- 外部商品维度筛选条件同步附加；inv 表无渠道字段，不附加渠道条件（与 Power BI 行为一致）
    GROUP BY inv.brand
)
```

- EOH Unit / EOH Amt / In-transit Unit 同法：换聚合字段（inv_qty / msrp_inv_amt / in_trans_inv_qty），金额类结果为原始 CNY
- 部分覆盖示例：全局 Day 至 2027-04-04、所选月 2027-04 → `least(月末日, 2027-04-04)` = 2027-04-04 当天快照
- 边界：交集最后一天无快照数据（如进行中的时间单位）→ SQL 无行返回，Power BI 显示空 / "-"

### 8.3 ST%（TY，跨双表）

```sql
WITH __sales AS (
    SELECT brand AS label, SUM(net_sales_amt) AS sls_amt
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE data_date >= '2027-04-01' AND data_date <= '2027-04-30'
        -- 所选行区间
        AND data_date >= '2027-04-01' AND data_date <= '2027-04-30'
        -- 全局区间（交集）
        -- sales 侧【不】附加渠道条件：ST% 全渠道（度量内 REMOVEFILTERS 渠道维度表）
        -- 外部商品维度条件同步附加
    GROUP BY brand
),
__inv AS (
    SELECT inv.brand AS label, SUM(inv.msrp_inv_amt) AS inv_amt
    FROM indep_rl_ads.a02_e2e_product_performance_inv_summary_d inv
    INNER JOIN indep_rl_dim.dim_t00_bi_fiscal_calendar c
        ON inv.data_date = least(c.timeframe_max, toDate('2027-04-30'))
        -- 期末 = 交集最后一天
    WHERE c.timeframe_id = 'Month' AND c.timeframe_value = '2027-04'
        AND inv.data_date >= '2027-04-01'
    GROUP BY inv.brand
)
SELECT
    s.label,
    s.sls_amt / (s.sls_amt + i.inv_amt) AS st_pct
FROM __sales s
FULL OUTER JOIN __inv i ON s.label = i.label
```

- sales 侧**不附加渠道条件**（全渠道口径：ST% 分子已 `REMOVEFILTERS` 渠道两张维度表，即使 Platform / Store 切片器有选择也按全渠道取数）、inv 侧不附加（无渠道字段）；外部商品维度条件双表同步附加
- 切换 Platform / Store 切片器时 SQL 的 ST% 结果不变；若 Power BI 的 ST% 随渠道切片器变化，说明渠道筛选未落在这两张维度表上（见 §3.4 生效前提）
- 期末库存缺失的行（inv 侧无数据）：Power BI ST% 显示空（空值保护返回 BLANK）

### 8.4 LY 指标与 YOY

- **LY 区间 = 所选行 [TimeFrame_Min_LY, TimeFrame_Max_LY] ∩ 全局 LY [Min_This[TimeFrame_Min_LY], Max_This[TimeFrame_Max_LY]]**（注意与 Merchandising Core KPI / Label & PT 模块不同，本模块 LY 读 `Slicer_Time_Frame_Sales_Trend` 表内预计算字段 + 全局 LY 框定，**不读 Min_Last / Max_Last 筛选器**）——SQL 即 8.1 / 8.3 的销售区间两组条件均换 LY 日期（示例 '2026-04-01' ~ '2026-04-30'）
- **LY 商品维度 = product_type 上年同季**（SQL 对应写法，各 LY 段通用）：本段全部 LY 取数（销售类区间、库存类 LY 期末）把商品条件由 `product_type IN (...)` 换成 `product_type_prev IN (...)`，IN 列表 = product_type 切片器选中值（与 TY 段同一组值，如 `('FA26', 'FA25', 'BSR', 'PF26')`）；两组条件不可同时保留（同时保留 = product_type 与 product_type_prev 都在选中值内，几乎无数据）。行 / 图例维度条件（brand 等）不变；ST%（LY）的库存侧仍按 `product_type IN (...)`（当期期末库存，不映射）
- SLS Amt%（LY）：同 8.1 结构整体换 LY 交集区间——分子分组聚合与 `SUM(...) OVER ()` 窗口分母均按 LY 交集重算（窗口对应 ALLSELECTED 六维度分母的 LY 全量合计）
- LY 库存类（EOH Unit / EOH Amt / In-transit Unit LY）：期末 = `least(c.ly_timeframe_max, 全局 TimeFrame_Max_LY)`（LY 交集最后一天，8.2 JOIN 换 `least(c.ly_timeframe_max, toDate('<全局LY末日>'))`）
- ST%（LY）：sales 侧时间换 LY 交集区间、inv 侧仍用**当前**交集最后一天（8.3 仅改 `__sales` 的时间范围）——口径不对称为原始口径定义，需业务确认；全渠道口径同 TY 版（sales 侧不附加渠道条件）
- YOY：框定后 TY / LY - 1，两侧按上述口径分别取数后计算；LY 空或 0 时 Power BI 显示空（Value 层 BLANK）

### 8.5 金额类（SLS Amt / EOH Amt，currency 4 个）

- 同 8.1（SLS，区间交集）与 8.2（EOH，交集最后一天）去掉窗口列换聚合字段；SLS LY 版区间换 LY 交集、EOH LY 版期末换 LY 交集最后一天
- 币种对齐：SQL 结果为原始 CNY，Power BI 模型值 = 原始值 ÷ 当前 `Currency_ExchangeRate`（RMB 汇率 = 1 时直接对比）

### 8.6 切片器 A 框定（§4.25）

```sql
SELECT
    timeframe_value
FROM indep_rl_dim.dim_t00_bi_fiscal_calendar
WHERE timeframe_id = 'Month'                            -- 切片器 B 所选粒度（Week / Month / Year）
    AND timeframe_min <= toDate('2027-04-04')           -- 全局 Max_This[TimeFrame_Max]（重叠：起点 ≤ 全局末日）
    AND timeframe_max >= toDate('2027-03-28')           -- 全局 Min_This[TimeFrame_Min]（重叠：终点 ≥ 全局起点）
ORDER BY id_sort
-- 结果即切片器 A 显示的 TimeFrame_Value 集合（与全局区间重叠即保留，含部分覆盖：
-- 全局 Day 2027-03-28~2027-04-04 → Month 粒度保留 2027-03、2027-04；
-- Week / Year 粒度同理取重叠的时间单位）
```

### 8.7 边界对齐

- 所选行完全落在全局区间内：交集 = 所选行区间，与原口径结果完全一致
- 部分覆盖（切片器 A 选 2027-04、全局 Day 至 2027-04-04）：销售类 = 交集内部分值、期末类 = 全局末日快照——切片器 A 框定保证此类值可选
- 全局未选择：切片器框定全显、指标不框定（谓词放行），与模版兜底一致
- 全局区间变化后切片器 A 已选值不再重叠：该值被隐藏、选择失效，表格返回空，需重新选择
- 交集最后一天无快照数据（进行中的时间单位 / ETL 缺数）：期末类指标空、ST% 空值保护返回 BLANK

### 8.8 表格行过滤（§4.31）

- 行保留条件（示例行维度 = label，TY / LY 时间范围同 8.1 / 8.4）：

```sql
-- 说明: 各段 CTE 与 8.1（SLS Amt TY / LY，LY 段用 product_type_prev）和
--       8.2（EOH Unit，期末 = 交集最后一天）结构一致，此处仅列过滤条件
WHERE COALESCE(s.sls_amt_ty, 0) <> 0              -- SLS Amt TY <> 0
   OR COALESCE(i.eoh_unit_ty, 0) > 0             -- EOH Unit TY > 0
   OR COALESCE(s.sls_amt_ly, 0) <> 0             -- SLS Amt LY <> 0
   OR COALESCE(i.eoh_unit_ly, 0) > 0             -- EOH Unit LY > 0
```

- SQL 中 NULL 与 0 比较结果为未知，需用 `COALESCE(..., 0)` 对齐 Power BI 的「BLANK 按 0 处理」语义；去掉该条件时 SQL 返回全部行，加上后返回的行应与 Power BI 中该度量 = 1 的行一一对应
- 两张表使用同一度量，任一表可见的行在另一表同样可见

---

## 9. 注意事项

1. **日期表差异（本模块核心差异）**：本模块使用 `Slicer_Time_Frame_Sales_Trend` **单选** TimeFrame_Value，TY / LY 区间与期末日期均读**同一所选行的表内字段**（TimeFrame_Min / TimeFrame_Max / TimeFrame_Min_LY / TimeFrame_Max_LY 预计算）——区别于 Merchandising Core KPI / Label & PT 的 Min_This / Max_This / Min_Last / Max_Last 四表模式（多选区间 + 独立 last period 筛选器）。本模块无 last period 筛选器，"去年" 固定为去年同期；单选保证 Min / Max / LY 字段同现同缺，未选择时度量返回 BLANK；多选时 SELECTEDVALUE 返回 BLANK（效果同未选择）。
2. **LY / YOY 时间基准**：LY = 日期表预计算去年同期区间 ∩ 全局 LY 区间；YOY = 今年 / 去年 - 1（引用框定后 Value 度量自动继承）。
3. **期末时点口径（交集最后一天）**：end period 最后一天 = **所选时间范围 ∩ 全局区间的最后一天** = `MIN(所选行 TimeFrame_Max, Max_This[TimeFrame_Max])`（LY 库存类 = `MIN(TimeFrame_Max_LY, Max_This[TimeFrame_Max_LY])`）——所选行完全落在全局区间内时即所选行 TimeFrame_Max（与口径「end period 最后一天」一致）；部分覆盖超出全局末日时取全局末日（如全局 Day 至 2027-04-04、所选月 2027-04 → 期末 = 2027-04-04）；全局未选择时不框定。无「范围内最后一个有数据的快照日」回退模式；inv 聚合并附 `>= __ThisMin` 防御谓词（所选时间单位整体在全局区间之前时返回空）。边界：交集最后一天无快照数据（进行中的时间单位 / ETL 缺数）时期末类指标返回 BLANK（口径忠实：期末未到无期末值）。
4. **ST%（LY）分子分母时间基准不对称**：分子（LY 销售）取 LY 交集区间，分母（期末库存金额）取**当前**交集最后一天（非 LY 期末）——原始口径明文如此定义（口径文档 §7 / §18 标注"需业务确认"），DAX 按口径原文实现；若业务确认应为 LY 期末，仅需将 `__InvAmt` 的 `__EndPeriodDate` 换为 LY 交集最后一天。
5. **ST% 空值保护**：期末库存缺失（交集最后一天无快照数据）时 ST%（TY / LY）返回 BLANK，避免 `DIVIDE(SLS, SLS + BLANK) = 100%`（即 100% 售罄）失真；期末有库存而期间无销售时仍为 0%（数学正确）。
6. **EOH Amt YOY / EOH Unit YOY 名称交叉错位**：原始口径两行的 Name_EN / Name_CN 交叉（EOH Amt YOY ↔ 期末库存数量YOY、EOH Unit YOY ↔ 期末库存金额YOY）；本方案按 EN 名称实现——EOH Amt YOY = EOH Amt（TY）/ EOH Amt（LY）- 1（金额口径），EOH Unit YOY = EOH Unit（TY）/ EOH Unit（LY）- 1（数量口径），需业务确认。
7. **inv 表无渠道字段**：a02_e2e_product_performance_inv_summary_d 无 platform / shop_name，渠道筛选（Slicer_Platform_Selection / Slicer_Store_Name）不影响 Inventory 侧全部指标（EOH / In-transit / EOH Amt% / ST% 分母）；ST% 分子（sales 侧）在度量内移除渠道筛选——**ST% 为全渠道口径，分子分母渠道口径一致**（原分子受渠道筛选、分母不受的口径不对称已消除，见注意事项 23）；SLS Amt% 分子分母同为 sales 侧、同受渠道筛选，比率语义不受影响。
8. **占比分母的 ALLSELECTED（整表写法）**：SLS Amt%（TY / LY）/ EOH Amt% 分母同时对六个商品维度表**整表**应用 `ALLSELECTED('Slicer_Label')` … `ALLSELECTED('Slicer_Division')`——一次只有一个维度表在表格行上，其余五个表为无操作；移除视觉对象内部的行维度筛选、保留外部切片器。**ALLSELECTED 与 REMOVEFILTERS 的语义差异是分母正确性的关键**：REMOVEFILTERS 连外部切片器一并移除，分母会脱离业务筛选条件；ALLSELECTED 仅移除视觉对象内部行筛选。**整表而非值列的原因（按列排序的隐藏筛选传播）**：值列配置「按列排序」后，视觉对象查询经 auto-existence（同表共存）把排序列隐式并入 GroupBy 并合并为表粒度组合筛选（绑定发生在查询生成阶段）；只移除值列筛选时排序列筛选独自存活，排序键与业务值 1:1（Sort 在表内唯一），1:1 反推等价于原值筛选，维度表仍被钉在当前行，分母与分子聚合范围重合 → 占比恒 100%（1:1 的指纹）；Sort 不唯一则占比异常但非恒 100%。**无论行字段切换到哪个维度，一个度量即可覆盖六个维度**。
9. **行字段必须从 Slicer_ 维度表拉取**：行筛选直接落在维度表上，`ALLSELECTED(维度表整表)` 才能连同按列排序隐式带入的排序列筛选一并正确移除；若误用事实表字段（如 sales[brand]）作行字段，维度表上无视觉对象内部筛选，ALLSELECTED 为无效操作，事实表字段的行筛选不被移除，占比恒 100%。
10. **label / brand 字段说明**：口径中的 "label" 维度对应事实表字段 `brand`（Slicer_Label 表 [label] 字段由 `select distinct brand as label` 生成，数据字典已由 label 统一更新为 brand）；本方案行字段与 ALLSELECTED 均作用于 Slicer_Label 维度表，字段映射由模型关系完成。
11. **币种换算分层**：currency 类 4 个指标在 Value 度量内完成换算（原始 CNY ÷ Currency_ExchangeRate，RMB 汇率 = 1 时值不变）；Display 度量仅拼接 Currency_Symbol；YOY 为 TY / LY 同汇率相除，比率不受币种选择影响；占比 / 比率 / 数量类不涉及换算（分子分母同表同币种）。
12. **Display 度量覆盖 currency 类 + MD 特例**：currency 类 4 个 Display（币种符号 + 千分位）；其余 percent_0dp / integer 类直接使用 Value 度量 + 度量值静态格式（`#,##0%` / `#,##0`，均不含正号，负值自动带负号）；**MD（TY、LY）为 percent 类 Display 特例**——业务明确要求 Value + Display 成对输出（§4.28 / §4.30，格式化 `#,##0%` 与 BLANK 显示 "-"）；BLANK 在 Value 列显示为空、在 Display 列显示 "-"。
13. **YOY 空值规则**：LY 空或 0 时 YOY 返回 BLANK（避免 `DIVIDE` 返回 BLANK 后 `- 1` 变成 -100% 的失真）。
14. **维度表 1:N 自动传递（无 TREATAS）**：六个商品维度表与 sales / inv 两张事实表均建立一对多关系，行维度与外部切片器筛选全部经模型关系自动传递——区别于 Sales Performance Details 方案（行字段取自 sales 表 + inv 侧 TREATAS 显式传递），本模块无需任何 TREATAS。
15. **ST% 两表共享度量**：ST%（TY）/ ST%（LY）在 Sales 与 Inventory 两表口径完全一致，按 Label & Product Type 模块共享模式输出一套度量（`S&I ST% TY Value` / `S&I ST% LY Value`，不带子模块前缀），两表各引用一次。
16. **度量值命名与组织**：模块前缀 `S&I` + 子模块前缀 `Sales` / `Inventory`（共享度量不带子模块前缀）+ 指标名 + 层次后缀 Value / Display；全部度量值存放于 `_Measures` 隐藏表；Display Folder 分 `Base Metrics` / `Formatting` / `Visual Filters` 三层。
17. **全局 this period 区间框定**：全局切片器（粒度可为 Day / Week / Month / Year / Quarter）确定 data_date ∈ [Slicer_Time_Frame_Min_This[TimeFrame_Min], Slicer_Time_Frame_Max_This[TimeFrame_Max]]，全部 21 个指标 Value 度量叠加该范围（与所选行区间取交集）——TY 用当前区间、LY 用其去年同期 [Min_This[TimeFrame_Min_LY], Max_This[TimeFrame_Max_LY]]（**LY 数据位于去年，直接套当前区间会把 LY 值全部清空**）；期末类取交集最后一天（见注意事项 3）；YOY / Display 为引用层自动继承；§4.23 / §4.24 辅助文本度量不加框定（按需求明确排除）；全局未选择时不框定（__ThisMin / __ThisMax 为 BLANK，谓词放行，与模版兜底一致）。所选行完全落在全局区间内时全部结果与原口径一致（交集 = 所选行区间）。
18. **切片器 A 框定度量（§4.25）与柱形图 IsVisible 的语义差异**：切片器 A 用**重叠**判定（行 TimeFrame_Min <= 全局 ThisMax && 行 TimeFrame_Max >= 全局 ThisMin，含部分覆盖月份——如全局 Day 2027-03-28~04-04、Month 粒度保留 2027-03、2027-04），服务表格的交集统计；柱形图 `S&I Trend TimeFrame IsVisible` 用**完全包含 + 粒度一致**判定（部分覆盖时间单位不显示柱子）——两套机制服务不同视觉对象，语义差异需知悉（如全局粒度为 Day 时柱形图无整月柱、但切片器 A 可选部分覆盖月份供表格用）。切片器粒度由按钮切片器 B 同表筛选天然限制，框定度量不做粒度判断；全局区间变化导致已选值不再重叠时选择自然失效，需重新选择。
19. **字段名已核对数据字典**：net_sales_amt / net_sales_qty / msrp_net_sales_amt（sales 表）；msrp_inv_amt / inv_qty / msrp_in_trans_inv_amt / in_trans_inv_qty（inv 表）；日期字段统一为 data_date（Date 类型）；TimeFrame_Min / TimeFrame_Max / TimeFrame_Min_LY / TimeFrame_Max_LY 为日期表预计算日期字段（Min_This / Max_This 表同样含 TimeFrame_Min_LY / TimeFrame_Max_LY 字段）。
20. **口径与语法**：口径文档中定义的所有指标必须遵守其数据类型与数据格式，与解决方案存在争议时一切以口径文档为准；DAX 文本常量使用双引号，单引号仅用于表名，列名使用方括号，例如：`[md_type] = "FP"`。
21. **MD（TY）新增与 SLS Amt% 拆分（业务指令）**：MD = 1 - sum(net_sales_amt) / sum(msrp_net_sales_amt)（业务确认口径，分子原为 md_net_sales_amt——与 Label & PT / Merchandising Core KPI / Sales Performance Details 板块口径变更同步），时间范围为 TY 区间 ∩ 全局区间，分母（吊牌金额）空或 0 时返回 BLANK（同款空值保护）。SLS Amt% 由单一度量拆分为 TY（§4.1，原度量更名、逻辑不变）与 LY（§4.26，分子分母同 LY 交集）两版——视觉对象值列需按 §7.1 顺序重拖（原 S&I Sales SLS Amt% Value 度量名已不存在）；MD 为 percent 类 Display 特例（§4.28），视觉对象建议拖 [S&I Sales MD TY Display]（BLANK 统一显示 "-"）。
22. **MD（LY）新增（业务指令）**：口径与 TY 版（§4.27）完全一致，公式同为 `1 - sum(net_sales_amt) / sum(msrp_net_sales_amt)`，仅时间范围换 LY 区间 ∩ 全局 LY 区间（所选行 TimeFrame_Min_LY / TimeFrame_Max_LY ∩ Min_This[TimeFrame_Min_LY] / Max_This[TimeFrame_Max_LY]），分母空或 0 同款空值保护（§4.29）；同为 percent 类 Display 特例（§4.30），Sales 表拖 [S&I Sales MD LY Display]，与 MD（TY）成对展示；未新增 MD YOY（业务未要求）。
23. **ST% 全渠道口径与渠道筛选移除方式（业务指令）**：ST% 只计算全渠道——`S&I ST% TY Value` / `S&I ST% LY Value` 的分子（sales 侧）在 CALCULATE 内追加 `REMOVEFILTERS('Slicer_Platform_Selection')`、`REMOVEFILTERS('Slicer_Store_Name')`，分母（inv 表无渠道字段）不变。三条结论：① **`REMOVEFILTERS` 渠道维度表整表即可切断切片器对事实表的筛选**——渠道筛选落在维度表列上，事实表对渠道的过滤是它经 1:N 关系传播的结果（筛选上下文展开），维度表整表移除后无渠道筛选可传播，**不需要再加 `REMOVEFILTERS(事实表)`**；② **不能加 `REMOVEFILTERS(事实表)`**——事实表上还承载商品维度（行字段 + 外部切片器）经关系传播过来的筛选，整表移除会把它们一并清掉，分子变全部商品而分母仍是当前行商品；③ **必须维度表整表而非列级**——维度表有按列排序字段，只移除值列时排序列隐藏筛选独自存活，渠道筛选切不干净（同 §3.3 ALLSELECTED 整表的原因）。生效前提：渠道筛选只来自这两张维度表、两张维度表到 sales 的关系为单向、没有其他视觉对象按事实表 platform / shop 字段分组后交叉筛选本表；若将来有筛选器直接使用事实表渠道字段，补事实表**列级** `REMOVEFILTERS(sales[platform])` 类写法，仍不可用整表移除。验证：切换 Platform / Store 切片器，SLS 系列变化、ST%（TY / LY）不变；Merchandising Core KPI 的 ST%（Metric_ID 5 / 6）同口径同步（见该方案）。
24. **LY 商品维度 = product_type 上年同季（业务指令）**：product_type 部分值自带季节年份（FA26 / FA25 / PF26 …），LY 要对比的是「去年同一季」的货。事实表在数据源加载层生成 `product_type_prev`（product_type 以两位数字结尾 → 前缀不变、末两位 +1，product_type = FA25 的行 prev = FA26；其余值原样，如 BSR），存的是该行商品在「今年」对应的季名。全部 10 处 LY 聚合（§4.6 / §4.7 / §4.9 分子 / §4.17 / §4.18 / §4.20 / §4.26 分子与分母 / §4.29 两个金额）的 CALCULATE 内统一追加两条筛选参数，日期条件不变：① `REMOVEFILTERS('Slicer_Product_Type')`（维度表整表）——解除切片器 / 行字段对事实表 `product_type` 的筛选，不移除则 `product_type` 与 `product_type_prev` 两个条件同时生效，LY 几乎无数据；② `__PrevFilter_Sales` / `__PrevFilter_Inv`——`FILTER(ALL(事实表[product_type_prev]), 事实表[product_type_prev] IN 选中值)`，不加则 LY 变成全部商品合计。四条要点：**a. 选中值必须在所有 CALCULATE 之外捕获**（`VALUES('Slicer_Product_Type'[product_type])`），写进含 `REMOVEFILTERS('Slicer_Product_Type')` 的 CALCULATE 内会被还原成全表值，等于没过滤；**b. 不做 ISFILTERED 判断**——切片器未选时 VALUES 即全表值，等同全选，与手动全选数值一致；**c. 占比 LY 分母例外**（§4.26）——Slicer_Product_Type 不能保留 `ALLSELECTED`（会让选中值继续过滤 product_type），改为 `REMOVEFILTERS` + 上年同季过滤，且选中值取「外部选中值」`CALCULATETABLE(VALUES(...), ALLSELECTED('Slicer_Product_Type'))` 而非分子用的 `VALUES`：行字段 = product_type 时 `VALUES` 只含当前行一个值，分母若用同一集合会与分子重合，占比恒 100%；**d. ST%（LY）分母不映射**（§4.9）——分母取【当前】交集最后一天的库存，属当期值，仍按 product_type 正常筛选。 TY 指标全部不受影响；YOY / Display 为引用层，自动继承。**已知边界（待业务确认）**：切片器未选时 LY 只统计 product_type_prev 落在切片器表值域内的行，product_type 为空的行、最新一季在 LY 区间已有销售的行（其 prev = 下一季名称，不在切片器表内）不计入 LY；备选方案（`ISFILTERED('Slicer_Product_Type')` 分支：未选时不加 product_type_prev 条件）已记录。
25. **表格行过滤度量（业务指令）**：`S&I Row IsVisible`（§4.31）用于 Sales / Inventory 两表的视觉对象级别筛选 `= 1`，判定条件为 `[S&I Sales SLS Amt TY Value] <> 0 OR [S&I Inventory EOH Unit TY Value] > 0 OR [S&I Sales SLS Amt LY Value] <> 0 OR [S&I Inventory EOH Unit LY Value] > 0`。三条要点：**a. 直接引用 4 个 Value 度量**，全局区间框定与 LY 上年同季口径自动继承，不重复实现取数逻辑；**b. 比较前先用 `ISNUMBER` 判断**，非数字（BLANK 或文本）按无数据处理：BLANK 本身按 0 参与比较（`BLANK <> 0`、`BLANK > 0` 均为 FALSE）；但两张表格的视觉对象上应用了「空值变 "-"」计算组（计算项改写计算表达式 `IF ( ISBLANK ( SELECTEDMEASURE() ), "-", SELECTEDMEASURE() )`，作用于视觉对象内求值的全部度量，包括本度量引用的 4 个 Value 度量），空值会返回文本 "-"，而文本与数字比较恒为不相等、文本恒大于数字（`"-" <> 0`、`"-" > 0` 均为 TRUE），不加 ISNUMBER 时空值行会被错误保留；**c. 判定符号按业务指令原样实现**——SLS Amt 用 `<> 0`（负值净销售也保留该行），EOH Unit 用 `> 0`（库存数量为 0 或负值时不因该项保留）。LY 值不为 0 即可使行保留（如本季无销售、上年同季有销售的行），切换时间筛选器后可见行随之变化。
26. **空值显示 0（v2.0，只改页面绑定的度量）**：页面金额类 4 列（SLS Amt TY / LY、EOH Amt TY / LY）绑定 Display，空值显示 币种符号 & "0"，负数四舍五入后不带负号时补负号；其余 17 列绑定数值 Value，在 RETURN 处 `COALESCE(__Result, 0)` 让空值返回 0，列格式用三段数字格式——百分比 `#,##0%;-#,##0%;0%`（SLS Amt% TY / LY、ST% TY / LY、MD TY / LY、4 个 YOY），整数 `#,##0;-#,##0;0`（SLS Unit TY / LY、EOH Unit TY / LY、In-transit Unit TY / LY）。第三段把 0 显示为 0，第二段对负数按绝对值取整后保留负号（极小负值显示 -0% / -0）。
    - **未改动的度量**：4 个金额 Value（`S&I Sales SLS Amt TY / LY Value`、`S&I Inventory EOH Amt TY / LY Value`，页面经 Display 展示，且被 `S&I Row IsVisible` 与 YOY 引用，必须保持返回空）、2 个 MD Display（页面未使用）、`S&I TimeFrame Value TY / LY`、`S&I TimeFrame Slicer IsVisible`、`S&I Row IsVisible`。
    - **`S&I Row IsVisible` 无需改动**：EOH Unit TY / LY 补 0 后 `> 0` 不成立，判定结果与返回空时一致；SLS Amt TY / LY 仍返回空，ISNUMBER 保护继续有效。
    - **「空值变横杠」计算组不用取消**：表格内已不存在空值（数值列返回 0、金额列返回 0 文本），计算项无空值可改写；Row IsVisible 的 ISNUMBER 判断对计算组改写文本的兼容逻辑保持不变。
    - **列格式需在页面手动设置**：三段格式是列级格式，不是度量静态格式，粘贴度量后需逐列设置（见 §7.1 / §7.2 值列说明）。
27. **两表整行非空过滤（备用扩展，页面未使用）**：`S&I Sales Row IsVisible`（§4.32）与 `S&I Inventory Row IsVisible`（§4.33）为可选扩展，页面只挂共享的 `S&I Row IsVisible`（§4.31），两表保留 / 隐藏的行完全一致。需要「按本表列判定、隐藏本表整行为空 / 0 的行」时再启用对应度量（与 §4.31 为「并且」关系）。要点：
    - **判定用 `<> 0` 即可**：17 个数值 Value 空值已返回 0；4 个金额 Value（Display 背后）保持返回空，DAX 比较时空按 0 处理（`BLANK <> 0` 为 FALSE），两类情况判定一致，无需区分空与 0。
    - **必须保留 ISNUMBER 判断**：视觉对象若挂「空值变横杠」计算组，被引用的度量在空值时返回文本 "-"，文本与数字比较恒为「不相等」，空值行会被错误保留；ISNUMBER 把非数字按无数据处理。
    - **共享的 `S&I Row IsVisible` 不受补 0 影响**：EOH Unit TY / LY 补 0 后 `> 0` 不成立，判定结果与返回空时一致。
