# Top Size Sales Performance 表格解决方案

> **版本**: v1.7（LP 基线改为 product_type 上年同季映射：`Top Size Sales LP SLS Amt% Value` / `Top Size Inventory LP EOH Amt% Value` 的 Last Period 分子与分母统一移除 `Slicer_Product_Type`，再按 `product_type_prev IN` 切片器选中值过滤，度量名称不变；行维度为 ax_class / sku_size_category / sku_size，product_type 不上行，仅切片器一层，详见 §3.6 / §4.4 / §4.7 / 注意事项 19）。v1.6（视觉筛选辅助度量**改名**，语义对齐三列联合判定：`Top Size Sales SLS Amt% IsVisible` → `Top Size Sales Row IsVisible`，`Top Size Inventory EOH Amt% IsVisible` → `Top Size Inventory Row IsVisible`；判定逻辑与阈值不变，仅名称与全部引用同步，详见 §4.21~§4.22；**PBI 侧需将 8 张表格的 IsVisible 视觉筛选器重新绑定新度量名**）。v1.5（IsVisible 升级为**三列联合判定**：当期占比 / LP 占比 / vs LP 任一列按显示精度非 0 即保留——修正 v1.4 误隐藏「当期 `0.0%` 但 LP `0.1%`」「当期与 LP 均 `0.0%` 但 vs LP 显示非 `0bp`（如 `10bp`）」的行；仅三列分别显示 `0.0%` / `0.0%` / `0bp` 时才隐藏。阈值：占比列 1 位小数 → `0.0005`（0.05%），vs LP 整数 bp → `0.00005`（0.5bp）；BLANK 按 0 参与判定。详见 §4.21~§4.22 / 注意事项 18）。v1.4（新增 2 个视觉筛选辅助度量 `Top Size Sales SLS Amt% IsVisible` / `Top Size Inventory EOH Amt% IsVisible`：以 `ABS(占比) < 0.0005`（0.05%，对应 1 位小数显示 0.0%）判定，Sales / Inventory 8 张表末尾各追加一条 `IsVisible = 1` 视觉级筛选器，隐藏四舍五入后显示 0.0% 的微小行；不改任何占比口径与测试 SQL，被隐藏行的金额仍留在分母，组内显示行合计略低于 100%，详见 §4.21~§4.22 / 注意事项 18；占比列格式由 `#,##0%` 同步为 `#,##0.0%`（1 位小数），类型标记 percent_0dp → percent_1dp）。v1.3（RANK() 替代 RANKX()：使用 RANK() + ORDERBY 多键排序，解决 v1.2 中 tiebreaker 跨上下文不一致导致 rank 显示值波动的问题；代码更简洁）
> **上一版本**: v1.6
> **模块**: RL E2E Merch Dashboard - SKU Sales Tracking Tab - Top Size Sales Performance
> **关联口径**: 口径文档/口径Markdown格式/SKU Sales Tracking.md - 子模块一【Sales】（§1）+ 子模块二【Inventory】（§2）
> **数据底表（销售类）**: s02_trade_sku_data_d
> **数据底表（库存类）**: s02_inventory_stock_sales_detail_d
> **关联维度**: Slicer_Time_Frame_Min_This / Max_This / Min_Last / Max_Last（时间，断开维度）；Slicer_Product_Type（product_type 多选切片器，经 1:N 关系传导到两张事实表）
> **筛选影响范围**: date + Platform + Store Name + Division + Slicer_Product_Type（This 侧正常生效；LP 基线在度量值内移除切片器后按 product_type 上年同季取数；其余商品维度切片器对图表的筛选在页面编辑交互中取消）

---

## 1. 需求理解

### 1.1 模块定位

Top Size Sales Performance 是 SKU Sales Tracking Tab 的第一个子模块，展示销售金额 / 期末库存金额视角下 Top4 ax_class（英文品类）的尺码（size）结构占比：

- **Sales 视图**（4 个并排表格）：Top4 ax_class 按 This Period `sum(net_sales_amt)` 排序，每个表格展示该 ax_class 下 SLS Amt% / LP SLS Amt% / vs LP 三列指标
- **Inventory 视图**（4 个并排表格）：Top4 ax_class 按 This Period 最后一天 `sum(msrp_inv_amt)` 排序，每个表格展示该 ax_class 下 EOH Amt% / LP EOH Amt% / vs LP 三列指标
- Sales 与 Inventory 视图通过按钮 + 书签控制两套表格的显示 / 隐藏（显隐切换由页面书签实现，不在本方案度量值范围内）

### 1.2 行维度与 Top4 机制

| 层级 | 字段          | Sales 表格来源                          | Inventory 表格来源                                    |
| ---- | ------------- | --------------------------------------- | ----------------------------------------------------- |
| 1    | ax_class（英文品类）      | s02_trade_sku_data_d[ax_class]          | s02_inventory_stock_sales_detail_d[ax_class]          |
| 2    | Size Category | s02_trade_sku_data_d[sku_size_category] | s02_inventory_stock_sales_detail_d[sku_size_category] |
| 3    | Size          | s02_trade_sku_data_d[sku_size]          | s02_inventory_stock_sales_detail_d[sku_size]          |

- **Sales Top4**：date + Platform + Store Name + Division 筛选组合下，按 ax_class 粒度 This Period `sum(net_sales_amt)` 降序取前 4（金额相同时按 ax_class 升序决胜，排名唯一）
- **Inventory Top4**：date + Division 筛选组合下，按 ax_class 粒度 This Period 最后一天 `sum(msrp_inv_amt)` 降序取前 4（金额相同时按 ax_class 升序决胜，排名唯一）
- 表格 1 = Top1 ax_class，表格 2 = Top2 ax_class，依次类推；通过表格视觉级筛选器（Rank 度量值 = N）实现

### 1.3 指标清单

| 视图      | 指标        | 计算公式                                                                                                                       | 时间口径                     | 数据类型 / 格式                       |
| --------- | ----------- | ------------------------------------------------------------------------------------------------------------------------------ | ---------------------------- | ------------------------------------- |
| Sales     | SLS Amt%    | 分子：该 ax_class + size category + size 下`sum(net_sales_amt)`；分母：该 ax_class + size category 下 `sum(net_sales_amt)` | This Period（区间）          | percent_1dp →`#,##0.0%`              |
| Sales     | LP SLS Amt% | 分子同 SLS Amt%（last period）；分母：该 ax_class + size category 层级 last period 汇总，且仅含 This Period 有销售金额的 size（可见 size 集合）                                                                                        | Last Period（区间）          | percent_1dp →`#,##0.0%`              |
| Sales     | vs LP       | SLS Amt% - LP SLS Amt%（差值，展示时 ×10000 转 bp）                                                                           | —                           | integer_bp →`#,##0bp;-#,##0bp;0bp` |
| Inventory | EOH Amt%    | 分子：该 ax_class + size category + size 下`sum(msrp_inv_amt)`；分母：该 ax_class + size category 下 `sum(msrp_inv_amt)`   | This Period 最后一天（时点） | percent_1dp →`#,##0.0%`              |
| Inventory | LP EOH Amt% | 分子同 EOH Amt%（last period 最后一天）；分母：该 ax_class + size category 层级 last period 最后一天汇总，且仅含 This Period 有库存金额的 size（可见 size 集合）                                                          | Last Period 最后一天（时点） | percent_1dp →`#,##0.0%`              |
| Inventory | vs LP       | EOH Amt% - LP EOH Amt%（差值，展示时 ×10000 转 bp）                                                                           | —                           | integer_bp →`#,##0bp;-#,##0bp;0bp` |

> 另有两个**视觉筛选辅助度量**（非展示指标，不进值区域）：`Top Size Sales Row IsVisible` / `Top Size Inventory Row IsVisible`——**三列联合判定**：当期占比与 LP 占比均 `ABS < 0.0005`（0.05%，1 位小数显示 0.0%）且 vs LP `ABS < 0.00005`（0.5bp，整数 bp 显示 0bp）时返回 0（隐藏），任一列按显示精度非 0 即返回 1（保留，如当期 `0.0%` 但 LP `0.1%`、或 vs LP 显示 `10bp`）；用于在 8 张表格末尾各追加一条视觉级筛选器，隐藏三列均显示为 0 的行（含微小负值）。不改任何占比口径，详见 §3.2 / §4.21~§4.22 / 注意事项 18。

> **LP 基线商品维度**：LP SLS Amt% / LP EOH Amt% 的分子与分母均按 product_type 上年同季取数（切片器选中值 → product_type_prev），可见 size 集合机制不变，详见 §3.6。

### 1.4 时间口径

| 口径                        | 时间范围                                                                                                                          | 适用指标                               |
| --------------------------- | --------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------- |
| This Period（区间类）       | dt ∈ [Slicer_Time_Frame_Min_This[TimeFrame_Min], Slicer_Time_Frame_Max_This[TimeFrame_Max]]                                      | SLS Amt% 分子分母、Sales Top4 排序     |
| Last Period（区间类）       | dt ∈ [Slicer_Time_Frame_Min_Last[TimeFrame_Min], Slicer_Time_Frame_Max_Last[TimeFrame_Max]]                                      | LP SLS Amt% 分子分母                   |
| End Period（期末时点类）    | end period 范围 [Slicer_Time_Frame_Max_This[TimeFrame_Min], Slicer_Time_Frame_Max_This[TimeFrame_Max]] 内**最后一个快照日** | EOH Amt% 分子分母、Inventory Top4 排序 |
| End Period LP（期末时点类） | end period 范围 [Slicer_Time_Frame_Max_Last[TimeFrame_Min], Slicer_Time_Frame_Max_Last[TimeFrame_Max]] 内**最后一个快照日** | LP EOH Amt% 分子分母                   |

说明：

- 没有特殊说明的情况下，计算 LY / LP 时使用 Last Period 特定筛选器的结果作为上期时间范围对比
- 期末时点口径实现为「end period 范围内最后一个有数据的快照日」：口径定义为 this period / last period 最后一天（两口径的最后一个自然日相同，均为所选最后一个周期的 TimeFrame_Max），快照缺数时自动回退到范围内最近一天，避免整段空值
- 快照表按日存储，期末时点**只取单日**，对 end period 整段区间求和会把库存重复计数
- **LP 商品维度映射**：Last Period / End Period LP 的聚合按 product_type 上年同季过滤（`product_type_prev IN` 切片器选中值），与时间范围筛选独立；This 侧不变（见 §3.6）

---

## 2. 现状分析

