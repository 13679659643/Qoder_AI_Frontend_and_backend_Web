# 变更日志 — RL E2E Merch Dashboard

> 本文件记录 RL E2E Merch Dashboard 看板的代码创建与修改历史。
> 看板模块：Merchandise Performance Overview · Dimension Cross Analysis · SKU Sales Tracking
> 口径文档：

---

## 模块索引


## [ Merchandise Performance Overview ] 模块

## [2026-10-12 17:09] DAX 修复 — Sales Performance Details Base Value YOY 分子始终空值

- **模块**: Merchandise Performance Overview - Sales Performance Details by Channel
- **任务**: 修复 4.3 总路由中度量值 YOY 分子 `__SLSAmt_This` 始终返回 BLANK 的问题
- **操作**: 修改
- **变更内容**:
  - `Sales Performance Details Base Value`：YOY 分子重路由由 `REMOVEFILTERS(Dim[ColName]) + ColType = "SLS Amt"` 改为「CALCULATE 外捕获 ChannelGroup / Label_Value 标量 + `REMOVEFILTERS(整表)` + 三条件重建」
  - 根因：矩阵列头 ChannelGroup > Label > ColName 在视觉对象查询（SUMMARIZECOLUMNS）中以 GroupBy 组合筛选形式存在，单列 REMOVEFILTERS 无法剥离 ColName 部分，残留筛选与 `ColType = "SLS Amt"` 互斥 → Dim 表空集 → 始终 BLANK（同坑在 Merchandising Core KPI 已实证沉淀）
  - 同步更新方案文档 3.1 分层图 / 4.3 代码与注释 / 度量值清单 / 血缘图 / 注意事项 7、12
- **关联文件**: Sales Performance Details by Channel/Sales_Performance_Details_ms.md
- **备注**: 分母 LY Base Value 无重路由、不受影响；ChannelGroup / Label 层汇总单元格显示 "-" 的行为不变

## [2026-10-22 20:30] DAX 修改 + 测试 SQL 新建 — Sales Performance Details 全组新增 MD 列 + LTD ST% 起算日改财年日历字段

- **模块**: Merchandise Performance Overview - Sales Performance Details by Channel
- **任务**: ① 12 个分组（Platform TTL / 4 平台 / Store TTL / 6 店铺）各新增 MD 列（每组末位）；② LTD ST% 起算日由固定 DATE(2024,1,1) 改为财年日历字段；③ 输出本模块首个测试 SQL（四段全指标）
- **操作**: 修改 + 新建
- **变更内容**:
  - Dim_ColMetric_Sales_Performance_Details.md：74 → 86 行（Platform 组 36 行 = TTL 8 列 + 4 渠道 × 7 列；Store 组 50 行 = TTL 8 列 + 6 店铺 × 7 列），新增 MD 列 Metric_ID 75-86（ColType="MD"、percent_0dp、fixed_black、非金额类、ColName_Sort=600 每组末位）；头注释规模 / 格式说明 / 排序说明 / 各分组列数同步
  - Sales_Performance_Details_ms.md：Act Base Value 新增 __MdAmt / __MsrpAmt / __MD 变量（渠道上下文 + This Period 区间）与 SWITCH "MD" 分支；§1.1（86 列）/ §1.2（10 种 ColType）/ §1.3 / §2 / §3.1 / §3.3 / §4.5 / §5 / §6 / 注意事项 14、17 全量同步；MD 空值保护：分母（msrp 合计）空或 0 时返回 BLANK，避免 1 - BLANK() = 1（100% 折扣）伪值，与 Label & Product Type 板块 MD 同款
  - LTD ST% 起算日调整：DATE(2024,1,1) 固定值改为 SELECTEDVALUE(Slicer_Time_Frame_Max_This[Fiscal_Year_First_Day])（end period 所在财年第一天，财年日历字段），同步更新 §1.3 时间口径表 / 说明 / §2 现状 / §4.1 依赖与变量 / 注意事项 8 共 7 处；口径来源为业务指令（原口径文档 LTD 待定项落定）
  - 新建 test_Sales_Performance_Details_ms.sql（381 行，四段独立执行，行维度 brand）：段 1 Platform TTL（8 指标）/ 段 2 Platform 各个（7 指标，行 = platform × brand）/ 段 3 Store TTL（8 指标）/ 段 4 Store 各个（7 指标，行 = shop_name × brand）；渠道上下文对齐 §3.2（TTL 无渠道条件、Platform 组只限 platform、Store 组只限 shop_name）；Vert./Horiz./SLS Amt% 分母分别对齐 ALLSELECTED 逻辑；LTD 起算日 '2026-03-29'（FY27 与 This 起点重合）
  - NULL 语义逐项对齐 DAX：vs LP 的 this NULL 按 0（→ -1）/ 占比分子 NULL → 0 / LTD ST% 单侧 NULL 按 0 / AUR 分母 NULL 拦截 / MD 分母空零拦截；段 1 与段 3 应同值互验，段 2 与段 4 Horiz. Amt% 同 brand 同值
- **关联文件**: Sales Performance Details by Channel/Dim_ColMetric_Sales_Performance_Details.md；Sales_Performance_Details_ms.md；test_Sales_Performance_Details_ms.sql
- **备注**: MD 口径来源为业务新增指令，原口径文档 §33-§41 未含 MD 待补录；对数假设无外部切片器筛选；金额为 RMB 原值（汇率换算 / 符号拼接在 Display 层不在 SQL 范围）

## [2026-11-25 15:33] DAX 修改 — ST% 改为全渠道口径（Sales & Inventory 表格 v1.7 / Merchandising Core KPI v1.4）

- **模块**: DAX
- **任务**: ST% 只计算全渠道——库存表无 Platform / Store 维度，销售分子需移除渠道筛选，与分母口径对齐；并核对占比分母 ALLSELECTED 整表写法
- **操作**: 修改
- **变更内容**:
  - `S&I ST% TY Value` / `S&I ST% LY Value`：分子（sales 侧）CALCULATE 内追加 `REMOVEFILTERS('Slicer_Platform_Selection')`、`REMOVEFILTERS('Slicer_Store_Name')`（维度表整表），度量名称不变；分母（inv 侧）不变
  - `Merchandising Core KPI Act Base Value` / `LY Base Value`：ST%（Metric_ID 5）分子不再复用受渠道筛选的 `__SLS_Act` / `__SLS_LY`，改为新增 `__STSLSAmt_Act` / `__STSLSQty_Act` / `__STSLS_Act`（LY 同构三个变量）独立聚合并移除渠道两张维度表；vs LY 差值 bp（ID 6）自动继承；度量名称不变
  - 结论（写入两份方案注意事项）：`REMOVEFILTERS` 渠道维度表整表即可切断切片器对事实表的筛选（事实表的渠道过滤是维度表筛选经 1:N 关系传播的结果），**不需要也不应该加 `REMOVEFILTERS(事实表)`**——整表移除会误删商品维度经关系传播的筛选；必须整表而非列级（维度表有按列排序字段）
  - 核对 ALLSELECTED：Sales_&_Inventory_Trend.md、Sales_&_Inventory_Table.md 六个商品维度表均已是整表写法且 DAX 内已有备注；Merchandising_Core_KPI_ms.md 无 ALLSELECTED 维度表语句，无需修改
  - `Merchandising_Core_KPI_test_MySQL.sql`：段 2 ST% 注明 sales 分子不附加切片器渠道条件（platform IN 仅对齐加载层过滤）；头部过时注释同步（TAR 类为 actual ÷ target 无 SQL 段、期末无快照日回退）
- **关联文件**: Merchandise Performance Overview/Sales & Inventory Penetration Trend/Sales_&_Inventory_Table.md（§3.4 / §4.5 / §4.9 / 注意事项 23）；Merchandise Performance Overview/Merchandising Core KPI/Merchandising_Core_KPI_ms.md（§4.1 / §4.2 / 注意事项 4、5）；Merchandise Performance Overview/Merchandising Core KPI/Merchandising_Core_KPI_test_MySQL.sql
- **备注**: 必须同步操作：PBI 内整段替换四个度量（S&I ST% TY Value、S&I ST% LY Value、Merchandising Core KPI Act Base Value、Merchandising Core KPI LY Base Value）；验证：切换 Platform / Store 切片器，SLS 等销售侧指标随之变化，ST%（TY / LY）与 Core KPI 的 ST% / ST% vs LY 数值不变。前提：渠道筛选只来自这两张维度表、两张维度表到 sales 表的关系为单向；若有筛选器直接使用事实表 platform / shop 字段，需补事实表列级 REMOVEFILTERS。未改动项：Core KPI ST% 的 EOH 空值保护仍待业务确认（注意事项 3）；Sales_Performance_Details_ms.md 的 LTD ST%（分渠道口径，按渠道展示）未在本次范围内

## [2026-11-25 16:25] DAX 修改 — LTD ST% 改为全渠道口径（Sales Performance Details by Channel v1.4）

- **模块**: DAX
- **任务**: Sales_Performance_Details_ms.md 的 LTD ST% 改为全渠道（库存表无 Platform / Store 维度，分子需与分母对齐）；核对文件内已有 ALLSELECTED 是否需要整表写法
- **操作**: 修改
- **变更内容**:
  - `Sales Performance Details Act Base Value`：`__LTDSalesAmt` 不再传入 `__PlatformCtx` / `__ShopNameCtx`（TTL 分支 = ALLSELECTED([platform])，保留外部渠道切片器），改为 `REMOVEFILTERS('Slicer_Platform_Selection')`、`REMOVEFILTERS('Slicer_Store_Name')`（维度表整表）；分母 `__InvAmt_End` 不变；度量名称不变。原写法在外部选了渠道切片器时分子被收窄而分母不变，比率失真
  - 仅影响 ColType = "LTD ST%"（Platform TTL / Store TTL 各一列），两列同值；其余 8 种基础 ColType 代码零改动；LY Base Value / Base Value / Cell 层度量不涉及
  - ALLSELECTED 核对结论：六个商品维度表（Slicer_Label / Slicer_Super_Season / Slicer_Product_Type / Slicer_AX_Class / Slicer_Md_Type / Slicer_Division）自 v1.2 已是整表写法；其余为事实表列级 `ALLSELECTED(sales[platform])` / `ALLSELECTED(sales[shop_name])`（渠道上下文构造、Horiz. Amt% 分母）——事实表这两列无按列排序、无排序列隐藏筛选，保持不变；不可改成 `ALLSELECTED(sales)` 整表（会连行维度筛选一并移除，破坏渠道路由）
  - Sales_Performance_Details_ms.md 升版 v1.3 → v1.4（版本记录、§1.2 TTL 例外与 ALLSELECTED 清单、§1.3、§2、§3.1、§3.2、§3.3、新增 §3.6 LTD ST% 全渠道口径、§4.1 度量代码与头注释、§5、注意事项 3 / 8 / 10 / 14、新增注意事项 18）
  - `test_Sales_Performance_Details_ms.sql`：仅注释同步（LTD ST% 分子全渠道、ltd_sales CTE 不带渠道条件、外部渠道筛选器下的对数例外说明），SQL 逻辑不变（ltd_sales 原本即无渠道条件）
  - `Dim_ColMetric_Sales_Performance_Details.md`：Label_Value 字段说明补 LTD ST% 例外；表定义不变，无需在 PBI 内重做
- **关联文件**: Merchandise Performance Overview/Sales Performance Details by Channel/Sales_Performance_Details_ms.md（§3.6 / §4.1 / 注意事项 18）；同目录 test_Sales_Performance_Details_ms.sql、Dim_ColMetric_Sales_Performance_Details.md
- **备注**: 必须同步操作：PBI 内整段替换度量 `Sales Performance Details Act Base Value`（度量名称不变）。验证：切换 Platform / Store 切片器，SLS Amt / vs LP / 占比等随切片器变化，LTD ST% 数值不变，且 Platform TTL 与 Store TTL 两列 LTD ST% 同值。前提：渠道筛选只来自这两张维度表、关系单向；若有筛选器直接使用事实表 platform / shop_name 字段，需补事实表列级 REMOVEFILTERS。未改动项：LTD ST% 空值保护（分母缺失返回 BLANK 而非 100%）仍待业务确认（注意事项 11）；§4.1 的 inv 侧代码（`__InvAmt_End` / `__EOHUnit`）实际未写 TREATAS，与文档「TREATAS 传递」的描述不一致，属既有问题，本次未处理

## [2026-12-08 15:28] DAX 修改 + 测试 SQL 修改 — 上期值改为 product_type 上年同季映射（Merchandising Core KPI v1.5）

- **模块**: Merchandise Performance Overview - Merchandising Core KPI
- **任务**: 第八轮指令——product_type 部分值自带季节年份（FA26 / FA25 / PF26 …），product_type 多选切片器下当期值不变，上期值（Last Period 基线）改为「解除切片器对事实表的筛选 + 用切片器选中值过滤事实表 product_type_prev」；并回答「是否需要先判断切片器有无选中值」
- **操作**: 修改
- **变更内容**:
  - `Merchandising Core KPI LY Base Value`（§4.2）：新增 `__SelectedProductType = VALUES('Slicer_Product_Type'[product_type])`（在所有 CALCULATE 之外捕获）、`__PrevFilter_Sales` / `__PrevFilter_Inv`（`FILTER(ALL(事实表[product_type_prev]), 事实表[product_type_prev] IN __SelectedProductType)`）；全部 17 处 Last Period 聚合（sales 区间 5 处 + Inbound / Outbound 4 处 + inv 期末 6 处 + ST% 分子 2 处）的 CALCULATE 内追加 `REMOVEFILTERS('Slicer_Product_Type')`（维度表整表）与对应的 `__PrevFilter_*`；Inbound / Outbound 的 `__Stores` 由 `VALUES(sales[shop_info_id])` 改为 `CALCULATETABLE(VALUES(sales[shop_info_id]), REMOVEFILTERS('Slicer_Product_Type'))`；度量名称不变
  - 不做 ISFILTERED 判断（结论）：切片器未选时 `VALUES` 返回切片器表全部值，与全选场景结果相同，直接用 `VALUES` 即可；关键约束是选中值必须在 `REMOVEFILTERS` 之前捕获
  - 边界说明（写入注意事项 21）：切片器未选时 LY 只统计 product_type_prev 落在切片器表值域内的行，product_type 为空的行、最新一季在 Last Period 已有销售的行（其 product_type_prev = 下一季名称，不在切片器表内）不计入 LY，即未选状态下 LY 与 Last Period 原始合计存在这两类行的差异；备选方案（`ISFILTERED` 分支）已记录，待业务确认
  - `Merchandising_Core_KPI_ms.md` 升版 v1.4 → v1.5（版本头、§1.2 差异 2、§1.3 时间口径表与说明、§2 现状、§3.1 分层图、§4.1 头注释、§4.2 度量代码与头注释、§5 度量清单、§6 血缘图、注意事项 2、新增注意事项 21）
  - `Merchandising_Core_KPI_test_MySQL.sql`：头部新增 product_type 切片器测试场景说明（默认模拟多选 FA26 / FA25 / BSR / PF26）与对比说明第 8 条；10 段当期条件追加 `product_type IN (...)`，8 段上期条件追加 `product_type_prev IN (...)`（段 1 / 2 / 3 / 4 / 5 / 6 / 9 / 10；段 7 / 8 仅 Act 无上期）；各段条件带【product_type 切片器】标注，改切片器选择时同步替换 IN 列表
- **关联文件**: Merchandise Performance Overview/Merchandising Core KPI/Merchandising_Core_KPI_ms.md（§4.2 / 注意事项 21）；Merchandise Performance Overview/Merchandising Core KPI/Merchandising_Core_KPI_test_MySQL.sql
- **备注**: 必须同步操作：PBI 内整段替换度量 `Merchandising Core KPI LY Base Value`（度量名称不变）；替换前确认两张事实表的 `product_type_prev` 字段已加载数据（数据源加载层生成，规则：以两位数字结尾的 product_type 末两位 +1，其余原值）。验证：① product_type 切片器选 FA26，Act = FA26 当期数据，LY = Last Period 中 product_type = FA25 的数据；② 选 BSR，LY = Last Period 中 BSR 的数据（不变）；③ 全部 vs LY 列（ID 2 / 6 / 8 / 10 / 12 / 14 / 18 / 20）随 LY 同步变化，Act 列（ID 1 / 5 / 7 / 9 / 11 / 13 / 15 / 16 / 17 / 19）与 TAR 类三列数值不变；④ 清空 product_type 切片器，LY 与改动前的差值 = product_type 为空的行 + 最新一季在 Last Period 已销售行的上期数据量。未改动项：Act Base Value / TAR Base Value / Base Value 及 Cell 层各度量；Dim_ColMetric_Merchandising_Core_KPI.md 无需变更

## [2026-12-08 15:46] 文档调整 — Merchandising_Core_KPI_ms.md DAX 注释清理（仅注释，度量逻辑不变）

- **模块**: Merchandise Performance Overview - Merchandising Core KPI
- **任务**: DAX 注释只保留当前逻辑的说明，去掉版本号与「原来怎样、后来改成怎样」的历史描述（版本信息以本日志为准）
- **操作**: 修改
- **变更内容**:
  - `Merchandising_Core_KPI_ms.md` 各 DAX 代码块注释（Act Base Value 头注释与 AVG MD / ST% 段注释、LY Base Value 头注释与 AVG MD / ST% LY 段注释、product_type 选中值与店铺集合注释）删除 v1.3 / v1.4 / v1.5 字样及「原为 / 改为 / 已移除 / 回退」类历史描述，只描述现行口径
  - §3.1 分层图、§6 血缘图中 LY Base Value 的说明同步去掉版本号
- **关联文件**: Merchandise Performance Overview/Merchandising Core KPI/Merchandising_Core_KPI_ms.md
- **备注**: 度量代码与测试 SQL 无变化，PBI 内无需重新替换度量。文档头部版本行及 §1 / §2 / §3.2 / §5 / 注意事项等说明章节中的版本标注未在本次范围内

## [2026-12-08 17:20] DAX 修改 — LY 改为 product_type 上年同季映射（Sales & Inventory Penetration Trend：表格 v1.8 / 柱形图 v1.5）

- **模块**: Merchandise Performance Overview - Sales & Inventory Penetration Trend（Sales 表格 / Inventory 表格 + Trend 柱形图）
- **任务**: 第八轮指令——product_type 部分值自带季节年份（FA26 / FA25 / PF26 …），product_type 多选切片器下当期值不变，上期值（LY）改为「解除切片器对事实表的筛选 + 用切片器选中值过滤事实表 product_type_prev」；写法沿用 Merchandising Core KPI v1.5，表格与柱形图两份方案保持一致
- **操作**: 修改
- **变更内容**:
  - `Sales_&_Inventory_Table.md`（8 个度量，10 处 LY CALCULATE）：`S&I Sales SLS Unit LY Value`（§4.6）、`S&I Sales SLS Amt LY Value`（§4.7）、`S&I ST% LY Value`（§4.9，仅分子）、`S&I Inventory EOH Unit LY Value`（§4.17）、`S&I Inventory EOH Amt LY Value`（§4.18）、`S&I Inventory In-transit Unit LY Value`（§4.20）、`S&I Sales SLS Amt% LY Value`（§4.26，分子 + 分母）、`S&I Sales MD LY Value`（§4.29，两个金额）；各度量新增 `__SelectedProductType = VALUES('Slicer_Product_Type'[product_type])`（所有 CALCULATE 之外）与 `__PrevFilter_Sales` / `__PrevFilter_Inv`，CALCULATE 内追加 `REMOVEFILTERS('Slicer_Product_Type')` 与对应 `__PrevFilter_*`；度量名称均不变
  - `Sales_&_Inventory_Trend.md`（4 个度量，6 处 LY CALCULATE）：`S&I Trend SLS Amt LY Value`（§4.2）、`S&I Trend SLS Amt% LY Value`（§4.4，分子 + 分母）、`S&I Trend EOH Amt LY Value`（§4.6）、`S&I Trend EOH Amt% LY Value`（§4.8，分子 + 分母），写法同表格
  - **与 Core KPI 的两处差异**：① 占比 LY 分母（表格 §4.26、柱形图 §4.4 / §4.8）中的 `ALLSELECTED('Slicer_Product_Type')` 不能保留（会让选中值继续过滤 product_type，与 product_type_prev 条件冲突），改为 `REMOVEFILTERS('Slicer_Product_Type')` + `__PrevFilter_*_Total`；且分母的选中值取「外部选中值」`CALCULATETABLE(VALUES(Slicer_Product_Type[product_type]), ALLSELECTED('Slicer_Product_Type'))`，不能用分子用的 `VALUES`——行 / 图例字段可以是 product_type 自身，此时 VALUES 只含当前行一个值，分母会与分子重合，占比恒 100%；其余五个维度表的 ALLSELECTED 整表不变。② `S&I ST% LY Value` 的分母为【当前】交集最后一天库存，属当期值，不做上年同季映射，只改分子
  - 未改动项：全部 TY 度量；4 个 YOY 与 6 个 Display 为引用层，自动继承；日期条件（单选行预计算 LY 区间 ∩ 全局 LY 区间 / LY 期末日期）原样保留
  - 不做 ISFILTERED 判断（结论同 Core KPI）：切片器未选时 VALUES 即全表值，等同全选；已知边界（product_type 为空的行、最新一季在 LY 区间已销售的行不计入 LY）与备选方案写入注意事项 24（表格）/ 18（柱形图），待业务确认
  - 文档同步：表格版本头 v1.7 → v1.8（§1 时间口径表与说明、§2 现状、§3.1 分层图、§3.2 注、§3.3 占比分母例外、§3.4 实现说明、各度量头注释、§6 血缘图、§7.3 切片器、§8.4 验证、新增注意事项 24）；柱形图版本头 v1.4 → v1.5（§1.3 时间口径表与说明、§2 现状、§3.1 分层图、§3.2 实现说明、§3.3 占比分母例外、各度量头注释、§7.3 切片器、§8.3 验证、新增注意事项 18）
  - 该目录无独立测试 SQL 文件；验证 SQL 位于各文档 §8，LY 段的商品条件按「`product_type IN (...)` 换为 `product_type_prev IN (...)`（同一组选中值，两组条件不可同时保留）」补充说明；ST%（LY）库存侧仍按 product_type
- **关联文件**: Merchandise Performance Overview/Sales & Inventory Penetration Trend/Sales_&_Inventory_Table.md；Merchandise Performance Overview/Sales & Inventory Penetration Trend/Sales_&_Inventory_Trend.md
- **备注**: 必须同步操作：PBI 内整段替换 12 个度量（名称均不变）——表格侧 8 个：S&I Sales SLS Unit LY Value、S&I Sales SLS Amt LY Value、S&I ST% LY Value、S&I Inventory EOH Unit LY Value、S&I Inventory EOH Amt LY Value、S&I Inventory In-transit Unit LY Value、S&I Sales SLS Amt% LY Value、S&I Sales MD LY Value；柱形图侧 4 个：S&I Trend SLS Amt LY Value、S&I Trend SLS Amt% LY Value、S&I Trend EOH Amt LY Value、S&I Trend EOH Amt% LY Value。替换前确认两张事实表的 `product_type_prev` 字段已加载数据。验证：① product_type 切片器选 FA26，各 LY 列 = LY 区间内 product_type = FA25 的数据，TY 列不变；② 选 BSR，LY = LY 区间内 BSR 的数据（不变）；③ 行 / 图例字段切到 product_type：各行 LY 有值，SLS Amt% LY 各行之和 = 100%（不会每行都是 100%）；④ SLS Amt YOY / SLS Unit YOY / EOH Amt YOY / EOH Unit YOY 随 LY 同步变化；⑤ 切换 Platform / Store Name 切片器，ST%（LY）分子仍为全渠道。未改动项：全部 TY 度量、Display 度量、S&I TimeFrame Value TY / LY、两个 IsVisible 度量

## [2026-12-08 17:40] 文档新增 — 待业务确认事项：product_type 上年同季口径（LY 边界 / Inbound·Outbound 店铺集合）

- **模块**: Merchandise Performance Overview - Merchandising Core KPI / Sales & Inventory Penetration Trend
- **任务**: 把第八轮改动中待业务确认的点整理成独立文档，写明原因、举例、受影响的模块 / 文件 / 度量与核对 SQL，便于后续出现数据差异时定点排查
- **操作**: 新增
- **变更内容**:
  - 新增 `待业务确认事项_product_type上年同季口径.md`，内容：背景与字段规则、影响范围（Core KPI 1 个度量 17 处 / Sales 表格 8 个度量 10 处 / Sales 柱形图 4 个度量 6 处）、待确认 1（切片器未选或全选时 LY 少算 A 类 product_type 为空、B 类最新一季在去年已有销售、C 类库存表独有 product_type 的行，含举例、核对 SQL、两种方案）、待确认 2（Core KPI Inbound / Outbound LY 的店铺集合同步解除 product_type 筛选，含举例与两种方案）、数据差异排查对照表、易被当成差异的既有口径
- **关联文件**: 待业务确认事项_product_type上年同季口径.md；Merchandise Performance Overview/Merchandising Core KPI/Merchandising_Core_KPI_ms.md（§4.2 / 注意事项 21）；Merchandise Performance Overview/Sales & Inventory Penetration Trend/Sales_&_Inventory_Table.md（注意事项 24）；Merchandise Performance Overview/Sales & Inventory Penetration Trend/Sales_&_Inventory_Trend.md（注意事项 18）
- **备注**: 仅新增文档，DAX 与测试 SQL 无变化，PBI 内无需操作。两项待确认的结论填写在文档 §3.6、§4.5

## [2026-12-08 17:50] DAX 修改 + 测试 SQL 修改 — LY 改为 product_type 上年同季映射（Sales Performance Details by Channel v1.5）

- **模块**: Merchandise Performance Overview - Sales Performance Details by Channel
- **任务**: 第八轮指令推广——vs LP 的 Last Period 分母改为 product_type 上年同季（行维度为 product_type 时取该行季度的上一季）；同时按新要求清理本文件 DAX 注释中的版本号 / 变更历史
- **操作**: 修改
- **变更内容**:
  - `Sales Performance Details LY Base Value`（§4.2）：CALCULATE 外新增 `__SelectedProductType = VALUES('Slicer_Product_Type'[product_type])`、`__IsProductTypeRow = ISINSCOPE(sales[product_type])`、`__RowProductType = SELECTEDVALUE(sales[product_type])`、`__PrevFilter_Sales`（ISINSCOPE 为 TRUE 时 prev = 行值，否则 prev ∈ 选中值）；CALCULATE 内新增 `REMOVEFILTERS('Slicer_Product_Type')`、`REMOVEFILTERS(sales[product_type])`（列级）与 `__PrevFilter_Sales`；度量名称不变
  - 行维度取自事实表（六选一含 product_type），行上下文不反向过滤切片器表，故不能只按选中值取数：不清产品列级筛选则行筛选与 prev 条件互斥、vs LP 为空；只按选中值取则各行分母相同
  - DAX 注释清理（仅代码块）：§4.1 头注释 LTD ST% 全渠道、MD 段 v1.3 变更说明与「独立演进与回退」措辞、LTD ST% 段「改为」历史描述与 v1.4 标注、vs LP 分支 v1.4 标注、§4.3「同坑已在 Merchandising Core KPI 实证并沉淀」
  - 文档同步：版本头 v1.4 → v1.5、关联维度补 Slicer_Product_Type、§1.3 时间口径表与说明、§2 现状（product_type_prev 字段与关系方向）、§3.1 分层图、§3.3 vs LP 公式、§5 度量清单、§6 血缘图、新增注意事项 19
  - `test_Sales_Performance_Details_ms.sql`：四段 CTE 全部补条件——dim_values / trade_this / trade_total / ltd_sales / inv_this / vert_total / horiz_total 加 `product_type IN ('FA26','FA25','BSR','PF26')`，trade_last 加 `product_type_prev IN (...)`；头注释补 product_type 切片器参数与对数要点 10（两组条件不可合并、行 = product_type 时的对数方式）
  - `待业务确认事项_product_type上年同季口径.md`：影响范围表补本模块（1 个度量 / 1 处 / vs LP 12 列）、度量明细、§3.3 影响表、§3.5 方案 2 范围、新增 §5「写法差异：行维度为事实表 product_type」（原因 / 写法 / 行为对照 / 后续模块判断）、排查表补 2 条、既有口径表补 1 条，原 §5 / §6 顺延为 §6 / §7
- **关联文件**: Merchandise Performance Overview/Sales Performance Details by Channel/Sales_Performance_Details_ms.md；Merchandise Performance Overview/Sales Performance Details by Channel/test_Sales_Performance_Details_ms.sql；待业务确认事项_product_type上年同季口径.md
- **备注**: 必须同步操作：PBI 内整段替换 `Sales Performance Details LY Base Value`（名称不变）；替换前确认 sales 表 `product_type_prev` 已加载。验证：① 行 = brand，product_type 切片器选 FA26，vs LP 分母 = Last Period 中 product_type_prev = FA26（去年 FA25）的金额；② 行 = product_type，FA26 行的 vs LP = 今年 FA26 ÷ 去年 FA25 - 1，各行分母不相同；行汇总与选中值口径一致；③ 选 BSR，LY = BSR 自己的数据；④ 清空切片器，LY 与改动前差值 = product_type 为空 + 最新一季在 Last Period 已销售的行（见待确认文档 §3）；⑤ 其余指标（SLS、占比、LTD ST%、EOH、AUR、MD）数值不变

## [2026-12-08 19:10] 修正 — Sales Performance Details LY 还原为维度表行维度标准写法

- **模块**: Merchandise Performance Overview / Sales Performance Details by Channel
- **任务**: 更正行维度来源误判（方案原描述「行取自 sales 表」有误，页面行字段实际为 `Slicer_Product_Type[product_type]` 等维度表字段）
- **操作**: 还原 DAX 与文档描述；撤销此前多加的 ISINSCOPE / 事实表列级 REMOVEFILTERS 分支
- **变更内容**:
  - `Sales_Performance_Details_ms.md`：§4.2 `Sales Performance Details LY Base Value` 还原为标准范式（外捕获 `VALUES('Slicer_Product_Type'[product_type])` + `REMOVEFILTERS('Slicer_Product_Type')` + `product_type_prev IN 选中值`），行上下文自动按行取上一季；§1.1 / §1.2 / §2 / §3.1 / §3.5 / §6 行维度说明改为六张 Slicer_ 维度表与两张事实表 1:N；注意事项 1 / 2 / 19 与 §4.1 LTD 注释移除 TREATAS / 事实表行维度说法，改为维度表关系传导
  - `test_Sales_Performance_Details_ms.sql`：四段 `dim_values` 移除 `product_type IN (...)` 过滤（行值域来自维度表，不受切片器收窄）；对数要点 1 改为行值域来自 Slicer_Label；要点 10 改为行 = `Slicer_Product_Type[product_type]` 时 trade_last 按 `product_type_prev` 分组、以「行 = prev」关联；TREATAS 注释改为维度表关系传导
  - `待业务确认事项_product_type上年同季口径.md`：删除「写法差异：行维度为事实表 product_type」整节（原 §5）及 §1.2 第 4 步，原 §6 / §7 顺延为 §5 / §6；排查表移除 ISINSCOPE / 列级 REMOVEFILTERS 两条，其余行维度说明改为 Slicer_Product_Type
- **关联文件**: Merchandise Performance Overview/Sales Performance Details by Channel/Sales_Performance_Details_ms.md；Merchandise Performance Overview/Sales Performance Details by Channel/test_Sales_Performance_Details_ms.sql；待业务确认事项_product_type上年同季口径.md
- **备注**: 度量名称不变；行为不变——行 = product_type 时行 FA26 的 vs LP 分母仍为去年 FA25，汇总行回退切片器选中值。其余三个已改模块（Core KPI、S&I 表格 / 柱形图）未受影响

## [2026-12-17 09:00] DAX 新建 — Sales Performance Details 矩阵行过滤 + 空值显示 "-"（v1.6）

- **模块**: Merchandise Performance Overview - Sales Performance Details by Channel
- **任务**: 矩阵只保留 TTL 本期 / 上期有销售或期末有库存的商品行，保留行内的空值显示 "-"
- **操作**: 新建 + 修改
- **变更内容**:
  - 新增 `Sales Performance Details Row IsVisible`（§4.8）：固定到 Platform / TTL 列判断 `[SLS Amt TY] <> 0 OR [EOH Unit TY] > 0 OR [SLS Amt LY] <> 0` → 1，否则 0；三个值分别引用 Act Base Value（ColType = "SLS Amt" / "EOH Unit"）与 LY Base Value（ColType = "vs LP"），度量内先 `REMOVEFILTERS` 整张列维度表再以 ChannelGroup + Label_Value + ColType 三条件重建；比较前用 `ISNUMBER` 判断，非数字按无数据处理
  - `Sales Performance Details Cell Display`（§4.5）：空值分支由 `BLANK()` 改为 `"-"`；原注释说明靠矩阵自动隐藏全空行，现改由行过滤度量隐藏
  - 矩阵视觉对象级别筛选加入 `[Sales Performance Details Row IsVisible] = 1`
  - 同步更新 §3.1 分层 / §5 度量值清单（7 → 8 个）/ §6 血缘图可视化层 / 注意事项 20
- **关联文件**: Sales Performance Details by Channel/Sales_Performance_Details_ms.md（Dim_ColMetric_Sales_Performance_Details.md 未改动）
- **备注**: 整列为空时照常显示整列 "-"（业务确认）。本模块无 EOH Unit LY 指标，行过滤不涉及库存上期值。上线后需核对：总计行是否只统计保留的行（EOH Unit / MD / LTD ST% 的合计或分母可能包含被隐藏的行，尚未在模型中验证）；行过滤度量在每个单元格上多计算三个基础值，矩阵 86 列，需观察打开速度。本矩阵不需要再挂「空值变横杠」计算组。

## [2026-12-17 09:30] DAX 新建 — Sales & Inventory 表格行过滤度量（v1.9）

- **模块**: Merchandise Performance Overview - Sales & Inventory Penetration Trend（Sales / Inventory 两张表格）
- **任务**: 隐藏所选期间 TY / LY 均无销售且无库存的商品行
- **操作**: 新建
- **变更内容**:
  - 新增 `S&I Row IsVisible`（§4.31）：`[S&I Sales SLS Amt TY Value] <> 0 OR [S&I Inventory EOH Unit TY Value] > 0 OR [S&I Sales SLS Amt LY Value] <> 0 OR [S&I Inventory EOH Unit LY Value] > 0` → 1，否则 0；Display Folder 为 `Sales & Inventory Penetration Trend\Visual Filters`
  - 比较前用 `ISNUMBER` 判断：表格视觉对象上挂了「空值变横杠」计算组（计算项改写计算表达式），其引用的四个 Value 度量在空值时返回文本 "-"，文本与数字比较恒为不相等且文本恒大于数字，不加判断时空值行会被错误保留
  - Sales / Inventory 两表视觉对象级别筛选加入 `[S&I Row IsVisible] = 1`
  - 同步更新 §3.1 / §3.2 指标口径清单（#23）/ §3.5 / §5 度量值清单（30 → 31 个）/ §6 血缘图 / §7.1 §7.2 表格配置 / 新增 §8.8 验证 SQL / 注意事项 25
- **关联文件**: Sales & Inventory Penetration Trend/Sales_&_Inventory_Table.md
- **备注**: SLS Amt 用 `<> 0`（负值净销售的行也保留），EOH Unit 用 `> 0`，按业务给定的条件实现。

## [2026-12-17 10:00] 文档规范 — 方案文档正文不再保留版本标注

- **模块**: 全部方案文档
- **任务**: 统一方案文档的版本写法
- **操作**: 文档调整（度量逻辑不变）
- **变更内容**:
  - 新规范：方案文档正文不出现 "vX.Y" 版本标注，只保留当前功能状态的功能说明或注释；文件顶部统一为 `> **版本**: vX.Y` 与 `> **功能说明**: ...` 两行，不再罗列历史版本；版本变更的信息和细节统一写入本 changelog
  - 本次已按新规范处理 `Sales_Performance_Details_ms.md`（v1.6，正文 34 处版本标注移除）与 `Sales_&_Inventory_Table.md`（v1.9，正文 57 处版本标注移除）；两份文件顶部的版本历史替换为当前功能说明，DAX 代码未改动
- **关联文件**: Sales Performance Details by Channel/Sales_Performance_Details_ms.md；Sales & Inventory Penetration Trend/Sales_&_Inventory_Table.md
- **备注**: 其余 20 份带 `> **版本**` 行的方案文档尚未按新规范处理，待确认后统一清理。

## [2026-12-17 10:30] 历史版本补录 — Sales Performance Details / Sales & Inventory 表格顶部版本历史（原文迁移）

