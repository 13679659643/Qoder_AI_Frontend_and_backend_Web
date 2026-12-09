# 待业务确认事项：product_type 上年同季口径（LY）

- **建立日期**：2026-12-08
- **状态**：待业务确认（共 2 项，见 §3、§4；确认结论填在各自小节末尾的表格中）
- **关联改动**：第八轮指令，上期值（LY / Last Period）改为「product_type 上年同季」口径
- **关联日志**：`changelog.md` 中以下条目
  - `[2026-12-08 15:28] DAX 修改 + 测试 SQL 修改 — 上期值改为 product_type 上年同季映射（Merchandising Core KPI v1.5）`
  - `[2026-12-08 15:46] 文档调整 — Merchandising_Core_KPI_ms.md DAX 注释清理`
  - `[2026-12-08 17:20] DAX 修改 — LY 改为 product_type 上年同季映射（Sales & Inventory Penetration Trend：表格 v1.8 / 柱形图 v1.5）`
  - `[2026-12-09 10:00] DAX 修改 + 测试 SQL 修改 — LY/LP 基线改为 product_type 上年同季映射（Dimension Cross Analysis 五个子模块）`
  - `[2026-12-09 11:00] DAX 修改 + 测试 SQL 重构 — LP 基线改为 product_type 上年同季映射（Handbags Sales Analysis by Dimension v1.2，字段参数事实表行双层移除）`
  - `[2026-12-09 12:00] DAX 修改 + 测试 SQL 修改 — LP 基线改为 product_type 上年同季映射（SKU Sales Tracking：Top Size v1.7 / Top Color v1.1）`

---

## 1. 背景速览

### 1.1 字段规则

事实表 `product_type_prev`（数据源加载层生成）：

| 行的 product_type | product_type_prev | 说明 |
| --- | --- | --- |
| FA25 | FA26 | 以两位数字结尾：前缀保留，末两位 +1 |
| PF25 | PF26 | 同上 |
| BSR | BSR | 不以两位数字结尾：原值 |
| 空 | 空 | 空 |

字段名虽然叫 prev，存的其实是「这一行充当哪个季度的上年同季」。例如 product_type = FA25 的行，是 FA26 的上年同季。

### 1.2 LY 的取数方式

1. 在所有 CALCULATE 之外取切片器选中值：`VALUES('Slicer_Product_Type'[product_type])`。
2. 每个 LY 聚合的 CALCULATE 内加两条：
   - `REMOVEFILTERS('Slicer_Product_Type')`：解除切片器经 1:N 关系对事实表 `product_type` 的筛选。
   - `product_type_prev IN 选中值`：按上年同季取 Last Period 的行。
3. 日期条件不变，仍用各自原来的 Last Period / LY 日期。

报表的行 / 图例字段默认取自 Slicer_ 维度表（如 `Slicer_Product_Type[product_type]`）。这类行字段在矩阵行上下文中的 `VALUES('Slicer_Product_Type'[product_type])` 就是当前行的值，因此行 FA26 的 LY 自动取 FA25 的销售，不需要任何额外写法；汇总单元格回退为切片器选中值。

当期值（TY / Act）不受影响，仍按 `product_type` 正常筛选。三个文件（Merchandising Core KPI、Sales & Inventory、Sales Performance Details）写法一致。

### 1.3 切片器表的取值范围

`Slicer_Product_Type` 的值来自销售表里出现过的、非空的 product_type。这张表三个文件共用。

- 值的范围会随销售表数据变化：新一季有销售后才会出现。
- 库存表独有的 product_type（销售表没有）不在其中。
- 下一季的名字不在其中（见 §3 的 B 类行）。

---

## 2. 影响范围

### 2.1 文件与度量