- 数据底表 `s02_trade_sku_data_d`（SKU 粒度交易表，dt 日粒度）：net_sales_amt 为 Power Query 取数时新增列（`ROUND(product_qty * sales_price, 6) AS net_sales_amt`），业务已确认；size_rank 亦为取数新增列（LEFT JOIN `dim_t00_size_category_mapping`，按 (sku_size, sku_size_category) 取 MIN(rank)，未命中映射为 NULL——业务尺码序，用于排序键组内顺序）；维度含 dt、platform、shop_name、division、ax_class、sku_size_category、sku_size 及其余商品维度
- 数据底表 `s02_inventory_stock_sales_detail_d`（库存+销售+补货 SKU 模型表，dt 日快照）：msrp_inv_amt（吊牌库存金额）为期末库存金额口径字段；size_rank 同为取数新增列（同 trade 侧映射逻辑，未命中映射为 NULL）；维度含 dt、division、ax_class、sku_size_category、sku_size 等；**无 platform / shop_name 字段**（渠道筛选不影响库存侧指标，口径限制见注意事项）
- 模型关系：日期筛选器（Slicer_Time_Frame_Min_This / Max_This / Min_Last / Max_Last）为断开维度，时间范围在 DAX 中显式筛选，不依赖模型关系传递；Platform（Slicer_Platform_Selection）、Store Name（Slicer_Store_Name）、Division（Slicer_Division）与两张事实表一对多关联，筛选自动传递，DAX 无需显式处理
- 本模块指标均为占比 / 差值比率类，不涉及币种兑换
- 字段名已逐一核对数据字典（两表日期字段统一为 dt，date 类型）

---

## 3. 方案设计

### 3.1 度量值分层

```
Category Rank（视觉级筛选）
    ←  Top4 ax_class 排名（Sales 按 This Period 区间净销售、Inventory 按 This Period 期末库存金额）
    ↓
Value（口径计算，保留小数原值）
    ←  分子 / 分母时间范围显式筛选 + 分母 REMOVEFILTERS(sku_size)
    ←  LP 侧：REMOVEFILTERS('Slicer_Product_Type') + product_type_prev IN 切片器选中值
    ↓
Display（格式化显示）
    ←  percent_1dp: FORMAT(#,##0.0%)；integer_bp: ×10000 转 bp
    ↓
IsVisible（视觉级筛选辅助，v1.5）
    ←  三列联合判定：当期占比 / LP 占比 < 0.0005（0.05%）且 vs LP < 0.00005（0.5bp）→ 返回 0
    ←  任一列按显示精度非 0（当期 0.0% 但 LP 0.1%、或 vs LP 10bp）即返回 1（保留）
    ←  不改占比口径与分母：隐藏行金额仍留在分母，组内显示行合计略低于 100%
```

### 3.2 Top4 行筛选机制

每个表格视觉对象配置两条视觉级筛选器（以 Sales 表格 1 为例）：

| 筛选器                          | 条件   | 作用                                                                 |
| ------------------------------- | ------ | -------------------------------------------------------------------- |
| Top Size Sales Category Rank    | 为 1   | 固定显示 Top1 ax_class 的行（表格 2 为 2，依次类推）                 |
| Top Size Sales SLS Amt% Value   | 不为空 | 仅显示 This Period 有销售数据的 ax_class + size category + size 组合 |
| Top Size Sales Row IsVisible | 为 1 | 三列联合判定隐藏：当期 / LP 占比均显示 0.0% 且 vs LP 显示 0bp 才隐藏（阈值 0.0005 / 0.00005；当期 0.0% 但 LP 0.1%、或 vs LP 非 0bp 的行保留） |

（Inventory 表格对应使用 Top Size Inventory Category Rank、Top Size Inventory EOH Amt% Value 与 Top Size Inventory Row IsVisible）

Rank 度量值在 ax_class / size category / size 任意层级行均返回所属 ax_class 的排名：表格行字段为层级展开时，ax_class 筛选在 size category 行与 size 行上依然存在，`SELECTEDVALUE(ax_class)` 逐行可取值，保证 size 行同样被正确筛选。

### 3.3 占比口径分母层级

分母 = 该 ax_class + size category 层级：分母计算中 `REMOVEFILTERS(sku_size)` 仅移除 size 行筛选，保留 ax_class / size category 行筛选与外部切片器（Platform / Store Name / Division）筛选，分母与分子处于同一时间范围。

**LP 分母额外限定可见 size 集合**（2026-10-15 业务确认）：上期占比的分母在分组层级汇总后，仅统计「This Period 有金额的 size」（判定与视觉级「Value 不为空」筛选器一致）——当期空、上期有值行的上期金额不进入 LP 分母，使 LP 占比基数与当期占比同为显示行汇总，vs LP 差值两期基于同一尺码集合；当期占比无需同款限定（空行当期金额为 0，全量汇总与显示行汇总数值恒等）。

**LP 商品维度按 product_type 上年同季**：LP 分子与分母在各自 CALCULATE 内移除 `Slicer_Product_Type`，再以 `product_type_prev IN` 切片器选中值过滤；行维度（ax_class / sku_size_category / sku_size）不含 product_type，事实表列上不存在行级筛选，因此只需移除切片器一层。可见 size 集合仍用 This Period 判定，不受映射影响（见 §3.6）。

### 3.4 度量值命名与组织

- 命名规则：模块前缀 `Top Size` + 视图（Sales / Inventory）+ 指标名 + 层次后缀（Rank / Value / Display）
- Display Folder：`Top Size Sales Performance\Rank`、`Top Size Sales Performance\Base Metrics`、`Top Size Sales Performance\Formatting`
- 度量值统一存放于 `_Measures` 隐藏表（与看板既有组织方式一致）

### 3.5 行排序机制（排序键编码）

表格视觉对象仅支持单键排序（点击列标题按该列升/降序），两级行排序规则通过排序键度量编码为一个整数，表格按该键升序排序：

| 层级          | 规则                                                                                              | 编码贡献                        |
| ------------- | ------------------------------------------------------------------------------------------------- | ------------------------------- |
| L1 分组顺序   | 按 ax_class + size category 粒度分组当期金额（SLS Amt Value / EOH Amt Value 上卷至分组粒度）降序；金额相同时按 sku_size_category 升序决胜 | 分组排名 × 1,000,000           |
| L2 组内顺序   | 按 size_rank 升序（事实表取数新增列，业务尺码序——XXS → XS → … / 0 → 1 → 2 …）；size_rank 为空的行排在分组最后（空值垫底） | size_rank 值（空值哨兵 999,999） |

排序键 = L1 + L2，升序排序后行序为：分组按当期金额降序（金额大的分组在前，金额相同按 sku_size_category 字母序决胜），每个分组组内 size 行按 size_rank 升序（业务尺码序）。

**v1.3 变更背景**：v1.2 使用 RANKX 嵌套 tiebreaker 实现决胜键，但 tiebreaker 依赖上下文导致 rank 显示值波动（视觉级筛选器上下文与表格显示上下文不一致）。v1.3 改用 RANK() + ORDERBY 多键排序，RANK() 通过 ORDERBY 中的列值自动匹配当前行，跨上下文一致，彻底解决 rank 显示值波动问题，且代码更简洁。

**size_rank 来源与空值边界**：取数 SQL `LEFT JOIN dim_t00_size_category_mapping`（按 (sku_size, sku_size_category) 分组取 MIN(rank)）——未命中映射表的尺码为 NULL，排序键以 999,999 哨兵值垫底（组内最后）；多个空 rank 行之间共享哨兵值、相对顺序不确定（属映射表未覆盖的异常数据，建议补映射）。size_rank 取值需 < 1,000,000（超出需调大编码系数）。

**候选上下文净化（L1 分组候选）**：视觉级度量筛选器（Rank = N）生效后落地为对行组合的跨列组合筛选，单列 ALL/REMOVEFILTERS 无法清除，会污染候选迭代——曾致当前行自身的分组候选在 RANKX 迭代阶段取 BLANK（FILTER 物化阶段非空、两阶段不一致），名次虚增。修复模式：候选值用 REMOVEFILTERS(三列组合) 清除行筛选与复合筛选（保留 Division/Platform/Store 外部筛选）+ TREATAS 重建候选 (ax_class, 分组) 二元组，一次计算物化为 [@GroupValue] 列，FILTER 与 RANKX 共用物化值，消除两阶段不一致。（v1.0 的组内占比候选迭代块已随 L3 改 size_rank 直接取值整体移除，净化机制仅剩分组候选一处。）

**L1 分组排名说明**（分组金额 = SLS Amt Value / EOH Amt Value 上卷至 ax_class + sku_size_category 粒度，同分组所有行共享）。
示例：

| 分组 (sku_size_category) | 分组当期金额 | L1 分组排名（金额降序） | 排序键区间     |
| ------------------------ | ------------ | ----------------------- | -------------- |
| 字母尺码 (XS-XXL)        | ¥800,000     | 2                       | 2,000,001 起   |
| 数字尺码 (00-18)         | ¥150,000     | 3                       | 3,000,001 起   |
| Knit                     | ¥900,000     | 1                       | 1,000,001 起   |

- 分组先后由分组金额降序决定（Knit 金额最大排第 1，字母/数字尺码不再有固定优先层）；金额相同时按 sku_size_category 升序决胜
- 组内行序按 size_rank 升序（业务尺码序），与金额 / 占比无关

### 3.6 LP 基线的 product_type 上年同季映射

LP 类指标（LP SLS Amt% / LP EOH Amt%）的商品维度基线改为 product_type 上年同季：选中值在 CALCULATE 之外捕获，LP 分子与分母均移除 `Slicer_Product_Type` 后按 `product_type_prev IN 选中值` 过滤。

| 项目 | 处理 |
| --- | --- |
| 筛选来源 | 行维度为 ax_class / sku_size_category / sku_size（均不含 product_type），事实表 `product_type` 只受全局切片器经 1:N 传导的单一筛选 |
| 选中值 | `VALUES('Slicer_Product_Type'[product_type])` 在所有 CALCULATE 之外捕获；未选（全选）= 全表值，与全选行为一致 |
| 分子 | 当前行分组（ax_class + size category + size）的 Last Period 金额，按 prev 选中值过滤 |
| 分母 | 与 This 侧同层级（ax_class + size category），保留 LP 可见 size 集合限定，按 prev 选中值过滤 |
| 库存侧 | LP 快照库存同口径（inv 表 product_type 同受切片器传导）；可见 size 集合仍取 This 快照日 |
| 边界 | 切片器未选（全选）时 LP 只含 prev 落在切片器值域的行，属待业务确认事项 §3 范围 |

This 侧指标、Top4 排名与可见 size 判定均不变。

---

## 4. 度量值实现

### 4.1 Top Size Sales Category Rank（Sales Top4 排名）