- **模块**: Merchandise Performance Overview - Sales Performance Details by Channel；Sales & Inventory Penetration Trend
- **任务**: 两份方案文档顶部的版本历史按新规范移除后，原文补录到本日志，避免信息丢失
- **操作**: 文档调整
- **变更内容**（以下为移除前文件顶部版本行的原文）:
  - Sales_Performance_Details_ms.md：v1.5（LY 商品维度改为上年同季：vs LP 分母移除 Slicer_Product_Type 筛选，改按事实表 product_type_prev 过滤；行维度为 Slicer_Product_Type[product_type] 时行上下文自动按该行取上一季；度量名称不变）。v1.4（LTD ST% 改为全渠道口径：分子（sales 侧）整表 REMOVEFILTERS Slicer_Platform_Selection / Slicer_Store_Name，与无渠道维度的分母库存对齐，度量名称不变；核对 ALLSELECTED：六个商品维度表已是整表写法，其余为事实表列级 ALLSELECTED（platform / shop_name）保持不变）。v1.3（MD 口径变更（业务确认）：分子由 md_net_sales_amt 改为 net_sales_amt，MD = 1 - sum(net_sales_amt) / sum(msrp_net_sales_amt)，时间范围仍 This Period）。v1.2（商品维度 category → ax_class 字段替换（度量名称不变，仅改度量内字段引用与描述）；占比分母 ALLSELECTED 由列级改为六个商品维度表【整表】移除——按列排序 auto-existence 隐藏筛选传播）。v1.1（期末时点口径调整：end period 最后一天直接取 Slicer_Time_Frame_Max_This 表 TimeFrame_Max 单日过滤，移除「范围内最后一个有数据的快照日」回退模式）
  - Sales_&_Inventory_Table.md：v1.8（LY 商品维度口径改为 product_type 上年同季：全部 LY 聚合先 `REMOVEFILTERS('Slicer_Product_Type')`，再用切片器选中值过滤事实表 `product_type_prev`；LY 占比分母中的 Slicer_Product_Type 由 ALLSELECTED 改为「外部选中值」集合）。v1.7（ST%（TY / LY）改为全渠道口径：分子（sales 侧）以 `REMOVEFILTERS('Slicer_Platform_Selection')` + `REMOVEFILTERS('Slicer_Store_Name')` 移除渠道维度表筛选，与天然全渠道的分母（inv 表无渠道字段）对齐；不加 `REMOVEFILTERS(事实表)`）。v1.6（MD 新增 LY 版：`S&I Sales MD LY Value` / `S&I Sales MD LY Display`，口径与 TY 版一致，Sales 表 11 列 → 12 列，度量值合计 28 → 30 个）。v1.5（新增 Sales 表 MD（平均折扣，TY）指标：MD = 1 − sum(net_sales_amt) / sum(msrp_net_sales_amt)，Value + Display 成对（percent 类 Display 特例），Sales 表 9 列 → 11 列；SLS Amt% 拆分 TY / LY 两版）。v1.4（商品维度 category → ax_class 字段替换：Slicer_Category → Slicer_AX_Class 维度表（度量名称不变）；占比分母 ALLSELECTED 由列级改为六个商品维度表【整表】移除）。v1.3（新增全局 this period 区间框定：全部指标与所选行区间取交集，期末类取交集最后一天 MIN(行 TimeFrame_Max, Max_This[TimeFrame_Max])；新增切片器 A 框定度量 §4.25）。v1.2（期末日期直接取 TimeFrame_Max 单日过滤）。v1.1（对齐 Label_&_Product_Type_table.md 度量值写法）
- **关联文件**: Sales Performance Details by Channel/Sales_Performance_Details_ms.md；Sales & Inventory Penetration Trend/Sales_&_Inventory_Table.md
- **备注**: v1.3 / v1.4 / v1.5（Sales Performance Details）与 v1.4–v1.8（Sales & Inventory 表格）的详细变更在本日志已有独立条目，此处仅保留原顶部摘要原文。

---


## [2026-12-24 11:23] DAX 修改 + 测试 SQL 修改 — Sales Performance Details 矩阵：Cell Display 空值按数据格式显示 0 + 极小负值补负号（v1.7）

- **模块**: Merchandise Performance Overview - Sales Performance Details by Channel（86 列矩阵）
- **任务**: 空值按数据格式返回对应的 0 文本（金额 币种符号 & 0 / 整数 0 / 百分比 0%，空值变的 0 不带小数位、不带正号），极小负值补负号；其余度量逻辑不改；vs LP 已是金额同比（SLS Amt This / Last − 1），EOH Unit 已取 inv_qty，均无需改动；库存字段无 stock_inv_qty，无字段替换；Row IsVisible 行过滤度量保持不变
- **操作**: 修改
- **变更内容**:
  - `Sales Performance Details Cell Display`（§4.5）：空值分支由固定 "-" 改为按 `Metric_Format` 返回固定文本——`currency` / `currency_M_K_Int_0db` → 币种符号 & "0"；`integer` / `integer_M_K_Int_0db` / `decimal_1dp` → "0"；`percent_0dp` / `percent_1dp` / `delta_pct_0dp` / `delta_pct_1dp` 与默认 → "0%"；新增 `__SignedText`（负数四舍五入后不带负号时补 "-"）；原 "-" 写法以注释保留在 RETURN 中；有值时的 SWITCH 格式化逻辑未改动
  - `Sales Performance Details Cell Value` / `Act Base Value` / `LY Base Value` / `Base Value` / `Row IsVisible`：未改动（Cell Value 保持返回空）
  - 文档同步：版本头 v1.7 与功能说明、§3.1 度量值分层、§6 血缘、注意事项 20（空值显示描述）、新增注意事项 21
  - 测试 SQL `test_Sales_Performance_Details_ms.sql`：文件头 NULL 语义说明同步（页面 Display 按格式显示 0 文本，SQL 仍输出 NULL）
- **关联文件**: Merchandise Performance Overview/Sales Performance Details by Channel/Sales_Performance_Details_ms.md；Merchandise Performance Overview/Sales Performance Details by Channel/test_Sales_Performance_Details_ms.sql
- **备注**: `Dim_ColMetric_Sales_Performance_Details.md`（列维度表定义，Metric_Format 枚举）无需改动；页面绑定不变，无需手动调整。修改后的 DAX 只写在文档中，尚未在 Power BI 模型中验证。
---


## [2026-12-24 11:40] DAX 修改 + 测试 SQL 新建 — Sales & Inventory 表格：页面绑定的 17 个数值 Value 空值返回 0 + 4 个金额 Display 空值显示 0 + 极小负值补负号（v2.0）

- **模块**: Merchandise Performance Overview - Sales & Inventory Penetration Trend（Sales 表 12 列 + Inventory 表 11 列）
- **任务**: 页面金额类 4 列绑定 Display、其余 17 列绑定数值 Value；按用户确认，只改页面用到的度量：数值类 Value 空值返回 0（`COALESCE(__Result, 0)`）+ 列格式三段数字格式，金额 Display 空值显示 币种符号 & 0 并补极小负值负号；未使用的度量不改；「空值变横杠」计算组无需取消（表内已无空值）；本模块无 vs LP / vs LY 同比列，库存字段已取 inv_qty，无字段替换；度量名称不变
- **操作**: 修改 + 新建
- **变更内容**:
  - 17 个页面绑定的数值 Value 改为 `VAR __Result = ... RETURN COALESCE(__Result, 0)`（计算逻辑不变）：`S&I Sales SLS Amt% TY Value`（§4.1）/ `S&I Sales SLS Unit TY Value`（§4.2）/ `S&I ST% TY Value`（§4.5）/ `S&I Sales SLS Unit LY Value`（§4.6）/ `S&I ST% LY Value`（§4.9）/ `S&I Sales SLS Amt YOY Value`（§4.10）/ `S&I Sales SLS Unit YOY Value`（§4.11）/ `S&I Inventory EOH Amt% Value`（§4.12）/ `S&I Inventory EOH Unit TY Value`（§4.13）/ `S&I Inventory In-transit Unit TY Value`（§4.16）/ `S&I Inventory EOH Unit LY Value`（§4.17）/ `S&I Inventory In-transit Unit LY Value`（§4.20）/ `S&I Inventory EOH Amt YOY Value`（§4.21）/ `S&I Inventory EOH Unit YOY Value`（§4.22）/ `S&I Sales SLS Amt% LY Value`（§4.26）/ `S&I Sales MD TY Value`（§4.27）/ `S&I Sales MD LY Value`（§4.29）
  - 4 个金额 Display（§4.4 SLS Amt TY / §4.8 SLS Amt LY / §4.15 EOH Amt TY / §4.19 EOH Amt LY）：空值由 "-" 改为 币种符号 & "0"，新增极小负值补负号；原 "-" 写法以注释保留在 RETURN 中
  - 未改动：4 个金额 Value（§4.3 / §4.7 / §4.14 / §4.18，页面经 Display 展示且被 Row IsVisible 与 YOY 引用，保持返回空）、2 个 MD Display（§4.28 / §4.30，页面未使用）、`S&I TimeFrame Value TY / LY`、`S&I TimeFrame Slicer IsVisible`、`S&I Row IsVisible`（EOH Unit 补 0 后 `> 0` 不成立，判定不变）
  - 文档同步：版本头 v2.0 与功能说明、§3.1 度量值分层、新增注意事项 26（各列三段格式、未改动度量清单、计算组无需取消、列格式需页面手动设置）
  - 新建测试 SQL `test_Sales_&_Inventory_Table.sql`（ClickHouse，单条语句输出 21 列 + Row_IsVisible）：参数区（行维度 / 切片器 A·B / 所选行与全局 TY·LY 区间 / product_type 切片器）、销售侧 TY·LY 与全渠道 ST% 段、库存侧 TY·LY 期末段、YOY 与行过滤标记
- **关联文件**: Merchandise Performance Overview/Sales & Inventory Penetration Trend/Sales_&_Inventory_Table.md；Merchandise Performance Overview/Sales & Inventory Penetration Trend/test_Sales_&_Inventory_Table.sql
- **备注**: 页面需手动把 17 个数值列的列格式改为三段格式（百分比 `#,##0%;-#,##0%;0%`，整数 `#,##0;-#,##0;0`）；MD 两列按用户口径绑定 Value（文档 §5 原写「经 Display」，若实际绑定 MD Display 请告知）。修改后的 DAX 只写在文档中，尚未在 Power BI 模型中验证。

---

## [2026-12-24 11:55] DAX 新建 + 测试 SQL 修改 — Sales & Inventory 表格：两张表各新增整行非空过滤度量（v2.0）

- **模块**: Merchandise Performance Overview - Sales & Inventory Penetration Trend
- **任务**: 两表各新增一个「整行非空」行过滤度量作为**备用扩展，页面未使用**（页面只挂共享的 `S&I Row IsVisible`，两表保留 / 隐藏的行完全一致，该度量不受补 0 影响，无需改动）；数值 Value 已补 0、金额 Value 保持返回空但比较时按 0 处理，故统一用 `<> 0` 判定；保留 ISNUMBER 判断以兼容「空值变横杠」计算组
- **操作**: 新建 + 修改
- **变更内容**:
  - 新增 `S&I Sales Row IsVisible`（§4.32）：Sales 表 12 列对应的 Value 任一 `<> 0` → 1，全部为空 / 0 → 0
  - 新增 `S&I Inventory Row IsVisible`（§4.33）：Inventory 表 11 列对应的 Value 任一 `<> 0` → 1，全部为空 / 0 → 0
  - 两者与共享的 `S&I Row IsVisible`（§4.31）为「并且」关系；两表按本表列判定，可见行可能不一致
  - 文档同步：§5 度量值清单（序号 32 / 33）、§7.1 / §7.2 视觉对象级别筛选、新增注意事项 27
  - 测试 SQL `test_Sales_&_Inventory_Table.sql`：外层新增 `Sales_Row_IsVisible` / `Inventory_Row_IsVisible` 两个标记列
- **关联文件**: Merchandise Performance Overview/Sales & Inventory Penetration Trend/Sales_&_Inventory_Table.md；Merchandise Performance Overview/Sales & Inventory Penetration Trend/test_Sales_&_Inventory_Table.sql
- **备注**: 两个新度量为新增，页面需在对应表格的「此视觉对象上的筛选器」里添加并设为 = 1。修改后的 DAX 只写在文档中，尚未在 Power BI 模型中验证。

---

## [2026-12-24 12:10] DAX 修改 — Sales & Inventory Trend 柱形图：库存侧 4 个度量期末日期与全局区间取交集（修复全局区间未结束时库存柱无数据）

- **模块**: Merchandise Performance Overview - Sales & Inventory Penetration Trend（柱形图）
- **任务**: 全局 This Period = 2027-01 ~ 2027-04、模块粒度 Year 时，库存侧柱形无数据而表格有数据。原因是柱形图库存侧期末日期直接取柱所在行 TimeFrame_Max（年末，超出全局区间且无快照），表格取 MIN(行 TimeFrame_Max, 全局 Max_This)。按用户确认，只改 Trend 文档库存侧 4 个度量，期末日期与全局区间取交集
- **操作**: 修改
- **变更内容**:
  - `S&I Trend EOH Amt TY Value`（§4.5）/ `S&I Trend EOH Amt% TY Value`（§4.7）：`__EndPeriodDate` 改为 `IF(ISBLANK(__ThisMax), 柱 TimeFrame_Max, MIN(柱 TimeFrame_Max, __ThisMax))`（VAR 顺序调整到 `__ThisMax` 之后）
  - `S&I Trend EOH Amt LY Value`（§4.6）/ `S&I Trend EOH Amt% LY Value`（§4.8）：`__EndPeriodDateLY` 改为 `IF(ISBLANK(__ThisMaxLY), 柱 TimeFrame_Max_LY, MIN(柱 TimeFrame_Max_LY, __ThisMaxLY))`
  - 占比度量的分子分母共用同一期末日期，随之一起变化；`data_date >= 全局起点` 的防御性框定保留
  - 未改动：销售侧 4 个度量（§4.1 ~ §4.4，区间类已是「柱区间 ∩ 全局区间」）、`S&I Trend TimeFrame IsVisible`（§4.9，当前为 = 1）
  - 文档同步：四个度量的口径 / 期末机制注释改为当前逻辑
- **关联文件**: Merchandise Performance Overview/Sales & Inventory Penetration Trend/Sales_&_Inventory_Trend.md
- **备注**: 页面绑定不变。修改后的 DAX 只写在文档中，尚未在 Power BI 模型中验证。
---

## [Dimension Cross Analysis] 模块

## [2026-10-19 15:31] DAX 新建 — Label & Product Type Inventory Structure 表格解决方案

- **模块**: Dimension Cross Analysis - Label & Product Type Inventory Structure
- **任务**: 子模块一~四（Label / Product Type Sales & Inventory Structure 主视图与交叉视图）Power BI 表格 + 柱形图解决方案
- **操作**: 新建
- **变更内容**:
  - 新建 26 个度量值（§4.1~§4.26）：主视图 8 指标 Value/Display + LP 中间度量值 2 个 + vs LP 附属 2 组；交叉视图 Cross Label / Cross PT 各 2 指标 Value/Display
  - 主视图占比分母 ALLSELECTED 六个 Slicer_ 维度表字段（label / super_season / product_type / category / md_type / division），六维度行切换一套逻辑通吃，子模块一/三共享；行字段从维度表拉取，行筛选经一对多关系自动传导双事实表，无需 TREATAS 桥接
  - 交叉视图分母 ALLSELECTED 五个交叉维度字段（保留 x 轴基数维度柱形筛选，与「移除后重加 x 轴当前值」等价），子模块二/四因交叉维度集合互异独立成套
  - 时间口径：This/Last Period 区间（Min_Last/Max_Last 直读）+ end period 范围最后快照日期末时点（LP 侧用 Max_Last 范围）+ YTD 财年区间（Fiscal_Year_First_Day）；vs LP 差值 ×10000 转 bp 在 Display 层
- **关联文件**: Dimension Cross Analysis/1 Label & Product Type Inventory Structure/Label_&_Product_Type_table.md
- **备注**: 全部指标为占比/数量/比率类，不涉及币种换算；inv 表无渠道字段，库存侧（EOH 系列、YTD ST% 分母、Cross EOH Amt%）不受渠道筛选影响；YTD ST% 分子分母渠道口径不对称为模型物理限制

## [2026-10-19 15:53] DAX 修改 — Label & PT Table 交叉视图补充金额类附属度量值

- **模块**: Dimension Cross Analysis - Label & Product Type Inventory Structure
- **任务**: 子模块二/四交叉视图金额类附属指标补充（口径文档 §7/§8/§15/§16 已由业务补入附属指标类型：SLS Amt:currency / EOH Amt:currency）
- **操作**: 修改
- **变更内容**:
  - 新增 8 个金额类附属度量值（§4.27~§4.34）：Cross Label SLS Amt / Cross Label EOH Amt / Cross PT SLS Amt / Cross PT EOH Amt 各 Value/Display；与对应占比主指标分子同维度同时间口径（SLS Amt 为 This Period 区间，EOH Amt 为快照日单日），不涉及占比分母
  - 币种处理：Value 层 ÷ Currency_ExchangeRate 换算为当前币种（RMB 汇率 = 1 时值不变），Display 层拼接 Currency_Symbol（#,##0）
  - 同步更新 §1.4 指标清单（序号 13~16）、§1.6 币种口径、§3.1 分层图、§5 度量值清单（15~18）、§6.2/6.3 备用说明、§7.6 验证 SQL、§8 注意事项 11/13
  - 金额附属度量值为备用输出，具体绑定（tooltip / 数据标签 / 轴切换）由后续视觉对象配置决定
- **关联文件**: Dimension Cross Analysis/1 Label & Product Type Inventory Structure/Label_&_Product_Type_table.md；口径文档/口径Markdown格式/Dimension Cross Analysis.md（业务已同步补入附属指标类型行）
- **备注**: SLS Amt 附属受渠道筛选影响（sales 侧），EOH Amt 附属不受（inv 表无渠道字段）

## [2026-10-20 10:12] 测试 SQL 新建 — Label & PT Table 三份拆分测试 SQL

- **模块**: Dimension Cross Analysis - Label & Product Type Inventory Structure
- **任务**: 主视图与交叉视图度量值对数测试 SQL（按视觉对象拆分三文件，字面量直嵌无用户变量）
- **操作**: 新建
- **变更内容**:
  - test_Label_&_Product_Type_table_1_主视图.sql：子模块一/三全部 8 指标，六种行维度 UNION ALL 一次输出（Row_Dimension 列区分），分母全量合计对应 ALLSELECTED 六维度；trade/inv 各自独立上卷后 LEFT JOIN（inv 同维度全量含 trade 无记录子组合）
  - test_Label_&_Product_Type_table_2_交叉视图_Label基数.sql：子模块二 SLS/EOH Amt% + 金额附属，五种图例维度一次输出，分母窗口 PARTITION BY Label 对应 ALLSELECTED 五交叉维度；行组合 trade ∪ inv（UNION ALL 再聚合还原 FULL OUTER，对齐 PBI 数据点由度量值非空驱动）
  - test_Label_&_Product_Type_table_3_交叉视图_PT基数.sql：子模块四同构，窗口 PARTITION BY Product_Type
  - NULL 传播对齐 DAX BLANK（显示 "-"）；YTD ST% 分母 COALESCE 对齐 DAX 算术 BLANK 当 0；vs LP 输出原始差值；金额附属输出 RMB 原值
- **关联文件**: Dimension Cross Analysis/1 Label & Product Type Inventory Structure/ 下上述三个 .sql
- **备注**: 参数：Platform/Store 全选不筛选，Sales This ['2026-03-29','2026-07-25'] / Last ['2025-03-30','2025-07-26']，双期快照日 '2026-07-25'/'2025-07-26'；YTD 财年第一天与 This 起点重合；sales 侧 platform IN ('JD','TM','RLE','DY') 为模型加载过滤与切片器无关

## [2026-10-20 11:35] DAX 新建 — Label & Division Table 表格解决方案（含测试 SQL）

- **模块**: Dimension Cross Analysis - Product Type Sales & Inventory Structure【Category × Division/Label】
- **任务**: 子模块五（§17~§18）SLS Amt% / EOH Amt% 及 vs LP / vs LY 附属指标表格解决方案 + 对数测试 SQL
- **操作**: 新建
- **变更内容**:
  - 新建 16 个度量值（§4.1~§4.16）：SLS Amt% / EOH Amt% 各 Value/Display + vs LP / vs LY 各 Value/Display + LP / LY 中间度量值 4 个；分母 ALLSELECTED(Slicer_Category[category]) 组内分母（保留 Division/Label 视觉对象筛选器，组内占比之和 = 100%），Division 分组表与 Label 分组表共用一套度量值
  - vs LP 与 vs LY 双独立基线：vs LP 读 Last Period 日期切片器（Min_Last/Max_Last）；vs LY 读 Min_This/Max_This 表的 TimeFrame_Min_LY/TimeFrame_Max_LY 字段（财年同期映射，与 LP 切片器无关）；EOH 三个快照日各自独立取值（This = Max_This 范围、LP = Max_Last 范围、LY = Max_This _LY 字段范围各自最后快照日）
  - 测试 SQL test_Label_&_Division_table.sql：一个文件两段独立 SQL（SQL 1/2 Division 分组、SQL 2/2 Label 分组/brand 字段），窗口 PARTITION BY 分组键还原组内分母；trade ∪ inv UNION ALL 再聚合还原 FULL OUTER；差值 CASE 拦截 NULL 对齐 DAX ISBLANK；参数：Platform/Store 全选不筛选，This/LP/TY/LY = ['2026-03-29','2026-07-25']/['2025-03-30','2025-09-27']/['2026-03-29','2026-07-25']/['2025-03-30','2025-07-26']，三快照日 '2026-07-25'/'2025-09-27'/'2025-07-26'
- **关联文件**: Dimension Cross Analysis/2 Product Type Sales & Inventory Structure/Label_&_Division_table.md；同目录 test_Label_&_Division_table.sql
- **备注**: 用户澄清分母口径为组内分母（Division/Label 视觉对象筛选器固定单值，页面多表分组展示，占比之和 = 100%）；口径文档§17/§18业务定义与公式列的“占所有 Category”表述按此澄清理解

## [2026-10-20 11:52] 口径类型统一 — integer_bp 更名 delta_bp

- **模块**: Dimension Cross Analysis - Label & Division Table / 口径文档
- **任务**: 附属指标类型命名统一（integer_bp → delta_bp，对齐《数据类型和格式总览》标准类型名）
- **操作**: 修改
- **变更内容**:
  - Label_&_Division_table.md：13 处（§1.2 指标清单 4 处、§3.1 分层图 1 处、4 个 Display 度量值注释、§5 度量值清单 4 处）
  - 口径文档 Dimension Cross Analysis.md：6 处附属指标类型行（§1/§2/§9/§10 各 1 处、§17/§18 各 1 处）
  - 数据格式与显示行为不变：`#,##0bp;-#,##0bp;0bp`（不含正号，负数自带负号，零值 0bp），与同看板既有 delta_bp 实现惯例一致
- **关联文件**: Dimension Cross Analysis/2 Product Type Sales & Inventory Structure/Label_&_Division_table.md；口径文档/口径Markdown格式/Dimension Cross Analysis.md
- **备注**: SKU Sales Tracking.md（另一 Tab 口径文档）中仍有自定义 integer_bp 数据类型/格式定义块（Top Size 附属指标引用），本次未动，如需全局统一另行确认

## [2026-10-21 09:48] DAX 新建 — MD Sales Table 表格/柱形图解决方案（含测试 SQL）

- **模块**: Dimension Cross Analysis - MD Sales Structure
- **任务**: 子模块六（§19~§20）SLS Amt% / SLS Amt / SLS Amt% vs LP / MSRP Amt% / MSRP Amt / MSRP Amt% vs LP 六指标解决方案 + 对数测试 SQL
- **操作**: 新建
- **变更内容**:
  - 新建 14 个度量值（§4.1~§4.14）：六指标各 Value/Display + LP 中间度量值 2 个；分母 ALLSELECTED(Slicer_Md_Type[md_type]) 保留 Division/渠道/商品维度切片器筛选（单选组内占比、全选全局占比，一套度量值兼容）；行维度 md_type 单级，全部指标取自 sales 单表（net_sales_amt / msrp_net_sales_amt），无库存表无期末时点
  - bp 转换位置变更：SLS Amt% vs LP / MSRP Amt% vs LP 的 ×10000 转换在 Value 层完成（Value 直接返回 bp 数值），柱形图 Y 轴绑定 Value 时刻度即 bp 数值；Display 层仅拼接 "bp" 后缀不再乘算（类型 integer_bp，本次方案独立命名）
  - 金额附属 SLS Amt / MSRP Amt 为 currency：Value 层 ÷ Currency_ExchangeRate，Display 层拼 Currency_Symbol（#,##0）
  - 测试 SQL test_MD_Sales_table.sql：单段独立执行，division × md_type 全组合 + 窗口 PARTITION BY division 还原分母；bp 差值 ×10000 直接输出对齐 Value 层；参数 This ['2026-03-29','2026-07-25'] / LP ['2025-03-30','2025-09-27']（沿用同看板）
- **关联文件**: Dimension Cross Analysis/3 MD Sales Structure/MD_Sales_table.md；同目录 test_MD_Sales_table.sql
- **备注**: 用户澄清本次 vs LP 类型用 integer_bp（独立于其他方案的 delta_bp 命名），且 bp 转换放 Value 层因 vs LP 度量值用于柱形图 Y 轴（刻度需为 bp 数值）；Y 轴/排序绑 Value（数值），表格展示绑 Display（文本），注意事项 1 已写明不可混绑

## [2026-10-21 15:22] DAX 新建 — Handbags Sales_ms 字段参数动态行维度解决方案

- **模块**: Dimension Cross Analysis - Handbags Sales Analysis by Dimension
- **任务**: 子模块十一（§48~§52）七指标（SLS Amt / SLS Amt% / SLS Amt% vs LP / SLS Unit / EOH Unit / EOH Unit vs LP / ST%）矩阵解决方案，字段参数动态行维度 + 双事实表 TREATAS 桥接
- **操作**: 新建
- **变更内容**:
  - 新建 17 个度量值（§4.1~§4.17）：七指标各 Value/Display + LP 中间度量值 2 个（LP SLS Amt% / LP EOH Unit）+ IsEmpty 行可见性 1 个
  - 字段参数路由：行区域 Field_Parameter_Store_Name[NAMEOF 列]，行筛选自动落 trade 表当前维度列（分子无需路由）；SELECTEDVALUE(参数名列) 读当前字段名 → SWITCH 五分支路由占比分母（ALLSELECTED trade[当前字段]）与 inv 侧 TREATAS 桥接
  - inv 桥接：SWITCH 五分支 TREATAS(VALUES(trade[当前字段]), inv[同名字段]) + inv[category]="Handbags"（Size 模式必需，尺码跨品类）；数据字典已确认 inv 表五字段齐备
  - 渠道上下文：Button_Store_Name 单选 TREATAS 施加 trade[shop_name]，TTL = 显式 IN 六实际值（TM/JD/RLE_CN/DY_Family/DY_W/DY_M）；inv 侧不受渠道影响（无渠道字段）
  - 前置筛选：trade 侧依赖页面视觉筛选器 Slicer_Category="Handbags" 关系传导；inv 侧 DAX 显式条件保证；Category 模式下 SLS Amt%=100% 为口径正确语义
  - SLS Amt% vs LP 的 ×10000 在 Display 层（表格场景）；EOH Unit vs LP 为变化率 percent_0dp 不含正号（按口径）
- **关联文件**: Dimension Cross Analysis/4 Handbags Sales Analysis by Dimension/Handbags_Sales_ms.md
- **备注**: 测试 SQL 未输出（本轮未要求），验证方法见方案 §7；s02 表 dt 字段、net_sales_amt 为 PQ 行级列（SQL 验证按 product_qty×sales_price 还原）

## [2026-10-21 16:40] DAX 修改 — Handbags Sales_ms 字段参数多选支持 + 渠道上下文范式修正

- **模块**: Dimension Cross Analysis - Handbags Sales Analysis by Dimension
- **任务**: 字段参数切片器支持多选（路由架构去参数表依赖）+ 渠道上下文 IF/TREATAS 表降级问题修正
- **操作**: 修改
- **变更内容**:
  - 路由架构重写：废弃 SELECTEDVALUE(参数名列) → SWITCH 五分支（多选时 SELECTEDVALUE 返回 BLANK 失效），改为天然路由——ISINSCOPE(trade 五个动态维度列) 判定行上字段 + VALUES(trade[字段]) 读当前行值，不读参数表，单选 / 多选 / 任意字段组合同一套逻辑
  - SLS Amt% / LP SLS Amt% 分母：SWITCH 五分支 ALLSELECTED(单列) 改为 ALLSELECTED(trade 五列) 整体移除行区域分组（单选 / 多选统一）；Handbags 前置筛选位于 Slicer_Category 表列（一对多关系传导），不受 trade 列 ALLSELECTED 影响；不使用 REMOVEFILTERS（会误删列上外部显式筛选）
  - EOH Unit / LP EOH Unit / ST% 库存侧桥接：SWITCH 五分支 TREATAS 改为 SUMX + FILTER 行上字段谓词匹配（(NOT ISINSCOPE) || inv[同名字段] IN VALUES(trade[字段]) 五谓词 AND）——行上字段精确匹配当前行值、非行字段短路放行（不传 trade 值域，纯库存无销售记录的 SPU / 子类 / 季节 / 尺码组合不漏算）；总计行五谓词全放行 → Handbags 全量库存，行值域与总计自洽
  - 渠道上下文：IF(__Store="TTL", TREATAS(...), TREATAS(...)) 改为 IF 分支均为 FILTER 迭代表范式（__IsAllStore 布尔 + FILTER(ALL(trade[shop_name]), IN/等于 条件)）——TREATAS 经 IF 分支会被降级为标量，禁用；变更应用于 SLS Amt / SLS Amt% / LP SLS Amt% / SLS Unit / ST% 全部 trade 侧度量值
  - 行区域字段说明修正：字段参数列 Field_Parameter_Store_Name[Field_Parameter_Store_Name] 由引擎自动展开为所选字段的实际值（单选单列 / 多选多列），删除原“必须使用 NAMEOF 列”警告；§6.2 切片器单选限制解除
  - 机制章节同步重写（§1.1/§1.2/§1.5/§1.6/§2/§3.1/§3.2/§3.3/§6/§7/§8，新增注意事项 13 inv 桥接性能）
- **关联文件**: Dimension Cross Analysis/4 Handbags Sales Analysis by Dimension/Handbags_Sales_ms.md
- **备注**: 行维度扩展时需同步三处（ALLSELECTED 列清单 / ISINSCOPE+VALUES 变量 / FILTER 谓词）；单选模式语义与原逐字段 TREATAS 等价

## [2026-10-22 09:20] 测试 SQL 新建 — Handbags Sales_ms 四段对数文件（多选架构全覆盖）

- **模块**: Dimension Cross Analysis - Handbags Sales Analysis by Dimension
- **任务**: 输出 Handbags_Sales_ms 测试 SQL，一个文件四段：总计 / spu_model / spu_model+ax_sub_class / 五维明细，对齐字段参数切换的四种行维度状态（含 v1.1 多选架构）
- **操作**: 新建
- **变更内容**:
  - 新建 test_Handbags_Sales_ms.sql（342 行，四段独立执行）：段 1 总计（ISINSCOPE 全 FALSE 口径，SLS Amt% = 100%）；段 2 spu_model 分组（单选 Model）；段 3 spu_model + ax_sub_class 分组（多选 Model + Subclass）；段 4 五维组合明细（全选，SKU 级）
  - 行值域机制：值域 = trade WHERE category='Handbags' 的分组列 DISTINCT（全期，不受时间 / 渠道限制——dt 与渠道均在度量值 CALCULATE 内），inv 纯库存组合经值域 LEFT JOIN 天然排除；维度列 NULL 用 <=> NULL 安全 JOIN（对齐 PBI (Blank) 行）
  - 占比分母 = SUM() OVER ()（对齐 ALLSELECTED 五列整体移除，与分组粒度无关）；vs LP 输出原始差值小数（×10000 在 Display 层）；NULL 语义全部对齐 DAX（分子 NULL→NULL / vs LP 单侧 NULL→NULL / EOH vs LP 零值拦截 / ST% 加法 BLANK 当 0）
  - 参数沿用同看板惯例：渠道 TTL（六值 IN）、This ['2026-03-29','2026-07-25']、LP ['2025-03-30','2025-09-27']、快照日 '2026-07-25' / '2025-09-27'
  - 同步更新方案文档 §7 验证方法（指向测试文件 + 四段对数表 + 值域 / NULL / IsEmpty 对数说明）
- **关联文件**: Dimension Cross Analysis/4 Handbags Sales Analysis by Dimension/test_Handbags_Sales_ms.sql；Handbags_Sales_ms.md（§7）
- **备注**: net_sales_amt 按行级 ROUND(product_qty×sales_price,6) 还原；段 4 行数为 SKU 级明细量级，对数时可按维度值先筛选

## [2026-10-22 11:05] DAX 新建 — Item Stockout_Table 双表格 Top 100 解决方案（SPU/SKU 切换 + 三元组桥接）

- **模块**: Dimension Cross Analysis - Item Stockout & Slow Mover Alert
- **任务**: 子模块七（§21~§33）十三个指标双表格（SPU / SKU 按钮书签切换，各取 SLS Amt Top 100）解决方案，命名为 Item_Stockout_Table
- **操作**: 新建
- **变更内容**:
  - 新建 33 个度量值（§4.1~§4.33）：Rank 2 个（SPU Rank / SKU Rank）+ 十三个指标 Value/Display 26 个（SLS Amt / SLS Units / EOH / In-transit / Weeks Cover / MTD / YTD / ST% / AUR / MD / Alert / Available Sizes / Replenishment）+ 属性度量 5 个（US Style / AX Class / SPU Image 一对一属性 SELECTEDVALUE，Product Tag / Special Supply inv 桥接）
  - 行主键三元组（业务修正）：(spu_id / sku_id, product_type, special_series) 为唯一键——product_type / special_series 一对多（同一主键展开多行各自排名），us_style / ax_class / spu_img_url 一对一经值区域度量输出，不进字段井（避免六列行分组下视觉级 Rank 筛选器落地为跨列组合筛选侵入候选集）
  - Rank 四键决胜：金额 DESC → 主键（spu_id / sku_id）→ product_type → special_series 字母序 ASC——三元组主键下仅一列决胜无法消除同行并列，四键保证名次唯一；relation = ADDCOLUMNS(ALL(主键三列), @Amt) 物化候选金额，ALL 三列整体清除行分组与视觉级落地的组合筛选；候选排除空白主键与当期无金额
  - 单度量双维度：trade 侧零分支（行分组筛选自动传导）；inv 侧 ISINSCOPE(trade[spu_id]) 判定 + TREATAS 三列交集桥接 + IF 标量双分支（TREATAS / CALCULATETABLE 不经 IF 传递）——除 Rank 外每指标一个度量两表通用
  - Alert 优先级聚合（用户裁定）：SPU 表该组合任一 sku 缺货→"缺货"，否则任一滞销→"滞销"，否则"其他"；快照日无 inv 记录返回 BLANK；oos_tag 判空含空字符（LEN(TRIM)>0）
  - 渠道：Slicer_Platform_Selection / Slicer_Store_Name 与 trade 表一对多自动传导（不显式处理，Top 100 候选随筛选收窄）；inv 侧无渠道字段不受影响，ST% / Weeks Cover 分子分母渠道不对称为物理限制
  - Product Tag / Special Supply（用户裁定进表）：SKU 表快照日单行 MAX 单值；SPU 表 distinct 顿号拼接
  - 视觉级筛选器：Rank 介于 1 与 100（含下界）+ SLS Amt Value 不为空双保险；行排序按 Rank 升序
  - MTD / YTD 起点读 Slicer_Time_Frame_Max_This 表 Fiscal_Month_First_Day / Fiscal_Year_First_Day；MD 行级乘积 NULL 行不计入 + 分母 0/任一侧 BLANK 拦截（1-BLANK=1 失真防护）；总计行不特判（交由视觉对象默认生成）
- **关联文件**: Dimension Cross Analysis/4 Item Stockout & Slow Mover Alert/Item_Stockout_Table.md
- **备注**: 测试 SQL 本轮未要求，还原要点见方案 §7；口径修正项（§25 分子分母写反、§28 ST% 数量口径、§33 reph_qty 以字段为准）已内嵌

## [2026-10-22 14:00] DAX 新建 — Handbags & Outwear Sales Performance 矩阵解决方案（含列维度表）

- **模块**: Dimension Cross Analysis - Handbags Sales Performance
- **任务**: 子模块十（§43-§47）Handbags/Outwear 前置筛选 + spu_model 行维度 × Store 渠道列指标矩阵解决方案（列维度表单独文件输出）
- **操作**: 新建
- **变更内容**:
  - 新建 Dim_ColMetric_Handbags&Outwear_Sales_ms.md：断开列维度表 31 行，三层 ChannelGroup（仅 Store）> Label（TTL + 6 店铺）> ColName；TTL 7 列（SLS Unit / SLS Amt / SLS Amt% / Amt vs LP / ST% / EOH / EOH vs LP）+ 6 店铺 × 4 列（SLS Unit / SLS Amt / SLS Amt% / vs LP，组合一致）；Label_Value 映射 shop_name（TM / JD / RLE_CN / DY_Family / DY_W / DY_M）；ColName 拼 Metric_ID 前缀避同名排序冲突；_Sort 字段 10 起步长 10
  - 新建 Handbags_&_Outwear_ms.md（7 个度量值，参照 Sales Performance Details by Channel 架构）：Act / LY / Base 总路由 + Cell Value / Display / Font Color / Background Color；渠道上下文 UNION+FILTER（TTL = ALLSELECTED 移除视觉内部 shop_name 筛选保留外部切片器）；vs LP 三种派生（Amt vs LP 比值 / vs LP 占比差值 / EOH vs LP 双快照比值）分子经整表 REMOVEFILTERS + ChannelGroup + Label_Value + 基础 ColType 三条件重路由
  - SLS Amt% 分母 ALLSELECTED('Slicer_Spu_Model') 整表：spu_model 按 sort_order 按列排序，单列 ALLSELECTED 无法剥离组合筛选中的 sort_order 部分（行维度筛选残留 → 占比恒 100% 坑），必须整表写法
  - inv 侧（EOH / EOH vs LP / ST% 库存侧）TREATAS(VALUES(trade[spu_model]), inv[spu_model]) 单字段桥接（行维度唯一，总计 = 可见行之和）+ inv[category] IN {"Handbags", "Outwear"} 显式限定（不依赖页面筛选器传导）
  - Display 层 BLANK 一律返回 BLANK()（非 "-"）：矩阵检测该行全部度量值均为 BLANK() 时自动隐藏行（含层级），无需 IsEmpty 视觉级筛选器
  - 口径格式：percent_0dp 不含正号（Amt vs LP / EOH vs LP 变化率）；integer_bp（vs LP 占比差值 ×10000 转 bp 在 Display 层）；currency 币种符号 + 千分位整数（Value 层汇率换算）