| 模块 | 文件 | 度量 | LY 聚合处数 |
| --- | --- | --- | --- |
| Merchandising Core KPI | `Merchandise Performance Overview/Merchandising Core KPI/Merchandising_Core_KPI_ms.md`（§4.2，v1.5） | `Merchandising Core KPI LY Base Value` | 17 处（销售区间 5 + Inbound / Outbound 4 + 库存期末 6 + ST% 分子 2） |
| Sales & Inventory Penetration Trend（表格） | `Merchandise Performance Overview/Sales & Inventory Penetration Trend/Sales_&_Inventory_Table.md`（v1.8） | 见下方表格，8 个度量 | 10 处（销售区间 7 + 库存期末 3） |
| Sales & Inventory Penetration Trend（柱形图） | `Merchandise Performance Overview/Sales & Inventory Penetration Trend/Sales_&_Inventory_Trend.md`（v1.5） | 见下方表格，4 个度量 | 6 处（销售区间 3 + 库存期末 3） |
| Sales Performance Details by Channel | `Merchandise Performance Overview/Sales Performance Details by Channel/Sales_Performance_Details_ms.md`（§4.2，v1.5） | `Sales Performance Details LY Base Value` | 1 处（vs LP 分母；行维度含 product_type 时按行值取上一季） |
| Dimension Cross Analysis - Label & Product Type Inventory Structure | `Dimension Cross Analysis/1 Label & Product Type Inventory Structure/Label_&_Product_Type_table.md`（v1.5） | LP SLS Amt% / LP EOH Amt%（占比基线，§4.3 / §4.8） | 4 处（分子 2 + 分母 2；占比分母用切片器外部选中值） |
| Dimension Cross Analysis - Product Type Sales & Inventory Structure | `Dimension Cross Analysis/2 Product Type Sales & Inventory Structure/Label_&_Division_table.md`（v1.3） | LP / LY SLS Amt%、LP / LY EOH Amt%（§4.3 / §4.4 / §4.11 / §4.12）+ SLS / EOH Amt LP / LY 金额基线（§4.19 / §4.20 / §4.22 / §4.23） | 8 处（行维度 AX_Class，分子分母共用同一 prev 过滤器） |
| Dimension Cross Analysis - MD Sales Structure | `Dimension Cross Analysis/3 MD Sales Structure/MD_Sales_table.md`（v1.1） | LP SLS Amt% / LP MSRP Amt%（§4.3 / §4.10） | 4 处（分子 2 + 分母 2；行维度 md_type，分子分母共用同一 prev 过滤器） |
| Dimension Cross Analysis - Platform Merchandising Performance（矩阵） | `Dimension Cross Analysis/5 Platform Merchandising Performance/Platform_Merchandising_ms.md`（§4.2，v1.3） | `Platform Merchandising LY Base Value` | 2 处（LP 分子 / LP 分母；行维度 framework / category） |
| Dimension Cross Analysis - Platform Merchandising Performance（卡片） | `Dimension Cross Analysis/5 Platform Merchandising Performance/Platform_Merchandising_Card.md`（§3.3，v1.2） | `Platform Merchandising Card SLS Amt% vs LP Value` | 2 处（LP 分子 / LP 分母；无行维度） |
| Dimension Cross Analysis - Handbags & Outwear Sales Performance | `Dimension Cross Analysis/7 Handbags Sales Performance/Handbags_&_Outwear_ms.md`（§4.2，v1.2） | `Handbags & Outwear Sales LY Base Value` | 3 处（销售 LP 分子 / 分母 + 库存 LP EOH；行维度 spu_model，销售 / 库存各一个 prev 过滤器） |
| Dimension Cross Analysis - Handbags Sales Analysis by Dimension | `Dimension Cross Analysis/8 Handbags Sales Analysis by Dimension/Handbags_Sales_ms.md`（§4.5 / §4.12，v1.2） | `Handbags Sales LP SLS Amt% Value` / `Handbags Sales LP EOH Unit Value`（vs LP 基线中间度量值） | 3 处（LP 销售分子 / 分母 + LP EOH；行 = 字段参数事实表列，Season 行按行值取上一季、其余按切片器选中值；需同时移除切片器与事实表 product_type 列两层） |
| SKU Sales Tracking - Top Size Sales Performance | `SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md`（§4.4 / §4.7，v1.7） | `Top Size Sales LP SLS Amt% Value` / `Top Size Inventory LP EOH Amt% Value` | 4 处（Sales LP 分子 / 分母 + Inventory LP 分子 / 分母；行维度 ax_class / sku_size_category / sku_size，product_type 不上行，仅移除切片器一层） |
| SKU Sales Tracking - Top Color Sales Performance | `SKU Sales Tracking/2 Top Color Sales Performance/Top_Color_Sales_Performance_table.md`（§4.11 / §4.12，v1.1） | `Top Color Sales LP SLS Amt Value` / `Top Color Sales LP SLS Amt% Value` | 3 处（LP SLS Amt 分子 + LP SLS Amt% 分子 / 分母；行维度 color_name，product_type 不上行，仅移除切片器一层） |