```dax
Top Size Sales Category Rank =
// ========================================
// 度量值: Top Size Sales Category Rank
// 中文名: Sales 板块 ax_class（英文品类）Top4 排名
// Display Folder: Top Size Sales Performance\Rank
// 用途: 计算当前行所属 ax_class 按 This Period sum(net_sales_amt) 的降序排名，
//       用于 Sales 表格视觉级筛选器固定 Top1~Top4 ax_class
//       金额相同时按 ax_class 升序决胜，排名唯一
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
// 口径: date + Platform + Store Name + Division 筛选组合下，
//       按 ax_class 粒度 This Period sum(net_sales_amt) 降序排名
// 说明: 排名基于 ax_class 粒度金额（非当前行金额），size category / size 层级行
//       返回所属 ax_class 的排名；空白/空字符/本期无销售的 ax_class 不参与排名
// 空白/空字符排除: ax_class 同时存在 NULL 与空字符 ""，空字符非 BLANK、金额最大，
//       NOT ISBLANK 无法排除（会占据排名 1）；视觉级 ax_class 筛选器会被候选集的
//       ALL(ax_class) 移除而失效，故必须在度量值内部用 LEN(TRIM()) > 0 排除
// 决胜键: 金额相同时按 ax_class 升序（字母序）决胜，确保排名唯一
// 实现: 使用 RANK() + ORDERBY 多键排序（v1.3），替代 v1.2 的 RANKX 嵌套 tiebreaker，
//       解决 tiebreaker 跨上下文不一致导致 rank 显示值波动的问题
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 当前行所属 ax_class（层级展开下 ax_class 筛选在任意层级行均存在）──
VAR __CurrentAxClass = SELECTEDVALUE('s02_trade_sku_data_d'[ax_class])

// ── 候选表：全部有效 ax_class 及其 This Period 销售金额（ax_class 粒度）──
// 有效 = 非空白且非空字符（LEN(TRIM()) > 0 同时排除 NULL、""、纯空格）
// ALL(ax_class) 仅移除 ax_class 列筛选；Platform / Store Name / Division 等外部筛选保留
// 关键：ALL(sku_size_category, sku_size) 必须显式移除表格行残留的尺码筛选，
//       否则每个候选 ax_class 的金额被限制在当前行尺码内，口径不一致
VAR __RankingTable =
    ADDCOLUMNS(
        FILTER(
            ALL('s02_trade_sku_data_d'[ax_class]),
            NOT ISBLANK('s02_trade_sku_data_d'[ax_class])
                && LEN(TRIM('s02_trade_sku_data_d'[ax_class])) > 0
        ),
        "@Amt",
            CALCULATE(
                SUM('s02_trade_sku_data_d'[net_sales_amt]),
                ALL('s02_trade_sku_data_d'[sku_size_category], 's02_trade_sku_data_d'[sku_size]),
                's02_trade_sku_data_d'[dt] >= __PeriodMin,
                's02_trade_sku_data_d'[dt] <= __PeriodMax
            )
    )

// ── 用 RANK() 排名：金额降序 + ax_class 升序决胜 ──
// RANK() 通过 ORDERBY 中的列值自动匹配当前行，跨上下文一致
// （视觉级筛选器上下文与表格显示上下文返回相同 rank 值）
VAR __Rank =
    RANK(
        DENSE,                          // 并列处理（金额+ax_class 组合唯一，实际无并列）
        __RankingTable,                 // relation：候选表（已物化）
        ORDERBY(
            [@Amt], DESC,               // 第一排序键：金额降序
            's02_trade_sku_data_d'[ax_class], ASC  // 第二排序键：ax_class 升序决胜
        )
    )

// 空白/空字符 ax_class 行返回 BLANK（被 Rank = N 视觉级筛选器排除），真实 ax_class 排名从 1 起
RETURN
    IF(
        NOT ISBLANK(__CurrentAxClass)
            && LEN(TRIM(__CurrentAxClass)) > 0,
        __Rank
    )
```

### 4.2 Top Size Inventory Category Rank（Inventory Top4 排名）

```dax
Top Size Inventory Category Rank =
// ========================================
// 度量值: Top Size Inventory Category Rank
// 中文名: Inventory 板块 ax_class（英文品类）Top4 排名
// Display Folder: Top Size Sales Performance\Rank
// 用途: 计算当前行所属 ax_class 按 This Period 最后一天 sum(msrp_inv_amt) 的降序排名，
//       用于 Inventory 表格视觉级筛选器固定 Top1~Top4 ax_class
//       金额相同时按 ax_class 升序决胜，排名唯一
// 依赖: Slicer_Time_Frame_Max_This[TimeFrame_Min] / [TimeFrame_Max]
// 口径: date + Division 筛选组合下，按 ax_class 粒度 This Period 最后一天
//       sum(msrp_inv_amt) 降序排名（期末时点数）
// 说明: inv 表无 platform / shop_name 字段，排名不受渠道筛选影响（口径限制见注意事项 1）
//       空白/空字符 ax_class 在度量值内部排除（LEN(TRIM()) > 0，机制同 Sales Rank）
// 决胜键: 金额相同时按 ax_class 升序（字母序）决胜，确保排名唯一
// 实现: 使用 RANK() + ORDERBY 多键排序（v1.3），替代 v1.2 的 RANKX 嵌套 tiebreaker，
//       解决 tiebreaker 跨上下文不一致导致 rank 显示值波动的问题
// ========================================

// ── End Period 时间范围（期末时点类）──
VAR __EndPeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Min])
VAR __EndPeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 当前行所属 ax_class ──
VAR __CurrentAxClass = SELECTEDVALUE('s02_inventory_stock_sales_detail_d'[ax_class])

// ── 候选表：全部有效 ax_class 及其期末快照日库存金额（ax_class 粒度）──
// 有效 = 非空白且非空字符（LEN(TRIM()) > 0；视觉级 ax_class 筛选器会被 ALL(ax_class) 移除而无效）
// 关键：ALL(sku_size_category, sku_size) 移除表格行残留的尺码筛选，保证候选金额口径一致
VAR __RankingTable =
    ADDCOLUMNS(
        FILTER(
            ALL('s02_inventory_stock_sales_detail_d'[ax_class]),
            NOT ISBLANK('s02_inventory_stock_sales_detail_d'[ax_class])
                && LEN(TRIM('s02_inventory_stock_sales_detail_d'[ax_class])) > 0
        ),
        "@Amt",
            CALCULATE(
                SUM('s02_inventory_stock_sales_detail_d'[msrp_inv_amt]),
                ALL('s02_inventory_stock_sales_detail_d'[sku_size_category], 's02_inventory_stock_sales_detail_d'[sku_size]),
                's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate
            )
    )

// ── 用 RANK() 排名：金额降序 + ax_class 升序决胜 ──
// RANK() 通过 ORDERBY 中的列值自动匹配当前行，跨上下文一致
VAR __Rank =
    RANK(
        DENSE,
        __RankingTable,
        ORDERBY(
            [@Amt], DESC,
            's02_inventory_stock_sales_detail_d'[ax_class], ASC
        )
    )

// 空白/空字符 ax_class 行返回 BLANK（被 Rank = N 视觉级筛选器排除），真实 ax_class 排名从 1 起
RETURN
    IF(
        NOT ISBLANK(__CurrentAxClass)
            && LEN(TRIM(__CurrentAxClass)) > 0,
        __Rank
    )
```

### 4.3 Top Size Sales SLS Amt% Value（This Period 销售金额占比）

```dax
Top Size Sales SLS Amt% Value =
// ========================================
// 度量值: Top Size Sales SLS Amt% Value
// 中文名: 销售金额占比（This Period）
// Display Folder: Top Size Sales Performance\Base Metrics
// 用途: 该 size 占所属 ax_class + size category 的销售金额比例（This Period 区间）
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
// 口径: 分子：该 ax_class + size category + size 下 sum(net_sales_amt)；
//       分母：该 ax_class + size category 下 sum(net_sales_amt)
// 数据底表: s02_trade_sku_data_d
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 分子：当前行（ax_class + size category + size）This Period 净销售金额 ──
VAR __Numerator =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

// ── 分母：该 ax_class + size category 层级 This Period 净销售金额 ──
// REMOVEFILTERS(sku_size) 移除 size 行筛选，保留 ax_class / size category 筛选与外部切片器筛选
VAR __Denominator =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        REMOVEFILTERS('s02_trade_sku_data_d'[sku_size]),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

RETURN
    DIVIDE(__Numerator, __Denominator)
```

### 4.4 Top Size Sales LP SLS Amt% Value（Last Period 销售金额占比）

```dax
Top Size Sales LP SLS Amt% Value =
// ========================================
// 度量值: Top Size Sales LP SLS Amt% Value
// 中文名: 销售金额占比（Last Period）
// Display Folder: Top Size Sales Performance\Base Metrics
// 用途: 该 size 占所属 ax_class + size category 的销售金额比例（Last Period 区间）
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       Slicer_Time_Frame_Min_Last[TimeFrame_Min] / Slicer_Time_Frame_Max_Last[TimeFrame_Max]
// 口径: 分子：该 ax_class + size category + size 下 sum(net_sales_amt)（Last Period）；
//       分母：该 ax_class + size category 下 sum(net_sales_amt)（Last Period），
//             且仅汇总「This Period 有销售金额的 size」（可见 size 集合）
// 说明: LP 分母限定可见 size 集合（2026-10-15 业务确认）——当期空 size（当期无销售、
//       上期有值的行）的上期金额不进入分母，LP 占比基数与当期占比同为显示行汇总，
//       vs LP 差值两期基于同一尺码集合；当期占比无需同款限定（空行当期金额为 0，
//       全量汇总与显示行汇总数值相同）
// 映射: LP 基线商品维度 = product_type 上年同季——分子 / 分母均移除
//       Slicer_Product_Type 后按 product_type_prev IN 选中值过滤；
//       This 侧可见 size 判定不变
// 数据底表: s02_trade_sku_data_d
// ========================================

// ── This Period 时间区间（可见 size 判定用）──
VAR __PeriodMin_This = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax_This = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── Last Period 时间区间 ──
VAR __PeriodMin_LY = SELECTEDVALUE(Slicer_Time_Frame_Min_Last[TimeFrame_Min])
VAR __PeriodMax_LY = SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Max])

// ── product_type 上年同季：必须在移除筛选【之前】捕获选中值 ──
VAR __SelectedPTSlicer = VALUES('Slicer_Product_Type'[product_type])
VAR __PrevFilterLP =
    FILTER(
        ALL('s02_trade_sku_data_d'[product_type_prev]),
        's02_trade_sku_data_d'[product_type_prev] IN __SelectedPTSlicer
    )

// ── 可见 size 集合：该分组内 This Period 有销售金额的 size ──
// 判定与视觉级「SLS Amt% Value 不为空」筛选器一致（占比非空 ⟺ 当期分子非空）；
// REMOVEFILTERS(sku_size) 使 VALUES 取分组内全部 size，逐 size 计算当期金额后过滤
VAR __VisibleSizes =
    CALCULATETABLE(
        FILTER(
            VALUES('s02_trade_sku_data_d'[sku_size]),
            NOT ISBLANK(
                CALCULATE(
                    SUM('s02_trade_sku_data_d'[net_sales_amt]),
                    's02_trade_sku_data_d'[dt] >= __PeriodMin_This,
                    's02_trade_sku_data_d'[dt] <= __PeriodMax_This
                )
            )
        ),
        REMOVEFILTERS('s02_trade_sku_data_d'[sku_size])
    )

// ── 分子：当前行（ax_class + size category + size）Last Period 净销售金额 ──
VAR __Numerator =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilterLP,
        's02_trade_sku_data_d'[dt] >= __PeriodMin_LY,
        's02_trade_sku_data_d'[dt] <= __PeriodMax_LY
    )

// ── 分母：可见 size 集合的 Last Period 净销售金额（ax_class + size category 层级）──
// REMOVEFILTERS(sku_size) 上卷至分组层级后，按 __VisibleSizes 限定 size 范围
VAR __Denominator =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        REMOVEFILTERS('s02_trade_sku_data_d'[sku_size]),
        __VisibleSizes,
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilterLP,
        's02_trade_sku_data_d'[dt] >= __PeriodMin_LY,
        's02_trade_sku_data_d'[dt] <= __PeriodMax_LY
    )

RETURN
    DIVIDE(__Numerator, __Denominator)
```