- **关联文件**: Dimension Cross Analysis/7 Handbags Sales Performance/Dim_ColMetric_Handbags&Outwear_Sales_ms.md；Handbags_&_Outwear_ms.md
- **备注**: 待确认项 #9（'Outwear' 疑似 'Outerwear'，以底表实际取值为准，确认后仅调整度量值内 IN 清单）；行维度 Slicer_Spu_Model 与 trade 一对多关系自动传导无需显式 DAX；EOH / ST% 库存侧不受渠道影响（inv 无渠道字段，且仅存在于 TTL 列）；表名含 "&" 引用需单引号

## [2026-10-22 16:30] DAX 修改 — Handbags & Outwear_ms 移除 inv 桥接 + Display 扩展格式 + Outerwear 笔误修正

- **模块**: Dimension Cross Analysis - Handbags Sales Performance
- **任务**: 三项调整——① inv 侧移除 TREATAS 桥接改关系自然传导；② Cell Display 补充 5 种扩展格式；③ 口径文档 'Outwear' 笔误确认修正为 'Outerwear'
- **操作**: 修改
- **变更内容**:
  - inv 侧（EOH / EOH vs LP / ST% 库存侧）：Slicer_Spu_Model 与 trade / inv 均建一对多关系（共享维度模式），行筛选经关系自动传导双表，移除全部 TREATAS（Act / LY 共 3 处聚合）；保留 inv[category] IN {"Handbags", "Outerwear"} 显式限定（不依赖 Slicer_Category 与 inv 的关系配置）
  - 总计行语义补录：总计行无 spu_model 行分组，trade / inv 两侧均为品类全量（行值域仅 3 个 model，总计 ≠ 明细行之和），需总计 = 展示行之和时关闭矩阵总计行（注意事项 5）
  - Cell Display 补充 5 种扩展格式（对齐参考方案 Sales_Performance_Details_ms）：currency_M_K_Int_0db / integer_M_K_Int_0db（M/K 缩写）、percent_1dp / delta_pct_1dp（1 位小数）、decimal_1dp；当前无列使用，预留便于后续快速调整
  - 'Outwear' 笔误修正：口径文档待确认项 #9 已确认为笔误，底表实际值 'Outerwear'；度量值 IN 清单与两份文档全文同步更新
- **关联文件**: Dimension Cross Analysis/7 Handbags Sales Performance/Handbags_&_Outwear_ms.md；Dim_ColMetric_Handbags&Outwear_Sales_ms.md
- **备注**: 若模型中 Slicer_Spu_Model 未与 inv 表建关系，inv 侧需回退 TREATAS 桥接（方案注意事项 2 已注明回退写法与参考）

## [2026-10-22 18:00] DAX 修改 + 测试 SQL 新建 — Handbags & Outwear_ms 品类硬编码移除（改双侧关系传导）+ 两段对数文件

- **模块**: Dimension Cross Analysis - Handbags Sales Performance
- **任务**: ① 移除度量值内 inv[category] IN 品类硬编码，改 Slicer_Category 与 trade / inv 双侧一对多关系自动传导；② 输出测试 SQL（MySQL 语法、字面量直嵌不支持变量）
- **操作**: 修改 + 新建
- **变更内容**:
  - 品类硬编码移除：Slicer_Category 与 trade / inv 均建一对多关系（建模前提），品类筛选经双侧关系自动传导，移除 3 处聚合的 `inv[category] IN {"Handbags", "Outerwear"}`（__EOHUnit / __InvAmt_End / __EOHUnit_LP）——后续品类切换（改值 / 增删值）仅需修改视觉对象筛选器配置，无需触碰 DAX；若 Slicer_Category 未与 inv 建关系需回退显式条件（注意事项 5 注明回退位置）
  - 同步更新：顶部关联维度行（一对多关系 × 2）、§1.1 / §2 / §3.5 / §6 血缘图 / §7 注意事项 5、11 + 新增注意事项 15（测试 SQL 引用）；维度表头注释同步
  - 新建 test_Handbags_&_Outwear_ms.sql（225 行，两段独立执行）：段 1 TTL 7 指标（行 = spu_model，渠道 = 六值 IN）；段 2 六 Store 列 4 指标（行 = Store × spu_model，store_label 映射 TM/JD/RLE_CN/DY_Family/DY_W/DY_M）
  - 参数字面量：This ['2026-03-29','2026-07-25'] / LP ['2025-03-30','2025-07-26'] / 双期快照日 '2026-07-25' 与 '2025-07-26'
  - NULL 语义逐项对齐 DAX：占比分子 NULL 输出 0（DIVIDE(BLANK,x)=0）/ Amt vs LP 的 this NULL 按 0 处理（→ -1）/ ST% 单侧 NULL 按 0（加法 BLANK 当 0）/ EOH vs LP 双侧拦截 / vs LP 输出原始差值小数（×10000 转 bp 在 Display 层）；行值域 = Slicer_Spu_Model 三值全集，全 NULL 行页面自动隐藏对数忽略；FIELD() 按页面 sort_order 排序
- **关联文件**: Dimension Cross Analysis/7 Handbags Sales Performance/Handbags_&_Outwear_ms.md；Dim_ColMetric_Handbags&Outwear_Sales_ms.md；test_Handbags_&_Outwear_ms.sql
- **备注**: TTL = ALLSELECTED([shop_name]) 全值域，SQL 按六值 IN 对数——若底表存在六值外 shop_name 页面会含，差异需核对；对数假设无外部渠道切片器筛选

## [2026-10-23 10:30] DAX 修改 — Item Stockout_Table v2.0 维度收敛为单列主键 + 属性字段全部指标化

- **模块**: Dimension Cross Analysis - Item Stockout & Slow Mover Alert
- **任务**: 需求变更——模块维度收敛为单列 spu_id/sku_id，七个属性字段全部指标化输出（最新值规则），排名与指标聚合按主键粒度
- **操作**: 修改（文档整体重写，v1.0 三元组结构废止）
- **变更内容**:
  - 字段井由三元组 (spu_id/sku_id, product_type, special_series) 收敛为单列主键——最终展示不重复的 spu_id/sku_id；product_type/special_series 转属性指标输出
  - 属性字段指标化（7 个，用户两轮裁定取值规则）：trade 侧六字段（us_style/ax_class/product_type/special_series/spu_img_url/special_supply）= This Period 区间 + 主键筛选下 MAX(dt) 那天 distinct 顿号拼接（同日多值常态全部拼接；一对一属性退化单值；区间无记录/当天全空白→BLANK）；Product Tag = inv 快照日 distinct 拼接（该表独有字段从 inv 取）；special_supply 改源为 trade（v1.0 曾从 inv 桥接）
  - Available Sizes 维持不取最新：快照日全部尺码（inv_qty>0）distinct 拼接（口径 §32 原文语义，与属性最新值规则明确区分）
  - Rank 由四键决胜简化为两键（金额 DESC → 主键 ASC）：主键单列在候选集内唯一，两键即保证名次唯一；relation 简化为 ALL(主键单列)
  - 全部指标聚合粒度扩大：主键全量（跨 product_type/special_series/尺码/渠道明细汇总）；inv 桥接由三列 TREATAS 交集简化为主键单列 TREATAS
  - 度量值数 33 → 35（新增 Product Type / Special Series 属性度量；US Style/AX Class/SPU Image/Special Supply 由 SELECTEDVALUE 单值模式重写为最新日期拼接模式；Product Tag 由 SPU拼接/SKU单值双模式统一为拼接模式）
  - 机制章节同步重写（§1.1/§1.2/§1.3 新增属性取值规则/§1.6/§1.7/§2/§3.1~§3.4/§5/§6.1/§7/§8 重写，注意事项 17 条）
- **关联文件**: Dimension Cross Analysis/4 Item Stockout & Slow Mover Alert/Item_Stockout_Table.md
- **备注**: 头部版本记录保留 v1.0→v2.0 演进说明；测试 SQL 未输出（本轮未要求），还原要点见 §7（属性字段 SQL 还原 = MAX(dt) 当天 GROUP_CONCAT distinct）

## [2026-10-23 15:40] DAX 修改 — Item Stockout_Table v2.1 Rank 度量性能优化（无 relation 窗口计算）

- **模块**: Dimension Cross Analysis - Item Stockout & Slow Mover Alert
- **任务**: 两个 Rank 度量卡顿优化——用户反馈“表中每一行都要去计算一次 ADDCOLUMNS”（relation 为表表达式时每单元格物化一次候选集）
- **操作**: 修改
- **变更内容**:
  - SPU Rank / SKU Rank 重写为 RANK 无 relation 用法：RANK(DENSE, ORDERBY(金额 CALCULATE DESC, 主键 ASC), LAST)——省略 relation 时默认 ALLSELECTED(orderBy 中的所有列)（官方文档语义），引擎对查询行集执行一次窗口排序计算（窗口函数下推，O(行数 log 行数)），废弃 FILTER(ADDCOLUMNS(ALL(主键), @Amt)) 表达式 relation（每单元格完整物化一次候选集，O(行数 × 候选集)，卡顿根源）
  - 空白主键行排除迁移：原 relation 内 FILTER 排除 → 视觉级列筛选器「spu_id/sku_id 不为空」（列筛选器直接收窄查询行集，Rank 无 relation 行集同步收窄；文本列 NULL 与空字符均归 (Blank) 组被排除）——§3.2 / §6.1 视觉级筛选器由两条扩为三条
  - blanks = LAST：金额 BLANK 行强制垫尾（净销售含负值退货，DEFAULT 的数值空白位于 0 与负值之间会插入名次序列）；当期无金额行不占有效名次 + 外层 IF 拦截（区间筛选排除）
  - ORDERBY 表达式约束写入注释：必须按行集行上下文求值（内联 CALCULATE），不可引用当前行标量 VAR（全行集排序键同值、名次恒 1）
  - 机制章节同步重写（§1.6 新增无 relation 窗口计算条 / §3.1 分层图 / §3.3 改名“排名行集与窗口计算” / §8 注意事项 5-6 重写含“禁止改回”警示）；头部版本记录 v2.1
- **关联文件**: Dimension Cross Analysis/4 Item Stockout & Slow Mover Alert/Item_Stockout_Table.md
- **备注**: 排名语义不变（金额降序 + 主键字母序决胜，名次唯一，Top 100 恰好 100 行）；对数时需确认表格已配三条视觉级筛选器（新增主键不为空）

## [2026-10-23 17:10] DAX 修改 — Item Stockout_Table v2.2 Rank 回退 relation 用法 + 行筛选改原生 TopN 列筛选器

- **模块**: Dimension Cross Analysis - Item Stockout & Slow Mover Alert
- **任务**: 修复 v2.1 Rank 无 relation 写法报错"已省略 RANK 的关系参数，并且其 ORDERBY 子句包含非引用列表达式。不支持此操作"，并重新定位性能根源
- **操作**: 修改
- **变更内容**:
  - SPU Rank / SKU Rank 回退 relation 用法（v2.0 模式）：RANK(DENSE, FILTER(ADDCOLUMNS(ALL(主键), @Amt, CALCULATE), 非空白 && @Amt 非空), ORDERBY(@Amt DESC, 主键 ASC))——引擎约束实证：**RANK 省略 relation 时 ORDERBY 仅允许简单列引用**（引擎依 orderBy 列构建默认行集），CALCULATE 等度量表达式作排序键直接报错；按度量值排名必须显式指定 relation
  - 性能根源重新定位：卡顿元凶非 relation 本身，而是「Rank 介于 1 与 100」**度量筛选器**（迫使引擎对全部主键分组逐组求值 Rank，每组物化一次候选集，O(行数 × 候选集)，数万主键量级下明显卡顿）
  - 行筛选改原生「前 N 个」列筛选器：spu_id/sku_id 前 100 个（按 Item Stockout SLS Amt Value 降序）——引擎单遍分组求值排序度量取 TopN，Rank 仅对可见 100 行求值；候选表跨行共享（各行候选求值上下文一致，ALL(主键) 移除行内差异筛选，引擎缓存复用，有效成本 = 一次候选物化 + 100 次名次匹配）
  - 视觉级筛选器三条定型：①主键 前 100 个（TopN 列筛选器）②SLS Amt Value 不为空 ③主键 不为空；**禁止配置 Rank 区间度量筛选器**（§3.2 / §6.1 / §8 注 5-6 明示）
  - 排名恒为全局真实名次：TopN 落地筛选被候选集 ALL(主键) 移除，可见行恰为全局 Top 100 → 显示 1..100；边界并列提示（TopN 引擎并列打破不确定，金额完全相等且恰跨第 100 名边界时与 Rank 决胜链可能不一致，6 位小数精度下概率极低）
  - 机制章节同步重写（§1.6 / §1.7 / §3.1 / §3.2 / §3.3 / §4.1 / §4.2 / §6.1 / §8，头部版本记录 v2.2，v2.1 条目标注"被引擎约束拒绝，已回退"保留实证）
- **关联文件**: Dimension Cross Analysis/4 Item Stockout & Slow Mover Alert/Item_Stockout_Table.md
- **备注**: 排名语义与 v2.0 完全一致（金额降序 + 主键字母序决胜，名次唯一）；落地操作：①两个 Rank 度量替换为 §4.1/§4.2 代码 ②删除视觉对象上「Rank 介于 1 与 100」筛选器 ③新增「spu_id/sku_id 前 100 个（按 SLS Amt Value 降序）」列筛选器

## [2026-10-23 18:20] DAX 修改 — Item Stockout_Table v2.3 Alert 判定规则修订 + 测试 SQL 输出

- **模块**: Dimension Cross Analysis - Item Stockout & Slow Mover Alert
- **任务**: Alert 判定规则修订（业务确认）+ TopN 列筛选器定型确认 + 输出两段测试 SQL
- **操作**: 修改
- **变更内容**:
  - Alert 判定规则修订（§4.23 / §1.2 / §8 注 8）：缺货 = oos_tag = "1"（String 字面量，用户确认字段为 String 类型）；滞销 = computed_product_tag = 'slow mover'；其他 = 有快照日记录但两条件均不成立；两条件 SKU 级互斥（oos_tag="1" 时 tag 必不为 'slow mover'）——SKU 表单行判定免优先级（结构与 SPU 分支同构，单行下聚合退化）；SPU 表按最高预警级别聚合（任一 sku 缺货 → "缺货"，否则任一滞销 → "滞销"，否则"其他"）；废弃原"oos_tag 不为空且 tag<>/='slow mover'"两分支判定与 oos_tag 判空含空字符逻辑（NULL 语义安全：oos_tag NULL 时 <>"1" 不成立）
  - 新建 test_Item_Stockout_Table.sql（328 行，两段独立执行）：SQL 1/2 SPU 维度（GROUP BY spu_id，Alert 优先级聚合 MAX(CASE)）、SQL 2/2 SKU 维度（GROUP BY sku_id，单行互斥判定）；每段 ORDER BY sls_amt_this DESC + 主键 ASC + LIMIT 100（对齐 PBI TopN 列筛选器与行序）；DENSE_RANK() 两键决胜对齐 PBI Rank
  - SQL 结构：trade_base（This Period + 主键非空）→ trade_maxdt（主键 MAX(dt)）→ trade_attr（最新日期当天 distinct 属性顿号拼接，NULLIF(TRIM()) 排空白）→ trade_agg（指标聚合，net_sales_amt 行级还原，MD 行级乘积 CASE 拦截 NULL）→ inv_agg（快照日单日，库存三指标 + Alert 判定 + Available Sizes（inv_qty>0 尺码拼接）+ Product Tag 拼接）→ LEFT JOIN 主查询（ST% / Weeks Cover / AUR / MD 空值边界全部 CASE 拦截对齐 DAX）
  - 参数：Platform / Store 全选、This Period ['2026-03-29','2026-07-25']、快照日 '2026-07-25'（用户确认 end period 最后一天，非参数模板残留的 '2025-07-26'）、财月首日 '2026-06-28'、财年首日 '2026-03-29'（YTD 与 This Period 重合）；Last Period / Last Year / This Year 组参数本方案无 vs 指标不参与计算，参数区留档
  - 同步更新方案文档 §7 验证方法（指向测试文件 + 两段结构 + 参数区）；头部版本记录 v2.3
- **关联文件**: Dimension Cross Analysis/4 Item Stockout & Slow Mover Alert/Item_Stockout_Table.md；test_Item_Stockout_Table.sql
- **备注**: TopN 列筛选器沿用 v2.2 定型（用户确认"直接使用自带的 TopN 列筛选器"）；对数时 PBI 表格 100 行 vs SQL 前 100 行逐列比对

## [2026-10-26 10:30] DAX 新建 — Top_SKUs_Analysis_Table Top 部分表格解决方案（每 category Top3 SKU）

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（Top 部分）
- **任务**: 子模块九 TOP 部分（§40 Weeks Cover / §41 SLS Units / §42 EOH + 属性列 Product Photo / Product Type / Price / Predictive Buy）每 category Top3 SKU 平铺表格解决方案；OPP 部分（§43~§49）后续另行方案
- **操作**: 新建
- **变更内容**:
  - 新建 14 个度量值（§4.1~§4.14）：SLS Amt（隐藏排序依据）Value/Display + SKU Rank / Sort Key 排名排序 2 个 + 属性度量 4 个（category+sku_id 分组下最新日期值，Item Stockout §1.3 同模式）+ SLS Units / EOH / Weeks Cover 各 Value/Display
  - 行分组双列（category + sku_id，平铺表格无层级小计）；Top3 行筛选 = 视觉级「Top SKUs SKU Rank 介于 1 与 3」组内排名度量筛选器（金额降序 + sku_id 字母序决胜名次唯一；原生「前 N 个」列筛选器为全局 TopN 不分组，不适用；区间含下界排除 BLANK）——双度量分工（用户裁定：Sort Key 编码"类别排名×权重+组内排名"，另设组内排名度量配筛选器）
  - Sort Key 行排序键 = 类别排名 × 1,000,000 + 组内排名（全局唯一：category 块按 SLS Amt 降序、块内 sku 按金额降序，行序完全确定；权重前提单 category sku 数 < 1,000,000）
  - 候选上下文净化（内嵌预防）：视觉级度量筛选器落地为 (category, sku_id) 跨列组合筛选，单列 ALL 无法清除——SKU Rank / Sort Key 候选金额统一 REMOVEFILTERS(两列) 清除 + TREATAS 重建候选/当前值（Top Size Sort Key 同源坑；类别排名候选同时上卷 category 粒度防 RANK 恒 1）
  - inv 侧 TREATAS(trade[sku_id] → inv[sku_id]) 单列桥接（仅 sku 粒度，无需 Item Stockout 的 ISINSCOPE+IF 分支）；快照日 REMOVEFILTERS(整表) 全局取值
  - 前置筛选 Slicer_Framework[framework]='Foundation' 经一对多关系自动传导双表（framework 字段两表齐备），DAX 不显式处理
  - Predictive Buy：String "1"→"Y" / "0"→"N" / 其余空（数据字典标注 Int32，以用户口径与底表实际取值为准，注意事项 8 注明回退写法）；Price = md_price 最新日期值（÷汇率 + 币种符号 + #,##0）；Weeks Cover 分子分母方向按 §40 修正项（库存+在途 / 销售数量）
- **关联文件**: Dimension Cross Analysis/5 Top & OPP SKUs Analysis/Top_SKUs_Analysis_Table.md
- **备注**: 测试 SQL 本轮未要求，还原要点见方案 §7（DENSE_RANK PARTITION BY category 还原组内排名、category_rank × 1000000 + sku_rank 还原 Sort Key）；对数参数 framework='Foundation'、This ['2026-03-29','2026-07-25']、快照日 '2026-07-25'

## [2026-10-26 11:40] DAX 修改 — Top_SKUs_Analysis_Table v1.1 排名候选集收窄性能修复 + Predictive Buy 改整数比较

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（Top 部分）
- **任务**: ① 修复表格加 Top SKUs Sort Key / SKU Rank 后加载超时（QueryUserError 锁定冲突，查询被取消）；② predictive_buy 实证为整数类型，比较修正
- **操作**: 修改
- **变更内容**:
  - 性能根因：v1.0 SKU Rank 候选集为 ALL(sku_id) 全模型 sku 值域——视觉级「介于 1 与 3」度量筛选器迫使引擎对全部 category+sku 行组合逐组求值 Rank，每次迭代全量值域逐候选 CALCULATE（含 TREATAS + dt 条件）→ O(行组合数 × 全值域)，数万 × 数万次聚合查询超时被取消
  - 修复：排名表整体改在 CALCULATETABLE 净化上下文（REMOVEFILTERS(category, sku_id 两列) 清除行筛选 / 视觉级组合筛选 + TREATAS 重限当前 category，外部筛选保留）中求值——候选集 = 净化上下文中的 VALUES(sku_id)（当前 category 内 sku 值域，非全模型 ALL）；@Amt 经上下文转换自动叠加候选筛选，无需逐候选 TREATAS；同 category 各行排名表求值上下文一致 → 引擎缓存复用，有效成本 = 每类别一次组内分组聚合；Sort Key 类别排名同步改同构写法（VALUES(category) 数十行级）
  - category / sku_id「不为空」列筛选器补充定位：先行收窄查询行集，进一步减少 Rank 求值行数（务必配置）
  - Predictive Buy：用户实证 predictive_buy 为整数类型（Nullable(Int32)，值 1 / 0 / NULL）——§4.8 比较改整数字面量（= 1 / = 0，SWITCH 1→"Y" / 0→"N"）；v1.0 按 String 比较恒不成立会输出全空
  - 排名语义 / 视觉对象配置 / 其余度量不变；机制章节同步（头部版本记录 v1.1、§1.2/§1.3/§1.6 候选集值域收窄条目、§2、§3.1 分层图、§3.2 性能结构、§4.3/§4.4 注释与代码、§8 注 4/5/6/8 重写 + 新增注 18 禁止回退警示）
- **关联文件**: Dimension Cross Analysis/5 Top & OPP SKUs Analysis/Top_SKUs_Analysis_Table.md
- **备注**: 落地操作：①替换 §4.3 SKU Rank / §4.4 Sort Key / §4.8 Predictive Buy 三个度量值 ②确认视觉对象已配 category / sku_id「不为空」列筛选器；若仍卡顿再评估计算表预聚合排名；净化后排名为全局真实名次（不受 Top3 筛选影响）不变

## [2026-10-26 14:30] DAX 修改 — Top_SKUs_Analysis_Table v2.0 排名表 SUMMARIZE 批量物化（性能修复第二轮）

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（Top 部分）
- **任务**: v1.1 候选集收窄后 SKU Rank / Sort Key 仍卡——定位逐候选上下文转换开销，排名表改单次分组查询批量物化
- **操作**: 修改
- **变更内容**:
  - 复杂度诊断（修正 v1.1 误判）：视觉级「介于 1 与 3」度量筛选器迫使引擎对全部 (category, sku) 行组合求值 Rank（非仅显示行）；当期无销售行组经 __CurrentAmt BLANK 短路（VAR 惰性），当期有销售的 R′ 行组各物化一次本 category 排名表——v1.1 的 ADDCOLUMNS + 逐候选 CALCULATE 为 O(R′ × K̄) 次上下文转换（R′=3万、K̄=1000 即 3000万次，仍卡根因；SE 查询可缓存但 FE 上下文转换开销无法被缓存消除）；v1.1 注释"每类别一次分组聚合、缓存复用"表述过于乐观，已在文档修正
  - 修复：SKU Rank 排名表改 CALCULATETABLE 净化上下文（REMOVEFILTERS 两列 + TREATAS 重限 category + dt 区间）中 SUMMARIZE 一次分组查询物化（GROUP BY sku_id 单条 SE 查询，同 category 各行共享缓存，候选集天然 = 该 category 在 dt 区间内有记录的 sku）；FE 仅余每行 O(K) 名次匹配，常数降 1~2 个数量级；Sort Key 类别排名保留 ADDCOLUMNS（category 值域数十行，C² 量级成本可忽略）
  - 新增注意事项 19（再优化路径）：① RANK 改计数式排名（COUNTROWS FILTER，免每次排序）② (dt, category, sku_id) 粒度聚合表 ③ 源侧预计算 Top3；定位手段：性能分析器看 SE / FE 耗时占比
  - 机制章节同步：头部版本记录 v2.0、§1.6 排名求值复杂度、§3.1 分层图、§3.2 性能结构、§4.3 注释与代码、§8 注 18 重写 + 新增注 19
- **关联文件**: Dimension Cross Analysis/5 Top & OPP SKUs Analysis/Top_SKUs_Analysis_Table.md
- **备注**: 落地操作：仅需替换 §4.3 Top SKUs SKU Rank 一个度量值（其余不变）；若 v2.0 仍卡，按注意事项 19 路径递进（先性能分析器定位 SE/FE 占比）

## [2026-10-26 16:00] DAX 修改（用户改写）— Top_SKUs_Analysis_Table v2.1 RANKX 迭代器 + Sort Key 金额编码

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（Top 部分）
- **任务**: 用户自行改写两个排名/排序度量（v2.0 后仍卡，用户实践验证可用）
- **操作**: 修改（用户改写，AI 仅补记版本记录与文档同步，代码未动）
- **变更内容**:
  - Top SKUs SKU Rank：RANK relation 候选集改 RANKX 迭代器模式——候选集 CALCULATETABLE(VALUES(sku_id), REMOVEFILTERS(sku_id), category 等值条件, dt 区间)（等值条件覆盖组合筛选的 category 部分，替代 REMOVEFILTERS 两列 + TREATAS 重建）；value 参数迭代外预计算；无中间表物化、SE 批量合并聚合；并列语义改 DENSE（金额并列共享名次，含并列放行，可能 >3 行/分组）
  - Top SKUs Sort Key：排名编码改金额编码——排序键 = -(CatAmt × 1,000,000 + SkuAmt)，负号翻转实现升序=金额降序，每行仅 2 次 SUM（排序与排名解耦，各司其职）；权重前提单 SKU 金额 < 1e6（超限改 1e9/1e12）
  - 文档头部补版本记录 v2.1；§4.3/§4.4 代码与注释为用户版本未改动
- **关联文件**: Dimension Cross Analysis/5 Top & OPP SKUs Analysis/Top_SKUs_Analysis_Table.md
- **备注**: 权重 1e6 前提提醒：Top3 头部 SKU金额大促期间可能超百万（SkuAmt > 1e6 会侵入下一 category 块），建议直接 1e9/1e12；方法论沉淀（RANKX 迭代器替代 relation 物化 / 排序不需要排名——金额本身即顺序）已同步至 OPP 方案复用

## [2026-10-26 16:30] DAX 新建 — OPP_SKUs_Analysis_Table OPP 部分表格解决方案（四条件资格筛选 + 资格集合内 Top3）

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（OPP 部分）
- **任务**: 子模块九 OPP 部分——四项资格条件（上架超 2 周 / ST% 低于全量均值 / WC 高于全量均值 / EOH 高于同 Label & CLASS 分组均值）筛选机会 SKU，资格集合内每 category 按 EOH（快照日 stock_inv_qty，库存表为主）降序取 Top3
- **操作**: 新建
- **变更内容**:
  - 新建 3 个度量：OPP SKUs Qualify（四条件行级判定，视觉级筛选器「为 1」先行收窄行集，每行常数次聚合无候选迭代）；OPP SKUs SKU Rank（RANKX 学 Top v2.1 模式，候选表物化：inv 侧 SUMMARIZE 一次分组查询（库存为主——brand/ax_class/launch_time/msrp_inv_amt 同表齐备，库存侧判定免桥接）+ trade 侧 2 列 TREATAS(ROW) 桥接 + 分组均值表 MAXX 内存匹配，FILTER 四条件后资格集合内 EOH 降序 DENSE 排名）；OPP SKUs Sort Key（学 Top v2.1 金额编码：-(CatEOH × 1e6 + SkuEOH) 负号翻转，块间按快照日库存量降序）
  - 展示指标复用 Top SKUs 系列 9 个度量（行分组双列同构 trade[category]+trade[sku_id]，传导机制一致）：Photo/Type/Price/Predictive Buy/SLS Units/EOH/Weeks Cover
  - 口径要点：Top3 在资格集合内取（非全量排名后过滤）；均值 = 比值均值（两侧各自全量 sum 后相除，SKU 域独立）；分组均值 = brand+ax_class 分组 EOH 合计 / 分组内快照日 distinct sku 数（全 inv 侧口径）；launch_time String 前 10 位 DATEVALUE，快照日 - 上架日 > 14 天严格大于；均值净化——trade 侧全量 REMOVEFILTERS(两列) 防视觉级组合筛选收窄均值（同源坑预防）
  - 视觉级筛选器五条：framework=Foundation / Qualify=1（勿用≤1）/ Rank 介于 1 与 3 / category 不为空 / sku_id 不为空；TOP/OPP 按钮书签切换
- **关联文件**: Dimension Cross Analysis/5 Top & OPP SKUs Analysis/OPP_SKUs_Analysis_Table.md
- **备注**: 测试 SQL 本轮未要求，还原要点见方案 §7（inv_agg/grp_avg/trade_agg 三 CTE + 四条件 + 资格集合内 DENSE_RANK）；纯库存无销售 SKU 天然排除（WC 分母 0 → BLANK 不成立，如需纳入需业务确认兑底规则）；Qualify 与 Rank 判定同构双写需同步维护（注 3）

## [2026-10-26 20:30] DAX 新建 — Platform_Merchandising_ms 矩阵解决方案（含列维度表补列）

- **模块**: Dimension Cross Analysis - Platform Merchandising Performance
- **任务**: 子模块八（§34-§39 + TAR 类口径）Framework + Category 层级行 × 渠道列指标矩阵解决方案 + 列维度表补齐 TAR ACH% 列
- **操作**: 新建 + 修改
- **变更内容**:
  - Dim_ColMetric_Platform_Merchandising_Performance.md：54 → 64 行（用户确认漏列后重写）——Platform 组 27 = TTL 7 + 4 渠道 × 5；Store 组 37 = TTL 7 + 6 店铺 × 5；非 TTL 列组合补入 TAR ACH%（每 Label 五指标：SLS Amt% / vs LP / TAR ACH% / MTD TAR Progress / YTD TAR Progress）；EOH / ST% 仍仅 TTL（inv 无渠道字段）；Metric_ID 1-64 重排，头注释规模 / 列结构 / ColName_Sort 说明同步
  - 新建 Platform_Merchandising_ms.md（7 个度量值，参照 Sales Performance Details by Channel 架构）：Act / LY / Base 总路由 + Cell Value / Display / Font Color / Background Color；Display 空值返回 BLANK() 支撑矩阵整行自动隐藏（含层级）
  - TAR 三指标五粒度分支（口径 actual除target逻辑详情.md）：actual 恒为 This Period 区间 sales[net_sales_amt]；TAR ACH% 全粒度 This/This；MTD = Day/Week 不跨财月取 Max_This 所在财月汇总 target（跨月 BLANK）、Month This/This、Quarter/Year BLANK；YTD = Day/Week/Month/Quarter 不跨财年取所在财年汇总 target（跨年 BLANK）、Year 始终 This/This；粒度读 Slicer_Time_Frame[TimeFrame_ID]，跨财月 / 跨财年判定不区分粒度直接比较 Min_This / Max_This 的 Month_Value / Year_Value（文本）；分母区间读 Max_This 的 Fiscal_Month/Year_First/Last_Day 字段
  - 渠道上下文对称构造：sales 侧与 fcst 侧各一组 UNION+FILTER（TTL = ALLSELECTED 保留外部切片器；a05 无 TTL 预聚合值，TTL 列 target 由 ALLSELECTED 汇总不重复计数）；行维度 Slicer_Framework / Slicer_Category 与三张事实表一对多自动传导，无 TREATAS；日期筛选器与三表断开维度，区间均度量值内 data_date 显式过滤
  - SLS Amt% 分母 ALLSELECTED(Slicer_Framework[framework]) + ALLSELECTED(Slicer_Category[category])，一套逻辑覆盖 §34-§36（framework 行）与 §37（category 行）；vs LP 为 SLS Amt% This - Last 占比差值，×10000 转 bp 在 Display 层（类型 integer_bp，不含正号），分子经整表 REMOVEFILTERS + 渠道三条件重路由
- **关联文件**: Dimension Cross Analysis/5 Platform Merchandising Performance/Dim_ColMetric_Platform_Merchandising_Performance.md；Platform_Merchandising_ms.md
- **备注**: 四项边界口径用户确认：Month 粒度 MTD = This/This（含跨月多选）；Year 粒度 YTD 始终计算且 This/This；跨财月 / 跨年判定不区分粒度；a05 无 TTL 值且渠道值域与 sales 一致直接过滤；口径文档待确认项 #4（TAR 交互细节）与 #3（Category SLS Amt% 分母范围）按 actual除target逻辑详情 + 列指标表设计落地

## [2026-10-26 21:10] DAX 新建 — Platform_Merchandising_Card 卡片图 KPI 解决方案

- **模块**: Dimension Cross Analysis - Platform Merchandising Performance（卡片图衍生场景）
- **任务**: 五指标（SLS Amt% / SLS Amt% vs LP / TAR ACH% / MTD TAR Progress / YTD TAR Progress）卡片图 KPI，无矩阵行列维度，每指标独立 Value + Display
- **操作**: 新建
- **变更内容**:
  - 新建 Platform_Merchandising_Card.md（10 个度量值）：筛选全部由页面筛选器（一对多自动传导）+ 视觉对象筛选器（固定单选 Slicer_Framework[framework]）提供，仅日期表断开维度需度量值内显式 data_date 过滤；无渠道路由层（无 ChannelGroup / Label_Value）
  - SLS Amt% / vs LP 分母：ALLSELECTED(Slicer_Framework[framework], Slicer_Framework[sort_order]) 两列同写（framework 按 sort_order 按列排序，视觉筛选以两列组合筛选落地，单列 ALLSELECTED 剥离不掉 sort_order 部分 → 分母恒等于分子占比恒 100%）——占比 = 单 framework ÷ 全部 framework；双期同构（This / Last 占比分子分母口径一致后作差）
  - 类型差异落地：SLS Amt% / TAR ACH% / MTD / YTD = percent_1dp（#,##0.0% 一位小数不含正号）；vs LP = delta_bp（Value 层原始差值小数，×10000 转 bp 在 Display 层，卡片无 Y 轴；不含正号）
  - TAR 三指标五粒度分支与矩阵方案同口径（TAR ACH% 全粒度 This/This；MTD：Day/Week 不跨财月取所在财月 target、Month This/This、Quarter/Year BLANK；YTD：Day~Quarter 不跨财年取所在财年 target、Year 始终 This/This）
  - Display 空值返回 BLANK()（卡片显示空白，“不计算”场景由此消化）
- **关联文件**: Dimension Cross Analysis/5 Platform Merchandising Performance/Platform_Merchandising_Card.md
- **备注**: 卡片主体/数据标签绑 Display（文本），数值类条件格式绑 Value（数值）；无金额类指标不涉及汇率换算；TAR 比率为 actual/target 同币种相除不受币种影响

## [2026-10-30 10:30] DAX 修改 — Item Stockout_Table v2.4 SPU 分支切换 spu 预聚合表 + Alert 规则简化 + Available Sizes 直读

- **模块**: Dimension Cross Analysis - Item Stockout & Slow Mover Alert
- **任务**: SPU 维度库存类指标改用新表 s02_inventory_stock_sales_detail_d_spu；Alert 判定规则修订（其他情况返回 BLANK、取消 SPU 最高预警级别聚合）；SKU 维度保持原状（Alert 分支性能简化）
- **操作**: 修改
- **变更内容**:
  - 8 个 inv 侧度量的 SPU 分支源表切换（SKU 分支不动）：`Item Stockout EOH Unit Value`(§4.7) / `In-transit Inventory Value`(§4.9) / `Weeks Cover Value` 分子(§4.11) / `ST% Value` 库存加项(§4.17) / `Alert Value`(§4.23) / `Available Sizes Value`(§4.25) / `Replenishment Count Value`(§4.27) / `Product Tag`(§4.35)——s02_inventory_stock_sales_detail_d → s02_inventory_stock_sales_detail_d_spu（同源 data_type='spu' 预聚合，快照日每 spu 单行），TREATAS 锚点列同步改指新表
  - `Item Stockout Alert Value` 重写：判定规则改为 oos_tag = "1" → 缺货，computed_product_tag = 'slow mover' → 滞销，其他情况 BLANK()（v2.3"其他"类别废止）；SPU 分支新表直判（取消跨 sku 行最高预警级别聚合）；SKU 分支由 CALCULATETABLE 整表物化 + 两次 COUNTROWS(FILTER) 迭代简化为 MAX 标量聚合 + COUNTROWS 行存在性判定
  - `Item Stockout Available Sizes Value` 重写 SPU 分支：直读 spu 表预拼接 sku_size（逗号分隔整串），VALUES + CONCATENATEX + inv_qty > 0 过滤逻辑废止；SKU 分支保持原状（顿号拼接）
  - `Item Stockout Product Tag` SPU 分支换表（CONCATENATEX 结构保留，预聚合单行下自然退化为单值）
  - 文档元信息同步：版本头 v2.4 + 版本记录、数据底表声明、§1.2 指标清单 / 属性列底表、§1.3 inv 侧取值 / Available Sizes 分源 / 取数源、§1.7 双维度机制（切换锚点列与源表）、§1.8 渠道、§2 现状（新增 spu 表条目）、§3.1 分层、§3.4 桥接设计（含建模前提：spu 表需建同款外部维度关系）、§5 清单、§6.1 属性拼接说明、§7 验证方法、§8 注意事项 4/8/9 + 新增 18
  - 测试 SQL 同步：test_Item_Stockout_Table.sql SPU 段 inv_agg 改查 s02_inventory_stock_sales_detail_result_d（data_type='spu'）直取单行（不再 GROUP BY 聚合），Alert 改单行 CASE 直判（其他 → NULL），Available Sizes 直读 sku_size 预拼接串，Product Tag 直取单值；SKU 段仅 Alert ELSE '其他' → NULL；文件头口径说明 4/5/6 与关联方案版本同步 v2.4