SKU Sales Tracking 的另两个子模块（Emerging Style Identification、Series Sales Performance）只有 This Period / End Period / YTD / LTD 口径，无 vs LP / vs LY 指标，不适用本映射。

测试 SQL：Merchandising Core KPI（`Merchandising_Core_KPI_test_MySQL.sql`，8 段上期条件已改为 `product_type_prev IN`）、Sales Performance Details（`test_Sales_Performance_Details_ms.sql`，四段均补 `product_type IN` / `product_type_prev IN` 两组条件）、Dimension Cross Analysis 五个子模块（`test_Label_&_Product_Type_table_1_主视图.sql` / `test_Label_&_Division_table.sql` / `test_MD_Sales_table.sql` / `test_Handbags_&_Outwear_ms.sql` / `test_Handbags_Sales_ms.sql`）与 SKU Sales Tracking 两个子模块（`test_Top_Size_Sales_Performance_table.sql` / `test_Top_Color_Sales_Performance_table.sql`），当期 CTE 用 `product_type IN`、基线 CTE 用 `product_type_prev IN`，两组条件不合并；Sales & Inventory 目录没有独立测试 SQL，验证 SQL 写在两份文档的 §8。

测试 SQL 默认模拟 product_type 多选 `('FA26', 'FA25', 'BSR', 'PF26')`，改选择时两组 IN 列表同步替换。

### 2.2 度量明细（Sales & Inventory）

| 度量 | 文件与章节 | 本次改动 |
| --- | --- | --- |
| S&I Sales SLS Unit LY Value | 表格 §4.6 | 整体改口径 |
| S&I Sales SLS Amt LY Value | 表格 §4.7 | 整体改口径 |
| S&I ST% LY Value | 表格 §4.9 | 只改分子；分母是当期期末库存，不映射 |
| S&I Inventory EOH Unit LY Value | 表格 §4.17 | 整体改口径 |
| S&I Inventory EOH Amt LY Value | 表格 §4.18 | 整体改口径 |
| S&I Inventory In-transit Unit LY Value | 表格 §4.20 | 整体改口径 |
| S&I Sales SLS Amt% LY Value | 表格 §4.26 | 分子、分母都改 |
| S&I Sales MD LY Value | 表格 §4.29 | 两个金额都改 |
| S&I Trend SLS Amt LY Value | 柱形图 §4.2 | 整体改口径 |
| S&I Trend SLS Amt% LY Value | 柱形图 §4.4 | 分子、分母都改 |
| S&I Trend EOH Amt LY Value | 柱形图 §4.6 | 整体改口径 |
| S&I Trend EOH Amt% LY Value | 柱形图 §4.8 | 分子、分母都改 |

Sales Performance Details by Channel（vs LP 列的 LY 分母，1 个度量）：

| 度量 | 文件与章节 | 本次改动 |
| --- | --- | --- |
| Sales Performance Details LY Base Value | `Sales_Performance_Details_ms.md` §4.2 | 整体改口径；行维度含 product_type 时按该行季度的上一季取数 |

对应报表列：vs LP 共 12 列（Platform 组 TTL + Tmall / JD / RLE / DY，Store 组 TTL + Tmall / JD / RLE / DY_Family / DY_W / DY_MN）。

### 2.3 报表上会跟着变的列

**Merchandising Core KPI**（LY 值来自 `Merchandising Core KPI LY Base Value`）