### 4.5 Top Size Sales SLS Amt% vs LP Value（差值）

```dax
Top Size Sales SLS Amt% vs LP Value =
// ========================================
// 度量值: Top Size Sales SLS Amt% vs LP Value
// 中文名: 销售金额占比 vs LP（差值）
// Display Folder: Top Size Sales Performance\Base Metrics
// 用途: this period - last period 占比差值（原始小数，×10000 转 bp 在 Display 层实现）
// 依赖: [Top Size Sales SLS Amt% Value], [Top Size Sales LP SLS Amt% Value]
// 口径: this period - last period（差值，bp 指标）
// 边界: 任一期为 BLANK 时返回 BLANK，避免单侧缺失产生失真差值
// ========================================
    VAR __ThisPct = [Top Size Sales SLS Amt% Value]
    VAR __LastPct = [Top Size Sales LP SLS Amt% Value]

    RETURN
        IF(
            ISBLANK(__ThisPct) || ISBLANK(__LastPct),
            BLANK(),
            __ThisPct - __LastPct
        )
```

### 4.6 Top Size Inventory EOH Amt% Value（This Period 期末库存金额占比）

```dax
Top Size Inventory EOH Amt% Value =
// ========================================
// 度量值: Top Size Inventory EOH Amt% Value
// 中文名: 期末库存金额占比（This Period）
// Display Folder: Top Size Sales Performance\Base Metrics
// 用途: 该 size 占所属 ax_class + size category 的期末库存金额比例（时点数）
// 依赖: Slicer_Time_Frame_Max_This[TimeFrame_Min] / [TimeFrame_Max]
// 口径: 分子：该 ax_class + size category + size 下 sum(msrp_inv_amt)；
//       分母：该 ax_class + size category 下 sum(msrp_inv_amt)；
//       时间范围看 this period 最后一天（实现为 end period 范围内最后一个快照日）
// 数据底表: s02_inventory_stock_sales_detail_d
// 说明: inv 表无 platform / shop_name 字段，指标不受渠道筛选影响（口径限制见注意事项 1）
// ========================================

// ── End Period 时间范围（期末时点类）──
VAR __EndPeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Min])
VAR __EndPeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 分子：当前行（ax_class + size category + size）期末库存金额 ──
VAR __Numerator =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d'[msrp_inv_amt]),
        's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate
    )

// ── 分母：该 ax_class + size category 层级期末库存金额 ──
// REMOVEFILTERS(sku_size) 移除 size 行筛选，保留 ax_class / size category 筛选与 Division 筛选
VAR __Denominator =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d'[msrp_inv_amt]),
        REMOVEFILTERS('s02_inventory_stock_sales_detail_d'[sku_size]),
        's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate
    )

RETURN
    DIVIDE(__Numerator, __Denominator)
```

### 4.7 Top Size Inventory LP EOH Amt% Value（Last Period 期末库存金额占比）

```dax
Top Size Inventory LP EOH Amt% Value =
// ========================================
// 度量值: Top Size Inventory LP EOH Amt% Value
// 中文名: 期末库存金额占比（Last Period）
// Display Folder: Top Size Sales Performance\Base Metrics
// 用途: 该 size 占所属 ax_class + size category 的期末库存金额比例（时点数）
// 依赖: Slicer_Time_Frame_Max_This[TimeFrame_Min] / [TimeFrame_Max]
//       Slicer_Time_Frame_Max_Last[TimeFrame_Min] / [TimeFrame_Max]
// 口径: 分子：该 ax_class + size category + size 下 sum(msrp_inv_amt)（Last Period 最后一天）；
//       分母：该 ax_class + size category 下 sum(msrp_inv_amt)（Last Period 最后一天），
//             且仅汇总「This Period 有库存金额的 size」（可见 size 集合）
// 说明: LP 分母限定可见 size 集合（2026-10-15 业务确认，机制同 Sales LP 占比）；
//       当期空 size（当期无快照、上期有值的行）的上期金额不进入分母
// 映射: LP 基线商品维度 = product_type 上年同季——分子 / 分母均移除
//       Slicer_Product_Type 后按 product_type_prev IN 选中值过滤；
//       This 侧可见 size 判定不变
// 数据底表: s02_inventory_stock_sales_detail_d
// ========================================

// ── End Period（This）时间范围与快照日（可见 size 判定用）──
VAR __EndPeriodMin_This = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Min])
VAR __EndPeriodMax_This = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])
// ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate_This = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期（LY）：end period LY 最后一天 = Max_Last 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate_LY = SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Max])

// ── End Period LP 时间范围（期末时点类）──
VAR __EndPeriodMin_LY = SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Min])
VAR __EndPeriodMax_LY = SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Max])

// ── product_type 上年同季：必须在移除筛选【之前】捕获选中值 ──
VAR __SelectedPTSlicer = VALUES('Slicer_Product_Type'[product_type])
VAR __PrevFilterLP =
    FILTER(
        ALL('s02_inventory_stock_sales_detail_d'[product_type_prev]),
        's02_inventory_stock_sales_detail_d'[product_type_prev] IN __SelectedPTSlicer
    )

// ── 可见 size 集合：该分组内 This Period 快照日有库存金额的 size ──
// 判定与视觉级「EOH Amt% Value 不为空」筛选器一致
VAR __VisibleSizes =
    CALCULATETABLE(
        FILTER(
            VALUES('s02_inventory_stock_sales_detail_d'[sku_size]),
            NOT ISBLANK(
                CALCULATE(
                    SUM('s02_inventory_stock_sales_detail_d'[msrp_inv_amt]),
                    's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate_This
                )
            )
        ),
        REMOVEFILTERS('s02_inventory_stock_sales_detail_d'[sku_size])
    )

// ── 分子：当前行（ax_class + size category + size）Last Period 期末库存金额 ──
VAR __Numerator =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d'[msrp_inv_amt]),
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilterLP,
        's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate_LY
    )

// ── 分母：可见 size 集合的 Last Period 期末库存金额（ax_class + size category 层级）──
VAR __Denominator =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d'[msrp_inv_amt]),
        REMOVEFILTERS('s02_inventory_stock_sales_detail_d'[sku_size]),
        __VisibleSizes,
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilterLP,
        's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate_LY
    )

RETURN
    DIVIDE(__Numerator, __Denominator)
```

### 4.8 Top Size Inventory EOH Amt% vs LP Value（差值）

```dax
Top Size Inventory EOH Amt% vs LP Value =
// ========================================
// 度量值: Top Size Inventory EOH Amt% vs LP Value
// 中文名: 期末库存金额占比 vs LP（差值）
// Display Folder: Top Size Sales Performance\Base Metrics
// 用途: this period - last period 占比差值（原始小数，×10000 转 bp 在 Display 层实现）
// 依赖: [Top Size Inventory EOH Amt% Value], [Top Size Inventory LP EOH Amt% Value]
// 口径: this period - last period（差值，bp 指标）
// 边界: 任一期为 BLANK 时返回 BLANK，避免单侧缺失产生失真差值
// ========================================
    VAR __ThisPct = [Top Size Inventory EOH Amt% Value]
    VAR __LastPct = [Top Size Inventory LP EOH Amt% Value]

    RETURN
        IF(
            ISBLANK(__ThisPct) || ISBLANK(__LastPct),
            BLANK(),
            __ThisPct - __LastPct
        )
```

### 4.9 Top Size Sales SLS Amt% Display

```dax
Top Size Sales SLS Amt% Display =
// ========================================
// 度量值: Top Size Sales SLS Amt% Display
// 中文名: 销售金额占比（This Period）显示
// Display Folder: Top Size Sales Performance\Formatting
// 用途: percent_1dp 格式化（百分比保留 1 位小数，不含正号）；BLANK 显示 "-"
// 依赖: [Top Size Sales SLS Amt% Value]
// ========================================
    VAR __Value = [Top Size Sales SLS Amt% Value]
    RETURN
        IF(
            ISBLANK(__Value),
            "-",
            FORMAT(__Value, "#,##0.0%")
        )
```

### 4.10 Top Size Sales LP SLS Amt% Display

```dax
Top Size Sales LP SLS Amt% Display =
// ========================================
// 度量值: Top Size Sales LP SLS Amt% Display
// 中文名: 销售金额占比（Last Period）显示
// Display Folder: Top Size Sales Performance\Formatting
// 用途: percent_1dp 格式化（百分比保留 1 位小数，不含正号）；BLANK 显示 "-"
// 依赖: [Top Size Sales LP SLS Amt% Value]
// ========================================
    VAR __Value = [Top Size Sales LP SLS Amt% Value]
    RETURN
        IF(
            ISBLANK(__Value),
            "-",
            FORMAT(__Value, "#,##0.0%")
        )
```

### 4.11 Top Size Sales SLS Amt% vs LP Display

```dax
Top Size Sales SLS Amt% vs LP Display =
// ========================================
// 度量值: Top Size Sales SLS Amt% vs LP Display
// 中文名: 销售金额占比 vs LP 显示
// Display Folder: Top Size Sales Performance\Formatting
// 用途: integer_bp 格式化：值 ×10000 转 bp，不含正号，含负号，零值 0bp；BLANK 显示 "-"
// 依赖: [Top Size Sales SLS Amt% vs LP Value]
// 数据格式: #,##0bp;-#,##0bp;0bp
// ========================================
    VAR __Value = [Top Size Sales SLS Amt% vs LP Value]
    RETURN
        IF(
            ISBLANK(__Value),
            "-",
            FORMAT(__Value * 10000, "#,##0") & "bp"   // 负数自带负号，零值 0bp
        )
```

### 4.12 Top Size Inventory EOH Amt% Display

```dax
Top Size Inventory EOH Amt% Display =
// ========================================
// 度量值: Top Size Inventory EOH Amt% Display
// 中文名: 期末库存金额占比（This Period）显示
// Display Folder: Top Size Sales Performance\Formatting
// 用途: percent_1dp 格式化（百分比保留 1 位小数，不含正号）；BLANK 显示 "-"
// 依赖: [Top Size Inventory EOH Amt% Value]
// ========================================
    VAR __Value = [Top Size Inventory EOH Amt% Value]
    RETURN
        IF(
            ISBLANK(__Value),
            "-",
            FORMAT(__Value, "#,##0.0%")
        )
```