- **关联文件**: Dimension Cross Analysis/4 Item Stockout & Slow Mover Alert/Item_Stockout_Table.md；test_Item_Stockout_Table.sql
- **备注**: 判定唯一性为数据不变量（SKU 级两条件互斥，单行必出且仅出一个状态，两条件同时成立属数据异常，SWITCH 顺序仅为兜底）；Available Sizes 两表分隔符不一致（SPU 逗号 / SKU 顿号）为已知显示差异；spu 表 sku_size 为预拼接串，其 size_rank 映射关联必然未命中（本模块不使用该字段，无影响）

## [2026-10-31 10:30] DAX 修改 — 库存类指标期末时点口径对齐（end period 最后一天直读日期表，废除范围内最后快照日回退）

- **模块**: Dimension Cross Analysis - Platform Merchandising Performance / Top & OPP SKUs Analysis / Handbags Sales Performance / Handbags Sales Analysis by Dimension
- **任务**: 库存相关指标（时间范围看 this period 最后一天）与口径描述对齐——原实现为「end period 范围内最后一个有数据的日期」（快照缺数自动回退到范围内最近一天），与口径「end period 最后一天」不一致，按参考写法改为直接读日期表单日过滤
- **操作**: 修改
- **变更内容**:
  - 期末日期取值统一改写（废除 `CALCULATE(MAX(inv 表日期), REMOVEFILTERS(整表), 范围条件)` 推导及 __EndPeriodMin / __EndPeriodMax 范围变量）：This = `SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])`（`__EndPeriodDate_This`）；LP = `SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Max])`（`__EndPeriodDate_LP`）——直接单日过滤，该日快照缺数时指标为空、不回退；日期表为断开维度，读值不随行维度 / 切片器上下文漂移
  - Platform_Merchandising_ms.md：Act Base Value 的 __EOHAmt（EOH / ST% 分母，a02_e2e_product_performance_inv_summary_d）——§1.3 时间口径 / §1.5 EOH 行 / §4.1 代码与注释 / 注意事项 11 同步改写
  - Top_SKUs_Analysis_Table.md：EOH Value（§4.11）/ Weeks Cover Value 分子（§4.13，s02_inventory_stock_sales_detail_d）——§1.4 时间口径 / §3.1 分层 / §3.4 桥接说明 / §4.x 依赖与口径注释 / 注意事项 9、10 同步改写
  - OPP_SKUs_Analysis_Table.md：Qualify（§4.1）/ SKU Rank（§4.2）/ Sort Key（§4.3）三度量库存侧判定基准日同步直读 TimeFrame_Max——launch 判定基准日由「end period 快照日（非 TimeFrame_Max）」更正为「end period 最后一天（= Max_This 表 TimeFrame_Max）」；§1.2 条件 1 / §1.4 / §4.x 依赖注释 / 注意事项 6、14 同步改写
  - Handbags_&_Outwear_ms.md：Act Base Value（__EOHUnit / __InvAmt_End）与 LY Base Value（__EOHUnit_LP）双期期末日期（EOH / EOH vs LP / ST% 库存侧，This = Max_This[TimeFrame_Max]、LP = Max_Last[TimeFrame_Max]）——§1.3 / §4.1 / §4.2 / 注意事项 8 同步改写
  - Handbags_Sales_ms.md：EOH Unit Value（§4.10）/ LP EOH Unit Value（§4.12）/ ST% Value（§4.15）双期期末日期——§1.3 / §3.3 / §4.x 依赖与口径注释 / 注意事项 7 同步改写
  - Platform_Merchandising_Card.md 复核：五指标（SLS Amt% / vs LP / TAR ACH% / MTD / YTD）均基于 sales + a05 两表，无库存类指标，不涉及本调整，未修改
- **关联文件**: Dimension Cross Analysis/5 Platform Merchandising Performance/Platform_Merchandising_ms.md；Dimension Cross Analysis/6 Top & OPP SKUs Analysis/Top_SKUs_Analysis_Table.md、OPP_SKUs_Analysis_Table.md；Dimension Cross Analysis/7 Handbags Sales Performance/Handbags_&_Outwear_ms.md；Dimension Cross Analysis/8 Handbags Sales Analysis by Dimension/Handbags_Sales_ms.md
- **备注**: ①属性列「最新日期」取值（This Period 区间内该组合 MAX(trade[dt]) 最后记录日）非库存期末时点口径，保持不变；②参考写法中的 LY 期末日期（Max_This 表 TimeFrame_Max_LY）场景本六方案未涉及（无 vs LY 库存类指标），后续如有按同模式取 Max_This[TimeFrame_Max_LY]；③既有测试 SQL 快照日字面量（'2026-07-25' / '2025-07-26' / '2025-09-27'）与各自 TimeFrame_Max 一致，数值口径不受影响，未调整；④Item_Stockout_Table.md / Label_&_Division_table.md / Label_&_Product_Type_table.md 不在本轮清单，未触碰

## [2026-11-19 16:55] DAX 修改 — Item Stockout_Table 两项口径调整（v2.6：Product Type 区间去重拼接 / Weeks Cover 字段直读）

- **模块**: Dimension Cross Analysis - Item Stockout & Slow Mover Alert
- **任务**: 业务确认口径调整——① Item Stockout Product Type（属性列）取值规则改为 This Period 区间内全部值去重顿号拼接（不再限定最大 dt 当天）；② Item Stockout Weeks Cover Value 改为数仓预计算 weeks_cover 字段直读（取 end period 最后一天快照日值，防御性 MAX——SPU/SKU + day 不保证唯一行），v2.5 近四周日均分母计算废止；度量名称均不变
- **操作**: 修改
- **变更内容**:
  - Item Stockout Product Type：删除 __MaxDt 最新日期判定，CONCATENATEX 值域改为 dt ∈ [TimeFrame_Min, TimeFrame_Max] 区间全部 distinct 值（空白排除，字母序顿号拼接）
  - Item Stockout Weeks Cover Value：删除 __InvUnits / __FourWeekStart / __DailyAvgSlsUnits 计算链，改 IF 标量双分支 + TREATAS 主键单列 + MAX(weeks_cover)（SPU 分支取 s02_inventory_stock_sales_detail_d_spu，SKU 分支取 s02_inventory_stock_sales_detail_d，快照日 = TimeFrame_Max 单日过滤）；Display 层不动（仅依赖 Value）
  - 方案文档 Item_Stockout_Table.md 升版 v2.5 → v2.6：版本记录新增、§1.2 指标表 / 属性表、§1.3 Product Type 独立规则、§1.4 时间口径（近四周行废止标注）、§1.7 双维度机制（Weeks Cover 由 trade 侧移入 inv 侧）、§3.1 分层、§4.11 / §4.31 度量重写、§5 清单、§7 验证方法、§8 注意事项 3 / 13 同步
  - test_Item_Stockout_Table.sql 两段同步：trade_attr 移除 product_type、新增 trade_product_type CTE（区间全值 GROUP_CONCAT DISTINCT 拼接）；trade_agg 删除 sls_unit_4w 近四周条件聚合；inv_agg 两段新增 MAX(weeks_cover)（SPU 段整体由直取改为 GROUP BY spu_id + MAX，对齐 DAX 标量聚合语义）；输出列 Weeks_Cover 改 i.weeks_cover 直读、Product_Type 改 pt.product_type
- **关联文件**: Dimension Cross Analysis/4 Item Stockout & Slow Mover Alert/Item_Stockout_Table.md；test_Item_Stockout_Table.sql
- **备注**: 两张 inv 类表（s02_inventory_stock_sales_detail_d / _dpu 同源表 s02_inventory_stock_sales_detail_result_d）均含 weeks_cover 字段；快照日无对应表行 / 字段 NULL → BLANK（显示 "-"）；ST% / 其他指标不受本次调整影响

## [2026-11-19 17:20] DAX 修改 — Top_SKUs_Analysis_Table 两项口径调整（v2.2：排名/排序基准改 SLS Units + Weeks Cover 字段直读）

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（Top 部分）
- **任务**: 业务确认口径调整——① Top3 排名（Top SKUs SKU Rank）与行排序（Top SKUs Sort Key）依据由 SLS Amt 改为 SLS Units（This Period sum(product_qty)，数量口径不涉及币种）；排序结构不变（category 权重大块靠前，块内 Top3 跟随）② Top SKUs Weeks Cover Value 改数仓预计算 weeks_cover 字段直读（取 end period 最后一天快照日值，防御性 MAX——sku + day 不保证唯一行），原"(库存+在途)/This Period 销售数量"计算废止；度量名称均不变
- **操作**: 修改
- **变更内容**:
  - Top SKUs SKU Rank：RANKX 排名表达式与当前行值由 SUM(net_sales_amt) 改 SUM(product_qty)，变量 __CurrentAmt 更名 __CurrentUnits；DENSE 并列语义保持（数量为整数聚合，并列概率高于金额口径，放行含并列）
  - Top SKUs Sort Key：编码改 -(category SLS Units × 1,000,000 + sku SLS Units)，变量 __SkuAmt / __CatAmt 更名 __SkuUnits / __CatUnits，聚合全部换 product_qty；新增知悉项：同 category 内两 sku 数量完全相等时排序键相同、行序不定（金额口径下概率极低，数量口径下常见，块归属与块序不受影响）
  - Top SKUs Weeks Cover Value：删除 __InvUnits / __SlsUnits 计算链，改 TREATAS(trade[sku_id] → inv[sku_id]) 单列桥接 + MAX(inv[weeks_cover])（快照日 = TimeFrame_Max 单日过滤）；Display 层不动
  - Top SKUs SLS Amt Value：角色调整——v2.2 起不再参与排名 / 排序，保留对数辅助（默认隐藏）；Top SKUs SLS Units Value 标注为排名 / 排序依据指标
  - 方案文档 Top_SKUs_Analysis_Table.md 升版 v2.0 → v2.2：版本记录新增、§1.1~§1.7（指标清单 / 时间口径 / 币种 / Top3 机制 / 渠道）、§2 现状（inv 表补 weeks_cover 字段）、§3.1~§3.3（分层 / 筛选 / Sort Key 编码与示例表）、§4.1 / §4.3 / §4.4 / §4.9 / §4.13 度量重写、§5 清单、§6.1 配置、§7 验证方法、§8 注意事项 3 / 7 / 11 / 12 / 14 同步
- **关联文件**: Dimension Cross Analysis/6 Top & OPP SKUs Analysis/Top_SKUs_Analysis_Table.md
- **备注**: Weeks Cover 与 Item Stockout 模块 v2.6 同款调整（本模块仅 sku 单分支无 IF，行粒度 category + sku_id 桥接仍 sku_id 单列）；本模块测试 SQL 未输出（§7 为还原要点，已同步更新）；数量并列行序不定项已标注，如业务要求并列行序确定需确认次级决胜键

## [2026-11-19 18:05] DAX 修改 — Top SKUs Sort Key 分组表头排序缺陷修复（v2.3）

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（Top 部分）
- **任务**: 用户实测反馈——块内排序正确但 category 块序未按数量降序（Dresses CatUnits=2585 排在 Outerwear=2774 前）；根因定位 + 修复
- **操作**: 修改
- **变更内容**:
  - 根因（非负号）：分组表格视觉对象对 category 块的排序 = Sort Key 在「仅 category 层级」上下文求值，该上下文 SELECTEDVALUE(sku_id) 为 BLANK，原度量空白拦截返回 BLANK → 全部块头排序键并列 → 块序回退 category 字母序（Dresses < Outerwear）；负号翻转本身已验证生效（块内 -2585000089 → -44 → -39 升序 = 数量 89/44/39 降序）
  - Top SKUs Sort Key 修复：外层拦截仅保留 category 空白条件（总计行 / 空白组）；sku_id 不在作用域（分组头）时 __SkuUnits 记 0，返回类别块键 -(CatUnits × 1,000,000)——块头升序 = 类别数量降序；sku 行仍返回完整键 -(CatUnits × 1e6 + SkuUnits)，块内排序不变；当期无数量 sku 行算术按 0 记（该类行已被 Rank 区间筛选排除，不展示）
  - 方案文档 Top_SKUs_Analysis_Table.md 升版 v2.2 → v2.3：版本记录、§3.3 新增分组表头排序条目（禁止恢复 sku 空白即 BLANK 的拦截写法）、§4.4 度量重写 + 头注释、§8 新增注意事项 20
- **关联文件**: Dimension Cross Analysis/6 Top & OPP SKUs Analysis/Top_SKUs_Analysis_Table.md
- **备注**: 修复后预期：Outerwear(-2774000085) 块排在 Dresses(-2585000089) 块前；分组头自身求值 = -(2774000000) / -(2585000000) 升序正确；若块序仍异常，检查表格是否实际按 Sort Key 列排序（列标题三角图标）及 sku_id 是否使用 SELECTEDVALUE 兼容的分组合并显示

## [2026-11-19 18:40] DAX 修改 — Top SKUs Sort Key v2.3 空行副作用修复（v2.4）

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（Top 部分）
- **任务**: 用户实测反馈——v2.3 修复块序后产生大量空行（无 Rank / 无图片 / 无属性的行，Sort Key 形如 -38706000000 = CatUnits×1e6+0）；视觉对象筛选条件不变
- **操作**: 修改
- **变更内容**:
  - 根因：v2.3 重写 Sort Key 时误删"sku 行当期无销售数量 → BLANK"内层拦截——无数量行 SUM 为 BLANK 算术按 0 记，得块键 -(CatUnits×1e6+0) 通过「Sort Key 不为空」；其 Top Rank 为 BLANK，在视觉实际配置「Top Rank 小于或等于 3」中 BLANK 视为 0 亦放行（§3.2 设计推荐「介于 1 与 3」，视觉实际为 ≤3）——此前该拦截 + Sort Key 不为空为空行双防线，一直生效
  - Top SKUs Sort Key 修复（三类上下文分别处理）：① category 空白（总计行 / 空白组）→ BLANK；② 分组表头（sku_id 不在作用域，__IsSkuRow = FALSE）→ SkuUnits 记 0，返回类别块键 -(CatUnits × 1e6)（v2.3 块序修复保持）；③ sku 行且 SkuUnits BLANK（当期无销售数量）→ BLANK（恢复空行防线，禁止删除）
  - 方案文档 Top_SKUs_Analysis_Table.md 升版 v2.3 → v2.4：版本记录、§4.4 度量重写（__IsSkuRow 变量 + 三类拦截注释）、§8 注意事项 20 补充空行防线条款
- **关联文件**: Dimension Cross Analysis/6 Top & OPP SKUs Analysis/Top_SKUs_Analysis_Table.md
- **备注**: 视觉对象筛选条件不变（用户确认）；验证：无数量行不再出现（Sort Key BLANK 被「不为空」排除），块序仍按类别数量降序，块内 Top3 顺序不变