| 列 | Metric_ID | LY 取数表 |
| --- | --- | --- |
| SLS vs LY | 2 | 销售表 |
| ST% vs LY | 6 | 销售表（分子） |
| AVG MD vs LY | 8 | 销售表 |
| Fullprice% vs LY | 10 | 销售表 |
| AUR vs LY | 12 | 销售表 |
| EOH vs LY | 14 | 库存表 |
| Inbound vs LY | 18 | 销售表（另见 §4） |
| Outbound vs LY | 20 | 销售表（另见 §4） |

不变的列：全部 Act 列、TAR 类三列、O2O 与 In-Transit（没有 LY 列）。

**Sales & Inventory**：表格和柱形图里所有 LY 列，以及引用它们的 YOY、Display 度量。TY 度量全部不变。

**Sales Performance Details by Channel**：vs LP 的 12 列（Platform 组 5 列 + Store 组 7 列）。其余列不变。

---

## 3. 待确认 1：切片器未选或全选时，LY 比 Last Period 原始合计少算部分行

### 3.1 现象

切片器未选或手动全选时，LY 只统计 `product_type_prev` 落在切片器可选值范围内的行。下面三类行在 Last Period 原始合计里有，但不进入 LY。

| 类型 | 行的特征 | 原因 |
| --- | --- | --- |
| A | product_type 为空 | product_type_prev 也为空，不在任何选中值内 |
| B | 最新一季的商品在去年已有销售 | 它的 product_type_prev 是下一季的名字，下一季还没有销售，不在切片器可选值内 |
| C | 只在库存表出现、销售表没有的 product_type | 不在切片器可选值内，影响库存类 LY |

B 类的例子：当前最新一季是 FA26，FA26 行的 product_type_prev 是 FA27。切片器里没有 FA27，所以未选或全选时 FA26 的行不会进入 LY。

这一项只在「未选 / 全选」时造成差异。选中具体值时，LY 取的就是上年同季的行，不存在漏算。

### 3.2 举例

假设 Last Period 日期范围内销售表有以下数据，切片器可选值为 FA26、FA25、BSR、PF26：

| 行的 product_type | product_type_prev | 销售额 | 选 FA26 | 未选 / 全选 | Last Period 原始合计 |
| --- | --- | --- | --- | --- | --- |
| FA25 | FA26 | 800 | 计入 | 计入 | 计入 |
| FA26（去年已提前销售） | FA27 | 150 | 不计入 | **不计入** | 计入 |
| BSR | BSR | 50 | 不计入 | 计入 | 计入 |
| 空 | 空 | 50 | 不计入 | **不计入** | 计入 |
| 合计 | | 1050 | 800 | 850 | 1050 |

- 选 FA26：LY = 800，等于 FA25 的数据，符合需求设计。
- 未选 / 全选：LY = 850，比原始合计 1050 少 200（B 类 150 + A 类 50）。
- 未选和手动全选的数值相同，两者没有差别；差别出在 LY 与 Last Period 原始合计之间。

库存类同理：EOH LY、In-transit LY 取 Last Period 最后一天的库存，当天如果有最新一季的库存（B 类）或库存表独有的 product_type（C 类），也不会计入。

### 3.3 影响的模块、文件、列

| 类型 | Merchandising Core KPI | Sales & Inventory 表格 | Sales & Inventory 柱形图 |
| --- | --- | --- | --- |
| A、B（销售类） | SLS / AVG MD / Fullprice% / AUR / ST% 的 vs LY | SLS Unit LY、SLS Amt LY、SLS Amt% LY、MD LY、ST% LY 分子 | SLS Amt LY、SLS Amt% LY |
| B、C（库存类） | EOH vs LY | EOH Unit LY、EOH Amt LY、In-transit Unit LY | EOH Amt LY、EOH Amt% LY |
| A、B（Inbound / Outbound） | Inbound vs LY、Outbound vs LY | 无 | 无 |

Sales Performance Details by Channel：vs LP 的 12 列分母受影响，属 A、B 两类（该模块无库存侧 LY、无 Inbound / Outbound）。