### 4.13 Top Size Inventory LP EOH Amt% Display

```dax
Top Size Inventory LP EOH Amt% Display =
// ========================================
// 度量值: Top Size Inventory LP EOH Amt% Display
// 中文名: 期末库存金额占比（Last Period）显示
// Display Folder: Top Size Sales Performance\Formatting
// 用途: percent_1dp 格式化（百分比保留 1 位小数，不含正号）；BLANK 显示 "-"
// 依赖: [Top Size Inventory LP EOH Amt% Value]
// ========================================
    VAR __Value = [Top Size Inventory LP EOH Amt% Value]
    RETURN
        IF(
            ISBLANK(__Value),
            "-",
            FORMAT(__Value, "#,##0.0%")
        )
```

### 4.14 Top Size Inventory EOH Amt% vs LP Display

```dax
Top Size Inventory EOH Amt% vs LP Display =
// ========================================
// 度量值: Top Size Inventory EOH Amt% vs LP Display
// 中文名: 期末库存金额占比 vs LP 显示
// Display Folder: Top Size Sales Performance\Formatting
// 用途: integer_bp 格式化：值 ×10000 转 bp，不含正号，含负号，零值 0bp；BLANK 显示 "-"
// 依赖: [Top Size Inventory EOH Amt% vs LP Value]
// 数据格式: #,##0bp;-#,##0bp;0bp
// ========================================
    VAR __Value = [Top Size Inventory EOH Amt% vs LP Value]
    RETURN
        IF(
            ISBLANK(__Value),
            "-",
            FORMAT(__Value * 10000, "#,##0") & "bp"   // 负数自带负号，零值 0bp
        )
```

### 4.15 Top Size Sales SLS Amt Value（当期净销售金额）

```dax
Top Size Sales SLS Amt Value =
// ========================================
// 度量值: Top Size Sales SLS Amt Value
// 中文名: 当期净销售金额
// Display Folder: Top Size Sales Performance\Base Metrics
// 用途: 当前行（ax_class + size category + size）This Period 净销售金额具体值，
//       用于行排序键的分组金额计算与交叉验证（如需表格展示可另配 Display 度量）
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
// 口径: This Period 区间 sum(net_sales_amt)
// 数据底表: s02_trade_sku_data_d
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

RETURN
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )
```

### 4.16 Top Size Inventory EOH Amt Value（当期期末库存金额）

```dax
Top Size Inventory EOH Amt Value =
// ========================================
// 度量值: Top Size Inventory EOH Amt Value
// 中文名: 当期期末库存金额
// Display Folder: Top Size Sales Performance\Base Metrics
// 用途: 当前行（ax_class + size category + size）This Period 最后一天期末库存金额具体值
//       （时点数），用于行排序键的分组金额计算与交叉验证
// 依赖: Slicer_Time_Frame_Max_This[TimeFrame_Min] / [TimeFrame_Max]
// 口径: 时间范围看 this period 最后一天；sum(msrp_inv_amt)
// 数据底表: s02_inventory_stock_sales_detail_d
// 说明: inv 表无 platform / shop_name 字段，不受渠道筛选影响（口径限制见注意事项 1）
// ========================================

// ── End Period 时间范围（期末时点类）──
VAR __EndPeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Min])
VAR __EndPeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

RETURN
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d'[msrp_inv_amt]),
        's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate
    )
```

### 4.17 Top Size Sales Sort Key（Sales 表格行排序键）

```dax
Top Size Sales Sort Key =
// ========================================
// 度量值: Top Size Sales Sort Key
// 中文名: Sales 表格行排序键
// Display Folder: Top Size Sales Performance\Rank
// 用途: Sales 表格行排序键（升序），表格视觉对象仅支持单键排序，
//       将两级排序规则编码为一个整数键（v1.2）：
//   L1 分组顺序：按分组（ax_class + size category 粒度）当期销售金额
//             （SLS Amt Value 上卷分组粒度）降序；金额相同时按 sku_size_category 升序决胜
//   L2 组内顺序：按 size_rank 升序（事实表取数新增列，业务尺码序——
//             不再按指标值排序）；size_rank 为空的行垫底组内最后
// 依赖: [Top Size Sales SLS Amt Value]
// 使用: 拖入表格值区域，点击该列标题按升序排序（配置见 §7.1）
// 编码: Key = 分组排名 × 1,000,000 + size_rank 值（空值垫底哨兵 999,999）
//       （size_rank 取值需 < 1,000,000，超出需调大系数）
// 唯一性: sku_size 与 size_rank 一一对应（业务确认），组内排序键天然唯一、
//       无需并列决胜层；size_rank 为空的行共享哨兵值（组内序不确定，属映射未覆盖）
// 上下文净化: L1 分组候选值用 REMOVEFILTERS(三列组合) + TREATAS 重建候选二元组后一次计算物化为列
//       （视觉级度量筛选器落地为跨列组合筛选，单列 ALL/REMOVEFILTERS 清不掉，
//       曾致候选在 RANKX 迭代阶段取 BLANK、名次虚增，见注意事项 16）
// 决胜键: L1 分组金额相同时按 sku_size_category 升序（字母序）决胜
// ========================================

// ── 分组锚点：候选上下文重建所需（行上下文取值）──
VAR __AxClass = SELECTEDVALUE('s02_trade_sku_data_d'[ax_class])
VAR __SizeCategory = SELECTEDVALUE('s02_trade_sku_data_d'[sku_size_category])

// ── L1 分组金额：当前分组（ax_class + size category 粒度）当期销售金额 ──
// REMOVEFILTERS(三列组合) 清除行筛选与视觉级复合组合筛选，保留 Division/Platform/Store 外部筛选；
// TREATAS 重建 (ax_class, 分组) 后计算，与候选 @GroupValue 同口径
VAR __GroupValue =
    CALCULATE(
        [Top Size Sales SLS Amt Value],
        REMOVEFILTERS(
            's02_trade_sku_data_d'[ax_class],
            's02_trade_sku_data_d'[sku_size_category],
            's02_trade_sku_data_d'[sku_size]
        ),
        TREATAS(
            ROW(
                "AxClass", __AxClass,
                "SizeCategory", __SizeCategory
            ),
            's02_trade_sku_data_d'[ax_class],
            's02_trade_sku_data_d'[sku_size_category]
        )
    )

// ── L1 分组候选：当前 ax_class 内全部有效 sku_size_category 及其分组金额 ──
// 逐候选 REMOVEFILTERS(三列组合) + TREATAS 重建 (ax_class, 候选分组)，不依赖上下文转换，
// 候选值一次计算物化为 [@GroupValue] 列，消除 FILTER 与 RANKX 两阶段取值不一致
VAR __GroupCandidates =
    ADDCOLUMNS(
        FILTER(
            ALL('s02_trade_sku_data_d'[sku_size_category]),
            NOT ISBLANK('s02_trade_sku_data_d'[sku_size_category])
                && LEN(TRIM('s02_trade_sku_data_d'[sku_size_category])) > 0
        ),
        "@GroupValue",
            CALCULATE(
                [Top Size Sales SLS Amt Value],
                REMOVEFILTERS(
                    's02_trade_sku_data_d'[ax_class],
                    's02_trade_sku_data_d'[sku_size_category],
                    's02_trade_sku_data_d'[sku_size]
                ),
                TREATAS(
                    ROW(
                        "AxClass", __AxClass,
                        "SizeCategory", 's02_trade_sku_data_d'[sku_size_category]   // 行上下文候选分组
                    ),
                    's02_trade_sku_data_d'[ax_class],
                    's02_trade_sku_data_d'[sku_size_category]
                )
            )
    )

// ── L1 分组排名：按分组金额降序；金额相同时按 sku_size_category 升序决胜 ──
// 使用 RANK() + ORDERBY 多键排序（v1.3），替代 v1.2 的 RANKX 嵌套 tiebreaker，
// 跨上下文一致，且代码更简洁
VAR __GroupRank =
    RANK(
        DENSE,
        __GroupCandidates,
        ORDERBY(
            [@GroupValue], DESC,
            's02_trade_sku_data_d'[sku_size_category], ASC
        )
    )

// ── L2 组内顺序：size_rank 升序（业务尺码序，事实表取数新增列，直接取列值、无需候选排名迭代）──
// size_rank 来自 dim_t00_size_category_mapping 的 MIN(rank)（按 (sku_size, sku_size_category) 关联），
// 未命中映射表的尺码为 NULL → 999,999 哨兵值垫底组内最后
VAR __SizeRankValue =
    COALESCE(
        SELECTEDVALUE('s02_trade_sku_data_d'[size_rank]),
        999999
    )

RETURN
    __GroupRank * 1000000 + __SizeRankValue
```

### 4.18 Top Size Inventory Sort Key（Inventory 表格行排序键）