## [2026-11-19 19:10] DAX 修改 — Top SKUs Sort Key v2.4 语法修正（v2.5）

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（Top 部分）
- **任务**: 用户反馈 v2.4 度量粘贴进 PBI 报"找不到名称 '_SkuUnits'"（IDE 红色波浪线在 IsSkuRow / ISBLANK / SkuUnits / BLANK）——本人代码缺陷，向用户致歉
- **操作**: 修改
- **变更内容**:
  - 根因：v2.4 重写时内层 VAR 块漏写 RETURN 关键字——DAX 规则：表达式内声明 VAR 后必须紧跟 RETURN 才能接表达式，VAR 后直接接 IF( 解析失败才报"找不到名称 __SkuUnits"
  - Top SKUs Sort Key 修正（v2.5 拍平结构，逻辑零变更）：外层 IF 拦 category 空白后，else 分支内 __PeriodMin / __PeriodMax / __IsSkuRow / __SkuUnits / __CatUnits 全部连续声明，然后统一一个 RETURN + 嵌套 IF 链（空行防线 → 类别块键输出）；v2.3 块序修复 + v2.4 空行防线两类拦截语义全部保持；__CatUnits 为 VAR 惰性求值，被短路路径不计算、无性能副作用
  - 方案文档 Top_SKUs_Analysis_Table.md 升版 v2.4 → v2.5：版本记录、§4.4 度量重写（头注释标注禁止 VAR 后直接接 IF）、§3.3 保持
- **关联文件**: Dimension Cross Analysis/6 Top & OPP SKUs Analysis/Top_SKUs_Analysis_Table.md
- **备注**: 验证方式不变：块序按类别 SLS Units 降序、块内 Top3 降序、无空行；若 IDE 仍报错，确认整段粘贴未截断（SELECTEDVALUE / RETURN 大小写不敏感）

## [2026-11-19 19:50] DAX 修改 — OPP_SKUs_Analysis_Table 两项口径调整（v2.0：Weeks Cover 直读 + Top Top3 sku 排除）

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（OPP 部分）
- **任务**: 业务确认口径调整——① 条件 3 Weeks Cover 判定切换数仓预计算 weeks_cover 字段直读（判定值 = 快照日 MAX(weeks_cover)，与 Top v2.2 / Item Stockout v2.6 同源同款），均值由比值均值改为 SKU 值算术平均（各 SKU 先按直读逻辑取值再 Σ ÷ 参与计算 SKU 数，BLANK 不参与分子分母），原"(stock+in_trans)/product_qty"计算废止；② 新增资格条件 5——OPP 行排除 Top 表各 category 组内 SLS Units Top3 sku（sku 级排除，非 category 级；Top3 口径跟随 Top 模块 v2.2：SLS Units 降序、DENSE 含并列、≤3、无数量 sku 不入集）；排序维持 EOH 库存量编码降序不变；度量名称均不变
- **操作**: 修改
- **变更内容**:
  - OPP SKUs Qualify：判定值 __WcInv/__Qty 计算链删除，新增 __SkuWc（快照日 MAX(weeks_cover) 直读）；均值 __T_Qty/__T_WcInv 比值均值删除，新增 __AvgWc = CALCULATE(AVERAGEX(VALUES(inv[sku_id]), CALCULATE(MAX(inv[weeks_cover]))), inv[dt] = 快照日)（AVERAGEX 自动跳过 BLANK）；新增 __TopCandSkus/__TopSet（trade 全类目 (category, sku_id, @Units) 一次分组查询 + 组内 RANKX 内存排名 ≤ 3，REMOVEFILTERS 两列防收窄）与 __NotInTop 判定；RETURN 判定由四条件改五条件（__NotInTop && __PassLaunch && __PassSt && __PassWc && __PassEoh）
  - OPP SKUs SKU Rank：候选判定同步——__InvAgg 的 @WcInv 计算列改 @Wc（MAX(weeks_cover) 直读）；__CandTable 删除 @Qty 桥接列（条件 3 不再需要 trade 侧数量）；__AvgWc 同 Qualify 算术平均；新增 __TopSet 排除集（同构）；__Qualified 过滤改五条件（含 NOT CONTAINSROW(__TopSet, sku)）
  - OPP SKUs Sort Key：无变更（排序维持 EOH 编码；排除逻辑落位资格 / 排名筛选层，被排除行不进入视觉无排序求值）
  - 副作用知悉：零销售高库存 sku 不再被条件 3 天然排除（原 product_qty=0 分母短路废止，预计算 weeks_cover 可为高值）；条件 3 判定与均值全量取自 inv 侧，原 WC 渠道口径不对称消失（ST% 保留）
  - 方案文档 OPP_SKUs_Analysis_Table.md 升版 v1.0 → v2.0：新增版本记录；§1.2 四条件改五条件（条件 3 直读 + 条件 5 排除）、§1.3~§1.5、§2 现状（inv 表补 weeks_cover 字段）、§3.1~§3.3（候选物化表增 __TopSet / @Wc，删 @Qty/@WcInv）、§4.1 / §4.2 度量重写、§4.3 无变更标注、§4.4 复用清单（WC 展示与判定同源直读）、§5 / §6.1 / §7 验证方法（WC 均值 = AVG(weeks_cover)、Top3 排除集还原）、§8 注意事项全面同步（新增 17 排除集口径跟随 / 18 直读防御性 MAX，更新 2/3/4/5/9/10/11/14/15）
- **关联文件**: Dimension Cross Analysis/6 Top & OPP SKUs Analysis/OPP_SKUs_Analysis_Table.md
- **备注**: Top3 排除集口径与 Top 模块当前实现强绑定（Top 口径再调整时本模块必须同步）；__TopSet 为每行 / 行组一次全类目分组查询（v2.0 新增性能成本），@Qty 桥接列删除互有抵消，卡顿时可限制 __TopSet 构建到当前 category（sku→category 一一对应时语义等价）或数仓预计算排除标签

## [2026-11-20 09:30] DAX 修改 — OPP SKUs Sort Key 分组表头排序缺陷修复 + 性能优化（v2.1）

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（OPP 部分）
- **任务**: 用户实测反馈——按 Sort Key 升序排序后 category 块序不按 EOH 降序（图一 Belts → Headwear → Pants、图二 Luggage/Bags → Pants 均为字母序）；另反馈度量偏卡需优化
- **操作**: 修改
- **变更内容**:
  - 根因：OPP SKUs Sort Key 沿袭 v1.0 旧写法（sku_id 空白即 BLANK 拦截），分组表头上下文（sku_id 不在作用域）排序键恒 BLANK → 全部块头排序键并列 → 块序回退 category 字母序——Top 模块 v2.3 同源缺陷漏移植（Top 已修，OPP 未同步）
  - OPP SKUs Sort Key 修复（三上下文，同 Top v2.5）：①category 空白 → BLANK；②分组表头 → SkuEOH 记 0，返回类别块键 -(CatEOH × 1e6)，块头升序 = 类别 EOH 降序；③sku 行快照日无库存 → BLANK（空行防线）；__CatEOH 惰性求值
  - 性能优化（Qualify / Rank 两处同步）：Top3 排除集 __TopCandSkus/__TopSet 构建由全类目（REMOVEFILTERS 两列 + 全类目 SUMMARIZE + 组内 FILTER 扫描排名，FE O(N²) 全类目）收窄到当前 category（REMOVEFILTERS(sku_id) + category 等值 + 单类目 RANKX，同 __CandSkus 模式）——sku→category 一一对应下语义等价，跨 category sku 数据需回退全类目写法；Rank 候选表 @StAmt 由每候选 TREATAS(ROW) 桥接聚合（N 次单 sku 查询）改为 __TradeAgg 一次分组查询 + MAXX 内存匹配；WC 均值 __AvgWc 由 VALUES 迭代 + 逐行上下文转换 AVERAGEX 改为 __WcBySku 一次分组物化 + AVERAGEX（上下文跨行相同 → SE 缓存共享）
  - 方案文档 OPP_SKUs_Analysis_Table.md 升版 v2.0 → v2.1：版本记录、§1.1 / §1.3 / §3.1 / §3.3 / §4.1 / §4.2 / §4.3（度量重写三上下文）/ §5 / §7 / §8 注意事项 2 / 8 / 10 / 17 同步
- **关联文件**: Dimension Cross Analysis/6 Top & OPP SKUs Analysis/OPP_SKUs_Analysis_Table.md
- **备注**: 验证：块序按 category 快照日 EOH 合计降序（注意是 category 全量 EOH 合计，非当前行 sku 的 EOH）、块内资格 Top3 按组内 EOH 降序、块内名次应随 EOH 递增（若 DENSE 并列除外）；排除集收窄构建假设 sku→category 一一对应，如存在跨 category sku 回退 v2.0 全类目写法

## [2026-11-20 10:40] DAX 修改 — OPP SKUs Rank 单通道重构根治内存不足（v2.2）

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（OPP 部分）
- **任务**: 用户反馈视觉对象加载报"内存不足，无法完成此操作"（OOM），询问换 RANK 窗口函数是否更快；根因定位 + 性能重构
- **操作**: 修改
- **变更内容**:
  - 根因（非 RANKX 慢）：「Qualify = 1」+「Rank 介于 1 与 3」双度量筛选器 = 引擎对全部 (category, sku) 分组跑两遍完整度量求值——Qualify 通道每行约 8 次 SE 查询 + 排除集物化，Rank 通道再物化一遍候选表，全表行组规模下 FE 物化叠加内存耗尽；RANK 窗口函数方案否决（瓶颈非排名计算；无 relation 时 ORDERBY 不接受度量表达式，带 relation 成本同 RANKX）
  - OPP SKUs SKU Rank 重构（自包含单通道）：不再引用 [OPP SKUs Qualify]，五条件判定内嵌本度量分三层惰性短路——第 0 层每行标量聚合（空白键 / EOH / launch / ST% / WC + 缓存命中全局均值，约 7 次 SE 查询）任一不成立直接 BLANK、候选表零物化；第 1 层条件 4 分组均值（TREATAS(ROW) 4 次聚合）；第 2 层仅资格候选行到达——条件 5 排除集（当前 category）+ 资格集合候选表（__CandSkus / __InvAgg / __TradeAgg / __GrpAvg）+ RANKX；非资格行（绝大多数）成本从重表物化降为标量聚合；候选表求值上下文仅含 category + 外部筛选 → 同 category 跨行 SE 缓存共享
  - 视觉对象配置变更：**移除视觉级「OPP SKUs Qualify = 1」筛选器**（保留 framework = Foundation / Rank 介于 1 与 3 / category 不为空 / sku_id 不为空）；Qualify 度量保留不删除（名称不变），降级为对数 / 调试辅助（临时拖入核对资格判定），不挂任何视觉
  - 方案文档 OPP_SKUs_Analysis_Table.md 升版 v2.1 → v2.2：版本记录、§1.1 / §1.3 / §3.1 / §3.2（筛选器表改四条 + 机制说明）、§4.1（降级标注）、§4.2 度量全量重写（分层结构）、§5 / §6.1 / §8 注意事项 10 同步
- **关联文件**: Dimension Cross Analysis/6 Top & OPP SKUs Analysis/OPP_SKUs_Analysis_Table.md
- **备注**: 必须同步操作：① PBI 内整段替换 OPP SKUs SKU Rank 度量 ② 删除该表格视觉对象上的「OPP SKUs Qualify = 1」筛选器（不删会退回双通道，OOM 复现）；验证：表能正常加载、结果行集与之前一致（无 Top Top3 sku、每 category ≤3 行资格 EOH 降序）；若仍 OOM → 终极方案为数仓预计算资格 / 排除标签（判定全部下沉源侧）

## [2026-11-20 11:30] DAX 修改 — OPP SKUs SKU Rank 全 1 缺陷修复（v2.3）

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（OPP 部分）
- **任务**: 用户实测反馈——Skirt 组 EOH 13/11/10/10 四行 OPP SKUs SKU Rank 全为 1（EOH 不同名次应递增）；根因定位 + 修复
- **操作**: 修改
- **变更内容**:
  - 根因（全 1 = 空候选表签名）：RANKX 的排名候选表 __Qualified 为空时无值可比较，对所有行返回 1——不是 EOH 基准错，是「和谁比」不存在；每行第 0~2 层标量判定通过（行能显示），但候选表内的同判定副本全军覆没 → 候选物化链路断裂
  - 缺陷 ①（__TradeAgg 筛选泄漏）：__TradeAgg 分组物化缺 REMOVEFILTERS(sku_id)——视觉行组当前 sku 筛选泄漏进 CALCULATETABLE，__TradeAgg 仅含当前 sku、其余候选 @StAmt 全 BLANK（候选 ST% 判定退化为 0 < 均值恒真，高售罄候选被误放行）；补 REMOVEFILTERS('s02_trade_sku_data_d'[sku_id]) 修复
  - 缺陷 ②（SUMMARIZE 传统扩展列脆弱）：全部候选物化表（__WcBySku / __TopCandSkus / __InvAgg / __TradeAgg / __GrpAvg）由 SUMMARIZE 分组列 + 扩展列混写改为「SUMMARIZE 仅分组列 + CALCULATETABLE(ADDCOLUMNS(..., CALCULATE(...)), 筛选参数)」分组/扩展分离——传统 SUMMARIZE 扩展列在 CALCULATETABLE + TREATAS 组合下求值上下文脆弱，扩展列值一旦成 BLANK，资格 FILTER 筛光全部候选 → 空表 → 全 1；Qualify（__WcBySku / __TopCandSkus）与 Rank 两处同步
  - 遗留边界（需业务确认）：category 本期无任何 trade 记录时 __CandSkus 为空——视觉行组不受 dt 筛选照常显示、候选集受 dt 筛选为空，组内全部资格 sku 均 Rank 1 全展示（Top3 截断失效）
- **关联文件**: Dimension Cross Analysis/6 Top & OPP SKUs Analysis/OPP_SKUs_Analysis_Table.md
- **备注**: 必须同步操作：PBI 内整段替换 OPP SKUs Qualify 与 OPP SKUs SKU Rank 两个度量（视觉级筛选器配置不变：framework = Foundation / Rank 介于 1 与 3 / category 不为空 / sku_id 不为空）；验证：Skirt 组 Rank 应为 1/2/3/3（EOH 13/11/10/10，10 为 DENSE 并列）；若仍全 1，按 §8 注意事项 19 调试三步定位（COUNTROWS(__Qualified) → COUNTROWS(__CandSkus) → 核对 SLS Units 列）

## [2026-11-20 14:20] DAX 修改 — OPP SKUs SKU Rank 全 1 真根因修复：候选域与行域对齐（v2.4）

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（OPP 部分）
- **任务**: 用户实测反馈——v2.3 修复后仍全 1（Skirt 组 EOH 13/11/10/10 四行 Rank 均 1），并提供关键线索：WMLRSKTS6H202994106 不属于本期财年（202701~202704，dt ∈ 2026-03-29 ~ 2026-07-25）；询问与本期间无 trade 记录是否相关
- **操作**: 修改
- **变更内容**:
  - 根因确认（候选域与行域错位）：时间切片器为断开维度、仅 DAX 显式筛选 → 视觉行组 (category, sku) 不受 dt 筛选、全历史 sku 照常显示；而 Rank 候选集 __CandSkus 沿习 Top v2.1 写法带本期 dt 区间筛选 → 本期无 trade 记录的 sku 全部缺席候选表——本期零销售 category（OPP 典型场景：旧季滞销库存）候选表为空 → __Qualified 空表 → RANKX 空表对所有行返回 1、Top3 截断失效全组放行；用户线索直接命中根因
  - 修复：__CandSkus 去掉 dt 区间筛选——候选域 = 当前 category 全部 sku（REMOVEFILTERS(sku_id) + category 等值，framework 等外部筛选经关系保留），对齐视觉行域；排名基准为快照日 EOH（时点值）本就不依赖本期销售；dt 仅保留约束 __TradeAgg（@StAmt 当期口径，无本期记录候选 @StAmt BLANK → ST% = 0 < 均值，与行级第 0 层判定一致）与 __TopCandSkus（Top3 排除集当期 SLS Units 口径，不动）
  - Top 模块不受影响：其排名基准即当期 SLS Units，候选域滤 dt 与基准同源，非同款缺陷
  - 副作用知悉：候选表规模由「本期活跃 sku」扩大为「category 全历史 sku」（快照日 inv 侧分组查询行数增加）；本期零销售 sku 正常参与排名（其 ST% = 0 恒低于均值，资格本就可能通过——v2.0 注意事项 5 已知悉，口径不变）
- **关联文件**: Dimension Cross Analysis/6 Top & OPP SKUs Analysis/OPP_SKUs_Analysis_Table.md
- **备注**: 必须同步操作：PBI 内仅改 OPP SKUs SKU Rank 一个度量（Qualify 无 __CandSkus 不涉及，但若 v2.3 未替换需两个一并整段替换）；验证：Skirt 组 Rank 应为 1/2/3/3（EOH 13/11/10/10，10 为 DENSE 并列），且行集可能变化——此前全组放行的组修复后恢复 Top3 截断（≤3 名次含并列）；若仍全 1 按 §8 注意事项 19 调试三步定位

## [2026-11-20 16:10] DAX 修改 — 属性度量零销售行兜底：区间无记录回退全历史最新 dt（Top v2.6 / OPP v2.5）

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（属性度量，Top / OPP 两表共用）
- **任务**: 用户发现 OPP 表本期零销售但 EOH 进前三的行（v2.4 修复后可展示）属性列为空，询问 Top SKUs SPU ID 是否需要修改；业务确认全部属性列统一加回退
- **操作**: 修改
- **变更内容**:
  - 根因：五个属性度量（Top SKUs Product Photo / Product Type / Price / Predictive Buy / SPU ID）"最新日期"原仅取 This Period 区间内 MAX(dt)，区间无记录直接 BLANK——Top 表行必有当期销售不受影响；OPP 表 v2.4 候选域修复后零销售 sku 可展示，此类行属性列全空
  - 修复：__MaxDt 包 COALESCE——区间内 MAX(dt) 为空时回退取该组合全历史 MAX(dt) 当天值（属性为 sku 级慢变字段，取最近已知值；framework / 渠道等外部筛选经关系保留）；全历史无记录 / 回退日当天该字段全空白仍 BLANK；五个属性度量同步修改（Top_SKUs_Analysis_Table.md §4.5 / §4.6 / §4.7 / §4.8 / §4.15）
  - Top 表行为零变化（行必有当期销售，回退分支永不触发）；OPP 表经复用自动生效
  - Top_SKUs_Analysis_Table.md 升版 v2.5 → v2.6（版本记录、§1.3 属性规则补零销售回退条目、五度量代码与头注释、§7 NULL 语义）；OPP_SKUs_Analysis_Table.md 升版 v2.4 → v2.5（版本记录、§4.4 复用说明补兜底条目，度量代码不另建）
- **关联文件**: Dimension Cross Analysis/6 Top & OPP SKUs Analysis/Top_SKUs_Analysis_Table.md；Dimension Cross Analysis/6 Top & OPP SKUs Analysis/OPP_SKUs_Analysis_Table.md
- **备注**: 必须同步操作：PBI 内整段替换五个属性度量（Top SKUs Product Photo / Product Type / Price / Predictive Buy / SPU ID），度量名称不变；验证：OPP 表零销售行（SLS Units 列为空 / "-"）的 Photo / Type / SPU ID / Price / Predictive Buy 应展示最近已知值，Top 表展示结果与改前完全一致

## [2026-11-25 10:52] DAX 修改 — ColType 按 ColName_Sort 排序失败修复（Platform Merchandising Performance 列维度表）

- **模块**: DAX
- **任务**: 用户在 PBI 中设置 ColType 按 ColName_Sort 排序报错，自查定位为 TAR ACH% / MTD TAR Progress / YTD TAR Progress 三个值
- **操作**: 修改
- **变更内容**:
  - 根因（粗排细违反函数依赖）：按列排序要求被排序列 → 排序列多对一（每个值只能有一个排序号）；TTL 组 9 列用 100-900，渠道/店铺组 5 列压缩编号，TAR ACH% = 700 / 500、MTD TAR Progress = 800 / 600、YTD TAR Progress = 900 / 700，各对应两个排序号
  - 修复：Platform / Store 共 10 个非 TTL 组（Metric_ID 10-12、15-17、20-22、25-27、37-39、42-44、47-49、52-54、57-59、62-64）的 ColName_Sort 改为 TAR ACH% = 700、MTD TAR Progress = 800、YTD TAR Progress = 900；EOH Amt% / ST% 的 500 / 600 档位在这些组留空
  - ColName_Sort 字段头注释补充「排序值按指标全局唯一」规则
  - 度量值仅按 ColType 路由，不引用 ColName_Sort 具体数值，度量无需改动
- **关联文件**: Dimension Cross Analysis/5 Platform Merchandising Performance/Dim_ColMetric_Platform_Merchandising_Performance.md
- **备注**: 必须同步操作：PBI 内整段替换 Dim_ColMetric_Platform_Merchandising_Performance 计算表，再依次设置 ColType 按 ColName_Sort 排序、ColName 按 ColType 排序；验证：两个排序均设置成功、矩阵列序不变（SLS Amt% / vs LP / TAR ACH% / MTD TAR Progress / YTD TAR Progress）；若矩阵上有基于 ColName_Sort 的视觉对象筛选器，切换排序列后需复核其是否仍生效。规则与案例已沉淀到 pbi Skill（rules/modeling-standards.md §6、knowledge/slicer-tips.md §7、knowledge/index.md）

## [2026-11-25 17:10] DAX 修改 — ST% / YTD ST% 改为全渠道口径（Dimension Cross Analysis 五个子模块）

- **模块**: DAX
- **任务**: Dimension Cross Analysis 五个子模块的 ST% / YTD ST% 统一改为全渠道——库存侧无 Platform / Store 维度字段，销售侧分子需移除渠道筛选与分母对齐；同时核对占比分母 ALLSELECTED 维度表是否整表写法
- **操作**: 修改
- **变更内容**:
  - `Label & PT Table YTD ST% Value`（1 Label & Product Type Inventory Structure，v1.2 → v1.3）：§4.15 `__SLSQty_YTD` CALCULATE 内追加 `REMOVEFILTERS('Slicer_Platform_Selection')`、`REMOVEFILTERS('Slicer_Store_Name')`（维度表整表）；度量名称不变。ALLSELECTED 核对：六个商品维度表均已是整表写法，无列级残留
  - `Item Stockout ST% Value`（4 Item Stockout & Slow Mover Alert，v2.7 → v2.8）：§4.17 `__SlsUnits` 聚合追加同两条整表 REMOVEFILTERS；销售侧与库存侧（inv 无渠道字段）均为全渠道，口径对齐；度量名称不变
  - `Platform Merchandising Act Base Value` / `Platform Merchandising LY Base Value`（5 Platform Merchandising Performance，v1.1 → v1.2）：§4.1 ST% 新增 `__STSLSAmt_This`（整表 REMOVEFILTERS 两张渠道维度表）；同时 SLS Amt% 分母 `__SLSAmt_Total_Channel`（§4.1）与 LY `__SLSAmt_Total_LP`（§4.2）的 `Slicer_Framework` / `Slicer_Category` ALLSELECTED 由列级改为**整表**——原列级 + 显式排序列组合存在 sort_order auto-existence 残留，占比有恒 100% 隐患；度量名称不变
  - `Handbags & Outwear Sales Act Base Value`（7 Handbags Sales Performance，v1.0 → v1.1）：§4.1 ST% 新增 `__STSLSAmt_This`（整表 `REMOVEFILTERS('Slicer_Platform_Selection')` / `REMOVEFILTERS('Slicer_Store_Name')`，不带 `__ShopNameCtx`），`__STPct` 改用新变量；仅影响 ST%（TTL 列），其余指标保持 `__ShopNameCtx` 路由；度量名称不变
  - `Handbags Sales ST% Value`（8 Handbags Sales Analysis by Dimension，v1.0 → v1.1）：§4.15 分子 `__SLSAmt` 移除 `__StoreFilter` 及 `__Store` / `__IsAllStore` 变量，并追加整表 `REMOVEFILTERS('Slicer_Platform_Selection')` / `REMOVEFILTERS('Slicer_Store_Name')` —— 全局渠道切片器与 trade 表一对多关系、筛选经关系传导，仅去掉 Button 过滤不足以全渠道；ST% 不再随渠道按钮 / 全局渠道切片器变化；度量名称不变
  - 测试 SQL 同步：`test_..._1_主视图.sql` 加口径说明（YTD ST% 全渠道，SQL 无渠道条件）；`test_Item_Stockout_Table.sql` 注意事项 9 更新；`test_Handbags_&_Outwear_ms.sql` 注意事项 4 / 6 / 8 更新（段 1 原本无渠道条件）；`test_Handbags_Sales_ms.sql` 四段新增 `st_agg` / `st_total` CTE（ST% 分子不带 shop_name 条件）并把 ST_Pct 指向新 CTE，头部参数与口径说明同步；M5 测试 SQL 本条无逻辑变化
  - 结论（五份方案注意事项同步）：渠道筛选经维度表 1:N 关系传播到事实表，整表 `REMOVEFILTERS(渠道维度表)` 即可切断，**不需要也不应该对事实表做整表移除**；必须整表而非列级（维度表含 sort_order 按列排序字段）；事实表列上的 `ALLSELECTED`（商品维度列 / 渠道列）保持列级不变
- **关联文件**: Dimension Cross Analysis/1 Label & Product Type Inventory Structure/Label_&_Product_Type_table.md；4 Item Stockout & Slow Mover Alert/Item_Stockout_Table.md；5 Platform Merchandising Performance/Platform_Merchandising_ms.md；7 Handbags Sales Performance/Handbags_&_Outwear_ms.md；8 Handbags Sales Analysis by Dimension/Handbags_Sales_ms.md；同目录各自测试 SQL
- **备注**: 必须同步操作：PBI 内整段替换六个度量（名称均不变）——Label & PT Table YTD ST% Value、Item Stockout ST% Value、Platform Merchandising Act Base Value、Platform Merchandising LY Base Value、Handbags & Outwear Sales Act Base Value、Handbags Sales ST% Value。验证：切换 Platform / Store 切片器与 Store 按钮，SLS 类指标随之变化，ST% / YTD ST% 保持不变；M5 若历史 SLS Amt% 出现恒 100%，替换后恢复正常。前提：渠道筛选只来自渠道维度表、关系单向；若有筛选器直接使用事实表 platform / shop_name 字段，需补事实表列级 REMOVEFILTERS。未改动项：M8 的 SLS Amt% 分母为事实表五列列级 ALLSELECTED，保持不变（事实表列无按列排序）

## [2026-11-26 10:20] DAX 修改 — vs LP / vs LY 改为金额同比（Label & Division Table v1.1 → v1.2）

- **模块**: Dimension Cross Analysis - 2 Product Type Sales & Inventory Structure
- **任务**: 指标口径变更——两张占比列（SLS Amt%、EOH Amt%）保留不动，其后的 vs LP / vs LY 从「占比相减 ×10000 转 bp」改为「金额同比」：销售侧用 SLS Amt、库存侧用 EOH Amt；度量名称全部不变，PBI 视觉对象绑定无需调整
- **操作**: 修改
- **变更内容**:
  - 新增六个内部金额度量（Value，无 Display）：`Label & Division Table SLS Amt TY / LP / LY Value`（§4.18–§4.20，`SUM(a02_..._sales_summary_d[net_sales_amt])`，日期区间分别取 Min_This/Max_This、Min_Last/Max_Last、Min_This[TimeFrame_Min_LY]/Max_This[TimeFrame_Max_LY]）；`Label & Division Table EOH Amt TY / LP / LY Value`（§4.21–§4.23，`SUM(a02_..._inv_summary_d[msrp_inv_amt])`，分别取 Max_This、Max_Last、Max_This[TimeFrame_Max_LY] 单日快照）
  - 替换四个 vs Value（名称不变）：`Label & Division Table SLS Amt% vs LP Value`（§4.5）、`… vs LY Value`（§4.7）、`Label & Division Table EOH Amt% vs LP Value`（§4.13）、`… vs LY Value`（§4.15）——逻辑统一为 `DIVIDE(__ThisAmt, __BaseAmt) - 1`；边界：同期 0 或空 → `BLANK()`（含双零 / 双空），本期 0 或空且同期有值 → `-1`
  - 替换四个 Display（名称不变）：§4.6 / §4.8 / §4.14 / §4.16 改为 `FORMAT(__Value, "#,##0%")`，空值 "-"（原 bp 整数格式废止）
  - 保留不删：§4.9 / §4.10 / §4.11 / §4.12 四个 LP / LY 占比中间度量（`… SLS Amt% LP / LY`、`… EOH Amt% LP / LY`）标注「v1.2 起不再被引用」
  - 文档同步：版本头 v1.2；§1.2 指标定义 / 格式列、§1.3 适用度量、§1.4 币种、§1.5、§3.1 结构图、§3.3 说明、§5 度量清单（新增 11–16 行）、§6.1、§7 NULL 行为、§8 注意事项 5 / 6 / 7 / 8 重写并新增注意事项 10（PBI 操作与验证顺序）
  - 测试 SQL 同步（两段 division / brand 一致改）：`pct` CTE 透出六列原始金额；四个 vs 列由 CASE 相减改为 `本期 / 同期 - 1`（基线空或 0 → NULL，本期空或 0 → -1）；追加 `SLS_Amt_TY / LP / LY`、`EOH_Amt_TY / LP / LY` 六个参照列；头部口径说明 5 / 6 / 7 / 8 更新，新增第 10 条（参照列与列序）
- **关联文件**: Dimension Cross Analysis/2 Product Type Sales & Inventory Structure/Label_&_Division_table.md；同目录 test_Label_&_Division_table.sql
- **备注**: 必须同步操作（顺序不可颠倒）：① PBI 内先新建六个金额度量（§4.18–§4.23）；② 再整段替换八个度量（四个 vs Value + 四个 vs Display，名称均不变）。验证：切换 This / Last Period 切片器，四列 vs 随对应金额变化；本期无销售而行内有库存的行显示 -100%；本期与基期均无数据的行为 "-"；IsEmpty（§4.17）判定范围未扩展，仍是原 SLS / EOH 指标，空行隐藏行为不变——金额同比仅被计算，不参与行可见性

## [2026-12-04 09:49] DAX 新建 + 测试 SQL 修改 — Label & PT Table 主视图新增 SLS Amt / EOH Amt 绝对金额指标

- **模块**: Dimension Cross Analysis - Label & Product Type Inventory Structure
- **任务**: 主视图表格新增两个绝对金额指标——SLS Amt（This Period 区间销售金额）、EOH Amt（期末快照日库存金额），处理方式同 SLS Unit / EOH Unit（时间口径一致，仅聚合字段为金额），按 currency 口径换算
- **操作**: 修改
- **变更内容**:
  - 新增 4 个度量值（§4.39~§4.42）：`Label & PT Table SLS Amt` / `Label & PT Table EOH Amt` 各 Value / Display；主视图六维度行切换共享，无占比分母
  - SLS Amt：This Period（Min_This / Max_This 区间）行维度下 `sum(net_sales_amt)`；EOH Amt：end period 最后快照日单日行维度下 `sum(msrp_inv_amt)`（单日过滤，不可区间求和）
  - 币种（对齐交叉视图金额附属）：Value 层 ÷ `Currency_ExchangeRate` 换算为当前币种（RMB 汇率 = 1 时值不变），Display 层拼接 `Currency_Symbol` + `#,##0`；BLANK 显示 "-"
  - 文档同步：版本头 v1.4；§1.3 主视图指标清单新增序号 9/10；§1.4 交叉视图序号顺延为 11~18；§1.6 币种口径新增主视图金额类说明；§3.1 分层图金额换算 / currency 格式化范围；§5 度量值清单新增 19/20；§6.1 值列顺序与列标题插入 SLS Amt / EOH Amt；§6.4 币种切片器说明；§8 注意事项 11
  - 测试 SQL（test_Label_&_Product_Type_table_1_主视图.sql）：新增 `SLS_Amt` / `EOH_Amt` 输出列（复用 trade_agg.sls_amt_this / inv_agg.eoh_amt_this），列顺序对齐 §6.1；文件头关联章节（§4.1~§4.18、§4.39~§4.42）与口径说明同步（新增第 10 条：金额列为 CNY 原值，PBI = 原值 ÷ 汇率）
- **关联文件**: Dimension Cross Analysis/1 Label & Product Type Inventory Structure/Label_&_Product_Type_table.md；同目录 test_Label_&_Product_Type_table_1_主视图.sql
- **备注**: SLS Amt 受渠道筛选影响（sales 侧），EOH Amt 不受（inv 表无 platform / shop_name 字段）；仅主视图表格新增，交叉视图度量值（§4.19~§4.34）不变

## [2026-12-04 16:12] DAX 修改 — Top_SKUs_Analysis_Table v3.0 SKU 颗粒度改 AXC（spu_id）颗粒度

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（Top 部分）
- **任务**: 新需求不再细化到 SKU，Top 表格直接到 SPU（页面列名 AXC）维度——行字段、排名、排序键、库存取数源全部切到 SPU 粒度；度量名称全部不变
- **操作**: 修改
- **变更内容**:
  - 行字段：`s02_trade_sku_data_d[sku_id]` 换为 `s02_trade_sku_data_d[spu_id]`（页面列名 AXC）；度量的分组 / 排名 / 桥接键全部由 sku_id 改为 spu_id
  - `Top SKUs SKU Rank`（名称沿用）：候选集改 `VALUES(spu_id)`，排名基准仍为 This Period `SUM(product_qty)` 降序 DENSE
  - `Top SKUs Sort Key`：金额编码改为**名次编码** = category 名次 × 1,000,000 + 组内 SPU 名次（SPU 数量级下金额编码不再适用）；category 名次 = 各 category 本期 SLS Units 合计降序的 DENSE 名次；三种上下文保持（category 空白 → BLANK / 分组表头 → category 名次 × 1e6 / SPU 行无名次 → BLANK）
  - 库存类度量（`Top SKUs EOH Value` / `Top SKUs Weeks Cover Value`）：取数源 `s02_inventory_stock_sales_detail_d` 改为 SPU 预聚合表 `s02_inventory_stock_sales_detail_d_spu`，桥接改 `TREATAS(VALUES(trade[spu_id]), inv_spu[spu_id])`，期末单日口径不变（SUM(stock_inv_qty) / MAX(weeks_cover)）
  - `Top SKUs SPU ID` 度量逻辑不变（行字段即 spu_id，退化为当前行取值，用于与行字段一致性比对）
  - 视觉级筛选器保持：framework = Foundation / Top SKUs SKU Rank 小于或等于 3 / Top SKUs Sort Key 不为空 / category 不为空 / spu_id 不为空
  - 文档整理（名称不变）：版本头只保留当前功能说明，逐次修改点统一见 changelog；度量头注释删除逐版本描述，改为当前语句的总结性说明，必要注释保留
- **关联文件**: Dimension Cross Analysis/6 Top & OPP SKUs Analysis/Top_SKUs_Analysis_Table.md
- **备注**: 建模前提——`s02_inventory_stock_sales_detail_d_spu` 需建立与原 inv 表同款的外部维度关系；PBI 操作：整段替换 Top SKUs 系列度量，行字段 sku_id 换 spu_id，保留「Sort Key 不为空」筛选器

## [2026-12-04 16:12] DAX 修改 — OPP_SKUs_Analysis_Table v3.0 AXC（spu_id）颗粒度 + ST% 全渠道

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（OPP 部分）
- **任务**: 配合 Top 部分改 AXC 颗粒度——OPP 五条件资格判定、资格集合内 Top3 排名、Top Top3 排除集、排序键全部切到 SPU 粒度；条件 2 ST% 销售侧对齐全渠道；度量名称全部不变
- **操作**: 修改
- **变更内容**:
  - 行字段：`s02_trade_sku_data_d[sku_id]` 换为 `s02_trade_sku_data_d[spu_id]`（页面列名 AXC）
  - `OPP SKUs SKU Rank`（名称沿用）：第 0 层判定值（EOH / launch / ST% / WC）改按 spu_id 经 `TREATAS(VALUES(trade[spu_id]), inv_spu[spu_id])` 桥接；条件 3 均值改「全部 SPU weeks_cover 算术平均」（按 spu_id 物化后 AVERAGEX）；条件 4 分组均值改「同 brand + ax_class 的 EOH 合计 ÷ SPU 数」（DISTINCTCOUNT(spu_id)）；条件 5 排除集改「Top 表各 category 的 SLS Units Top3 **SPU**」；资格集合候选表 `__CandSpus` / `__InvAgg` / `__TradeAgg` / `__Qualified` 全部按 spu_id；三层惰性短路 + 单通道结构不变
  - 条件 2 ST% 改**全渠道**：行值与均值两处销售侧分子整表 `REMOVEFILTERS('Slicer_Platform_Selection')`、`REMOVEFILTERS('Slicer_Store_Name')`，与无渠道字段的库存侧对齐
  - 库存侧取数源 `s02_inventory_stock_sales_detail_d` 改为 SPU 预聚合表 `s02_inventory_stock_sales_detail_d_spu`（判定值与候选表同步）
  - `OPP SKUs Qualify`（名称沿用，对数 / 调试辅助不挂视觉）：五条件同步切 SPU 粒度 + ST% 全渠道，与 Rank 判定同构
  - `OPP SKUs Sort Key`：改**名次编码** = category 名次 × 1,000,000 + 组内 SPU 名次；category 名次 = 各 category 快照日 EOH 合计降序的 DENSE 名次（经 `TREATAS(VALUES(trade[category]), inv_spu[category])` 桥接）；三种上下文保持
  - 度量头注释新增五条件大白话对照（判定值 vs 比较对象、举例、候选域为什么不滤 dt），删除逐版本描述
  - 文档整理：版本头只保留当前功能说明，逐次修改点统一见 changelog
- **关联文件**: Dimension Cross Analysis/6 Top & OPP SKUs Analysis/OPP_SKUs_Analysis_Table.md
- **备注**: 视觉级筛选器保持「OPP SKUs SKU Rank 大于 0 且 小于或等于 3」单通道（不挂 Qualify）；PBI 操作：整段替换 OPP SKUs Qualify / SKU Rank / Sort Key 三个度量，行字段 sku_id 换 spu_id；Top 与 OPP 的 Top3 排除集口径联动，Top 再调整时 OPP 条件 5 须同步

## [2026-12-09 10:00] DAX 修改 + 测试 SQL 修改 — LY/LP 基线改为 product_type 上年同季映射（Dimension Cross Analysis：Label & Product Type v1.5 / Label & Division v1.3 / MD Sales v1.1 / Platform Merchandising 矩阵 v1.3 · 卡片 v1.2 / Handbags & Outwear v1.2）

- **模块**: Dimension Cross Analysis - 1 Label & Product Type Inventory Structure / 2 Product Type Sales & Inventory Structure / 3 MD Sales Structure / 5 Platform Merchandising Performance / 7 Handbags Sales Performance
- **任务**: 四个子模块全部 LP / LY 对比基线统一改为 product_type 上年同季口径（切片器选中值 → product_type_prev 过滤），与 Merchandise Performance Overview 模块已落地映射保持一致；度量名称全部不变
- **操作**: 修改
- **变更内容**:
  - Label & Product Type Inventory Structure（v1.4 → v1.5）：`Label & PT Table LP SLS Amt% Value`（§4.3）/ `Label & PT Table LP EOH Amt% Value`（§4.8）分子分母均加 REMOVEFILTERS('Slicer_Product_Type') + product_type_prev 过滤器；product_type 可上行，占比分母用 `CALCULATETABLE(VALUES(...), ALLSELECTED('Slicer_Product_Type'))` 外部选中值单独构造 prev 过滤器（避免分母 = 分子占比恒 100%）
  - Product Type Sales & Inventory Structure（v1.2 → v1.3）：LP / LY SLS Amt%、LP / LY EOH Amt%（§4.3 / §4.4 / §4.11 / §4.12）及 SLS / EOH Amt LP / LY 金额基线（§4.19 / §4.20 / §4.22 / §4.23）共 8 个度量映射；行维度为 AX_Class（product_type 不上行），分子分母共用同一组选中值
  - MD Sales Structure（v1.0 → v1.1）：`MD Sales Table LP SLS Amt% Value`（§4.3）/ `LP MSRP Amt% Value`（§4.10）分子分母均映射；行维度为 md_type，共用同一 prev 过滤器
  - Platform Merchandising Performance 矩阵（v1.2 → v1.3）：`Platform Merchandising LY Base Value`（§4.2）的 LP 分子 / LP 分母 2 处 CALCULATE 映射；行维度为 framework / category，共用同一 prev 过滤器
  - Platform Merchandising Performance 卡片（v1.1 → v1.2）：`Platform Merchandising Card SLS Amt% vs LP Value`（§3.3）的 LP 分子 / LP 分母 2 处 CALCULATE 映射；无行维度
  - Handbags & Outwear Sales Performance（v1.1 → v1.2）：`Handbags & Outwear Sales LY Base Value`（§4.2）的 `__SLSAmt_Last` / `__SLSAmt_Total_LP`（s02_trade，`__PrevFilter_Trade`）与 `__EOHUnit_LP`（s02_inventory，`__PrevFilter_Inv`）3 处 CALCULATE 映射；行维度为 spu_model，产品 / 库存两侧各用一个 prev 过滤器
  - 通用模式：VALUES('Slicer_Product_Type'[product_type]) 在所有 CALCULATE 之前捕获，基线 CALCULATE 内 REMOVEFILTERS('Slicer_Product_Type') + product_type_prev IN 选中值（两步缺一不可）；This / TY 侧度量不变
  - 测试 SQL 同步：`test_Label_&_Product_Type_table_1_主视图.sql` 重构（新增 trade_agg_last / inv_agg_last 按 product_type_prev 分组、行值与基线同维度 LEFT JOIN）；`test_Label_&_Division_table.sql` 两段各拆出 4 个基线 CTE（product_type_prev 仅作 WHERE 条件）；`test_MD_Sales_table.sql` 拆出 trade_agg_lp；`test_Handbags_&_Outwear_ms.sql` 两段 This 侧 CTE 补 `product_type IN`、LP 侧 CTE（含 LP 快照库存）补 `product_type_prev IN`，两组条件不合并；子模块 1 另两个交叉视图 SQL 仅补 product_type 切片器条件（无 vs LP 指标）
  - 文档同步：四份方案的时间口径表、指标清单、口径说明与注意事项均补上年同季映射说明；待业务确认事项 §2.1 / §3.3 / §3.5 增补四个子模块
- **关联文件**: Dimension Cross Analysis/1 Label & Product Type Inventory Structure/Label_&_Product_Type_table.md 及同目录 3 个 .sql；Dimension Cross Analysis/2 Product Type Sales & Inventory Structure/Label_&_Division_table.md 及 test_Label_&_Division_table.sql；Dimension Cross Analysis/3 MD Sales Structure/MD_Sales_table.md 及 test_MD_Sales_table.sql；Dimension Cross Analysis/5 Platform Merchandising Performance/Platform_Merchandising_ms.md、Platform_Merchandising_Card.md（无独立测试 SQL，验证 SQL 说明未附）；Dimension Cross Analysis/7 Handbags Sales Performance/Handbags_&_Outwear_ms.md 及 test_Handbags_&_Outwear_ms.sql；待业务确认事项_product_type上年同季口径.md
- **备注**: 商品维度行 / 图例字段来源均为 Slicer_ 维度表（用户确认）；未映射项说明——Item Stockout / Top & OPP SKUs 无 vs LP / vs LY 指标，无需调整；Handbags & Outwear 底表 s02_* 已由数据源加载层生成 product_type_prev，且 Slicer_Product_Type 与所有含 product_type 的事实表建立 1:N 关系，映射方式适用。另需核对：`维度复用/数据源/s02_inventory_stock_sales_detail_d.sql` 与 `_spu.sql` 的参考定义中 CASE 计算缺少 `END AS product_type_prev` 别名行（s02_trade 定义完整），请确认 Power Query 实际写法；product_type 切片器未选（全选）时基线比 Last Period 原始合计少算部分行，属既有待确认事项 §3 范围

## [2026-12-09 11:00] DAX 修改 + 测试 SQL 重构 — LP 基线改为 product_type 上年同季映射（字段参数事实表行，双层移除）（Handbags Sales Analysis by Dimension v1.1 → v1.2）

- **模块**: Dimension Cross Analysis - 8 Handbags Sales Analysis by Dimension
- **任务**: 矩阵行来自字段参数（五个字段均为 `s02_trade_sku_data_d` 事实表列，含 product_type），同时受全局多选切片器 `Slicer_Product_Type` 经 1:N 传导；LP 基线需按上年同季映射，度量名称不变
- **操作**: 修改
- **变更内容**:
  - `Handbags Sales LP SLS Amt% Value`（§4.5）3 处改造：LP 销售分子、LP 占比分母；`Handbags Sales LP EOH Unit Value`（§4.12）1 处 LP 快照库存
  - 两层筛选源同时处理：`REMOVEFILTERS('Slicer_Product_Type')` 只去切片器传导，Season 上到行轴时事实表列 `product_type` 还有行级筛选，必须再 `REMOVEFILTERS('s02_trade_sku_data_d'[product_type])`；只移除其中一层会让 `product_type = 当前季` 与 `product_type_prev = 当前季` 交集为空
  - LP 销售分子按行取值：`ISINSCOPE(trade[product_type])` + `VALUES(trade[product_type])`，Season 行取上一季（FA26 行 → prev FA25），其他行模式 / 小计 / 总计回退切片器选中值；用布尔 IF 内嵌于 FILTER 实现（不返回表变量）
  - LP 销售分母用切片器外部选中值构造 prev 过滤器（`__PrevFilterTradeTotal`），不能复用行值，否则占比恒 100%；分母 ALLSELECTED 保留 spu_model / ax_sub_class / ax_class / sku_size 四列，对 fact[product_type] 与切片器显式 REMOVEFILTERS，规避 ALLSELECTED(product_type) 与 REMOVEFILTERS 的语义冲突
  - LP 快照库存（§4.12）：CALCULATETABLE 加 `REMOVEFILTERS('Slicer_Product_Type')`，Season 谓词由 `product_type IN 行值` 改为 prev 布尔 IF（行值 / 切片器选中值切换）
  - 只移除 product_type 列，绝不对事实表整表 REMOVEFILTERS（否则品类 / 行维度 / 渠道筛选全被清空）
  - 测试 SQL `test_Handbags_Sales_ms.sql` 四段重构：This 侧 CTE `product_type IN`、LP 侧 CTE `product_type_prev IN`，两组不合并；LP 占比分母改用标量 `trade_total_lp`（prev 选中值合计）；五维明细段 LP 按 `product_type_prev AS product_type` 分组并与行 product_type 关联
  - 文档同步：版本头、关联维度、筛选影响范围、§1.3 / §1.5 口径表、§3.1–§3.3 分层说明、新增 §3.5「两层移除」专节、§4.5 / §4.12 DAX、§6.2 切片器、§7 指标清单、注意事项 14
- **关联文件**: Dimension Cross Analysis/8 Handbags Sales Analysis by Dimension/Handbags_Sales_ms.md；同目录 test_Handbags_Sales_ms.sql；待业务确认事项_product_type上年同季口径.md
- **备注**: 度量名称不变；Season 未上到行轴时事实表列无行级筛选，第二层移除为无害的一致性写法；切片器未选（全选）时 LP 只含 prev 落在切片器值域的行的边界属既有待确认事项 §3 范围

## [2026-12-18 11:06] DAX 新建 — Label & PT Table 主视图行过滤度量 + 文档按新规范整理（v1.6）

- **模块**: Dimension Cross Analysis - Label & Product Type Inventory Structure
- **任务**: 主视图表格隐藏当期无销售金额且期末库存数量不大于 0 的商品行
- **操作**: 新建 + 文档调整
- **变更内容**:
  - 新增 `Label & PT Table Row IsVisible`（§4.43）：`[Label & PT Table SLS Amt Value] <> 0 OR [Label & PT Table EOH Unit Value] > 0` → 1，否则 0；Display Folder 为 `Label & Product Type Inventory Structure\Visual Filters`；比较前用 `ISNUMBER` 判断（兼容「空值变横杠」计算组，该计算项会把空值改写为文本 "-"）
  - 主视图表格视觉对象级别筛选加入 `[Label & PT Table Row IsVisible] = 1`；条件是「或者」关系，需合并在一个度量值内判断，不能拆成两张筛选卡片（多卡片为「并且」）
  - 隐藏范围：整行为空、整行为 0、有 0 有空的行；与 `Label & Product Dimensions Table IsEmpty`（只判断是否为空）的隐藏范围不同
  - 同步更新 §3.1 度量值分层 / §3.5 命名与 Display Folder / §5 度量值清单（20 → 21 个）/ §6.1 主视图表格配置 / 注意事项 16
  - 文档按新规范整理：顶部版本行改为 `> **版本**: v1.6` + `> **功能说明**: ...`；正文 11 处版本标注移除（§1.3、§4.15、§4.17 注释、§6.4、§7.4、注意事项 1 / 8 / 14 / 15），DAX 代码未改动
- **关联文件**: Dimension Cross Analysis/1 Label & Product Type Inventory Structure/Label_&_Product_Type_table.md
- **备注**: 原顶部版本历史摘要迁入本日志——v1.5（vs LP 商品维度改上年同季，详见 2026-12-09 条目）；v1.4（新增 SLS Amt / EOH Amt 绝对金额指标，详见 2026-12-04 条目）；v1.3（YTD ST% 改全渠道口径）；v1.2（MD 分子由 md_net_sales_amt 改为 net_sales_amt）；v1.1（商品维度 category → ax_class，占比分母 ALLSELECTED 改为六个商品维度表整表移除）。判断条件只含 SLS Amt 与 EOH Unit，这两个值为 0 或为空的行即使 YTD ST%、MD 有值也会被隐藏。

## [2026-12-18 15:13] DAX 新建 — Label & Division Table 分组表行过滤度量 + 文档按新规范整理（v1.4）

- **模块**: Dimension Cross Analysis - Product Type Sales & Inventory Structure
- **任务**: Division / Label 分组表隐藏本期、LP、LY 六个金额全为空或 0 的 AX_Class 行
- **操作**: 新建 + 文档调整
- **变更内容**:
  - 新增 `Label & Division Table Row IsVisible`（§4.24）：`[SLS Amt TY] <> 0 OR [EOH Amt TY] > 0 OR [SLS Amt LY] <> 0 OR [EOH Amt LY] > 0 OR [SLS Amt LP] <> 0 OR [EOH Amt LP] > 0` → 1，否则 0；六个值分别引用 §4.18–§4.23 的金额度量；Display Folder 为 `Label & Division Table\Visual Filters`；比较前用 `ISNUMBER` 判断（兼容「空值变横杠」计算组）
  - Division 分组表（§6.1）与 Label 分组表（§6.2）视觉对象级别筛选加入 `[Label & Division Table Row IsVisible] = 1`；§6.1 原「六个指标全为 BLANK 的行由表格自动隐藏」改为由行过滤度量控制；六个条件是「或者」关系，需合并在一个度量值内判断，不能拆成多张筛选卡片
  - 隐藏范围：六期金额全为空或 0 的行；与 `Label & Division Dimensions IsEmpty`（只判断六个展示指标是否为空）的隐藏范围不同，分组表不要同时挂 IsEmpty
  - 同步更新 §3.1 度量值分层 / §3.5 命名与 Display Folder / §5 度量值清单（16 → 17 个）/ §6.1 §6.2 表格配置 / 注意事项 10 的行可见性说明，新增注意事项 12
  - 文档按新规范整理：顶部版本行改为 `> **版本**: v1.4` + `> **功能说明**: ...`；正文版本标注移除（§1.2、§3.1、§3.3、§4.5–§4.16 注释、§4.18–§4.23 标题与注释、§5、§6.1、§7、注意事项 6 / 10 / 11），DAX 代码未改动
- **关联文件**: Dimension Cross Analysis/2 Product Type Sales & Inventory Structure/Label_&_Division_table.md
- **备注**: 原顶部版本历史摘要迁入本日志——v1.3（LP / LY 基线商品维度改上年同季，详见 2026-12-09 条目）；v1.2（vs LP / vs LY 改金额同比口径，新增 6 个金额度量，Display 由 bp 改为百分比整数）；v1.1（商品维度 category → ax_class，占比分母 ALLSELECTED 改为维度表整表移除）。

## [2026-12-18 15:26] DAX 新建 + 修改 — Label & Division Table 行过滤的库存判断由 EOH Amt 改为 EOH Unit（v1.5）

- **模块**: Dimension Cross Analysis - Product Type Sales & Inventory Structure
- **任务**: 行过滤度量中的期末库存判断由库存金额改为库存数量
- **操作**: 新建 + 修改
- **变更内容**:
  - 新增 3 个内部引用度量（§4.25–§4.27）：`Label & Division Table EOH Unit TY Value` / `EOH Unit LP Value` / `EOH Unit LY Value`，时间口径与结构同对应的 EOH Amt 度量，仅聚合字段由 `msrp_inv_amt` 改为 `inv_qty`；Display Folder 为 `Label & Division Table\Base Metrics`；不直接进视觉对象、不做 Display，需在 PBI 内新建
  - 修改 `Label & Division Table Row IsVisible`（§4.24）：三个库存条件由 `[EOH Amt TY / LP / LY] > 0` 改为 `[EOH Unit TY / LP / LY] > 0`，销售金额条件不变；度量名称不变
  - 同步更新 §3.1 度量值分层 / §5 度量值清单（17 → 20 个）/ §6.1 表格配置 / 注意事项 12 / 顶部功能说明
- **关联文件**: Dimension Cross Analysis/2 Product Type Sales & Inventory Structure/Label_&_Division_table.md
- **备注**: 原 EOH Amt TY / LP / LY 三个度量继续被 vs LP / vs LY 引用，不受影响。

## [2026-12-18 17:17] DAX 新建 — Platform Merchandising 矩阵行过滤度量 + 文档按新规范整理（v1.4）

- **模块**: Dimension Cross Analysis - Platform Merchandising Performance（子模块八）
- **任务**: 矩阵挂载「空值变横杠」计算组后，隐藏 TTL 本期 / 上期均无销售且期末无库存的行
- **操作**: 新建 + 文档调整
- **变更内容**:
  - 新增 `Platform Merchandising Row IsVisible`（§4.8）：TTL 口径下判断 `[SLS Amt TY] <> 0 OR [EOH Unit TY] > 0 OR [SLS Amt LY] <> 0` → 1，否则 0；Display Folder 为 `Platform Merchandising Performance\Visual Filters`
  - 三个值的取法：本模块列指标没有 SLS Amt 绝对值这一 ColType，SLS Amt TY / LY 在度量值内直接计算（TTL 用 ALLSELECTED 渠道列、品牌 `[brand] IN VALUES(Slicer_Label_Default_Value[label])`；TY 取 This Period 区间，LY 取 Last Period 区间并按 product_type_prev 上年同季，口径同 `LY Base Value` 的 `__SLSAmt_Last`）；EOH Unit TY 引用 `Platform Merchandising Act Base Value`，`REMOVEFILTERS` 列维度表整表后以 ChannelGroup = "Platform" + Label_Value = "TTL" + ColType = "EOH Units" 固定取值
  - 比较前用 `ISNUMBER` 判断（兼容「空值变横杠」计算组）；矩阵视觉对象级别筛选加入 `[Platform Merchandising Row IsVisible] = 1`
  - `Cell Display` 不改动：仍对空值返回 BLANK()，由计算组显示为 "-"；整列为空的列显示为整列 "-"
  - 同步更新 §3.1 度量值分层 / §5 度量值清单（7 → 8 个）/ 注意事项 13，新增注意事项 20
  - 文档按新规范整理：顶部改为 `> **版本**: v1.4` + `> **功能说明**: ...`，删除原「版本记录」区块；正文版本标注移除（§1.2、§3.5、§3.6、§4.1 注释、注意事项 5 / 8 / 10 / 16–19），DAX 代码未改动
- **关联文件**: Dimension Cross Analysis/5 Platform Merchandising Performance/Platform_Merchandising_ms.md
- **备注**: 原顶部版本历史摘要迁入本日志——v1.3（vs LP 基线商品维度改上年同季，详见 2026-12-09 条目）；v1.2（ST% 改全渠道口径，SLS Amt% 分母改 Slicer_Framework / Slicer_Category 整表写法）；原「版本记录」区块：v1.2（2026-11-20，品牌筛选器改为 Slicer_Label_Default_Value 断开维度，度量值内 VALUES + brand IN 显式过滤，页面原 Slicer_Label 切片器移除）、v1.1（2026-11-20，TTL 组 EOH 拆为 EOH Units / EOH Amt / EOH Amt% 三列，列指标表 64 → 68 行）。上线后需核对：总计行是否只统计保留的行；行过滤度量值在每个单元格上多计算三个基础值，矩阵 68 列，留意打开速度。

## [2026-12-18 17:39] DAX 新建 + 修改 — Handbags & Outwear 矩阵行过滤度量 + Cell Display 空值显示 "-"（v1.3）

- **模块**: Dimension Cross Analysis - Handbags Sales Performance（子模块十）
- **任务**: 隐藏 TTL 本期无销售金额且期末库存数量不大于 0 的行；保留行内的空值显示 "-"
- **操作**: 新建 + 修改 + 文档调整
- **变更内容**:
  - 新增 `Handbags & Outwear Sales Row IsVisible`（§4.8）：TTL 口径下判断 `[SLS Amt TY] <> 0 OR [EOH Unit TY] > 0` → 1，否则 0；本模块不涉及 LY / LP 的行过滤；两个值引用 `Handbags & Outwear Sales Act Base Value`，`REMOVEFILTERS` 列维度表整表后以 ChannelGroup = "Store" + Label_Value = "TTL" + ColType = "SLS Amt" / "EOH" 固定取值；Display Folder 为 `Handbags Sales Performance\Visual Filters`；比较前用 `ISNUMBER` 判断
  - `Handbags & Outwear Sales Cell Display`（§4.5）：空值分支由 `BLANK()` 改为 `"-"`（业务已在模型中修改，本次同步文档并修正注释中的度量名称）；矩阵不挂计算组
  - 矩阵视觉对象级别筛选加入 `[Handbags & Outwear Sales Row IsVisible] = 1`
  - 同步更新 §3.1 度量值分层 / §3.6 Display Folder / §5 度量值清单（7 → 8 个）/ 注意事项 4、7，新增注意事项 17
  - 文档按新规范整理：顶部版本行改为 `> **版本**: v1.3` + `> **功能说明**: ...`；正文版本标注移除（§1.2、§1.3、§3.2、§3.3、§3.5、§4.1 注释、注意事项 6 / 15 / 16），DAX 代码除 Cell Display 注释外未改动
- **关联文件**: Dimension Cross Analysis/7 Handbags Sales Performance/Handbags_&_Outwear_ms.md
- **备注**: 原顶部版本历史摘要迁入本日志——v1.2（LP 基线商品维度改上年同季，详见 2026-12-09 条目）；v1.1（ST% 改全渠道口径）；v1.0 为首版。整列为空的列显示为整列 "-"。本模块总计行本就为品类全量语义（注意事项 5），行过滤后总计是否只统计保留的行需在模型中核对。

## [2026-12-18 17:52] DAX 新建 — Handbags Sales by Dimension 行过滤度量 + LP 销售金额中间度量（v1.3）

- **模块**: Dimension Cross Analysis - Handbags Sales Analysis by Dimension（子模块十一）
- **任务**: 隐藏本期 / LP 均无销售金额且期末库存数量不大于 0 的行
- **操作**: 新建 + 文档调整
- **变更内容**:
  - 新增 `Handbags Sales LP SLS Amt Value`（§4.19，中间度量值）：Last Period 区间净销售金额，口径同 `Handbags Sales LP SLS Amt% Value` 的分子（Button_Store_Name 渠道上下文 + product_type 上年同季两层移除），不做占比，保留 CNY 原值；仅被行过滤度量引用，不进视觉对象，需在 PBI 内新建
  - 新增 `Handbags Sales Row IsVisible`（§4.20）：`[SLS Amt TY] <> 0 OR [EOH Unit TY] > 0 OR [SLS Amt LP] <> 0 OR [EOH Unit LP] > 0` → 1，否则 0；四个值分别引用 `Handbags Sales SLS Amt Value` / `EOH Unit Value` / `LP SLS Amt Value` / `LP EOH Unit Value`；Display Folder 为 `Handbags Sales by Dimension\Visual Filters`；比较前用 `ISNUMBER` 判断
  - 视觉对象级别筛选由 `Handbags Sales IsEmpty = 1` 改为 `Handbags Sales Row IsVisible = 1`（二者不要同时挂）；不使用「空值变横杠」计算组，空值 "-" 由各 Display 度量值输出
  - 排序配置写入 §6.1：以 `Handbags Sales SLS Amt Value` 作为排序键（列宽 0 隐藏），展示列使用 Display 度量值
  - 同步更新 §3.1 度量值分层 / §5 度量值清单（10 → 12 个，LP 中间度量值 2 → 3 个）/ §6.1 视觉对象配置 / 注意事项 10，新增注意事项 15
  - 文档按新规范整理：顶部版本行改为 `> **版本**: v1.3` + `> **功能说明**: ...`；正文版本标注移除（文件头、§1.2、§1.3、§1.5、§1.6、§3.1、§3.3、§4.15 注释、§7、注意事项 5），DAX 代码未改动
- **关联文件**: Dimension Cross Analysis/8 Handbags Sales Analysis by Dimension/Handbags_Sales_ms.md
- **备注**: 原顶部版本历史摘要迁入本日志——v1.2（vs LP 基线商品维度改上年同季，详见 2026-12-09 条目）；v1.1（ST% 改全渠道口径）；v1.0 为首版。`Handbags Sales IsEmpty` 保留不删，只判断是否为空，隐藏范围与行过滤度量不同。

## [2026-12-21 15:58] DAX 修改 — Label & Division Table 六个 Display 度量值空值按 0 显示（v1.6）

- **模块**: Dimension Cross Analysis - Product Type Sales & Inventory Structure
- **任务**: 分组表中展示指标的空值由显示 "-" 改为显示 0%
- **操作**: 修改 + 文档调整
- **变更内容**:
  - 修改 6 个 Display 度量值（§4.2 / §4.6 / §4.8 / §4.10 / §4.14 / §4.16）：`SLS Amt%` / `SLS Amt% vs LP` / `SLS Amt% vs LY` / `EOH Amt%` / `EOH Amt% vs LP` / `EOH Amt% vs LY` 的 Display，取值改为 `COALESCE([… Value], 0)`，空值按 `#,##0%` 格式化后显示 0%；`SLS Amt% Display` 的极小负值补负号逻辑保留；度量名称不变，视觉对象无需调整
  - Value 层不改动：六个展示指标的 Value 度量值继续对空值返回 BLANK；内部引用度量（SLS Amt / EOH Amt × TY / LP / LY、EOH Unit × TY / LP / LY）与 `Row IsVisible`、`Dimensions IsEmpty` 均未改动
  - 同步更新顶部功能说明 / §1.2 说明 / §3.1 度量值分层 / §3.4 / 四个 vs Value 注释 / §7 NULL 语义 / 注意事项 4、6、10、12，新增注意事项 13
- **关联文件**: Dimension Cross Analysis/2 Product Type Sales & Inventory Structure/Label_&_Division_table.md
- **备注**: 选择改 Display 而非 Value 的原因：`Dimensions IsEmpty` 用 `ISBLANK` 判断展示指标的 Value，Value 补 0 后该度量值恒为 1；vs 指标的「同期无数据」与「本期为 0」需要在 Value 层保持区分。

## [2026-12-21 16:05] DAX 修改（仅注释）— Label & Division Table 六个 Display 度量值以注释保留原 "-" 空值写法（v1.7）

- **模块**: Dimension Cross Analysis - Product Type Sales & Inventory Structure
- **任务**: Display 度量值内同时保留两套空值写法，便于后续按需求切换
- **操作**: 修改（表达式输出不变，仅调整注释）
- **变更内容**:
  - 6 个 Display 度量值（§4.2 / §4.6 / §4.8 / §4.10 / §4.14 / §4.16）改为两套写法并存：方案一「空值显示 0%」为当前启用；方案二「空值显示 "-"」以 `//` 注释保留。切换时注释掉一套、放开另一套
  - `SLS Amt% Display` 的 `__Value` 恢复为直接引用 Value 度量值，空值补 0 移到 `FORMAT(COALESCE(__Value, 0), __Format)` 中计算，两套写法共用同一个 `__Text`，极小负值补负号逻辑不变
  - 度量名称与表格显示结果不变；同步更新顶部版本 / 注意事项 13
- **关联文件**: Dimension Cross Analysis/2 Product Type Sales & Inventory Structure/Label_&_Division_table.md

## [2026-12-21 16:39] DAX 修改 — Label & Division Table 六个 Display 度量值统一处理极小负值（v1.8）

- **模块**: Dimension Cross Analysis - Product Type Sales & Inventory Structure
- **任务**: 所有 Display 度量值对齐 `SLS Amt% Display` 的极小负值处理
- **操作**: 修改 + 文档调整
- **变更内容**:
  - 修改 5 个 Display 度量值（§4.6 / §4.8 / §4.10 / §4.14 / §4.16）：`SLS Amt% vs LP` / `SLS Amt% vs LY` / `EOH Amt%` / `EOH Amt% vs LP` / `EOH Amt% vs LY` 的 Display，写法与 `SLS Amt% Display`（§4.2）统一：先算 `__Text = FORMAT(COALESCE(__Value, 0), "#,##0%")`，再判断 `__Value < 0 && NOT CONTAINSSTRING(__Text, "-")` 时在文本前补负号；注释保留的「空值显示 "-"」写法同步加入该判断
  - 变化点：极小负数（四舍五入后为 0）原来显示 0%，现在显示 -0%；空值仍显示 0%，其余数值显示不变；度量名称不变
  - 同步更新 5 个 Display 的头部注释 / 注意事项 13 / 顶部版本
- **关联文件**: Dimension Cross Analysis/2 Product Type Sales & Inventory Structure/Label_&_Division_table.md

## [2026-12-21 17:30] DAX 新建 + 修改 + 测试 SQL 修改 — Label & PT Table 新增金额同比指标 + 全部 Display 空值按 0 显示（v1.7）

- **模块**: Dimension Cross Analysis - Label & Product Type Inventory Structure（子模块一~四）
- **任务**: 在占比差值（SLS Amt% vs LP / EOH Amt% vs LP）之外新增占比分子的金额同比；页面展示的 Display 度量值空值由 "-" / BLANK 改为显示 0
- **操作**: 新建 + 修改 + 文档调整 + 测试 SQL 修改
- **变更内容**:
  - 新增 `Label & PT Table SLS Amt LP Value`（§4.44，中间度量值）：Last Period 区间净销售金额，取数的时间范围与上年同季商品条件同 `LP SLS Amt% Value` 的分子（REMOVEFILTERS('Slicer_Product_Type') + product_type_prev IN 切片器选中值），行级聚合无占比分母，结果 ÷ Currency_ExchangeRate；不进视觉对象、不做 Display，需在 PBI 内新建
  - 新增 `Label & PT Table EOH Amt LP Value`（§4.45，中间度量值）：LP 期末快照日（Max_Last 表 TimeFrame_Max）单日 sum(msrp_inv_amt)，商品条件同年同季，结果 ÷ Currency_ExchangeRate；不进视觉对象、不做 Display，需在 PBI 内新建
  - 新增 `Label & PT Table SLS Amt vs LP Value / Display`（§4.46 / §4.48）与 `Label & PT Table EOH Amt vs LP Value / Display`（§4.47 / §4.49）：金额同比 = 本期金额 / 同期金额 − 1，本期金额直接复用 `Label & PT Table SLS Amt Value` / `EOH Amt Value`，同期金额引用上述两个新增中间度量值；同期为 0 或空返回 BLANK，本期为 0 或空且同期有值返回 −1；Display 为 percent_0dp（`#,##0%`）；两期金额均除以当前汇率，币种选择不影响比值
  - 修改 18 个已有 Display 度量值（主视图 10 个 + 交叉视图 8 个）：取值改为 `COALESCE(__Value, 0)` 后格式化，空值显示 0（0% / 0bp / 0 / 币种符号 & 0）；原写法（主视图返回 "-"、交叉视图返回 BLANK()）整体以 `//` 注释保留，切换时注释一套、放开另一套；每个 Display 度量值均加入极小负值补负号判断，极小负数显示 -0% / -0bp / -0 / 币种符号 & -0；Value 度量值、IsEmpty 系列与 `Row IsVisible` 均未改动
  - 主视图表格值列由 10 列增至 12 列，新列位置：EOH Amt% vs LP Display → SLS Amt vs LP Display → EOH Amt vs LP Display → SLS Amt Display
  - 测试 SQL 1/3 主视图：新增 `SLS_Amt_vs_LP` / `EOH_Amt_vs_LP` 两列（CASE 实现同期空 / 0 → NULL、本期空 / 0 且同期有值 → −1），复用已有 `trade_agg_last` / `inv_agg_last` 的 LP 金额；头部说明同步列顺序与空值显示口径
  - 测试 SQL 2/3、3/3 交叉视图：SQL 逻辑未改动，仅更新头部与 `cross_rollup` 处的空值显示说明（NULL 对应 PBI Display 显示 0%）
  - 同步更新顶部功能说明 / §1.1 / §1.3 / §1.5 / §1.6 / §3.1 / §3.4 / §5 度量值清单（21 → 25 个）/ §6.1 / §7.5 / 注意事项 8、9、16，新增注意事项 17、18
- **关联文件**: Dimension Cross Analysis/1 Label & Product Type Inventory Structure/Label_&_Product_Type_table.md；同目录 test_Label_&_Product_Type_table_1_主视图.sql、test_Label_&_Product_Type_table_2_交叉视图_Label基数.sql、test_Label_&_Product_Type_table_3_交叉视图_PT基数.sql
- **备注**: LP 金额中间度量值在本模块原不存在（只有 LP 占比中间度量值），因此新增两个；金额同比在占比 vs LP 之后新增列，原占比差值（bp）逻辑未改动。交叉柱形图 Display 原对空值返回 BLANK()（不显示数据点），当前启用「空值显示 0」后无数据的交叉组合会以 0 显示，需要恢复时切换为注释保留的 BLANK() 写法。

## [2026-12-22 10:25] DAX 新建 + 修改 + 测试 SQL 修改 — MD Sales Table 新增金额同比指标 + 全部 Display 空值按 0 显示（v1.2）

- **模块**: Dimension Cross Analysis - MD Sales Structure
- **任务**: 在占比差值（SLS Amt% vs LP / MSRP Amt% vs LP）之外新增占比分子的金额同比；页面展示的 Display 度量值空值由 "-" 改为显示 0
- **操作**: 新建 + 修改 + 文档调整 + 测试 SQL 修改
- **变更内容**:
  - 新增 `MD Sales Table SLS Amt LP Value`（§4.16，中间度量值）：取数条件与 `LP SLS Amt% Value` 的分子完全一致（Last Period 区间 + REMOVEFILTERS('Slicer_Product_Type') + product_type_prev IN 切片器选中值），仅去掉占比分母，结果 ÷ Currency_ExchangeRate；不进视觉对象、不做 Display，需在 PBI 内新建
  - 新增 `MD Sales Table MSRP Amt LP Value`（§4.17，中间度量值）：取数条件同 `LP MSRP Amt% Value` 的分子（msrp_net_sales_amt），结果 ÷ Currency_ExchangeRate；需在 PBI 内新建
  - 新增 `MD Sales Table SLS Amt vs LP Value / Display`（§4.18 / §4.19）与 `MD Sales Table MSRP Amt vs LP Value / Display`（§4.20 / §4.21）：金额同比 = 本期金额 / 同期金额 − 1，本期金额直接复用 `MD Sales Table SLS Amt Value` / `MSRP Amt Value`，同期金额引用上述两个新增中间度量值；同期为 0 或空返回 BLANK，本期为 0 或空且同期有值返回 −1；Display 为 percent_0dp（`#,##0%`）；Value 为原始比率，不乘 10000；两期金额均除以当前汇率，币种选择不影响比值
  - 修改 6 个已有 Display 度量值（§4.2 / §4.5 / §4.7 / §4.9 / §4.12 / §4.14）：取值改为 `COALESCE(__Value, 0)` 后格式化，空值显示 0（0% / 0bp / 币种符号 & 0）；原 "-" 写法整体以 `//` 注释保留，切换时注释一套、放开另一套；每个 Display 度量值均加入极小负值补负号判断（占比差值类 Value 已是 bp 数值，直接按 bp 值判断）；Value 度量值与 `MD Sales Table IsEmpty` 未改动
  - 表格值列由 6 列增至 8 列，新列位置：SLS Amt% vs LP Display → SLS Amt vs LP Display；MSRP Amt% vs LP Display → MSRP Amt vs LP Display
  - 行可见性：Display 空值显示 0 后表格不再自动隐藏空行，表格视觉对象级别筛选需加入 `[MD Sales Table IsEmpty] = 1`（度量已存在，逻辑未改动）
  - 测试 SQL：新增 `SLS_Amt_vs_LP` / `MSRP_Amt_vs_LP` 两列（CASE 实现同期空 / 0 → NULL、本期空 / 0 且同期有值 → −1），`pct` CTE 透传 `sls_amt_lp` / `msrp_amt_lp`；头部说明同步空值显示口径与金额同比说明
  - 同步更新顶部功能说明 / §1.1 / §1.2 / §1.3 / §1.4 / §3.1 / §3.3 / §5 度量值清单（8 → 13 行）/ §6.1 / §7 / 注意事项 1、5，新增注意事项 10、11
- **关联文件**: Dimension Cross Analysis/3 MD Sales Structure/MD_Sales_table.md；同目录 test_MD_Sales_table.sql
- **备注**: 本模块无期末库存（EOH）指标，金额同比按本模块的两个金额指标落地为 SLS Amt vs LP 与 MSRP Amt vs LP；LP 金额中间度量值在本模块原不存在，因此新增两个；原占比差值（bp，Value 层 ×10000）逻辑未改动。

## [2026-12-22 11:34] DAX 修改 — Item Stockout Table 空值显示规则调整（数值 Value 返回 0 / 文本 Value 返回 "-" / SLS Amt 与 AUR Display 两套方案）（v2.9）

- **模块**: Dimension Cross Analysis - Item Stockout & Slow Mover Alert
- **任务**: 表格空值显示：数值列显示 0、文本列显示 "-"；仅 SLS Amt / AUR 的 Display 做极小负值处理并保留两套空值写法
- **操作**: 修改 + 文档调整 + 测试 SQL 注释调整
- **变更内容**:
  - 修改 11 个数值类 Value（§4.5 / §4.7 / §4.9 / §4.11 / §4.13 / §4.15 / §4.17 / §4.21 / §4.27 / §4.36 / §4.38）：SLS Units / EOH Unit / In-transit Inventory / Weeks Cover / MTD SLS Unit / YTD SLS Unit / ST% / MD / Replenishment Count / Price / MD Price，结果改为 `COALESCE(__Result, 0)`，空值返回 0；表格直接绑定 Value，列格式用三段数字格式（金额类显示 币种符号 & 0）
  - 修改 9 个文本类度量（§4.23 / §4.25 / §4.29~§4.35）：Alert Value / Available Sizes Value 与 7 个属性度量（US Style / AX Class / Product Type / Special Series / SPU Image / Special Supply / Product Tag），结果改为 `COALESCE(__Result, "-")`，空值返回 "-"；五个「最新日期拼接」属性度量去掉 `ISBLANK(__MaxDt)` 分支（区间无记录时拼接结果为空，同样落到 "-"）；文本类不做 Display，Alert Display / Available Sizes Display 不再使用（文档 §4.24 / §4.26 改为说明）
  - 修改 2 个 Display（§4.4 / §4.20）：`Item Stockout SLS Amt Display` / `Item Stockout AUR Display` 取值改为 `COALESCE(__Value, 0)`，空值显示 币种符号 & 0；原 "-" 写法以 `//` 注释保留（两套写法二选一）；加入极小负值补负号判断
  - 不改动：`Item Stockout SLS Amt Value` / `AUR Value` 保持空值返回 BLANK（SLS Amt Value 的「不为空」视觉级筛选器与「前 100 个」排序依赖该行为，补 0 会让无金额主键通过筛选）；其余数值指标的 Display 度量值定义保留，不再绑定到表格
  - 不使用计算组：表格同时含数值列与文本列，「空值变 0」计算组对文本列同样生效（属性列 / 预警列空值会变成 0），空值改在度量值内按类型处理
  - 测试 SQL：SQL 逻辑未改动，仅更新头部与 Weeks Cover 处的空值显示说明（NULL 对应 PBI 的 0 或 "-"）
  - 同步更新顶部版本说明 / 版本记录 / §1.1 / §3.1 / §5 度量值清单说明 / §6.1 值区域列绑定（SLS Amt / AUR 用 Display，其余数值指标用 Value，Alert / Available Sizes 用 Value）/ §7 / 注意事项 13、16、19，新增注意事项 20
- **关联文件**: Dimension Cross Analysis/4 Item Stockout & Slow Mover Alert/Item_Stockout_Table.md；同目录 test_Item_Stockout_Table.sql
- **备注**: 三段数字格式对「负数四舍五入后为 0」的极小负值是否保留负号取决于所用格式字符串，未在 PBI 实测；如有极小负值显示为 0 的列，可参照 SLS Amt / AUR Display 的方式处理。

## [2026-12-22 15:46] DAX 修改 — Item Stockout Table 吊牌价 / 折扣价改回 Display 方式（v2.9）

- **模块**: Dimension Cross Analysis - Item Stockout & Slow Mover Alert
- **任务**: Price / MD Price 为「币种符号 + 数值」的金额格式，与 SLS Amt / AUR 一致，改为在 Display 中处理空值，Value 保持原逻辑
- **操作**: 修改 + 文档调整 + 测试 SQL 注释调整
- **变更内容**:
  - 还原 2 个 Value（§4.36 / §4.38）：`Item Stockout Price Value` / `Item Stockout MD Price Value` 恢复为上一条之前的写法，空值返回 BLANK（区间无记录时 `ISBLANK(__MaxDt)` 分支返回 BLANK），不再补 0
  - 修改 2 个 Display（§4.37 / §4.39）：`Item Stockout Price Display` / `Item Stockout MD Price Display` 取值改为 `COALESCE(__Value, 0)`，空值显示 币种符号 & 0；原 "-" 写法以 `//` 注释保留（两套写法二选一）；加入极小负值补负号判断
  - 表格绑定：Price / MD Price 两列绑定 Display（与 SLS Amt / AUR 相同）；数值类直接绑定 Value 的指标由 11 个减为 9 个（SLS Units / EOH Unit / In-transit Inventory / Weeks Cover / MTD SLS Unit / YTD SLS Unit / ST% / MD / Replenishment Count）
  - 测试 SQL：查询逻辑未改动，仅更新头部空值显示说明
  - 同步更新顶部版本说明 / 版本记录 / §1.1 / §3.1 / §5 度量值清单说明 / §6.1 / §7 / 注意事项 20
- **关联文件**: Dimension Cross Analysis/4 Item Stockout & Slow Mover Alert/Item_Stockout_Table.md；同目录 test_Item_Stockout_Table.sql

## [2026-12-22 17:05] DAX 修改 — Platform Merchandising Performance 矩阵与卡片：vs LP 列改为金额同比 + 空值按数据格式显示 0 + 极小负值补负号（矩阵 v1.5 / 卡片 v1.3）

- **模块**: Dimension Cross Analysis - Platform Merchandising Performance（矩阵 + 卡片图 + 列维度表）
- **任务**: vs LP 由 SLS Amt% 占比差值（bp）改为对应的 SLS Amt 金额同比（百分比一位小数，替换现有列）；空值按数据格式返回对应的 0（$0 / 0 / 0%）；极小负值补负号；度量名称全部不变
- **操作**: 修改 + 文档调整（列维度表 Metric_Format 调整）
- **变更内容**:
  - `Platform Merchandising Act Base Value`（§4.1）：SWITCH 新增内部路由键 `"SLS Amt" → __SLSAmt_This`，仅供 Base Value 的 vs LP 分支重路由取本期金额，列维度表无对应行；其余分支不变
  - `Platform Merchandising LY Base Value`（§4.2）：返回值由 LP SLS Amt%（LP 分子 / LP 分母）改为 LP SLS Amt 金额，删除不再使用的 LP 占比分母聚合 `__SLSAmt_Total_LP`；渠道上下文、上年同季 product_type_prev、Last Period 区间、品牌过滤均不变
  - `Platform Merchandising Base Value`（§4.3）：vs LP 分支由 `SLS Amt% This ×10000 − SLS Amt% Last ×10000` 改为金额同比 = 本期金额 / 同期金额 − 1；本期金额重路由条件由 ColType = "SLS Amt%" 改为 ColType = "SLS Amt"；同期金额为 0 或空返回 BLANK，本期金额为 0 或空且同期有值返回 −1；原「空值返回 "-" 文本」写法取消，空值交由 Cell Display 按格式显示 0%
  - `Platform Merchandising Cell Display`（§4.5）：空值由返回 "-" 改为按 Metric_Format 显示对应的 0（currency / currency_M_K_Int_0db → 币种符号 & 0，integer / integer_M_K_Int_0db → 0，integer_bp → 0bp，百分比类 → 0% 且不带小数位）；原 "-" 写法以注释保留（两套写法二选一）；格式化改用 `__Value = COALESCE(__RawValue, 0)`，新增 `__SignedText` 极小负值补负号判断（原值为负且文本不含 "-" 时在文本前补负号）；Act Base Value 返回文本 "-" 的 TAR 类单元格原样显示 "-"
  - `Platform Merchandising Cell Value`、`Cell Font Color`、`Cell Background Color`、`Row IsVisible`：未改动
  - 列维度表 `Dim_ColMetric_Platform_Merchandising_Performance`：12 行 vs LP 的 Metric_Format 由 `integer_bp` 改为 `percent_1dp`；ColName / ColType / 排序 / 颜色字段不变，矩阵列绑定无需调整；表头注释同步
  - 卡片图（Platform_Merchandising_Card.md）：`Card SLS Amt% vs LP Value` 由占比差值改为金额同比（本期金额按单 framework + This Period 区间计算，同期金额复用原 LP 分子聚合，删除 LP 占比分母）；`Card SLS Amt% vs LP Display` 输出百分比一位小数并含正号（+26.5% / -3.0%），空值显示 0%；其余四个 Display（SLS Amt% / TAR ACH% / MTD TAR Progress / YTD TAR Progress）空值由返回 BLANK() 改为显示 0%，五个 Display 均加极小负值补负号，原「返回 BLANK()」写法以注释保留
  - 同步更新矩阵文档顶部功能说明 / §1.1 / §1.3 / §1.5 / §3.1 / §3.3 / §3.4 / §5 度量值清单 / 注意事项 7、新增注意事项 13；卡片文档顶部版本说明 / §1.2 / §1.3 / §2.1 / §2.2 / 注意事项 3、4
- **关联文件**: Dimension Cross Analysis/5 Platform Merchandising Performance/Platform_Merchandising_ms.md、Platform_Merchandising_Card.md、Dim_ColMetric_Platform_Merchandising_Performance.md
- **备注**: 按用户确认采用「替换现有 vs LP 列」方案，矩阵不再展示 SLS Amt% 占比差值（bp）；本目录无测试 SQL 文件。vs LP 列的字体颜色仍按正 / 负 / 零三色规则，空值显示 0% 时使用默认色。

## [2026-12-22 17:28] DAX 修改 — Platform Merchandising Performance 矩阵：TAR 类空值统一显示 0% + vs LP 列名改为 Amt vs LP + 空值 0 文本按格式逐项列举（v1.6）

- **模块**: Dimension Cross Analysis - Platform Merchandising Performance（矩阵 + 列维度表）
- **任务**: TAR 类「不计算」的 "-" 与空值显示统一为 0%；矩阵 vs LP 列名改为 Amt vs LP；Cell Display 空值对应的 0 文本覆盖全部 Metric_Format
- **操作**: 修改 + 文档调整
- **变更内容**:
  - `Platform Merchandising Act Base Value`（§4.1）：TAR ACH% / MTD TAR Progress / YTD TAR Progress 三个分支去掉 `IF(ISBLANK(...) && NOT ISBLANK(__SLSAmtPct), "-", ...)`，「不计算」时直接返回 BLANK，由 Cell Display 按空值规则显示 0%
  - `Platform Merchandising Cell Display`（§4.5）：空值 0 文本改为按 Metric_Format 逐项列举（currency / currency_M_K_Int_0db → 币种符号 & 0，percent_0dp / percent_1dp / delta_pct_0dp / delta_pct_1dp → 0%，integer / integer_M_K_Int_0db / decimal_1dp → 0，integer_bp → 0bp，未识别格式 → 0）；integer_bp 分支去掉对文本 "-" 的判断
  - 列维度表 `Dim_ColMetric_Platform_Merchandising_Performance`：12 行 vs LP 的 ColName 由「Metric_ID-vs LP」改为「Metric_ID-Amt vs LP」；ColType 仍为 "vs LP"（度量值路由键）；表头注释同步
  - 同步更新矩阵文档顶部功能说明对应描述 / §1.1 / §1.4 / §4.5 头部注释 / 注意事项 13（新增空值与计算得到的 0 的区别、列名说明）
  - 卡片图与卡片度量名称未改动
- **关联文件**: Dimension Cross Analysis/5 Platform Merchandising Performance/Platform_Merchandising_ms.md、Dim_ColMetric_Platform_Merchandising_Performance.md
- **备注**: 上一条日志的标题时间已按系统时间校正为 17:05。

## [2026-12-22 17:38] DAX 修改 — Platform Merchandising Performance 矩阵：vs LP 的 ColType 改为 Amt vs LP（度量同步）+ 金额同比改为整数百分比（v1.7）

- **模块**: Dimension Cross Analysis - Platform Merchandising Performance（矩阵 + 列维度表）
- **任务**: 矩阵列使用 ColType 作为二级列标题，vs LP 需在 ColType 层面改名；矩阵金额同比的数据格式改为 percent_0dp（整数百分比）
- **操作**: 修改 + 文档调整
- **变更内容**:
  - 列维度表 `Dim_ColMetric_Platform_Merchandising_Performance`：12 行的 ColType 由 `vs LP` 改为 `Amt vs LP`，Metric_Format 由 `percent_1dp` 改为 `percent_0dp`；ColName / 排序 / 颜色字段不变
  - `Platform Merchandising Base Value`（§4.3）与 `Platform Merchandising LY Base Value`（§4.2）：路由判断由 `__ColType = "vs LP"` 改为 `__ColType = "Amt vs LP"`；列维度表与度量值须同步更新，否则该列无数据
  - `Platform Merchandising Cell Display`（§4.5）：DAX 未改动；金额同比列按 percent_0dp 显示为百分比整数（如 13% / -3%），空值显示 0%（不带正负号），金额格式空值显示 币种符号 & 0（如 $0）
  - 同步更新矩阵文档顶部功能说明 / §1.2 / §1.5 / §3.3 / §3.4 / §4.2、§4.3、§4.5 头部注释 / 注意事项 7、13（空值与计算得到的 0 的区别按整数百分比重新说明）
  - 卡片图未改动（仍为百分比一位小数，度量名称不变）
- **关联文件**: Dimension Cross Analysis/5 Platform Merchandising Performance/Platform_Merchandising_ms.md、Dim_ColMetric_Platform_Merchandising_Performance.md
- **备注**: 矩阵金额同比列改为整数百分比后，空值显示的 0% 与计算得到的 0 显示的 0% 仅靠显示无法区分，只能通过字体颜色区分（空值默认色、真实 0 零值色）。

## [2026-12-22 18:18] DAX 修复 — Platform Merchandising Performance 矩阵：vs LP 本期金额改为在 Base Value 内直接计算（修复 Amt vs LP 全部显示 -100% / 100%）

- **模块**: Dimension Cross Analysis - Platform Merchandising Performance（矩阵）
- **任务**: 修复 Amt vs LP 列结果异常（有销售的行全部显示 100%，无销售的行显示 -100%，且与卡片图不一致）
- **操作**: 修复
- **问题原因**: vs LP 分支的本期金额用 `ColType = "SLS Amt"` 重路由 Act Base Value，但列维度表没有这个 ColType 的行。重路由后列维度表筛选结果为空集，Act Base Value 里的 `SELECTEDVALUE` 取不到值，本期金额返回空。用户临时核对结果与此一致：把 vs LP 分支改为输出本期金额时全部为 0，改为输出同期金额时正常
- **变更内容**:
  - `Platform Merchandising Base Value`（§4.3）：去掉重路由写法，本期金额改为在 vs LP 分支内直接计算，渠道上下文（`__IsTTL` / `__PlatformCtx` / `__ShopNameCtx`）、品牌过滤、This Period 时间区间与 Act Base Value 的 SLS Amt 保持一致
  - `Platform Merchandising Act Base Value`（§4.1）：去掉上一版本新增的 `"SLS Amt"` 分支，恢复为原逻辑；头部注释同步
  - 同步更新 §1.2 / §3.1 / §3.3 / §3.4 / 注意事项 7 中本期金额的取数说明
- **关联文件**: Dimension Cross Analysis/5 Platform Merchandising Performance/Platform_Merchandising_ms.md
- **备注**: 修复后的 DAX 只写在文档中，尚未在 Power BI 模型中验证。列维度表中不存在的 ColType 不能用于重路由，因为 Act Base Value 依赖 `SELECTEDVALUE(列维度表字段)` 取路由键。

## [2026-12-23 10:17] DAX 修改 + 测试 SQL 修改 — Handbags Sales Performance 矩阵：店铺 vs LP 列改为金额同比 + EOH 改用 inv_qty + 空值按数据格式显示 0 + 极小负值补负号（v1.4）

- **模块**: Dimension Cross Analysis - Handbags Sales Performance（矩阵，子模块十）
- **任务**: 处理逻辑与 Platform Merchandising 矩阵保持一致：店铺列 Amt% vs LP 改为 Amt vs LP（金额同比，percent_0dp）；EOH 取 This Period 最后一天 inv_qty，LP 侧 EOH 同样取 Last Period 最后一天 inv_qty；空值显示 0、极小负值补负号
- **操作**: 修改
- **变更内容**:
  - 列维度表 `Dim_ColMetric_Handbags&Outwear_Sales_ms`：6 个店铺的 vs LP 列（Metric_ID 11 / 15 / 19 / 23 / 27 / 31）ColName `N-Amt% vs LP` → `N-Amt vs LP`、ColType `Amt% vs LP` → `Amt vs LP`、Metric_Format `integer_bp` → `percent_0dp`；表头注释同步（ColType 由 8 种减为 7 种，integer_bp 保留为当前无列使用的扩展格式）。TTL 列 7 列不变
  - `Handbags & Outwear Sales Act Base Value`（§4.1）：`__EOHUnit` 取数字段 `stock_inv_qty` → `inv_qty`（时间条件不变，仍为 This Period 最后一天单日）
  - `Handbags & Outwear Sales LY Base Value`（§4.2）：`__EOHUnit_LP` 取数字段 `stock_inv_qty` → `inv_qty`（LP 期末最后一天单日）；删除 `"Amt% vs LP"` 分支及 `__SLSAmt_Total_LP` / `__SLSAmtPct_LP` 两个变量
  - `Handbags & Outwear Sales Base Value`（§4.3）：删除 `"Amt% vs LP"` 分支及对应的基础 ColType 映射；Amt vs LP 空值规则与 Platform Merchandising 矩阵一致——同期金额为 0 或空返回 BLANK，本期金额为 0 或空且同期有值返回 -1；EOH vs LP 重路由逻辑不变（基础 ColType "SLS Amt" / "EOH" 在同渠道列下均存在）
  - `Handbags & Outwear Sales Cell Display`（§4.5）：空值由显示 "-" 改为按 Metric_Format 显示对应的 0（currency → 币种符号 & 0、integer → 0、percent_0dp → 0%、integer_bp → 0bp，未识别格式按 0）；新增极小负值补负号；原 "-" 写法以注释保留在 RETURN 中（方案二），两套写法切换时互换启用即可；数值层不补 0
  - `Handbags & Outwear Sales Cell Font Color`（§4.6）：仅注释同步（vs LP 类为 Amt vs LP / EOH vs LP），逻辑不变
  - `Handbags & Outwear Sales Row IsVisible`（§4.8）：逻辑不变；EOH Unit TY 引用 Act Base Value 的 "EOH" 路由，随之改为 inv_qty
  - 文档同步：版本头 v1.4 与功能说明、§1.1 列组合与行可见性、§1.2 路由维度、§1.3 时间口径、§2 现状、§3.1 分层、§3.3 指标口径、§5 度量值清单、§6 血缘图、注意事项 7 / 10 / 12 / 15 / 16 / 17
  - 测试 SQL `test_Handbags_&_Outwear_ms.sql`：段 1 的 `inv_this` / `inv_last` 改用 `inv_qty`；段 2 第 4 指标改为 Amt vs LP（删除 `trade_total_last` CTE 与 `pct_base` 中间层，输出 `amt_vs_lp`）；文件头注释同步
- **关联文件**: Dimension Cross Analysis/7 Handbags Sales Performance/Handbags_&_Outwear_ms.md；Dim_ColMetric_Handbags&Outwear_Sales_ms.md；test_Handbags_&_Outwear_ms.sql
- **备注**: 度量名称不变。ST% 库存侧仍取 `msrp_inv_amt`，本次未改。修改后的 DAX 只写在文档中，尚未在 Power BI 模型中验证。

## [2026-12-23 10:39] DAX 修改 — Handbags Sales Performance 矩阵：EOH vs LP 空值规则与 Amt vs LP 统一（v1.5）

- **模块**: Dimension Cross Analysis - Handbags Sales Performance（矩阵，子模块十）
- **任务**: EOH vs LP 原规则为本期侧 BLANK 即返回 BLANK，与 Amt vs LP（本期为 0 或空且同期有值返回 -1）不一致；按用户确认统一为同一口径
- **操作**: 修改
- **变更内容**:
  - `Handbags & Outwear Sales Base Value`（§4.3）的 `"EOH vs LP"` 分支：LP 侧 BLANK 或 0 返回 BLANK；本期 BLANK 或 0 且 LP 侧有值返回 -1（Display 显示 -100%）；其余返回 本期 / LP − 1。原写法在任一侧 BLANK 时均返回 BLANK
  - 文档同步：版本头 v1.5、§3.3 指标口径表 EOH vs LP 行、§4.3 头部注释空值规则、注意事项 10
  - 测试 SQL `test_Handbags_&_Outwear_ms.sql`：段 1 `eoh_vs_lp` 计算与文件头注释同步
- **关联文件**: Dimension Cross Analysis/7 Handbags Sales Performance/Handbags_&_Outwear_ms.md；test_Handbags_&_Outwear_ms.sql
- **备注**: 度量名称不变；列维度表无变化。修改后的 DAX 只写在文档中，尚未在 Power BI 模型中验证。

## [2026-12-23 10:59] DAX 修改 + 测试 SQL 修改 — Handbags Sales by Dimension 表格：vs LP 改为金额同比 + EOH 改用 inv_qty + Display 空值显示 0 + 极小负值补负号（v1.4）

- **模块**: Dimension Cross Analysis - Handbags Sales Analysis by Dimension（表格，子模块十一）
- **任务**: 与 7 Handbags Sales Performance 矩阵的处理逻辑保持一致；页面各列挂载的都是 Display 度量值，空值与极小负值只在 Display 层处理；度量值名称全部不改（页面已按原名称配置）
- **操作**: 修改
- **变更内容**:
  - `Handbags Sales SLS Amt% vs LP Value`（§4.6，名称沿用旧名）：由占比差值（bp）改为金额同比 = 本期销售金额 / LP 销售金额 − 1；本期金额取 `SLS Amt Value` 乘回汇率还原为 CNY，与 `LP SLS Amt Value`（CNY 原值）相除；LP 为空或 0 返回 BLANK，本期为空或 0 且 LP 有值返回 -1
  - `Handbags Sales SLS Amt% vs LP Display`（§4.7，名称沿用旧名）：由 bp 格式改为百分比整数 `#,##0%`，空值显示 0%
  - `Handbags Sales EOH Unit Value`（§4.10）/ `Handbags Sales LP EOH Unit Value`（§4.12）：取数字段 `stock_inv_qty` → `inv_qty`（时间条件不变，分别为 This Period / Last Period 最后一天单日）
  - `Handbags Sales EOH Unit vs LP Value`（§4.13）：LP 库存为空或 0 返回 BLANK，本期库存为空或 0 且 LP 有值返回 -1（原写法在任一侧 BLANK 时均返回 BLANK）
  - 七个 Display 度量值（§4.2 / §4.4 / §4.7 / §4.9 / §4.11 / §4.14 / §4.16）：空值由显示 "-" 改为按格式显示对应的 0（金额 币种符号 & 0、数量 0、百分比 0%）；新增极小负值补负号；原 "-" 写法以注释保留在 RETURN 中；Value 度量值保持返回 BLANK
  - `Handbags Sales LP SLS Amt% Value`（§4.5）：逻辑不变，自 v1.4 起不再被任何度量值引用，保留不删；仅注释同步
  - 文档同步：版本头 v1.4 与功能说明、§1.1 / §1.2 / §1.3 / §2 / §3.1、§5 度量值清单、§6.1 视觉对象配置、§7 验证方法、注意事项 9 / 15
  - 测试 SQL `test_Handbags_Sales_ms.sql`：四段的 `SLS_Amt_Pct_vs_LP` 改为金额同比（LP 为 0 或 NULL 输出 NULL，this 为 0 或 NULL 且 LP 有值输出 -1）、`EOH_Unit_vs_LP` 同步空值规则、`inv_this` / `inv_lp` 改用 `inv_qty`；文件头注释同步
- **关联文件**: Dimension Cross Analysis/8 Handbags Sales Analysis by Dimension/Handbags_Sales_ms.md；test_Handbags_Sales_ms.sql
- **备注**: 度量名称不变，页面无需重新拉取度量；第三列的页面列标题仍显示 "SLS Amt% vs LP"，要显示 "Amt vs LP" 需在页面上手动重命名列标题。ST% 库存侧仍取 `msrp_inv_amt`，本次未改。修改后的 DAX 只写在文档中，尚未在 Power BI 模型中验证。

---

## [2026-12-23 11:28] DAX 修改 — Top & OPP SKUs Analysis 表格：EOH 改用 inv_qty + 数值类 Value 空值返回 0 + 属性度量空值返回 "-"（v3.1）

- **模块**: Dimension Cross Analysis - Top & OPP SKUs Analysis（Top 表格 + OPP 表格，子模块九）
- **任务**: 不涉及 LP / LY；EOH 取数字段 `stock_inv_qty` 改为 `inv_qty`；页面各列绑定的是 Value 度量值，数值类 Value 空值返回 0 并用三段数字格式，文本类属性度量空值返回 "-"；表格同时含数值列与文本列，不挂「空值变 0」计算组；Display 度量值页面未使用，一并按同样规则调整作扩展；度量值名称全部不改（页面已按原名称配置）
- **操作**: 修改
- **变更内容**:
  - 两份文档全部 `SUM('s02_inventory_stock_sales_detail_d_spu'[stock_inv_qty])` 改为 `[inv_qty]`（含说明文字与测试 SQL 还原要点）：`Top_SKUs_Analysis_Table.md` 的 §3.4 桥接示例 / `Top SKUs EOH Value`（§4.11）；`OPP_SKUs_Analysis_Table.md` 的 `OPP SKUs Qualify`（§4.1）/ `OPP SKUs SKU Rank`（§4.2）/ `OPP SKUs Sort Key`（§4.3）内全部 EOH 聚合
  - `Top_SKUs_Analysis_Table.md` 数值类 Value 空值返回 0（`COALESCE(__Result, 0)`）：`Top SKUs SLS Amt Value`（§4.1）/ `Top SKUs SLS Units Value`（§4.9）/ `Top SKUs EOH Value`（§4.11）/ `Top SKUs Weeks Cover Value`（§4.13）
  - `Top_SKUs_Analysis_Table.md` 文本类属性度量空值返回 "-"（`IF(LEN(__Result) = 0, "-", __Result)`）：`Top SKUs SPU ID`（§4.15）/ `Top SKUs Product Photo`（§4.5）/ `Top SKUs Product Type`（§4.6）/ `Top SKUs Predictive Buy`（§4.8）
  - 文本类空值判断用 LEN（`IF(LEN(__Result) = 0, "-", __Result)`）：用户在模型中测试，`COALESCE("", "-")` 结果仍是空字符串（COALESCE 只替换空白）；随后测试确认 CONCATENATEX 没有可拼接的值时返回空白，原 `COALESCE(__Result, "-")` 写法同样有效，两种写法结果相同，用户决定统一使用 LEN 写法
  - `Top_SKUs_Analysis_Table.md` 的 `Top SKUs Price`（§4.7）空值显示 币种符号 & 0（`IF(LEN(__Result) = 0, __CurrencySymbol & "0", __Result)`，如 ¥0 / $0，与 md_price 为 0 的行一致；用户确认价格为金额类属性，不按文本类返回 "-"）
  - `Top_SKUs_Analysis_Table.md` 四个 Display 度量值（§4.2 / §4.10 / §4.12 / §4.14）页面未使用：空值按 0 显示（金额 → 币种符号 & 0，数量 / 周数 → "0"）；新增极小负值补负号；原 "-" 写法以注释保留在 RETURN 中
  - `Top SKUs SKU Rank` / `Top SKUs Sort Key` 与 `OPP SKUs Qualify` / `OPP SKUs SKU Rank` / `OPP SKUs Sort Key` 的空值逻辑不变（仍对无销售 / 无资格行返回 BLANK）：排名与空行拦截用度量内的 SUM，不引用已补 0 的 Value
  - 文档同步：两份文档版本头 v3.1、§1 说明、§3.1 度量值分层、§4.4 复用度量清单（OPP）、§5 度量值清单、§6.1 视觉对象配置（值区域改绑 Value + 三段格式 `#,##0;-#,##0;0` / `#,##0.0;-#,##0.0;0.0`）、§7 验证方法、注意事项（Top 13 / 15 / 16 / 新增 19；OPP 12 / 新增 25）
- **关联文件**: Dimension Cross Analysis/6 Top & OPP SKUs Analysis/Top_SKUs_Analysis_Table.md；Dimension Cross Analysis/6 Top & OPP SKUs Analysis/OPP_SKUs_Analysis_Table.md
- **备注**: 度量名称不变，页面无需重新拉取度量；数值列格式需在页面上手动改为三段数字格式，SLS Amt 列绑定 Value 后显示纯数字（不带币种符号）。修改后的 DAX 只写在文档中，尚未在 Power BI 模型中验证。Item_Stockout_Table.md 中 Alert / Available Sizes / Product Tag 仍用 `COALESCE(__Result, "-")`，本次未改，待确认是否同步。

---

## [2026-12-23 14:31] DAX 修改 — Item Stockout 表格：文本类度量的空值判断由 COALESCE 改为 LEN（v3.0）

- **模块**: Dimension Cross Analysis - Item Stockout & Slow Mover Alert（表格，子模块七）
- **任务**: 用户在模型中测试 `COALESCE("", "-")` 结果仍是空字符串（COALESCE 只替换空白），随后测试确认 CONCATENATEX 没有可拼接的值时返回空白，原 COALESCE 写法同样有效；用户决定把拼接类的文本度量统一改为按长度判断，与 Top & OPP SKUs 模块一致
- **操作**: 修改
- **变更内容**（只改拼接结果交给 COALESCE 的度量，共 8 个；度量名称不变）:
  - `Item Stockout Available Sizes Value`（§4.25）：RETURN 由 `COALESCE(__Result, "-")` 改为 `IF(LEN(__Result) = 0, "-", __Result)`（SPU 分支已显式返回 BLANK，风险在 SKU 分支的 CONCATENATEX）
  - 6 个 trade 侧属性度量：`Item Stockout US Style`（§4.29）/ `AX Class`（§4.30）/ `Product Type`（§4.31）/ `Special Series`（§4.32）/ `SPU Image`（§4.33）/ `Special Supply`（§4.34）：`COALESCE(CONCATENATEX(...), "-")` 改为 `VAR __Result = CONCATENATEX(...)` + `RETURN IF(LEN(__Result) = 0, "-", __Result)`，拼接逻辑不变
  - `Item Stockout Product Tag`（§4.35）：RETURN 由 `COALESCE(__Result, "-")` 改为 `IF(LEN(__Result) = 0, "-", __Result)`
  - `Item Stockout Alert Value`（§4.23）不改动：结果来自 IF / SWITCH，空值时返回空白，COALESCE 有效
  - 文档同步：版本头 v3.0 与版本记录、注意事项 20
- **关联文件**: Dimension Cross Analysis/4 Item Stockout & Slow Mover Alert/Item_Stockout_Table.md
- **备注**: 度量名称不变，页面无需重新拉取度量。修改后的 DAX 只写在文档中，尚未在 Power BI 模型中验证。

---

## [SKU Sales Tracking] 模块

## [2026-10-13 10:30] DAX 新建 — Top Size Sales Performance 表格解决方案

- **模块**: SKU Sales Tracking - Top Size Sales Performance
- **任务**: Sales / Inventory 双视图 Top4 category 尺码结构占比表格（SLS Amt% / LP SLS Amt% / vs LP；EOH Amt% / LP EOH Amt% / vs LP）
- **操作**: 新建
- **变更内容**:
  - 新建解决方案文档 `SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md`（14 个度量值 + 表格视觉对象配置）
  - Rank 度量值 2 个：`Top Size Sales Category Rank`（This Period sum(net_sales_amt) 降序）、`Top Size Inventory Category Rank`（This Period 最后一天 sum(msrp_inv_amt) 降序），用于表格视觉级筛选器固定 Top1~Top4 category
  - Sales 三指标 Value + Display：SLS Amt% / LP SLS Amt%（分母 category + size category 层级，REMOVEFILTERS(sku_size)）、vs LP（差值 bp，×10000 在 Display 层）
  - Inventory 三指标 Value + Display：EOH Amt% / LP EOH Amt%（期末快照日单日时点，end period 范围内最后一天回退保护）、vs LP
  - 表格行筛选机制：视觉级筛选器 Rank = N 且 Value 不为空，仅显示本期有数据的 category + size category + size 组合
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md
- **备注**: net_sales_amt 为取数新增列（ROUND(product_qty × sales_price, 6)，业务确认）；inv 表无 platform / shop_name 字段，Inventory 指标不受渠道筛选影响（业务确认接受）；Sales/Inventory 视图切换由页面按钮 + 书签实现，不在度量值范围内

## [2026-10-14 09:30] DAX 修复 — Top Size Category Rank 恒返回 1

- **模块**: SKU Sales Tracking - Top Size Sales Performance
- **任务**: 修复两个 Rank 度量值在表格中每行均返回 1、视觉级筛选器 Rank = 1 放行全部行的问题
- **操作**: 修改
- **变更内容**:
  - `Top Size Sales Category Rank` / `Top Size Inventory Category Rank`：__Ranking 候选集 @Amt 的 CALCULATE 补充 `ALL(sku_size_category, sku_size)`，使候选金额与 __CurrentCategoryAmt 同为 category 粒度
  - 根因：视觉对象行字段在每行残留 sku_size_category / sku_size 筛选，上下文转换只添加候选 category 筛选不清除残留筛选 → 候选金额被限制在当前行尺码内，而对比值为 category 全尺码真实金额（恒为最大）→ RANKX 恒返回 1
  - 同步更新方案文档 §4.1 / §4.2 代码与注释、注意事项新增第 12 条（排名候选集口径一致）
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md
- **备注**: 修复后非 Top1 category（如 Belts/mail accessories）返回真实排名，被 Rank = N 筛选器正确过滤，Top1 表格仅显示真实第一名 category

## [2026-10-14 11:00] 文档补充 — Rank 显示值验证现象说明

- **模块**: SKU Sales Tracking - Top Size Sales Performance
- **任务**: 说明视觉级筛选器 Rank = N 生效后，拖入表格的 Rank 显示值恒为 1 的上下文机制
- **操作**: 修改（仅文档，无度量值变更）
- **变更内容**:
  - 方案文档注意事项新增第 13 条：筛选器取值发生在筛选生效前（真实排名，行正确保留）；显示值在筛选后上下文重新评估（视觉内仅剩单 category，其余候选与组合筛选冲突取 BLANK，故恒显示 1），不影响筛选正确性
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md
- **备注**: 验证真实排名需临时移除视觉级筛选器；Rank 为辅助度量不建议展示给最终用户

## [2026-10-14 15:00] DAX 修复 + 新增 — Rank 空字符排除、当期具体值度量与行排序键

- **模块**: SKU Sales Tracking - Top Size Sales Performance
- **任务**: ① 修复空白/空字符 category 占据排名 1 导致 Top1~4 筛选异常；② 新增当期具体值度量 2 个；③ 新增表格行排序键 2 个（字母尺码 > 数字尺码 > 其余，组内占比升序）
- **操作**: 修改 / 新建
- **变更内容**:
  - `Top Size Sales Category Rank` / `Top Size Inventory Category Rank`：候选集与 RETURN 增加 LEN(TRIM()) > 0 排除空字符 category（数据中 NULL 与 "" 并存，空字符非 BLANK 且金额最大占据排名 1；视觉级 category 筛选器被候选集 ALL(category) 移除而无效，必须在度量值内部排除）
  - 新增 `Top Size Sales SLS Amt Value`（This Period 区间当期净销售金额）/ `Top Size Inventory EOH Amt Value`（This Period 最后一天期末库存金额，时点数）
  - 新增 `Top Size Sales Sort Key` / `Top Size Inventory Sort Key`：三级排序键编码（L1 分组优先级：含"字母尺码"=0、含"数字尺码"=1、其余=2；L2 同优先级按分组当期金额降序；L3 组内按占比升序），表格按排序键升序排序；L3 候选 FILTER 排除 BLANK（升序 RANKX 中 BLANK 计为更小值会虚增组内排名）
  - 方案文档新增 §3.5 行排序机制、§4.15~4.18 度量值，更新 §5 清单 / §6 血缘图 / §7 表格配置（排序操作 + 移除 category 空白筛选说明）/ §8 注意事项 4、7、14
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md
- **备注**: 组内占比升序与金额升序等价（同分组分母相同）；排序键编码系数要求分组数与组内 size 数 < 1,000

## [2026-10-14 16:30] 文档补充 — Sort Key L2 分组排名机制说明

- **模块**: SKU Sales Tracking - Top Size Sales Performance
- **任务**: 补充 §3.5 中 L2 分组排名的分工说明与示例（金额与优先级错开的对照表）
- **操作**: 修改（仅文档，无度量值变更）
- **变更内容**:
  - 方案文档 §3.5 新增 L2 说明：L1 定层（跨优先级顺序）、L2 定同层内分组先后（分组当期金额降序）、L3 定组内行序（占比升序）；__GroupRank 为全部分组统一排名，L1 权重主导下与分层排名等价
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md
- **备注**: 无

## [2026-10-14 18:00] 测试 SQL 新建 — Top Size Sales Performance 八段测试 SQL

- **模块**: SKU Sales Tracking - Top Size Sales Performance
- **任务**: 输出 Sales Top1~4 + Inventory Top1~4 八段测试 SQL（MySQL 8.0+ 语法），验证八个表格视觉对象数值口径
- **操作**: 新建
- **变更内容**:
  - 新建 `SKU Sales Tracking/1 Top Size Sales Performance/test_Top_Size_Sales_Performance_table.sql`（八段独立查询 + 统一参数区）
  - Sales 段（1~4）：category 级 RANK() 竞争排名（This Period SUM(ROUND(product_qty×sales_price,6)) 降序）→ 取 rank=N category → size 组合输出 SLS_Amt_Value / SLS_Amt_Pct / LP_SLS_Amt_Pct / Vs_LP / Vs_LP_Bp
  - Inventory 段（5~8）：排名与指标均为期末时点（dt = '2026-07-25' / '2025-07-26'），输出 EOH_Amt_Value / EOH_Amt_Pct / LP_EOH_Amt_Pct / Vs_LP / Vs_LP_Bp
  - 口径还原：dt 日期字段、net_sales_amt 行级 ROUND 等价还原、category 空字符/空白排除（TRIM(category) <> ''）、占比分母 = category + sku_size_category（窗口 PARTITION）、CASE 无 ELSE 对应 DAX SUM 空集 BLANK、行序对应 Sort Key 三级编码（L1/L2/L3）
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/test_Top_Size_Sales_Performance_table.sql
- **备注**: division 单选参数化为 SET @division（默认 'WM'，改后需重跑全部八段）；Platform / Store Name 全选等价不筛选；inv 表无渠道字段，Inventory 段仅 date + Division 筛选；并列第 1 时 Top2 段返回空集（与 DAX RANKX 竞争排名一致）

## [2026-10-14 20:30] DAX 修复 — Sort Key 新增 L4 决胜排名（并列行序确定）

- **模块**: SKU Sales Tracking - Top Size Sales Performance
- **任务**: 解决组内占比精确相等并列时 Sort Key 同值、行序不确定的问题（XL/XXL 同为 1003 现象）
- **操作**: 修改
- **变更内容**:
  - `Top Size Sales Sort Key` / `Top Size Inventory Sort Key`：新增 __TieRank 第四级决胜（按 sku_size 名称字典序升序，COUNTROWS(FILTER(ALL(sku_size), sku_size < 当前值)) + 1），编码升级为优先级×1e9 + 分组排名×1e6 + 组内排名×1e3 + 决胜排名，保证排序键全局唯一、行序确定
  - 方案文档 §3.5 升级为四级编码表并列语义说明（L3 竞争排名：占比精确相等才并列，同分组下等价于金额分毫不差；展示值舍入后肉眼不可辨），L2 示例区间同步 1e9 编码；§4.17/4.18 代码与头部注释、§5 清单、§7 排序说明、§8 注意事项 7/14/15 同步
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md
- **备注**: 并列本身是 RANKX 竞争排名预期行为非计算错误；后续用户报告 XL/XXL 金额不同仍同 Key，已提供诊断度量（拼接未舍入金额/占比/分组标签）与源侧 SQL 验证行值归属——升序排列中 602K 不可能夹在 4.3M 与 8.7M 之间，待诊断结果确认是否存在行对齐偏移或真 bug

## [2026-10-14 22:00] DAX 修复 — Sort Key 候选迭代被视觉级度量筛选器污染（XXL 名次虚增）

- **模块**: SKU Sales Tracking - Top Size Sales Performance
- **任务**: 修复 Rank = 1 视觉级筛选器生效时，XXL 行 L3 组内名次虚增 1（PctRank 2→3、Sort Key 1002→1003）且 XL 同为 1003 的问题；源侧 SQL 与 Power BI 实证两行金额/占比均不同，非真实并列；取消筛选器后排名恢复正确
- **操作**: 修改
- **变更内容**:
  - `Top Size Sales Sort Key` / `Top Size Inventory Sort Key`：L2/L3 候选值计算重构——新增分组锚点 VAR（__Category / __SizeCategory）；候选 CALCULATE 改用 REMOVEFILTERS(category, sku_size_category, sku_size 三列组合) 清除行筛选与视觉级复合组合筛选（保留 Division/Platform/Store 外部筛选）+ TREATAS 重建候选三元组；候选值一次计算物化为 [@GroupValue]/[@Pct] 列，FILTER 与 RANKX 共用物化值
  - 根因：Rank = N 度量筛选器落地为跨列组合筛选，单列 ALL/REMOVEFILTERS 清不掉；候选上下文转换与组合筛选取交集时，当前行自身 size 候选在 RANKX 迭代阶段取 BLANK（FILTER 物化阶段非空、两阶段不一致），升序下被计入“小于当前值”致名次虚增 1（与注意事项 13 Rank 显示恒 1 同源）
  - 方案文档 §3.5 新增候选上下文净化说明；§4.17/4.18 代码与头部注释同步；§8 新增注意事项 16
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md
- **备注**: 修复后 L4 决胜与四级编码不变；Rank 度量（Category Rank）不受影响（仅作筛选，显示值恒 1 属预期现象 13）；上一轮 L4 决胜变更已另条记录

## [2026-10-15 09:30] DAX 修复 — Sort Key L3 空值垫底与上期值边界说明

- **模块**: SKU Sales Tracking - Top Size Sales Performance
- **任务**: ① 当期占比为空的行排在分组最后（原升序 RANKX 中 BLANK 计为更小值浮到组内最前，如 XXL 行 EOH Amt% 空、LP 有值排序异常）；② 澄清过滤当期空值行对上期值计算的影响
- **操作**: 修改
- **变更内容**:
  - `Top Size Sales Sort Key` / `Top Size Inventory Sort Key`：L3 增加空值垫底——候选 [@Pct] 与 value 参数双侧把 BLANK 映射为 1E15 哨兵值（同构避免两阶段不一致），空值行排在分组最后且不占正序名次；外层 ADDCOLUMNS 嵌套新增 [@RankValue] 列
  - 方案文档 §3.5 L3 规则与新增空值垫底说明（真 BLANK 垫底 vs 0% 小值按真实值排序的区分）；§4.17/4.18 代码与头部注释同步；§8 注意事项 6 重写（行显示范围与空值边界：真 BLANK 被「不为空」筛选器排除，小值 0% 保留展示），新增注意事项 17（空值垫底机制 + LP 类 Value 按行组合独立计算不受行级过滤影响 + 零值与真空区分）
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md
- **备注**: 过滤当期空值行不会影响剩余行的上期值（LP 按行内组合独立计算），但会丢掉被过滤行自身承载的上期信息——需展示上期信息时应保留行并垫底而非过滤；「不为空」筛选器排不掉 0% 小值行（非 BLANK）

## [2026-10-15 10:30] 文档补充 — LP 占比分母的上卷语义澄清

- **模块**: SKU Sales Tracking - Top Size Sales Performance
- **任务**: 澄清「过滤当期空值行后，LP 占比分母是否也会丢掉被过滤行的上期金额」的边界问题
- **操作**: 修改（仅文档，无度量值变更）
- **变更内容**:
  - 方案文档注意事项 17② 扩写：LP 分母经 REMOVEFILTERS(sku_size) 上卷至 category + size category 层级，汇总覆盖该分组底层数据中的全部 size（含被表格过滤掉的行组合的上期金额）；视觉级度量筛选器只决定行组合显示与否、不向其他行度量值注入列筛选，sku_size 列筛选器/切片器也会被分母 REMOVEFILTERS(sku_size) 移除；并注明 LP 分母为普通 CALCULATE + REMOVEFILTERS 模式，不受注意事项 16 候选迭代类污染影响
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md
- **备注**: 结论——过滤当期空值行不会改变剩余行的 LP 分子分母，代价仅为丢掉被过滤行自身承载的上期信息

## [2026-10-15 15:30] 方案新建 — Top Color Sales Performance 双表格解决方案（Top10 密集排名）

- **模块**: SKU Sales Tracking - Top Color Sales Performance
- **任务**: 依据口径文档子模块三【Sales】+ 子模块四【Inventory】，产出 Color 行维度双表格（Sales / Inventory 并排）完整解决方案，每表 4 列指标（SLS Amt / SLS Amt% / SLS Unit / SLS Unit%；EOH Amt / EOH Amt% / EOH Unit / EOH Unit%）
- **操作**: 新建
- **变更内容**:
  - 新建 `SKU Sales Tracking/2 Top Color Sales Performance/Top_Color_Sales_Performance_table.md`（18 个度量值 = 2 个 Color Rank + 8 个指标 Value + 8 个指标 Display）
  - Color Rank 为 DENSE 密集排名（金额并列共享名次、下一名次不跳号，RANKX(..., DESC, Dense)），视觉级筛选器「介于 1 与 10」固定 Top10 行；空白/空字符/当期无金额 color 返回 BLANK 被区间筛选排除（仅配「≤ 10」会放行 BLANK，已标注）；行排序按 SLS Amt Value / EOH Amt Value 降序（Value 列拖入值区域收窄列宽作排序依据）
  - 占比类分母为全量 color（REMOVEFILTERS(color_name) 上卷，含 Top10 之外颜色与空白 color_name 金额），Top10 行占比加总 < 100%；§9 标注拓展为 Top10 color 集合分母的修改方式（__Top10Colors CALCULATETABLE 限定，Rank 判定与视觉级筛选器同源）
  - 金额类（SLS Amt / EOH Amt Value）Value 层完成币种汇率换算（原始 RMB ÷ Currency_ExchangeRate），Display 层拼接币种符号（Slicer_Currency_Selection）
  - SLS Unit% 分母口径修正：口径文档原文 sum(sales_qty) 字段在 s02_trade_sku_data_d 数据字典与取数 SQL 中均不存在，经业务确认修正为 sum(product_qty)（与分子同字段）
  - EOH 系列期末单日时点 + end period 快照回退（快照日 REMOVEFILTERS(整表) 全表确定性取值）；Inventory 侧不受渠道筛选（inv 表无 platform / shop_name）
  - 新建配套测试 SQL `test_Top_Color_Sales_Performance_table.sql`（Sales / Inventory 两段：row_agg → color_rank(DENSE_RANK + 空白排除) → total(全量分母) → Top10 输出）
- **关联文件**: SKU Sales Tracking/2 Top Color Sales Performance/Top_Color_Sales_Performance_table.md、SKU Sales Tracking/2 Top Color Sales Performance/test_Top_Color_Sales_Performance_table.sql
- **备注**: Sales Top10 排名受 date + Platform + Store Name + Division 影响，Inventory Top10 仅受 date + Division 影响（口径限制同 Top Size 板块，已与业务确认）；DENSE 并列时排名 ≤ 10 的行数可能超过 10 行（密集名次共享，已在注意事项 5 标注）

## [2026-10-15 16:30] DAX 重构 — Color Rank 改用新版 RANK 窗口函数（名称决胜唯一名次）

- **模块**: SKU Sales Tracking - Top Color Sales Performance
- **任务**: ① 解答 color_name 空值行排名显示（BLANK 空单元格，被「介于 1 与 10」区间筛选排除，候选集不占名次）；② 两个 Color Rank 度量由 RANKX Dense 改写为新版 RANK 窗口函数，排名语义从「金额并列共享名次」改为「金额降序 + color_name 字母序决胜的严格唯一名次」（经业务确认）
- **操作**: 修改
- **变更内容**:
  - `Top Color Sales Color Rank` / `Top Color Inventory Color Rank`：RANKX(候选集, value 参数, Dense) 重构为 RANK(DENSE, relation, ORDERBY(金额 CALCULATE, DESC, color_name, ASC))——无 value 参数，当前行经 ORDERBY 中的 relation 列（color_name）与 relation 行匹配确定名次；relation = FILTER(ALL(color_name)) 同时排除空白/空字符与当期无金额候选（无金额候选不占名次，避免 BLANK 排序位置使有效 color 名次整体偏移导致区间筛选误排）
  - 排名语义变更：金额相同的 color 按 color_name 字母序分先后（名次相邻不并列，1,2,3,4 严格连续），「Rank 介于 1 与 10」恒放行恰好 10 行（原 Dense 共享名次语义下并列可能超过 10 行）
  - 行排序依据由 SLS Amt Value / EOH Amt Value 列降序改为 Color Rank 列升序（名次唯一 → 行序 = 金额降序 + 名称字母序决胜，金额并列行序确定）
  - 方案文档同步：§1.2 / §3.1 / §3.2 / §3.5 / §4.1 / §4.2 / §5 / §6 / §7 / §8 注意事项 5、8 重写 + 新增注意事项 15（RANK 版本要求 2022 年 9 月+、无金额候选排除机制）/ §9 并列描述修正
  - 测试 SQL 同步：DENSE_RANK 双列 ORDER BY（金额 DESC, color_name ASC）还原名称决胜，恰好 10 行，行序注释更新
- **关联文件**: SKU Sales Tracking/2 Top Color Sales Performance/Top_Color_Sales_Performance_table.md、SKU Sales Tracking/2 Top Color Sales Performance/test_Top_Color_Sales_Performance_table.sql
- **备注**: ORDERBY 金额方向为 DESC（金额最大 = 名次 1，Top10 降序）；relation 用 ALL(color_name) 而非 ALLSELECTED（候选需不受视觉级筛选器落地筛选影响，行为更确定）；金额列绑定 Display（文本含动态币种符号）无法数值排序，Rank 列兼任行排序依据

## [2026-10-15 17:30] 方案新建 — Emerging Style Identification 双矩阵解决方案

- **模块**: SKU Sales Tracking - Emerging Style Identification
- **任务**: 依据口径文档子模块五【Sales】（§11）+ 子模块六【Inventory】（§12），产出 color × size 交叉矩阵（行 color_name、列 sku_size）双矩阵（Sales / Inventory 并排）解决方案，每矩阵单一占比指标
- **操作**: 新建
- **变更内容**:
  - 新建 `SKU Sales Tracking/3 Emerging Style Identification/3 Emerging_Style_ms.md`（4 个度量值 = 2 个指标 Value + 2 个指标 Display）
  - SLS Amt%：分子 = 该 color + sku_size This Period sum(net_sales_amt)（矩阵单元格上下文）；分母 REMOVEFILTERS(sku_size) 保留行 color 筛选 → 该 color 层级全 size 汇总（口径「该 color + size 占该 color」）
  - EOH Amt%：期末快照日单日时点（REMOVEFILTERS(整表) 取 end period 最后一个有数据快照日 + 回退），分母同构收敛到该 color 层级
  - 矩阵行列均为原始字段（color_name / sku_size），非自定义行列路由，无需断开维度表；行显示范围口径未定义 TopN，默认全部行 + 「Value 不为空」视觉级筛选
  - 汇总单元格行为（§3.4）：行小计/总计恒 100%（分子 = 分母）、列总计 = 该 size 占 total（分母层级不同），建议关闭全部小计/总计
  - 值绑定：默认绑 Value（列格式 #,##0%，支持热力图背景色/数据条条件格式）；Display 文本备用（不支持条件格式）
  - 新建配套测试 SQL `test_3 Emerging_Style_ms.sql`（Sales / Inventory 两段：GROUP BY (color_name, sku_size) + SUM(SUM()) OVER (PARTITION BY color_name) 窗口还原 color 级分母，对应 REMOVEFILTERS(sku_size)）
- **关联文件**: SKU Sales Tracking/3 Emerging Style Identification/3 Emerging_Style_ms.md、SKU Sales Tracking/3 Emerging Style Identification/test_3 Emerging_Style_ms.sql
- **备注**: 占比分母为 color 级全量（含矩阵未显示/被筛选排除的 size 与空白 sku_size 金额）→ 可见列占比加总可能 < 100%；空白行/(Blank) 列建议视觉级筛选排除（排除后加总仍 < 100%，分母含空白 size 金额）；inv 表无渠道字段，Inventory 矩阵仅受 date + Division 影响

## [2026-10-15 18:30] 方案重构 — Emerging Style 行列维度表化 + 热力 SVG（v2.0）

- **模块**: SKU Sales Tracking - Emerging Style Identification
- **任务**: 矩阵行列改为从四张维度表获取（用户已建：Dim_Sales_color_name / Dim_Sales_sku_size / Dim_Inventory_color_name / Dim_Inventory_sku_size，distinct + 非空白过滤），占比分母限定维度表字段值（整行相加 100%），新增行/列可见性与 SVG 热力度量
- **操作**: 重构
- **变更内容**:
  - `3 Emerging_Style_ms.md` 升级 v2.0（度量值 4 → 10 个）：每视图新增 Is_Matrix_Row / Is_Matrix_Col（MAXX 遍历 ALLSELECTED(对侧维度表) 逐候选复刻单元格 Value，CALCULATE 上下文转换使 Value 内 SELECTEDVALUE 读到候选值）+ SVG（背景/字体四点三段插值，双 ISINSCOPE 明细判定，空值三段 RETURN：总计 BLANK / 空值且行列均有效才返回灰色占位 SVG、否则 BLANK / 有值直接 SVG）
  - Value 重构：行列值经 SELECTEDVALUE 从维度表读取 + 显式等值桥接事实表；分母 `事实表[color_name] = 当前行值 + TREATAS(ALLSELECTED(Dim_xxx_sku_size), 事实表[sku_size])` 限定维度表 size 值范围——空白 sku_size 金额不进分母，同一 color 行全部 size 列占比相加 = 100%（用户明确口径）
  - 矩阵配置：值字段绑 Value + 条件格式图像 URL 绑 SVG；关闭小计/总计与「显示无数据的项」；可见性度量不配视觉级筛选器（视觉筛选器按行字段定粒度、列向无法对称过滤，行列双向抑制统一在 SVG 内调用）
  - 测试 SQL 同步：WHERE 增 color_name / sku_size 非空白过滤（对应维度表限定），新增整行加总 = 100% 验证说明
- **关联文件**: SKU Sales Tracking/3 Emerging Style Identification/3 Emerging_Style_ms.md、test_3 Emerging_Style_ms.sql
- **备注**: 维度表与事实表建不建一对多关系均可（显式等值桥接两种建模行为一致）；SVG 插值色标与 Co-Purchase 热力矩阵同款（0%→#d8dee5→30%→#95afcf→50%→#0c2340→100%→#000000，字体白色提前到 35%）；Value 按明细单元格设计，汇总位置 SELECTEDVALUE=BLANK 不可用（小计/总计已关闭 + SVG 层 ISINSCOPE 排除）

## [2026-10-16 16:30] 方案新建 — Series Sales Performance 表格解决方案

- **模块**: SKU Sales Tracking - Series Sales Performance
- **任务**: 依据口径文档子模块七（§13~§27），产出 Series > AXC 层级行 + Image 图片列单表格完整解决方案（15 列指标 + Sort Key，开启行小计），解决两事实表无模型关系下行维度值向库存侧传递与 series 汇总行数据正常问题
- **操作**: 新建
- **变更内容**:
  - 新建 `SKU Sales Tracking/4 Series Sales Performance/Series_Sales_Table.md`（31 个度量值 = 1 个 Sort Key + 15 个指标 Value + 15 个指标 Display）
  - 行维度值跨表传递：库存类指标（EOH / ST% 库存加项）在度量内部以 ISINSCOPE 分层 TREATAS 桥接——明细行传 spu_id（单 spu 精确匹配）、series 汇总行传 special_series（该 series 全部库存，不受渠道筛选影响）、总计行不传维度仅 series 非空；IF 标量分支实现（IF 返回表会降级为标量），行小计数据正常
  - special_series 非空前提核查（§1.6）：销售占比分母 REMOVEFILTERS(两列) 后显式重加 series 非空条件（视觉级「不为空」筛选被 REMOVEFILTERS 移除后必须还原，否则空白 series 金额混入分母）；库存分母显式 inv 侧 series 非空
  - Sort Key：L1 series 粒度当期净销售金额降序 + L2 series 内 spu 金额降序（两级维度值升序决胜，RANK(DENSE, ALL(列), ORDERBY(金额 DESC, 维度 ASC)) 窗口函数；L2 relation ALL(spu_id) 保留 series 筛选 → series 内排名无需上下文重建）；汇总行编码 999,999 组内最后；当期无金额行键值垫底
  - YTD 区间起点读 Slicer_Time_Frame_Max_This[Fiscal_Year_First_Day]（新增字段）；LTD 销售侧仅上限 dt ≤ TimeFrame_Max、库存侧 end period 快照日；ST% 库存字段 inv_qty（≠ EOH Unit 的 stock_inv_qty）；模型加载窗口对 YTD/LTD 的截断限制已注明（§8.7）
  - 新建配套测试 SQL `test_Series_Sales_Table.sql`（明细 + series 汇总行两段 UNION ALL + DENSE_RANK 双列 ORDER BY 还原两级排名与 Sort Key；ST% 分母 NULL 侧按 0 处理对齐 DAX BLANK 算术行为；默认附加模型加载窗口与 PBI 值对齐，去窗口即全量 LTD/YTD 口径）
- **关联文件**: SKU Sales Tracking/4 Series Sales Performance/Series_Sales_Table.md、SKU Sales Tracking/4 Series Sales Performance/test_Series_Sales_Table.sql
- **备注**: 表格视觉级筛选器仅 special_series 不为空；Image 列拖值区域（数据类别图像 URL，汇总行为空）；金额 Display 统一 BLANK 显示 "-"（无 TopN 金额筛选器，空值行正常显示）

## [2026-10-16 17:30] 方案修复 — Series Sales 行区域新增 spu_img_url 后占比恒 100% / Sort Key 恒 1 修复

- **模块**: SKU Sales Tracking - Series Sales Performance
- **任务**: spu_img_url 拖入表格行区域（第三层图片列，行粒度变为 (special_series, spu_id, spu_img_url) 三元组）后，占比类指标恒 100%、Sort Key 恒 1000001——修复占比分母与 Sort Key 排名候选的子级行筛选残留；新增 IsEmpty 行非空判定度量
- **操作**: 修改
- **变更内容**:
  - 根因：url 列进入行轴后成为行筛选上下文的一部分——SLS Amt% / SLS Unit% 分母 REMOVEFILTERS 仅移除两列，url 筛选残留使分母被收窄为分子自身（占比恒 100%）；Sort Key L1 relation ALL(special_series) / L2 relation ALL(spu_id) 均仅移除自身列筛选，spu_id / url 子级行筛选残留在候选金额评估中使候选集收窄为当前行自身（名次恒 1）
  - `Series Sales SLS Amt% Value` / `Series Sales SLS Unit% Value`：分母 REMOVEFILTERS 扩为三列（special_series / spu_id / spu_img_url）
  - `Series Sales Sort Key`：L1 候选金额 CALCULATE 内 REMOVEFILTERS(spu_id, spu_img_url) 上卷到 series 粒度、L2 候选金额 CALCULATE 内 REMOVEFILTERS(spu_img_url) 上卷到 spu 粒度（relation FILTER 与 ORDERBY 两处同步）；__CurrentAmt 保持三元组行粒度（垫底判定）
  - 库存类指标无需修改：url 明细行与 spu 层小计行均满足 ISINSCOPE(spu_id)，TREATAS 按 spu_id 传递天然兼容三层结构（一对多异常时 url 行显示相同 spu 级库存，为可接受降级；inv 表 url 与 trade 表 url 不保证同步，双列传递存在库存漏计风险）
  - 新增 `Series Sales IsEmpty`（行非空判定，§4.32）：判断组合按分子依赖简化——SLS Amt 为空则 SLS Amt% 必为空，占比类不单独判断；原子集 = SLS Amt / SLS Unit / EOH Amt / EOH Unit / YTD SLS Unit / LTD SLS Unit，全空返回 0（视觉级筛选器 IsEmpty = 1 仅显示有数据行）
  - 方案文档同步：§1.1 / §1.2（行粒度三元组 + 一对多异常说明）/ §1.6 / §3.2 / §3.3 / §3.4（排名粒度上卷）/ §4.1 / §4.3 / §4.5 / §4.32 新增 / §5（32 个度量值）/ §6 / §7（行字段三层 + IsEmpty 筛选器 + spu 层小计建议关闭）/ §8 注意事项 5、6 重写 + 新增 15（spu_img_url 行维度）、16（IsEmpty）
  - 测试 SQL 同步：trade_agg GROUP BY 三元组、新增 trade_spu CTE（L2 排名依据跨 url 上卷）、Spu_Rank / Sort_Key 排序列改用 spu_rank_amt、垫底判定用三元组粒度 spu_amt、头部口径还原说明更新
- **关联文件**: SKU Sales Tracking/4 Series Sales Performance/Series_Sales_Table.md、SKU Sales Tracking/4 Series Sales Performance/test_Series_Sales_Table.sql
- **备注**: 一对多异常时同一 spu 的多个 url 行共享 (SeriesRank, SpuRank)，键值相同行序由表格呈现确定；销售类指标按 (spu, url) 记录归属拆分（历史换图记录按各自 url 归属）

## [2026-10-16 18:00] 测试 SQL 调整 — Series Sales 变量改字面量直嵌 + 拆分明细 / 汇总两段

- **模块**: SKU Sales Tracking - Series Sales Performance
- **任务**: 测试环境不支持用户变量模式（SET @var），改为字面量直嵌；拆分为两段独立 SQL 分别验证明细行与 series 汇总行
- **操作**: 修改
- **变更内容**:
  - 删除全部 SET @变量与参数取值辅助查询，参数字面量直嵌：Division 四值全选（division IN ('CW','HM','MN','WM')，等价切片器全选）、This Period ['2026-03-29', '2026-07-25']、End Period 快照日 '2026-07-25'、YTD 财年第一天 '2026-03-29'（FY27 财年首日 = TimeFrame_Min，本参数下 YTD 与 This Period 重合）
  - 拆为 SQL 1/2 明细行（(special_series, spu_id, spu_img_url) 三元组粒度，库存按 spu_id 匹配）+ SQL 2/2 series 汇总行（仅 special_series 维度、非空，库存按 series 值匹配，Spu_Rank 固定 999,999）两段独立执行
  - SQL 1/2 排名窗口去除 row_level 隔离分区（纯明细段不再需要）；分母 CTE 简化（sales_total 从 trade_agg 直接 SUM 金额 / 数量，inv_total 去嵌套子查询改为全量条件聚合）
- **关联文件**: SKU Sales Tracking/4 Series Sales Performance/test_Series_Sales_Table.sql
- **备注**: 后续修改参数时对两段全文替换对应日期 / 维度值；去窗口条件即全量 LTD / YTD 口径

## [2026-10-29 10:30] DAX 修复 — Emerging_Style_ms v2.1 sku_size 维度表补列后单列 ALLSELECTED 失效（占比恒 100% / 行可见性候选集钉死）

- **模块**: SKU Sales Tracking - Emerging Style Identification
- **任务**: 两张 sku_size 维度表补入 4 个排序列（sku_size_category / size_rank / category_sort / global_sort_key，sku_size 按 global_sort_key 按列排序）后，占比分母与行可见性候选集的单列 ALLSELECTED 写法失效修复
- **操作**: 修改
- **变更内容**:
  - 根因：sku_size 按 global_sort_key 按列排序后，矩阵列头分组在视觉对象查询中以 (sku_size, global_sort_key) 组合筛选落地（auto-existence 同表共存，绑定发生在查询生成阶段）；`ALLSELECTED(Dim_*_sku_size[sku_size])` 单列写法只移除 sku_size 列筛选、global_sort_key 筛选残留——排序键与业务值 1:1，残留筛选独自存活等价于仍钉在当前列 → 分母与分子聚合范围重合（占比恒 100%，1:1 指纹）；Is_Matrix_Row 候选集同理被钉死在当前列（仅剩 1 个候选，行可见性判定失效）
  - `Emerging Style Sales SLS Amt% Value` / `Emerging Style Inventory EOH Amt% Value`：分母 TREATAS 值集由 `ALLSELECTED(Dim_*_sku_size[sku_size])` 改为 `CALCULATETABLE(VALUES(Dim_*_sku_size[sku_size]), ALLSELECTED(Dim_*_sku_size))` 整表写法（同 Handbags ALLSELECTED 整表 / Platform Merchandising Card 两列同写先例）
  - `Emerging Style Sales Is_Matrix_Row` / `Emerging Style Inventory Is_Matrix_Row`：__AllVisibleSizes 候选集同改整表写法；Is_Matrix_Col 遍历的 color 维度表仍单列、无排序绑定，不受影响（保留单列写法）
  - 方案文档同步：版本 v2.1、§1.2 维度表五列结构与排序落地说明、§2、§3.1 / §3.2 整表写法机制（auto-existence）、§4.1 / §4.3 / §4.6 / §4.8 代码与注释、§6 血缘图、注意事项 4 / 12（排序列已落地）+ 新增注意事项 14（按列排序 × 单列 ALLSELECTED 失效机制）
- **关联文件**: SKU Sales Tracking/3 Emerging Style Identification/3 Emerging_Style_ms.md；维度复用/维度表/Emerging Style Identification/Dim_Sales_sku_size.sql、Dim_Inventory_sku_size.sql
- **备注**: 数值口径不变（分母仍 = 该 color 下维度表 size 值范围金额，整行相加 100%），纯筛选上下文机制修复，测试 SQL 无需调整；global_sort_key 与 sku_size 需保持表内 1:1（按列排序配置前提，维度表按 (sku_size_category, sku_size) DISTINCT——同一 size 若跨 category 出现两行需在取数侧收敛，否则按列排序报错）

## [2026-10-29 11:30] DAX 修改 — Top_Size_Sales Performance_table v1.1 Sort Key 简化（取消 L1 优先级 / L4 决胜，组内改 size_rank 业务尺码序）

- **模块**: SKU Sales Tracking - Top Size Sales Performance
- **任务**: 两个排序键度量值调整（业务指令）：① 取消 L1 字母尺码 > 数字尺码 > 其余分组优先级（分组金额降序已决定分组顺序，优先级层冗余）；② 组内顺序改按新增 size_rank 字段升序（不再按指标值）；③ 取消 L4 尺码名决胜（sku_size 与 size_rank 一一对应、不同 sku_size 的 rank 一定不同，无并列）；其余指标不动
- **操作**: 修改
- **变更内容**:
  - `Top Size Sales Sort Key` / `Top Size Inventory Sort Key`：四级编码（优先级×1e9 + 分组排名×1e6 + 组内占比排名×1e3 + 尺码名决胜）简化为两级（分组排名×1e6 + size_rank 值）——删除 __GroupPriority（SWITCH 字母/数字尺码优先级）、__PctRank（组内占比 RANKX 候选迭代整块，含 1E15 空值垫底双侧哨兵）、__TieRank（尺码名字典序决胜）三个变量；新增 __SizeRankValue = COALESCE(SELECTEDVALUE(表[size_rank]), 999999)（空 rank 垫底组内最后）
  - L1 分组金额 / 分组候选 / 分组排名（REMOVEFILTERS 三列组合 + TREATAS 重建 (category, 分组) 二元组 + 物化 @GroupValue，注意事项 16 净化机制）保持不变，仅层级标签 L2→L1；依赖收窄为 [SLS Amt Value] / [EOH Amt Value]（不再依赖 Amt% Value）
  - size_rank 来源：两张事实表取数 SQL 新增列（LEFT JOIN dim_t00_size_category_mapping，按 (sku_size, sku_size_category) MIN(rank)，未命中映射为 NULL）；性能副产：组内候选 RANKX 迭代整块移除，排序键计算量下降
  - 测试 SQL 同步：8 段 ORDER BY 由「L1 优先级 CASE + L2 this_denom DESC + L3 占比 ASC」改为「p.this_denom DESC + COALESCE(sr.size_rank, 999999) ASC」，各段外查询 LEFT JOIN 映射表子查询（MIN(rank)，与 PBI 取数 SQL 同逻辑）；头注释第 8 条同步
  - 方案文档同步：版本 v1.1、§2 现状（size_rank 字段说明）、§3.5 两级编码表 + v1.1 简化背景 + 示例表重写、§4.17 / §4.18 代码与头注释、§5 清单 17/18、§6 血缘图字段清单、§7.1 / §7.2 排序说明、注意事项 7 / 14 / 15 / 16 / 17
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md；test_Top_Size_Sales_Performance_table.sql；维度复用/数据源/s02_trade_sku_data_d.sql、s02_inventory_stock_sales_detail_d.sql
- **备注**: 其余指标（Rank / Value / Display / IsEmpty）未动（用户确认目前无问题）；数值口径不受排序键变更影响；多个空 size_rank 行之间顺序不确定（映射未覆盖数据，建议补 dim_t00_size_category_mapping 映射）；v1.0 的「升序 RANKX BLANK 候选须 FILTER 排除」与组内并列决胜注意事项已随候选迭代移除改写

## [2026-11-25 17:35] DAX 修改 — YTD / LTD ST% 改为全渠道口径（Series Sales Performance v1.1）

- **模块**: SKU Sales Tracking - 4 Series Sales Performance
- **任务**: 三个 ST% 指标（§24 YTD ST% Unit、§25 YTD ST% Amt、§27 LTD ST% Unit）销售侧改为全渠道，与无渠道字段的库存分母对齐，口径同 Dimension Cross Analysis 五个子模块
- **操作**: 修改
- **变更内容**:
  - `Series Sales YTD ST% (Unit) Value`（§4.13）：`__YtdSalesQty` CALCULATE 内、日期条件前追加整表 `REMOVEFILTERS('Slicer_Platform_Selection')`、`REMOVEFILTERS('Slicer_Store_Name')`；度量名称不变
  - `Series Sales YTD ST% (Amt) Value`（§4.14）：`__YtdSalesAmt` 同样追加两条整表 REMOVEFILTERS；度量名称不变
  - `Series Sales LTD ST% (Unit) Value`（§4.16）：`__LtdSalesQty` 同样追加两条整表 REMOVEFILTERS；度量名称不变
  - 文档同步：版本头 v1.0 → v1.1；§1 指标表 §24 / §25 / §27 与时间口径表 YTD / LTD 标注全渠道；§2 库存底表说明；§3 ST% 双分母结构说明；series 非空影响表新增「ST% 销售侧渠道口径」行；注意事项 1 改题并补例外，新增注意事项 20（1:N 传播原理、必须整表移除、禁止 REMOVEFILTERS(事实表)、仅限这三个指标）
  - 测试 SQL 同步（仅注释，无逻辑变化）：`test_Series_Sales_Table.sql` 参数区补渠道例外说明，口径说明第 6 条补 ST% 销售侧全渠道，新增第 13 条（ST% 与其余销售类指标渠道口径不同，验证单项渠道时不可整段统一加条件）
- **关联文件**: SKU Sales Tracking/4 Series Sales Performance/Series_Sales_Table.md；同目录 test_Series_Sales_Table.sql
- **备注**: 必须同步操作：PBI 内整段替换三个度量（名称均不变）——Series Sales YTD ST% (Unit) Value、Series Sales YTD ST% (Amt) Value、Series Sales LTD ST% (Unit) Value。验证：切换全局 Platform / Store Name 切片器，SLS Qty / SLS Amt / AUR / MD 等随之变化，三个 ST% 保持不变；SQL 两段本就无渠道条件，验证结果应与替换后的 PBI 一致，逻辑无需改。未改动项：This Period 及其他 YTD / LTD 销售类指标仍随渠道筛选；§24 / §25 / §27 的库存侧 inv 表无渠道字段，天然全渠道；占比分母 `REMOVEFILTERS(series, spu_id, spu_img_url)` 为事实表列级移除，保持不变

## [2026-12-04 10:16] DAX 新建（视觉筛选辅助） — Top Size Sales Performance 隐藏四舍五入显示 0.0% 的行（v1.4）

- **模块**: SKU Sales Tracking - Top Size Sales Performance
- **任务**: 8 张表格（Sales ×4 / Inventory ×4）末尾各追加一条视觉级筛选器，隐藏占比四舍五入后显示 0.0% 的微小行；不改任何占比口径与测试 SQL
- **操作**: 修改（新增度量 + 视觉筛选器配置文档）
- **变更内容**:
  - 新增 2 个辅助度量（§4.21 / §4.22）：`Top Size Sales SLS Amt% IsVisible` / `Top Size Inventory EOH Amt% IsVisible`，判定式 `IF(ISBLANK(Value) || ABS(Value) < 0.0005, 0, 1)`；1 = 显示、0 = 隐藏（Display Folder 归 Rank）
  - 阈值 `0.0005 = 0.05%`，对应占比列 1 位小数显示（0.0%）；采用 ABS 判定——仅绝对值极小才隐藏，退货等较大负占比仍正常显示；BLANK 行返回 0（与既有「Value 不为空」语义一致）
  - 视觉筛选器：Sales 表格 1~4 挂 `Sales SLS Amt% IsVisible = 1`，Inventory 表格 1~4 挂 `Inventory EOH Amt% IsVisible = 1`（各表末尾追加，保留原有 Rank = N 与 Value 不为空筛选器）
  - 口径影响：分母不变、被隐藏行金额仍留在分母，故组内显示行占比合计略低于 100%（1 位小数下通常仍呈现 100.0% / 99.9%）；测试 SQL 继续输出全部行，对数时忽略 `ABS(占比) < 0.0005` 的行即可
  - 文档同步：版本头 v1.4、§1.3 辅助度量说明、§3.1 分层图 IsVisible 层、§3.2 筛选器表新增一行、§4.21~§4.22 代码、§5 清单 19/20、§6 血缘图筛选说明、§7.1/§7.2 视觉级筛选器行、注意事项 6 补注 + 新增 18
  - 占比列格式同步（业务确认实际 UI 为 1 位小数）：`#,##0%` → `#,##0.0%`——§1.3 指标清单（类型标记 percent_0dp → percent_1dp）、§3.1 分层图、§4.9/§4.10/§4.12/§4.13 Display 代码与注释、§5 清单元格式、§7.1/§7.2 列格式；注意事项 18 与 §4.21/§4.22 注释中的「0 位小数（#,##0%）」改为条件说明（若改 0 位则阈值 0.005）
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md
- **备注**: 测试 SQL 未修改（保留全量行）；该筛选器与「Value 不为空」功能重叠，可保留亦可由 IsVisible 单独替代；口径文档 SKU Sales Tracking.md 仍以 percent_0dp / #,##0% 定义（本轮未改），如需全量同步另行确认

## [2026-12-04 11:05] DAX 修改 — Top Size Sales Performance IsVisible 升级为三列联合判定（v1.5）

- **模块**: SKU Sales Tracking - Top Size Sales Performance
- **任务**: 修正 v1.4 IsVisible 判定不足——当期 SLS Amt% 显示 0.0%、但 LP SLS Amt% 显示 0.1%（或 vs LP 显示非 0bp）的行被误隐藏；LP 占比与 vs LP 需一并纳入判定
- **操作**: 修改
- **变更内容**:
  - `Top Size Sales SLS Amt% IsVisible`（§4.21）：判定由 `ISBLANK(当期) || ABS(当期) < 0.0005` 改为**三列联合判定**——`COALESCE(ABS(当期),0) < 0.0005 && COALESCE(ABS(LP),0) < 0.0005 && COALESCE(ABS(vs LP),0) < 0.00005` 时返回 0（隐藏），任一列按显示精度非 0 返回 1（保留）
  - `Top Size Inventory EOH Amt% IsVisible`（§4.22）：同构改造，引用 EOH Amt% / LP EOH Amt% / vs LP
  - 阈值：占比列 1 位小数（#,##0.0%）→ 0.0005（0.05%）；vs LP 列整数 bp（#,##0bp）→ 0.00005（0.5bp，×10000 后四舍五入显示 0bp）；占比列若改 0 位小数则占比阈值改 0.005（vs LP 阈值不变）
  - 语义：BLANK 按 0 参与判定（显示 "-"）；当期 0.0% 但 LP 0.1% 的行保留；当期与 LP 均 0.0% 但 vs LP 非 0bp（如 10bp）的行保留；三列均显示 0（0.0% / 0.0% / 0bp）才隐藏
  - 文档同步：版本头 v1.5、§1.3 辅助度量说明、§3.1 分层图 IsVisible 层、§3.2 筛选器表、§4.21~§4.22 代码与注释、§5 清单 19/20、§7.1/§7.2 视觉级筛选器行、注意事项 6 补注 + 注意事项 18 重写
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md
- **备注**: 不改任何占比口径与分母；测试 SQL 未修改（仍输出全量行，对数时按三列显示精度忽略三列均为 0 的行）；度量名称未变，PBI 中现有 `IsVisible = 1` 视觉筛选器无需重新连线，仅需刷新度量公式

## [2026-12-04 11:40] DAX 改名 — Top Size IsVisible 辅助度量更名为 Row IsVisible（v1.6）

- **模块**: SKU Sales Tracking - Top Size Sales Performance
- **任务**: 判定已于 v1.5 升级为三列联合判定，原度量名仍暗示单列（SLS Amt% / EOH Amt%），按用户确认改名对齐语义
- **操作**: 修改（度量改名 + 文档引用同步）
- **变更内容**:
  - `Top Size Sales SLS Amt% IsVisible` → `Top Size Sales Row IsVisible`
  - `Top Size Inventory EOH Amt% IsVisible` → `Top Size Inventory Row IsVisible`
  - 判定逻辑、阈值、Display Folder（Rank）、BLANK / ABS 语义全部不变
  - 文档同步：版本头 v1.6、§1.3 辅助度量说明、§3.2 筛选器表与 Inventory 对照行、§4.21 / §4.22 标题与代码首行（含改名说明注释）、§5 清单 19/20、§7.1 / §7.2 视觉级筛选器行、注意事项 18
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md
- **备注**: **PBI 侧动作**——8 张表格（Sales×4 / Inventory×4）的 `IsVisible = 1` 视觉筛选器按旧度量名绑定，改名后需删除旧筛选项并按新度量名重新挂载；两个辅助度量无其他引用（无度量依赖），测试 SQL 与其他指标均不受影响

## [2026-12-09 12:00] DAX 修改 + 测试 SQL 修改 — LP 基线改为 product_type 上年同季映射（Top Size v1.7 / Top Color v1.1；Emerging Style / Series Sales 不适用）

- **模块**: SKU Sales Tracking - 1 Top Size Sales Performance / 2 Top Color Sales Performance
- **任务**: 两个模块的 vs LP 基线统一改为 product_type 上年同季口径（切片器选中值 → product_type_prev 过滤），与 Merchandise Performance Overview / Dimension Cross Analysis 已落地映射保持一致；度量名称全部不变
- **操作**: 修改
- **变更内容**:
  - Top Size Sales Performance（v1.6 → v1.7）：`Top Size Sales LP SLS Amt% Value`（§4.4）的 LP 销售分子 / 分母、`Top Size Inventory LP EOH Amt% Value`（§4.7）的 LP 快照分子 / 分母共 4 处 CALCULATE，均加 `REMOVEFILTERS('Slicer_Product_Type')` + `product_type_prev IN` 选中值过滤器；LP 分母的可见 size 集合限定（`__VisibleSizes`，This Period 判定）保持不变
  - Top Color Sales Performance（v1.0 → v1.1）：`Top Color Sales LP SLS Amt Value`（§4.11）分子、`Top Color Sales LP SLS Amt% Value`（§4.12）分子 / 分母共 3 处 CALCULATE 映射；LP 占比分母仍为全量 color（prev 选中值下的全量）
  - 两个模块行维度均不含 product_type（Top Size：ax_class / sku_size_category / sku_size；Top Color：color_name），事实表 product_type 只受切片器经 1:N 传导的单一筛选，因此只需移除切片器一层；只移除 product_type 相关筛选，不对事实表整表 REMOVEFILTERS；This 侧指标、Top4 / Top10 排名、可见 size 判定与币种换算均不变
  - 测试 SQL 同步：`test_Top_Size_Sales_Performance_table.sql` 8 段 This 侧 `product_type IN`、Last 侧 `product_type_prev IN`（row_amt 按日期分支分别带条件，窗口 last_denom 自动继承）；`test_Top_Color_Sales_Performance_table.sql` row_agg_this / Inventory row_agg 加 `product_type IN`、row_agg_lp 加 `product_type_prev IN`；两组条件不合并
  - 文档同步：两份方案版本头、关联维度、筛选影响范围、指标清单 / 时间口径表、§3 分层与占比说明、新增 §3.6「LP 基线的 product_type 上年同季映射」、§4 对应 DAX、注意事项 19
  - 不适用项：Emerging Style Identification、Series Sales Performance 仅有 This Period / End Period / YTD / LTD 口径，无 vs LP / vs LY 指标，无需调整
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md 及 test_Top_Size_Sales_Performance_table.sql；SKU Sales Tracking/2 Top Color Sales Performance/Top_Color_Sales_Performance_table.md 及 test_Top_Color_Sales_Performance_table.sql；待业务确认事项_product_type上年同季口径.md
- **备注**: 度量名称不变；切片器未选（全选）时 LP 只含 prev 落在切片器值域的行，属既有待确认事项 §3 范围。Top Size 测试 SQL 沿用原有的可见 size 窗口口径，本次仅补 product_type 条件

## [2026-12-18 18:06] DAX 新建 — Series Sales Table 表格行过滤度量 + 文档按新规范整理（v1.2）

- **模块**: SKU Sales Tracking - Series Sales Performance
- **任务**: 表格隐藏当期无销售金额且期末库存数量不大于 0 的行
- **操作**: 新建 + 文档调整
- **变更内容**:
  - 新增 `Series Sales Row IsVisible`（§4.34）：`[SLS Amt TY] <> 0 OR [EOH Unit TY] > 0` → 1，否则 0；两个值引用 `Series Sales SLS Amt Value`（§4.2）与 `Series Sales EOH Unit Value`（§4.8）；Display Folder 为 `Series Sales Performance\Visual Filters`；比较前用 `ISNUMBER` 判断；本模块不涉及同期 / 上期的行过滤
  - 表格视觉对象级别筛选由 `Series Sales IsEmpty = 1` 改为 `Series Sales Row IsVisible = 1`（二者不要同时挂）；不使用「空值变横杠」计算组，空值 "-" 由各 Display 度量值输出，排序依据仍为 Sort Key 度量
  - 同步更新 §3.1 度量值分层 / §3.5 命名规则 / §5 度量值清单（33 → 34 个）/ §7 表格视觉对象配置 / 注意事项 16，新增注意事项 21
  - 文档按新规范整理：顶部版本行改为 `> **版本**: v1.2` + `> **功能说明**: ...`；正文版本标注移除（§1.3、§1.6、§1.7、§3、§4.13 / §4.14 / §4.16 注释、注意事项 1 / 20），DAX 代码未改动
- **关联文件**: SKU Sales Tracking/4 Series Sales Performance/Series_Sales_Table.md
- **备注**: 原顶部版本历史摘要迁入本日志——v1.1（YTD / LTD ST% 改全渠道口径，详见 2026-11-25 17:35 条目）；v1.0 为首版。表格为 series > spu_id > spu_img_url 三层行并开启行小计，行过滤在明细行和 series 汇总行上各自判断；`Series Sales IsEmpty` 保留不删。

---

## [2026-12-23 16:20] DAX 修改 + 新建 + 测试 SQL 修改 — Top Size Sales Performance 表格：vs LP 改为金额同比 + 占比 Value 空值返回 0 + Display 空值显示 0 + 极小负值补负号（v1.8）

- **模块**: SKU Sales Tracking - 1 Top Size Sales Performance（Sales 表格 1~4 + Inventory 表格 1~4）
- **任务**: 页面绑定 `Top Size Sales SLS Amt% vs LP Display` / `Top Size Inventory EOH Amt% vs LP Display`，其余列绑定 Value；按用户确认，vs LP 由占比差值改为金额同比（百分比 1 位小数）；数值类 Value 空值返回 0 并用三段格式，Display 空值按格式显示 0；表格数值列与文本列混合，不挂「空值变 0」计算组；度量值名称全部不改（页面已按原名称配置）
- **操作**: 修改 + 新建
- **变更内容**:
  - `Top Size Sales SLS Amt% Value`（§4.3）/ `Top Size Sales LP SLS Amt% Value`（§4.4）/ `Top Size Inventory EOH Amt% Value`（§4.6）/ `Top Size Inventory LP EOH Amt% Value`（§4.7）：占比为空时由返回 BLANK 改为返回 0（`COALESCE(__Result, 0)`）
  - `Top Size Sales SLS Amt% vs LP Value`（§4.5，名称沿用旧名）/ `Top Size Inventory EOH Amt% vs LP Value`（§4.8，名称沿用旧名）：由占比差值（bp）改为金额同比 = 本期金额 / LP 金额 − 1；基期金额为空或 0 返回 BLANK，本期金额为空或 0 且基期有值返回 -1，其余为 本期 / 基期 − 1
  - 新增 2 个中间度量：`Top Size Sales LP SLS Amt Value`（§4.23，LP 区间净销售金额，product_type 上年同季映射）/ `Top Size Inventory LP EOH Amt Value`（§4.24，LP 最后一天 msrp_inv_amt 单日时点），供 vs LP 作为基期金额引用，保持返回 BLANK，不直接进视觉对象；本模块不涉及币种兑换
  - `Top Size Sales SLS Amt% vs LP Display`（§4.11）/ `Top Size Inventory EOH Amt% vs LP Display`（§4.14）：由 bp 文本改为百分比 1 位小数 `#,##0.0%`，空值显示 "0%"，新增极小负值补负号；原 "-" 写法以注释保留在 RETURN 中
  - 四个占比 Display（§4.9 / §4.10 / §4.12 / §4.13）页面未使用，一并处理：空值显示 "0%"，新增极小负值补负号，原 "-" 写法以注释保留
  - `Top Size Sales Row IsVisible`（§4.21）/ `Top Size Inventory Row IsVisible`（§4.22）：vs LP 列显示格式由整数 bp 改为 1 位小数百分比后，vs LP 阈值由 0.00005 改为 0.0005（三列阈值一致）
  - `Top Size Sales IsEmpty`（§4.19）/ `Top Size Inventory IsEmpty`（§4.20）：占比 Value 已补 0，判空改用保持返回空的金额度量（当期金额 / LP 金额 / vs LP）
  - 视觉对象配置：8 张表格的「不为空」筛选器由占比 Value 改绑金额度量 `Top Size Sales SLS Amt Value` / `Top Size Inventory EOH Amt Value`（金额度量、Rank、Sort Key 均保持返回 BLANK，显示的行不变）；占比两列列格式改为三段格式 `#,##0.0%;-#,##0.0%;0.0%`；新增 §7.4 空值显示 0 与计算组（各列绑定的度量、三段格式、不挂计算组的原因）
  - 文档同步：版本头 v1.8 与功能说明、§1.3 指标清单、§3.1 度量值分层、§3.2 筛选器、§3.3、§5 度量值清单（20 → 22 个）、§6 血缘、§7.1 / §7.2 / §7.3，注意事项 6 / 9 / 10 / 18 / 19 / 新增 20
  - 测试 SQL `test_Top_Size_Sales_Performance_table.sql`：八段的 `Vs_LP` / `Vs_LP_Bp` 改为 `Amt_Vs_LP` 金额同比（LP 金额为 0 或 NULL 输出 NULL，本期金额为 0 或 NULL 且 LP 有值输出 -1）；文件头口径说明与 WHERE 注释同步
  - 字段替换：本模块无库存数量指标，未使用 `stock_inv_qty`，本次无字段替换；库存金额仍取 `msrp_inv_amt`
- **关联文件**: SKU Sales Tracking/1 Top Size Sales Performance/Top_Size_Sales Performance_table.md；SKU Sales Tracking/1 Top Size Sales Performance/test_Top_Size_Sales_Performance_table.sql
- **备注**: 度量名称不变，页面无需重新拉取度量；页面上需手动改三处——8 张表格的「不为空」筛选器改绑金额度量、占比两列列格式改为三段格式、vs LP 列标题按需改为 "Amt vs LP"。原顶部版本历史（v1.4 ~ v1.7）不再在文档顶部罗列，详见本日志对应条目。修改后的 DAX 只写在文档中，尚未在 Power BI 模型中验证。

---

## [2026-12-23 17:02] DAX 修改 + 测试 SQL 修改 — Top Color Sales Performance 表格：Display 空值按格式显示 0 + 极小负值补负号 + EOH Unit 改用 inv_qty（v1.2）

- **模块**: SKU Sales Tracking - 2 Top Color Sales Performance（Sales 表格 6 列 + Inventory 表格 4 列）
- **任务**: 页面各指标列均绑定 Display 度量，Rank 列置于最后一列收窄列宽作为排序依据；按用户确认，Value 层不改动（保持返回空，视觉级「金额 Value 不为空」筛选依赖空值），仅在 Display 层实现空值显示 0；`SLS Amt vs LP` 已是金额同比，逻辑不改；库存数量字段 `stock_inv_qty` 改为 `inv_qty`；度量值名称全部不改
- **操作**: 修改
- **变更内容**:
  - `Top Color Inventory EOH Unit Value`（§4.9）/ `Top Color Inventory EOH Unit% Value`（§4.10）：聚合字段由 `stock_inv_qty` 改为 `inv_qty`（分子与分母同步），注释同步；库存金额仍取 `msrp_inv_amt`
  - 10 个 Display 度量（§4.14 / §4.16 / §4.17 / §4.18 / §4.19 / §4.20 / §4.21 / §4.22 / §4.23 / §4.24）：空值由显示 "-"（金额 Display 原返回 BLANK）改为按列格式显示固定文本——金额显示 币种符号 & "0"，百分比显示 "0%"，数量显示 "0"，bp 显示 "0bp"；新增极小负值补负号（负数四舍五入后不带负号时在文本前补 "-"）；原 "-" 写法以注释保留在 RETURN 中
  - `Top Color Sales SLS Amt vs LP Value`（§4.13）：已是金额同比（DIVIDE 本期 / LP − 1），逻辑不改；空值规则保持任一侧空返回 BLANK，Display 层显示 "0%"
  - `Top Color Sales SLS Amt% vs LP Value / Display`（§4.15 / §4.16）：保持占比差值 bp 口径不改（若改为金额同比会与 SLS Amt vs LP 列重复），Display 空值显示 "0bp"
  - 视觉对象配置：绑定度量不变（各指标列仍绑定 Display，筛选器仍绑定 `Top Color Sales SLS Amt Value` / `Top Color Inventory EOH Amt Value` 不为空）；§7.3 新增不挂「空值变 0」计算组的原因（值区域含数值列 Rank 与文本列 Display 混合）
  - 文档同步：版本头 v1.2 与功能说明、§1.3 指标清单（空值显示说明）、§2 现状分析、§3.1 度量值分层、§5 度量值清单、§6 血缘、§7.1 / §7.2 / §7.3，注意事项 12 / 16 / 新增 20 / 21
  - 测试 SQL `test_Top_Color_Sales_Performance_table.sql`：Inventory 段 `SUM(stock_inv_qty)` 改为 `SUM(inv_qty)`；文件头新增口径说明 15（inv_qty）/ 16（Display 空值显示，SQL 侧输出 NULL）
- **关联文件**: SKU Sales Tracking/2 Top Color Sales Performance/Top_Color_Sales_Performance_table.md；SKU Sales Tracking/2 Top Color Sales Performance/test_Top_Color_Sales_Performance_table.sql
- **备注**: 度量名称与页面绑定均不变，页面无需手动调整；Top10 行内空值仅可能出现在 vs LP 列（LP 侧无数据）。`SLS Amt% vs LP` 保留 bp 占比差值，如需改为金额同比或移除该列请确认。修改后的 DAX 只写在文档中，尚未在 Power BI 模型中验证。

---

## [2026-12-23 17:44] DAX 修改 + 测试 SQL 修改 — Series Sales 表格：数值类 Value 空值返回 0 + 金额 Display 空值显示 0 + 极小负值补负号 + EOH Unit 改用 inv_qty（v1.3）

- **模块**: SKU Sales Tracking - 4 Series Sales Performance（series > spu_id > spu_img_url 三层表格）
- **任务**: 页面金额类三列（SLS Amt / EOH Amt / AUR）绑定 Display，其余 12 列绑定数值 Value；按用户确认，数值 Value 空值返回 0 并用三段列格式（空值显示 0、极小负值保留负号），金额 Display 空值显示 币种符号 & 0 并补极小负值负号；`Series Sales IsEmpty` 因数量类 Value 已补 0 改用保持返回空的金额度量判空；库存数量字段 `stock_inv_qty` 改为 `inv_qty`；本模块无 vs LP / vs LY 指标；度量值名称全部不改
- **操作**: 修改
- **变更内容**:
  - 12 个数值 Value 空值返回 0（`VAR __Result = ... RETURN COALESCE(__Result, 0)`）：`Series Sales SLS Amt% Value`（§4.3）/ `SLS Unit Value`（§4.4）/ `SLS Unit% Value`（§4.5）/ `EOH Amt% Value`（§4.7）/ `EOH Unit Value`（§4.8）/ `EOH Unit% Value`（§4.9）/ `MD Value`（§4.11）/ `YTD SLS Unit Value`（§4.12）/ `YTD ST% (Unit) Value`（§4.13）/ `YTD ST% (Amt) Value`（§4.14）/ `LTD SLS Unit Value`（§4.15）/ `LTD ST% (Unit) Value`（§4.16）；计算逻辑不变
  - `Series Sales EOH Unit Value`（§4.8）/ `Series Sales EOH Unit% Value`（§4.9）：聚合字段由 `stock_inv_qty` 改为 `inv_qty`（分子与分母同步），与 ST% 库存加项同字段；库存金额仍取 `msrp_inv_amt`
  - `Series Sales SLS Amt Value`（§4.2）/ `EOH Amt Value`（§4.6）/ `AUR Value`（§4.10）：页面绑定 Display，保持返回空，不改
  - 15 个 Display 度量（§4.17 ~ §4.31）：空值由显示 "-"（金额 Display 原返回 BLANK）改为按列格式显示固定文本——金额显示 币种符号 & "0"，百分比显示 "0%"，数量显示 "0"；新增极小负值补负号；原 "-" 写法以注释保留在 RETURN 中；页面仅使用 SLS Amt / EOH Amt / AUR 三个 Display，其余 12 个作扩展保留
  - `Series Sales IsEmpty`（§4.32）：判定范围不变，仍引用 SLS Amt / SLS Unit / EOH Amt / EOH Unit / YTD SLS Unit / LTD SLS Unit 六个 Value；因数量类 Value 空值已返回 0，`ISBLANK` 不再成立，改为 `<> 0`（空值按 0 处理，与原「为空」判定同义），六个指标全部为 0（含空值）时返回 0
  - `Series Sales Row IsVisible`（§4.34）：逻辑不改；EOH Unit Value 空值返回 0 后 `> 0` 不成立，判定结果与原来一致（注释同步）
  - 视觉对象配置：绑定度量不变（金额三列 Display、其余 12 列 Value）；§7.1 新增各列绑定度量与三段格式的对照表（百分比 `#,##0%;-#,##0%;0%`，整数 `#,##0;-#,##0;0`）、三段格式的作用、不挂「空值变 0」计算组的原因
  - 文档同步：版本头 v1.3 与功能说明、§1.3 指标清单（空值显示说明、库存数量字段）、§2 现状分析、§3.1 度量值分层、§5 度量值清单说明、§6 血缘、§7 表格配置、§7.1 绑定说明，注意事项 10 / 11 / 16 / 21 / 新增 22
  - 测试 SQL `test_Series_Sales_Table.sql`：三段的 `stock_inv_qty` 改为 `inv_qty`；文件头口径说明 6（inv_qty 统一）/ 7（PBI 侧空值显示 0 不在 SQL 中模拟，SQL 仍输出 NULL）同步
- **关联文件**: SKU Sales Tracking/4 Series Sales Performance/Series_Sales_Table.md；SKU Sales Tracking/4 Series Sales Performance/test_Series_Sales_Table.sql
- **备注**: 度量名称不变，页面无需重新拉取度量；页面上需手动改一处——12 个数值列的列格式改为三段格式（见 §7.1 对照表），否则空值显示为空白。三段格式对极小负值的负号处理按 Power BI 自定义格式规则推断，建议在模型中用一行负值占比验证。修改后的 DAX 只写在文档中，尚未在 Power BI 模型中验证。

---

## [2026-12-23 18:20] DAX 修改 + 测试 SQL 修改 — Series Sales 表格：明细行库存改为 special_series + spu_id 双维度匹配（修复行小计与明细对不上）（v1.4）

- **模块**: SKU Sales Tracking - 4 Series Sales Performance
- **任务**: 页面 series 行小计与明细行库存对不上（如 FY25-Only Polo&workplace effortless chic&FY26-618 FP 明细 EOH Unit 2、小计 0）。排查确认两表 special_series 名称不一致（trade `...FY26-618 linen` / inv `...FY26-618 linen capsule`；另有 FY26-MLB / FY26-SS MLB、FY27-World cup 系列 / FY27-World cup（世界杯）等），明细行按 spu_id 能取到、series 汇总行按名称匹配不到。按用户确认，以销售表为主，明细行库存改为 special_series + spu_id 双维度匹配，汇总行（按 special_series）与总计行（inv 侧 series 非空全量）不变
- **操作**: 修改
- **变更内容**:
  - 7 个库存类度量的明细行分支（ISINSCOPE(spu_id)）在原 `TREATAS(trade[spu_id] → inv[spu_id])` 前增加 `TREATAS(trade[special_series] → inv[special_series])`：`Series Sales EOH Amt Value`（§4.6）/ `EOH Amt% Value` 分子（§4.7）/ `EOH Unit Value`（§4.8）/ `EOH Unit% Value` 分子（§4.9）/ `YTD ST% (Unit) Value` 库存加项（§4.13）/ `YTD ST% (Amt) Value` 库存加项（§4.14）/ `LTD ST% (Unit) Value` 库存加项（§4.16）
  - 7 个库存类度量的总计行分支同步由「inv 侧 `special_series` 非空全量」改为 `TREATAS(trade[special_series] → inv[special_series])`（trade 侧全部 series 名称），使 Total = 各 series 行小计之和；库存占比分母（EOH Amt% / EOH Unit% 分母）仍为 inv 侧 series 非空全量，未改动；series 汇总行分支不变；度量名称不变
  - `Series Sales EOH Amt% Value`（§4.7）/ `Series Sales EOH Unit% Value`（§4.9）的分母同步改为「inv 表中 series 名称落在 trade 侧 series 全集内」：`CALCULATETABLE(VALUES(trade[special_series]), ALLSELECTED(trade[special_series], trade[spu_id], trade[spu_img_url]))` 取 series 全集后 `TREATAS` 名称匹配（分母必须先移除行维度筛选，否则明细行分母被收窄为自身 series、占比恒 100%）；至此库存侧明细 / 汇总 / 总计 / 占比分母统一为 trade 侧 series 名称匹配口径，Total 行占比回到 100%，库存侧随 trade 侧筛选收窄
  - 影响：inv 侧 series 名称与 trade 不一致或为空的 spu，其库存不再计入明细行（显示 0），明细之和 = series 行小计，Total = 各 series 行小计之和；Total 与库存占比分母会随 trade 侧筛选（渠道、商品维度、special_series 切片器）收窄
  - 文档同步：版本头 v1.4、§3.1 度量值分层、§3.2 桥接表与实现要点、七个度量的行维度传递注释、新增注意事项 23
  - 测试 SQL `test_Series_Sales_Table.sql`：`inv_spu` 改为 GROUP BY special_series, spu_id，明细段 LEFT JOIN 增加 `t.special_series = i.special_series`；两段 `inv_total`（库存占比分母）改为 series 名称匹配 `trade_series`；文件头口径说明 5 同步；库存表名改为数据库真实表名 `s02_inventory_stock_sales_detail_result_d`
- **关联文件**: SKU Sales Tracking/4 Series Sales Performance/Series_Sales_Table.md；SKU Sales Tracking/4 Series Sales Performance/test_Series_Sales_Table.sql
- **备注**: 页面绑定与列格式不变，无需手动调整。修改后的 DAX 只写在文档中，尚未在 Power BI 模型中验证。