Dimension Cross Analysis 五个子模块：vs LP / vs LY 列的 LP / LY 基线受影响，属 A、B 两类（Label & Product Type 与 MD Sales Structure 还含库存侧基线，兼 B、C 类）——
Label & Product Type Inventory Structure：SLS Amt% vs LP、EOH Amt% vs LP（占比及金额基线，product_type 可上行，占比分母用外部选中值）；
Product Type Sales & Inventory Structure（AX_Class × Division/Label）：SLS / EOH Amt 的 vs LP、vs LY（金额同比）；
MD Sales Structure：SLS Amt% vs LP、MSRP Amt% vs LP（bp 差值）；
Platform Merchandising Performance（矩阵 + 卡片）：vs LP 列（SLS Amt% 双期占比差值）；
Handbags & Outwear Sales Performance：Amt vs LP、Amt% vs LP、EOH vs LP（含库存侧基线，兼 B、C 类）；
Handbags Sales Analysis by Dimension（字段参数行）：SLS Amt% vs LP、EOH Unit vs LP（Season 行按行值的上一季，含库存侧基线，兼 B、C 类）。

SKU Sales Tracking 两个子模块：Top Size（Sales 的 LP SLS Amt%、Inventory 的 LP EOH Amt%）、Top Color（SLS Amt vs LP、SLS Amt% vs LP），属 A、B 两类；Top Size 的 Inventory 侧兼 B、C 类。两模块的行维度均不含 product_type，只需移除切片器一层。

### 3.4 核对 SQL

以下 SQL 查出会被少算的行。日期请换成页面上 Last Period 的实际日期。示例日期为 2025-01-01 至 2025-11-30、期末日 2025-11-30。

销售表（按 Last Period 日期范围）：

```sql
SELECT s.product_type,
       s.product_type_prev,
       CASE WHEN s.product_type_prev IS NULL THEN 'A: product_type 为空'
            ELSE 'B: 最新一季在去年已有销售' END AS gap_type,
       COUNT(*) AS row_cnt,
       SUM(s.net_sales_amt) AS sls_amt
FROM a02_e2e_product_performance_sales_summary_d s
WHERE s.data_date BETWEEN '2025-01-01' AND '2025-11-30'
  AND (s.product_type_prev IS NULL
       OR s.product_type_prev NOT IN (
            SELECT DISTINCT t.product_type
            FROM a02_e2e_product_performance_sales_summary_d t
            WHERE t.product_type IS NOT NULL
       ))
GROUP BY s.product_type, s.product_type_prev,
         CASE WHEN s.product_type_prev IS NULL THEN 'A: product_type 为空'
              ELSE 'B: 最新一季在去年已有销售' END
ORDER BY sls_amt DESC;
```

库存表（Last Period 最后一天，单日快照）：

```sql
SELECT i.product_type,
       i.product_type_prev,
       CASE WHEN i.product_type_prev IS NULL THEN 'A: product_type 为空'
            ELSE 'B/C: 最新一季 或 库存表独有' END AS gap_type,
       COUNT(*) AS row_cnt,
       SUM(i.inv_qty) AS inv_qty,
       SUM(i.msrp_inv_amt) AS inv_amt
FROM a02_e2e_product_performance_inv_summary_d i
WHERE i.data_date = '2025-11-30'
  AND (i.product_type_prev IS NULL
       OR i.product_type_prev NOT IN (
            SELECT DISTINCT t.product_type
            FROM a02_e2e_product_performance_sales_summary_d t
            WHERE t.product_type IS NOT NULL
       ))
GROUP BY i.product_type, i.product_type_prev,
         CASE WHEN i.product_type_prev IS NULL THEN 'A: product_type 为空'
              ELSE 'B/C: 最新一季 或 库存表独有' END
ORDER BY inv_amt DESC;
```

结果为空，或金额可以忽略时，这项差异对报表没有实际影响。

### 3.5 可选方案

| 方案 | 未选 / 全选时的 LY | 未选与手动全选 | 需要的改动 |
| --- | --- | --- | --- |
| 1. 保持现状（当前实现） | 少算 A、B、C 三类行 | 数值相同 | 无 |
| 2. 加 `ISFILTERED('Slicer_Product_Type')` 判断 | 未选时取 Last Period 全部行，全选时仍按选中值 | 数值可能不同，差额就是这三类行 | 各文件的 LY / 基线度量（Core KPI 1 个、Sales 表格 8 个、柱形图 4 个、Sales Performance Details 1 个、Dimension Cross Analysis 17 个、SKU Sales Tracking 4 个，明细见 §2.1）各加一个分支，需重新替换 PBI 度量 |