```dax
Top Size Inventory Sort Key =
// ========================================
// 度量值: Top Size Inventory Sort Key
// 中文名: Inventory 表格行排序键
// Display Folder: Top Size Sales Performance\Rank
// 用途: Inventory 表格行排序键（升序），编码规则与 Sales 排序键一致（v1.2）：
//   L1 分组顺序：按分组（ax_class + size category 粒度）当期期末库存金额
//             （EOH Amt Value 上卷分组粒度）降序；金额相同时按 sku_size_category 升序决胜
//   L2 组内顺序：按 size_rank 升序（事实表取数新增列，业务尺码序——
//             不再按指标值排序）；size_rank 为空的行垫底组内最后
// 依赖: [Top Size Inventory EOH Amt Value]
// 使用: 拖入表格值区域，点击该列标题按升序排序（配置见 §7.2）
// 编码: Key = 分组排名 × 1,000,000 + size_rank 值（空值垫底哨兵 999,999）
// 唯一性: sku_size 与 size_rank 一一对应（业务确认），组内排序键天然唯一、无需决胜层
// 上下文净化: 同 Sales 排序键（REMOVEFILTERS(三列组合) + TREATAS 重建候选二元组，见注意事项 16）
// 决胜键: L1 分组金额相同时按 sku_size_category 升序（字母序）决胜
// ========================================

// ── 分组锚点：候选上下文重建所需（行上下文取值）──
VAR __AxClass = SELECTEDVALUE('s02_inventory_stock_sales_detail_d'[ax_class])
VAR __SizeCategory = SELECTEDVALUE('s02_inventory_stock_sales_detail_d'[sku_size_category])

// ── L1 分组金额：当前分组（ax_class + size category 粒度）期末库存金额（时点数）──
// REMOVEFILTERS(三列组合) 清除行筛选与视觉级复合组合筛选，保留 Division 外部筛选
VAR __GroupValue =
    CALCULATE(
        [Top Size Inventory EOH Amt Value],
        REMOVEFILTERS(
            's02_inventory_stock_sales_detail_d'[ax_class],
            's02_inventory_stock_sales_detail_d'[sku_size_category],
            's02_inventory_stock_sales_detail_d'[sku_size]
        ),
        TREATAS(
            ROW(
                "AxClass", __AxClass,
                "SizeCategory", __SizeCategory
            ),
            's02_inventory_stock_sales_detail_d'[ax_class],
            's02_inventory_stock_sales_detail_d'[sku_size_category]
        )
    )

// ── L1 分组候选：当前 ax_class 内全部有效 sku_size_category 及其分组金额 ──
// 逐候选 REMOVEFILTERS(三列组合) + TREATAS 重建 (ax_class, 候选分组)，一次计算物化为 [@GroupValue]
VAR __GroupCandidates =
    ADDCOLUMNS(
        FILTER(
            ALL('s02_inventory_stock_sales_detail_d'[sku_size_category]),
            NOT ISBLANK('s02_inventory_stock_sales_detail_d'[sku_size_category])
                && LEN(TRIM('s02_inventory_stock_sales_detail_d'[sku_size_category])) > 0
        ),
        "@GroupValue",
            CALCULATE(
                [Top Size Inventory EOH Amt Value],
                REMOVEFILTERS(
                    's02_inventory_stock_sales_detail_d'[ax_class],
                    's02_inventory_stock_sales_detail_d'[sku_size_category],
                    's02_inventory_stock_sales_detail_d'[sku_size]
                ),
                TREATAS(
                    ROW(
                        "AxClass", __AxClass,
                        "SizeCategory", 's02_inventory_stock_sales_detail_d'[sku_size_category]   // 行上下文候选分组
                    ),
                    's02_inventory_stock_sales_detail_d'[ax_class],
                    's02_inventory_stock_sales_detail_d'[sku_size_category]
                )
            )
    )

// ── L1 分组排名：按分组金额降序；金额相同时按 sku_size_category 升序决胜 ──
// 使用 RANK() + ORDERBY 多键排序（v1.3），替代 v1.2 的 RANKX 嵌套 tiebreaker
VAR __GroupRank =
    RANK(
        DENSE,
        __GroupCandidates,
        ORDERBY(
            [@GroupValue], DESC,
            's02_inventory_stock_sales_detail_d'[sku_size_category], ASC
        )
    )

// ── L2 组内顺序：size_rank 升序（业务尺码序，事实表取数新增列，直接取列值、无需候选排名迭代）──
// 未命中映射表的尺码 size_rank 为 NULL → 999,999 哨兵值垫底组内最后
VAR __SizeRankValue =
    COALESCE(
        SELECTEDVALUE('s02_inventory_stock_sales_detail_d'[size_rank]),
        999999
    )

RETURN
    __GroupRank * 1000000 + __SizeRankValue
```

### 4.19 Top Size Sales IsEmpty（过滤整行为空值）

```dax
Top Size Sales IsEmpty = 
    IF(
        ISBLANK([Top Size Sales SLS Amt% Value]) &&
        ISBLANK([Top Size Sales LP SLS Amt% Value]) &&
        ISBLANK([Top Size Sales SLS Amt% vs LP Value]),
        0,
        1
    )
```

### 4.20 Top Size Inventory IsEmpty（过滤整行为空值）

```dax
Top Size Inventory IsEmpty = 
    IF(
        ISBLANK([Top Size Inventory EOH Amt% Value]) &&
        ISBLANK([Top Size Inventory LP EOH Amt% Value]) &&
        ISBLANK([Top Size Inventory EOH Amt% vs LP Value]),
        0,
        1
    )
```

### 4.21 Top Size Sales Row IsVisible（三列均显示 0 时隐藏）

```dax
Top Size Sales Row IsVisible =
// ========================================
// 度量值: Top Size Sales Row IsVisible
// 中文名: Sales 行可见性（三列按显示精度均为 0 时隐藏）
// Display Folder: Top Size Sales Performance\Rank
// 用途: 视觉级筛选辅助——「SLS Amt% / LP SLS Amt% / vs LP」三列按各自
//       显示精度全部为 0 时返回 0（隐藏），任一列显示非 0 返回 1（保留）；
//       用于 Sales 表格 1~4 末尾追加「IsVisible = 1」视觉级筛选器
// 命名: v1.6 由 Top Size Sales SLS Amt% IsVisible 改名（三列联合判定，
//       不再针对单列；判定逻辑与阈值未变）
// 依赖: [Top Size Sales SLS Amt% Value]
//       [Top Size Sales LP SLS Amt% Value]
//       [Top Size Sales SLS Amt% vs LP Value]
// 阈值: 占比列 1 位小数（#,##0.0%）→ 0.0005 = 0.05%（四舍五入后显示 0.0%）；
//       vs LP 列整数 bp（#,##0bp）→ 0.00005 = 0.5bp（×10000 后四舍五入显示 0bp）；
//       若占比列改为 0 位小数（#,##0%），占比阈值需改为 0.005（vs LP 阈值不变）
// 说明: 三列联合判定（v1.5）——修正 v1.4 误隐藏：
//       ① 当期显示 0.0% 但 LP 显示 0.1%（承载上期信息）→ 保留；
//       ② 当期与 LP 均显示 0.0% 但 vs LP 显示非 0bp（如 10bp）→ 保留；
//       ③ 仅三列分别显示 0.0% / 0.0% / 0bp 时才隐藏；
//       BLANK 按 0 参与判定（对应显示 "-"）；
//       ABS 处理：较大负占比（如退货 -5%）绝对值大，正常保留；
//       不改占比口径与分母：被隐藏行金额仍留在分组分母中，
//       故组内显示行占比合计会略低于 100%（差 = 被隐藏行真实占比之和）
// ========================================
    VAR __ThisPct = [Top Size Sales SLS Amt% Value]
    VAR __LastPct = [Top Size Sales LP SLS Amt% Value]
    VAR __Diff    = [Top Size Sales SLS Amt% vs LP Value]

    RETURN
        IF(
            COALESCE(ABS(__ThisPct), 0) < 0.0005 &&
            COALESCE(ABS(__LastPct), 0) < 0.0005 &&
            COALESCE(ABS(__Diff), 0)    < 0.00005,
            0,
            1
        )
```

### 4.22 Top Size Inventory Row IsVisible（三列均显示 0 时隐藏）

```dax
Top Size Inventory Row IsVisible =
// ========================================
// 度量值: Top Size Inventory Row IsVisible
// 中文名: Inventory 行可见性（三列按显示精度均为 0 时隐藏）
// Display Folder: Top Size Sales Performance\Rank
// 用途: 视觉级筛选辅助——「EOH Amt% / LP EOH Amt% / vs LP」三列按各自
//       显示精度全部为 0 时返回 0（隐藏），任一列显示非 0 返回 1（保留）；
//       用于 Inventory 表格 1~4 末尾追加「IsVisible = 1」视觉级筛选器
// 命名: v1.6 由 Top Size Inventory EOH Amt% IsVisible 改名（三列联合判定，
//       不再针对单列；判定逻辑与阈值未变）
// 依赖: [Top Size Inventory EOH Amt% Value]
//       [Top Size Inventory LP EOH Amt% Value]
//       [Top Size Inventory EOH Amt% vs LP Value]
// 阈值: 占比列 1 位小数（#,##0.0%）→ 0.0005 = 0.05%（四舍五入后显示 0.0%）；
//       vs LP 列整数 bp（#,##0bp）→ 0.00005 = 0.5bp（×10000 后四舍五入显示 0bp）；
//       若占比列改为 0 位小数（#,##0%），占比阈值需改为 0.005（vs LP 阈值不变）
// 说明: 三列联合判定（v1.5）——修正 v1.4 误隐藏：
//       ① 当期显示 0.0% 但 LP 显示 0.1% → 保留；
//       ② 当期与 LP 均显示 0.0% 但 vs LP 显示非 0bp（如 10bp）→ 保留；
//       ③ 仅三列分别显示 0.0% / 0.0% / 0bp 时才隐藏；
//       BLANK 按 0 参与判定（对应显示 "-"）；
//       库存占比为时点值通常非负，ABS 写法与 Sales 侧保持一致，
//       仅为统一处理极端负库存/调整值场景；
//       不改占比口径与分母：被隐藏行金额仍留在分组分母中，
//       故组内显示行占比合计会略低于 100%
// ========================================
    VAR __ThisPct = [Top Size Inventory EOH Amt% Value]
    VAR __LastPct = [Top Size Inventory LP EOH Amt% Value]
    VAR __Diff    = [Top Size Inventory EOH Amt% vs LP Value]

    RETURN
        IF(
            COALESCE(ABS(__ThisPct), 0) < 0.0005 &&
            COALESCE(ABS(__LastPct), 0) < 0.0005 &&
            COALESCE(ABS(__Diff), 0)    < 0.00005,
            0,
            1
        )
```

---

## 5. 度量值清单与 Display Folder

| 序号 | 度量值名称                                | Display Folder | 模型格式      | 用途                                                                             |
| ---- | ----------------------------------------- | -------------- | ------------- | -------------------------------------------------------------------------------- |
| 1    | Top Size Sales Category Rank              | Rank           | 整数          | Sales Top4 ax_class 排名（视觉级筛选器），金额相同按 ax_class 升序决胜             |
| 2    | Top Size Inventory Category Rank          | Rank           | 整数          | Inventory Top4 ax_class 排名（视觉级筛选器），金额相同按 ax_class 升序决胜         |
| 3    | Top Size Sales SLS Amt% Value             | Base Metrics   | 百分比 #,##0.0% | This Period 销售金额占比                                                         |
| 4    | Top Size Sales LP SLS Amt% Value          | Base Metrics   | 百分比 #,##0.0% | Last Period 销售金额占比                                                         |
| 5    | Top Size Sales SLS Amt% vs LP Value       | Base Metrics   | 小数          | 占比差值（bp 原值）                                                              |
| 6    | Top Size Inventory EOH Amt% Value         | Base Metrics   | 百分比 #,##0.0% | This Period 期末库存金额占比                                                     |
| 7    | Top Size Inventory LP EOH Amt% Value      | Base Metrics   | 百分比 #,##0.0% | Last Period 期末库存金额占比                                                     |
| 8    | Top Size Inventory EOH Amt% vs LP Value   | Base Metrics   | 小数          | 占比差值（bp 原值）                                                              |
| 9    | Top Size Sales SLS Amt% Display           | Formatting     | 文本          | SLS Amt% 格式化显示                                                              |
| 10   | Top Size Sales LP SLS Amt% Display        | Formatting     | 文本          | LP SLS Amt% 格式化显示                                                           |
| 11   | Top Size Sales SLS Amt% vs LP Display     | Formatting     | 文本          | vs LP 转 bp 显示（26bp / -80bp / 0bp）                                           |
| 12   | Top Size Inventory EOH Amt% Display       | Formatting     | 文本          | EOH Amt% 格式化显示                                                              |
| 13   | Top Size Inventory LP EOH Amt% Display    | Formatting     | 文本          | LP EOH Amt% 格式化显示                                                           |
| 14   | Top Size Inventory EOH Amt% vs LP Display | Formatting     | 文本          | vs LP 转 bp 显示（26bp / -80bp / 0bp）                                           |
| 15   | Top Size Sales SLS Amt Value              | Base Metrics   | 数值          | 当期净销售金额具体值（排序键分组金额 / 验证用）                                  |
| 16   | Top Size Inventory EOH Amt Value          | Base Metrics   | 数值          | 当期期末库存金额具体值（时点数，排序键分组金额 / 验证用）                        |
| 17   | Top Size Sales Sort Key                   | Rank           | 整数          | Sales 表格行排序键（分组金额降序 + sku_size_category 决胜，组内 size_rank 升序，空 rank 垫底）             |
| 18   | Top Size Inventory Sort Key               | Rank           | 整数          | Inventory 表格行排序键（规则同 Sales）                                           |
| 19   | Top Size Sales Row IsVisible              | Rank           | 整数（0/1）   | 视觉级筛选辅助：三列联合判定，当期 / LP 占比 < 0.0005 且 vs LP < 0.00005 才返回 0（Sales 表格 1~4） |
| 20   | Top Size Inventory Row IsVisible          | Rank           | 整数（0/1）   | 视觉级筛选辅助：三列联合判定，当期 / LP 占比 < 0.0005 且 vs LP < 0.00005 才返回 0（Inventory 表格 1~4）|