方案 2 中，未选时 LY 不做上年同季映射；手动全选仍按映射取数，所以两者会差这三类行。

### 3.6 确认结论

| 项目 | 内容 |
| --- | --- |
| 采用方案 | （待填：1 / 2 / 其他） |
| 是否接受未选时 LY 与 Last Period 原始合计存在差异 | （待填） |
| 确认人 | （待填） |
| 确认日期 | （待填） |
| 备注 | （待填） |

---

## 4. 待确认 2：Core KPI 的 Inbound / Outbound LY，店铺范围不再受 product_type 切片器限制

### 4.1 现象与原因

- **只影响** `Merchandising_Core_KPI_ms.md` 的 `Merchandising Core KPI LY Base Value`（§4.2），对应 Inbound vs LY（Metric_ID 18）和 Outbound vs LY（Metric_ID 20）。Sales & Inventory 两个文件没有 Inbound / Outbound，不受影响。
- Inbound / Outbound 的 LY 是按店铺逐个取值再汇总，需要先确定「哪些店铺参与计算」。
- 改动前，店铺集合取自销售表，带有 product_type 切片器的筛选，只包含卖过当期选中 product_type 的店铺。
- 举例：切片器选 FA26。某店铺去年卖过 FA25（也就是 FA26 的上年同季），但今年到目前为止还没卖过 FA26。改动前这个店铺不在集合内，它的去年 Inbound / Outbound 被漏算；改动后取店铺集合时先解除 product_type 切片器的筛选，这个店铺会被计入。
- 切片器未选时没有这个筛选，改动前后数值相同。

### 4.2 举例

切片器选 FA26，Last Period 内某店铺的情况：

| 店铺 | 今年卖过 FA26 | 去年卖过 FA25 | 改动前计入 LY | 改动后计入 LY |
| --- | --- | --- | --- | --- |
| 店铺 1 | 是 | 是 | 是 | 是 |
| 店铺 2 | 否 | 是 | 否（漏算） | 是 |
| 店铺 3 | 是 | 否 | 是 | 是（Last Period 内没有数据，金额为 0） |

所以切片器选中具体值时，改动后的 Inbound / Outbound LY 大于或等于改动前。

### 4.3 测试 SQL 的对应关系

`Merchandising_Core_KPI_test_MySQL.sql` 的上期条件只写了 `product_type_prev IN (...)`，没有附加店铺条件，与改动后的 DAX 一致。如果 PBI 的 Inbound / Outbound LY 比 SQL 小，先检查 PBI 里的 `__Stores` 是否已替换为下面的写法：

```dax
VAR __Stores =
    CALCULATETABLE(
        VALUES('a02_e2e_product_performance_sales_summary_d'[shop_info_id]),
        REMOVEFILTERS('Slicer_Product_Type')
    )
```

### 4.4 需要业务确认的问题

切片器选中具体 product_type 时，Inbound / Outbound 的 LY 店铺范围应该是哪一种？

| 方案 | LY 的店铺范围 | 与销售类 LY 的一致性 |
| --- | --- | --- |
| 1. 保持现状（当前实现） | Last Period 内有上年同季数据的全部店铺 | 一致：销售类 LY 也不要求店铺今年卖过当期商品 |
| 2. 改回按当期选中商品限定店铺 | 同时卖过当期选中 product_type 的店铺 | 不一致：会与同一列里的销售类 LY 口径不同 |

### 4.5 确认结论

| 项目 | 内容 |
| --- | --- |
| 采用方案 | （待填：1 / 2 / 其他） |
| 确认人 | （待填） |
| 确认日期 | （待填） |
| 备注 | （待填） |

---

## 5. 数据差异排查对照表

按「看到的现象」找到对应原因和位置。

| 现象 | 最可能的原因 | 位置 |
| --- | --- | --- |
| 未选 / 全选切片器时，LY 比 Last Period 原始合计小；选中具体值后差异消失 | §3 待确认 1（A / B / C 类行被排除） | 三个文件的全部 LY 度量；用 §3.4 SQL 核对 |
| 选 FA26 后 LY 很小或接近空值 | 只加了 `product_type_prev` 条件，没有同时加 `REMOVEFILTERS('Slicer_Product_Type')`；或 SQL 里同时保留了 `product_type IN` 和 `product_type_prev IN` | §2.1 表格中的全部 LY CALCULATE；测试 SQL 的上期段 |
| 字段参数行（Season）的 vs LP 全部为空 | 只移除了 Slicer_Product_Type，没有移除事实表列上的行筛选（`REMOVEFILTERS(trade[product_type])`），导致 `product_type = 当前季` 与 `product_type_prev = 当前季` 同时生效 | Handbags Sales by Dimension §3.5 / §4.5 / §4.12 |
| 字段参数行（Season）的 LP 占比恒 100% | 分母用了行值构造 prev 过滤器，而不是切片器外部选中值 | Handbags Sales by Dimension §4.5 / §3.5 |
| LY 等于全部商品的上期合计，选哪个值都一样 | 只加了 `REMOVEFILTERS('Slicer_Product_Type')`，没有加 `product_type_prev` 条件 | §2.1 表格中的全部 LY 度量；测试 SQL 的上期段 |
| 所有 LY 都为空或明显不对 | 事实表的 `product_type_prev` 字段没有加载数据 | 数据源加载层；两张事实表的 `product_type_prev` |
| SLS Amt% LY 每一行都是 100% | 占比的分母用了分子的选中值，而不是外部选中值 | 表格 §4.26；柱形图 §4.4、§4.8 |
| ST%（LY）与 SQL 的上年同季数对不上 | 分母是当期期末库存，本来就按 product_type 筛选，不做映射 | 表格 §4.9（`S&I ST% LY Value`） |
| 切换 Platform / Store Name 切片器，ST%（LY）跟着变 | 分子里移除渠道筛选的写法缺失 | 表格 §4.9；Core KPI §4.2 的 ST% LY 分子 |
| Inbound / Outbound 的 LY 比 SQL 小 | PBI 里的 `__Stores` 还是旧写法 | Core KPI §4.2；见 §4.3 |
| TY 值发生变化 | 本次没有改 TY 度量，原因不在本次改动 | 检查其他切片器或数据刷新 |
| 行字段或图例字段为 product_type 时，LY 某些行为空 | 该行的 product_type 在上年同季没有数据，属于正常结果 | 无需处理 |

排查顺序建议：

1. 确认 PBI 里的度量已按 changelog 的备注整段替换（Core KPI 1 个、表格 8 个、柱形图 4 个）。
2. 确认两张事实表的 `product_type_prev` 已加载。
3. 用测试 SQL 核对「选中具体值」的场景，这一场景应当完全对得上。
4. 再看「未选 / 全选」场景，用 §3.4 的 SQL 确认差额是否全部来自 A、B、C 三类行。

---

## 6. 不属于待确认、但容易被当成差异的口径

| 口径 | 说明 | 位置 |
| --- | --- | --- |
| 占比 LY 的分母 | 分母按外部选中值取上年同季合计，不按当前行。行 / 图例为 product_type 时，各行占比之和为 100% | 表格 §4.26、§4.29；柱形图 §4.4、§4.8 |
| ST%（LY）的分母 | 当期期末库存，按 product_type 筛选，不做上年同季映射 | 表格 §4.9 |
| TAR 类三列、O2O、In-Transit（Core KPI） | 没有 LY 值，或目标表没有 `product_type_prev`，不受本次改动影响 | Core KPI §4.3；O2O、In-Transit 见 §4.1 |
| LY 的日期范围 | 与本次改动无关，沿用各文件原有的 Last Period / LY 日期 | Core KPI 注意事项 2；表格 §1.3；柱形图 §1.3 |
| 行维度为 `Slicer_Product_Type[product_type]`（Sales Performance Details） | 行上下文的选中值即当前行值，该行 vs LP 的 LY = 该行季度的上一季（行 FA26 → 去年 FA25），是设计行为 | Sales_Performance_Details_ms.md 注意事项 19 |