> 表格视觉对象值区域的绑定选择见 §7：占比两列绑定 Value（数值格式 + 数据条），vs LP 列绑定 Display（文本 bp 后缀）；Display 层全部输出，占比列如无需数据条可整体改绑 Display。

---

## 6. 血缘关系图

```
┌─────────────────────────────────────────────────────────────────────┐
│                        数据源层                                      │
│  s02_trade_sku_data_d（销售类，dt 日粒度）                            │
│  字段: dt, platform, shop_name, division, ax_class,                  │
│        sku_size_category, sku_size, size_rank, net_sales_amt          │
│        （net_sales_amt = ROUND(product_qty × sales_price, 6)；        │
│         size_rank = 映射表 MIN(rank) 业务尺码序）                     │
│  s02_inventory_stock_sales_detail_d（库存类，dt 日快照）              │
│  字段: dt, division, ax_class, sku_size_category, sku_size,          │
│        size_rank, msrp_inv_amt（无 platform / shop_name）             │
└──────────────────────────────┬──────────────────────────────────────┘
                               │ Platform / Store Name / Division
                               │ 一对多关联自动传递（无需 DAX）
                               ▼
┌─────────────────────────────────────────────────────────────────────┐
│                        度量值层                                      │
│                                                                     │
│  ┌─────────────────────────────┐  ┌─────────────────────────────┐   │
│  │ Top Size Sales              │  │ Top Size Inventory          │   │
│  │ Category Rank               │  │ Category Rank               │   │
│  │ (This Period 区间净销售排名) │  │ (This Period 期末库存排名)   │   │
│  └──────────────┬──────────────┘  └──────────────┬──────────────┘   │
│                 │ 视觉级筛选器 = 1~4              │                  │
│                 ▼                                 ▼                  │
│  ┌─────────────────────────────┐  ┌─────────────────────────────┐   │
│  │ SLS Amt% Value              │  │ EOH Amt% Value              │   │
│  │ LP SLS Amt% Value           │  │ LP EOH Amt% Value           │   │
│  │ SLS Amt% vs LP Value        │  │ EOH Amt% vs LP Value        │   │
│  │ SLS Amt Value / Sort Key    │  │ EOH Amt Value / Sort Key    │   │
│  │ (分子分母 + REMOVEFILTERS)   │  │ (期末快照日单日时点)         │   │
│  └──────────────┬──────────────┘  └──────────────┬──────────────┘   │
│                 ▼                                 ▼                  │
│  ┌─────────────────────────────┐  ┌─────────────────────────────┐   │
│  │ SLS Amt% / LP SLS Amt% /    │  │ EOH Amt% / LP EOH Amt% /    │   │
│  │ vs LP Display (×10000 转 bp) │  │ vs LP Display (×10000 转 bp) │   │
│  └─────────────────────────────┘  └─────────────────────────────┘   │
│                    ▲ Slicer_Time_Frame_Min/Max_This                   │
│                    ▲ Slicer_Time_Frame_Min/Max_Last                   │
│                      （断开维度，DAX 显式时间筛选）                     │
└─────────────────────────────────────────────────────────────────────┘
                               │
                               ▼
┌─────────────────────────────────────────────────────────────────────┐
│                        可视化层（表格 × 8）                           │
│  Sales 表格 1~4:                                                     │
│    列: s02_trade_sku_data_d[ax_class] > [sku_size_category] >        │
│        [sku_size]                                                    │
│    值: SLS Amt% Value / LP SLS Amt% Value /                          │
│        SLS Amt% vs LP Display / Sales Sort Key（升序排序）           │
│    视觉级筛选: Sales Rank = N 且 Value 不为空 且 IsVisible = 1        │
│  Inventory 表格 1~4:                                                 │
│    列: s02_inventory_stock_sales_detail_d[ax_class] >                 │
│        [sku_size_category] > [sku_size]                              │
│    值: EOH Amt% Value / LP EOH Amt% Value /                          │
│        EOH Amt% vs LP Display / Inventory Sort Key（升序排序）       │
│    视觉级筛选: Inventory Rank = N 且 Value 不为空 且 IsVisible = 1    │
│  Sales / Inventory 视图切换: 按钮 + 书签控制两组表格显示 / 隐藏        │
└─────────────────────────────────────────────────────────────────────┘
```

---

## 7. 表格视觉对象配置

### 7.1 Sales 表格（4 个并排）

| 配置项       | 内容                                                                                                                                               |
| ------------ | -------------------------------------------------------------------------------------------------------------------------------------------------- |
| 列字段       | s02_trade_sku_data_d[ax_class] → [sku_size_category] → [sku_size]（三列并列，行粒度为 size）                                                     |
| 值 1         | [Top Size Sales SLS Amt% Value]（列格式 #,##0.0%，绑定数据条深蓝#1F4E79）                                                                            |
| 值 2         | [Top Size Sales LP SLS Amt% Value]（列格式 #,##0.0%，绑定数据条中蓝#5B9BD5）                                                                         |
| 值 3         | [Top Size Sales SLS Amt% vs LP Display]（文本 bp 后缀，如 26bp / -80bp / 0bp）                                                                     |
| 值 4         | [Top Size Sales Sort Key]（排序辅助列，置于最后一列并收窄列宽）                                                                                    |
| 排序         | 点击 Sort Key 列标题按升序排序：分组按当期销售金额降序（金额相同按 sku_size_category 升序决胜），组内按 size_rank 升序（业务尺码序，size_rank 为空垫底组内最后） |
| 视觉级筛选器 | [Top Size Sales Category Rank] 为 N（表格 1→1，表格 2→2，表格 3→3，表格 4→4）                                                                  |
| 视觉级筛选器 | [Top Size Sales SLS Amt% Value] 不为空                                                                                                             |
| 视觉级筛选器 | [Top Size Sales Row IsVisible] 为 1（三列联合判定：当期 / LP 占比均显示 0.0% 且 vs LP 显示 0bp 才隐藏；当期 0.0% 但 LP 0.1%、或 vs LP 非 0bp 的行保留；阈值 0.0005 / 0.00005；详见注意事项 18）          |
| 视觉级筛选器 | 无需为 ax_class 添加空白/空字符筛选：Rank 度量值内部已排除，且该列视觉级筛选会被候选集 ALL(ax_class) 移除、对排名无效                              |
| 显示元素     | 关闭总计；数据条最小值固定 0、最大值自动（保证不同表格间条长可比）                                                                                 |

### 7.2 Inventory 表格（4 个并排）

| 配置项       | 内容                                                                                                                         |
| ------------ | ---------------------------------------------------------------------------------------------------------------------------- |
| 列字段       | s02_inventory_stock_sales_detail_d[ax_class] → [sku_size_category] → [sku_size]                                            |
| 值 1         | [Top Size Inventory EOH Amt% Value]（列格式 #,##0.0%，数据条深蓝#1F4E79）                                                      |
| 值 2         | [Top Size Inventory LP EOH Amt% Value]（列格式 #,##0.0%，数据条中蓝#5B9BD5）                                                   |
| 值 3         | [Top Size Inventory EOH Amt% vs LP Display]（文本 bp 后缀）                                                                  |
| 值 4         | [Top Size Inventory Sort Key]（排序辅助列，置于最后一列并收窄列宽）                                                          |
| 排序         | 点击 Sort Key 列标题按升序排序（规则同 Sales：分组按当期期末库存金额降序，金额相同按 sku_size_category 升序决胜，组内按 size_rank 升序，空 rank 垫底组内最后） |
| 视觉级筛选器 | [Top Size Inventory Category Rank] 为 N                                                                                      |
| 视觉级筛选器 | [Top Size Inventory EOH Amt% Value] 不为空                                                                                   |
| 视觉级筛选器 | [Top Size Inventory Row IsVisible] 为 1（三列联合判定：当期 / LP 占比均显示 0.0% 且 vs LP 显示 0bp 才隐藏；阈值 0.0005 / 0.00005；详见注意事项 18） |
| 显示元素     | 关闭总计；数据条最小值固定 0、最大值自动                                                                                     |

### 7.3 数据条说明

- 占比两列（SLS Amt% / LP SLS Amt%、EOH Amt% / LP EOH Amt%）绑定数值型 Value 度量值并配置条件格式数据条；文本型 Display 度量值不支持数据条
- vs LP 列为文本 bp 显示，不配置数据条；如需正负着色，可对该列追加字体颜色条件格式（正值 #1A9018 / 负值 #D64550 / 零值 #E1C233，或统一灰色 #5F6165）
- 各表格数据条最小值统一固定为 0：四个表格为不同 ax_class 的占比结构，固定下限保证条长在同一标尺下可比

### 7.4 Sales / Inventory 视图切换

- 页面放置 Sales / Inventory 两个按钮，分别关联两组书签：书签 A 仅显示 Sales 表格 1~4（隐藏 Inventory 表格），书签 B 仅显示 Inventory 表格 1~4
- 两组表格的视觉级筛选器与度量值相互独立（Rank、Value、Display 均按视图分套），切换不产生口径串扰
- 显隐控制仅涉及视觉对象显示状态，不影响日期 / 渠道 / Division 筛选器的公共作用

---

## 8. 注意事项

1. **inv 表无渠道字段**：s02_inventory_stock_sales_detail_d 无 platform / shop_name 字段，Inventory 全部指标（EOH Amt% / LP EOH Amt% / vs LP）与 Inventory Top4 排名不受 Platform / Store Name 筛选影响，仅受 date + Division 影响；Sales 全部指标受 date + Platform + Store Name + Division 四组筛选影响。该口径限制已与业务确认。
2. **期末时点只取单日**：EOH 系列分子分母取 end period 范围内最后一个快照日的单日值；快照表按日存储，对整段区间求和会把库存重复计数。快照缺数时在 end period 窗口内自动回退到最近一天（口径定义为 this period / last period 最后一天，两者最后一个自然日一致）。
3. **快照日 REMOVEFILTERS 机制**：__EndPeriodDate 用 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤
4. **Top4 排名的筛选范围**：Rank 度量值中 ALL(ax_class) 仅移除 ax_class 列筛选，Platform / Store Name（Sales 侧）/ Division 筛选保留，排名是当前筛选组合下的排名；空白与空字符 ax_class（数据中 NULL 与 "" 并存，空字符金额最大）在度量值内部用 LEN(TRIM()) > 0 排除，不参与排名。注意：视觉级 ax_class 筛选器会被候选集的 ALL(ax_class) 移除而无法影响排名，空白排除必须在度量值内部实现。
5. **并列排名（v1.3 已消除）**：v1.3 使用 RANK() + ORDERBY 多键排序，金额相同时按 ax_class 字母序排名靠前，确保排名唯一（不再出现并列）。RANK() 通过 ORDERBY 中的列值自动匹配当前行，跨上下文一致，解决了 v1.2 中 RANKX 嵌套 tiebreaker 导致 rank 显示值波动的问题。
6. **行显示范围与空值边界**：「Value 不为空」视觉级筛选器排除当期真 BLANK（该组合当期无任何记录）的行；当期有记录但金额极小的行为零值/小值（非 BLANK），占比显示 0%，保留显示并按真实值（0.00x）参与组内升序排序。**v1.4 起**：占比微小行改由 `IsVisible = 1` 视觉级筛选器隐藏（v1.5 起为三列联合判定：当期 / LP 占比与 vs LP 三列按显示精度均为 0 才隐藏，见注意事项 18）；本期空、上期有值的行仍按原逻辑被「不为空」排除。当期真空但 Last Period 有值的行会被该筛选器排除——若需展示此类行（承载上期信息），应移除该筛选器，由空值垫底规则（注意事项 17）将其排在分组最后，而非依赖零值语义。
7. **行排序（排序键）**：表格行序由 Sort Key 度量值控制（点击该列升序排序，机制见 §3.5，v1.2 两级编码）：L1 分组按 ax_class + size category 粒度当期金额降序（金额相同时按 sku_size_category 升序决胜），L2 组内按 size_rank 升序（业务尺码序 XXS → XS → S → M、0 → 1 → 2 …——size_rank 为事实表取数新增列，v1.0「需为 sku_size 生成排序列」的待办已落地）；size_rank 为空的行垫底组内最后。
8. **日期筛选器依赖**：SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min]) 等依赖日期切片器保持单选且必选；切片器未选或多选时时间边界为 BLANK，指标不可用（与看板既有日期筛选器使用方式一致）。
9. **vs LP 边界规则**：this period 与 last period 任一期占比为 BLANK 时，差值返回 BLANK（显示 "-"），避免单侧缺失产生失真差值；差值 bp 的 ×10000 转换只在 Display 层实现，Value 层保留原始小数可复用。
10. **DIVIDE 空值保护**：占比分母（该 ax_class + size category 层级金额）为空或 0 时 DIVIDE 返回 BLANK，显示 "-"。
11. **DAX 语法规范**：文本常量使用双引号，单引号仅用于表名，列名使用方括号；与口径文档存在争议时一切以口径文档为准。
12. **排名候选集口径一致**：Rank 度量值中 __Ranking 候选集的 @Amt 与 __CurrentAxClassAmt 必须同为 ax_class 粒度（CALCULATE 内显式 ALL(sku_size_category, sku_size) 移除表格行残留的尺码筛选）。上下文转换只添加候选 ax_class 筛选、不清除行残留的 sku_size_category / sku_size 筛选，若候选金额被限制在当前行尺码内而对比值为 ax_class 全尺码金额，RANKX 将恒返回 1，导致视觉级筛选器 Rank = 1 放行全部行。
13. **Rank 显示值的上下文一致性（v1.3 已修复）**：v1.2 使用 RANKX 嵌套 tiebreaker 时，视觉级筛选器上下文与表格显示上下文中计算的 rank 值不一致（筛选器显示 rank = 2 的行，表格中可能显示 rank = 3）。v1.3 改用 RANK() + ORDERBY，RANK() 通过 ORDERBY 中的列值自动匹配当前行，不依赖"当前值"的上下文计算，跨上下文返回一致的 rank 值。Rank 仍为视觉级筛选辅助度量，不建议作为列展示给最终用户。
14. **排序键使用限制**：排序键度量必须位于表格值区域才能作为排序依据（无法隐藏，建议置于最后一列并收窄列宽）；编码系数（1e6 / 1）要求 size_rank 取值 < 1,000,000（空值垫底哨兵 999,999 为上限，超出需调大系数）；分组排名无上限约束（乘 1e6 后单调递增即可）。v1.0 的「升序 RANKX 中 BLANK 候选须 FILTER 排除」约束已随组内候选迭代移除而不复存在（组内顺序直接取 size_rank 列值，不再 RANKX）。
15. **分组并列语义（v1.2）**：组内无并列——sku_size 与 size_rank 一一对应（业务确认），组内排序键天然唯一、无需决胜层；分组金额精确相等时按 sku_size_category 升序决胜（v1.2 新增），确保分组排名唯一；若发现同一分组内多行共享同一 size_rank（非空值哨兵），说明映射表违反一一对应假设或数据异常，需核查 dim_t00_size_category_mapping。
16. **视觉级度量筛选器污染候选迭代（已修复）**：Rank = N 视觉级筛选器落地为对 (ax_class, sku_size_category, sku_size) 的跨列组合筛选，度量值内部候选迭代（RANKX/ADDCOLUMNS 的上下文转换）与该组合筛选取交集时，**候选会在 RANKX 迭代阶段取 BLANK**，导致名次虚增（实证：XXL 行 PctRank 2→3、Sort Key 1002→1003，仅受影响行出错、其余行全对，取消筛选器后恢复正确——与注意事项 13 的 Rank 显示恒 1 同源）。修复：候选值计算用 REMOVEFILTERS(三列组合) 清除复合筛选（不能只 ALL/REMOVEFILTERS 单列，也不能 REMOVEFILTERS 整表否则连外部筛选一并丢失）+ TREATAS 重建候选组，一次计算物化为列后 FILTER 与 RANKX 共用，消除两阶段不一致。v1.1 后该机制仅保护 L1 分组候选（组内 size 候选迭代已随 L3 改 size_rank 直接取值整体移除）。注意事项 13 的 Rank 恒 1 现象不受此修复影响（Rank 仅作筛选、显示值无需准确）。
17. **当期空值行排序与上期值口径**：① 空值垫底——size_rank 为空（尺码未命中 dim_t00_size_category_mapping）的行排序键以 999,999 哨兵值垫底组内最后（多个空 rank 行之间顺序不确定，属映射未覆盖数据，建议补映射）；② LP 分母限定可见 size 集合（2026-10-15 业务确认，替代此前“分母含被过滤行上期金额”的旧结论）——LP 类 Value 分母经 REMOVEFILTERS(sku_size) 上卷至分组层级后，按 __VisibleSizes（This Period 有金额的 size，判定与「Value 不为空」筛选器一致）限定汇总范围：当期空、上期有值行（如上期 1.8%）的上期金额不进入 LP 分母，LP 占比基数 = 显示行汇总；限定在度量值内部实现，与页面是否配置「不为空」筛选器无关——过滤与否剩余行 LP 值一致；若保留空行显示（垫底），其 LP 行基于同一分母，显示行 LP% 合计可超 100%（基数不含未显示贡献）；当期占比无需同款限定（空行当期金额为 0，全量汇总与显示行汇总数值恒等）；③ 零值与真空区分：占比 0%（有记录、金额极小）非空，不会被「不为空」筛选器排除，组内按其 size_rank 正常排序（v1.1 组内顺序与指标值无关）。
18. **隐藏三列均显示为 0 的行（v1.5 判定升级 / v1.6 度量改名；仅视觉筛选器，不改口径）**：Sales / Inventory 8 张表格末尾各保留一条 `IsVisible = 1` 视觉级筛选器。两个辅助度量 `Top Size Sales Row IsVisible` / `Top Size Inventory Row IsVisible`（v1.6 由 `Top Size Sales SLS Amt% IsVisible` / `Top Size Inventory EOH Amt% IsVisible` 改名，判定逻辑不变）采用**三列联合判定**：仅当「当期占比 / LP 占比 / vs LP」三列按各自显示精度均为 0 时返回 0（隐藏）；任一列显示非 0 即返回 1（保留）。① **阈值**：占比列 1 位小数（`#,##0.0%`）→ `0.0005`（0.05%，四舍五入后显示 `0.0%`）；vs LP 列整数 bp（`#,##0bp`）→ `0.00005`（0.5bp，×10000 后四舍五入显示 `0bp`）；若占比列改为 0 位小数（`#,##0%`），占比阈值改为 `0.005`，vs LP 阈值不变。② **v1.4 误隐藏场景（v1.5 修正）**：当期 `0.0%` 但 LP 显示 `0.1%`（承载上期信息）→ 保留；当期与 LP 均 `0.0%` 但 vs LP 显示非 `0bp`（如 `10bp`）→ 保留；仅 `0.0% / 0.0% / 0bp` 三列同时成立才隐藏。③ **用 ABS 而非直接比较**：退货导致的较大负占比（如 `-5%`）保留，避免误伤。④ **BLANK 按 0 参与判定**（显示 `-`）：当期真空但 LP 有值的行不再被 IsVisible 单独隐藏；若同时保留「Value 不为空」筛选器，仍由该筛选器排除（语义与注意事项 6 一致），移除「不为空」后此类行会以 `- / LP% / -` 显示。⑤ **不改占比口径与分母**：分母仍为该 ax_class + size_category 的全量金额，被隐藏行金额仍留在分母中，因此组内**显示行占比合计会略低于 100%**（少掉的部分 = 被隐藏行真实占比之和）；1 位小数显示下通常仍呈现 `100.0%` 或 `99.9%`，属四舍五入巧合，非严格 100%。⑥ **测试 SQL 不变**：仍输出全部行便于对数，对数时按三列显示精度忽略「三列均显示为 0」的行。
19. **LP 基线 product_type 上年同季**：LP SLS Amt% / LP EOH Amt% 的 Last Period 分子与分母在 CALCULATE 内移除 `Slicer_Product_Type`，再以 `product_type_prev IN VALUES('Slicer_Product_Type'[product_type])`（CALCULATE 外捕获）过滤；This 侧指标、Top4 排名与可见 size 判定均不变。行维度为 ax_class / sku_size_category / sku_size，product_type 不上轴，不存在事实表列行筛选，因此只需移除切片器一层，不能对事实表整表 REMOVEFILTERS。切片器未选（全选）时的边界见待业务确认事项 §3。
