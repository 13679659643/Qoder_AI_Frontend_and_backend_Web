# 知识索引

> Power BI 领域知识的轻量索引。每条用一句话说清核心逻辑。
> 格式：- **触发关键词**: 一句话核心逻辑 → `相关度量值/表名`（可选）

# DAX 模式库

> 详见 dax-patterns.md

- **累计求和**: CALCULATE + 日期筛选器实现 Running Total → 见 dax-patterns.md §1
- **同比环比**: 时间智能函数 SAMEPERIODLASTYEAR / DATEADD → 见 dax-patterns.md §2
- **动态 TopN**: TOPN + RANKX 组合实现动态排名 → 见 dax-patterns.md §3
- **ABC 分析**: 帕累托分析的标准 DAX 模式 → 见 dax-patterns.md §4
- **空值与极小负值的显示**: 优先用格式字符串（方案对照见 display-format-tips.md），拓展做法为显示度量值用 FORMAT 加 CONTAINSSTRING 补负号 → 见 dax-patterns.md §7

# 展示格式知识库

> 详见 display-format-tips.md

- **空值显示方案选择**: 度量值内 COALESCE、计算项空值变 0、动态格式字符串、计算项空值变横杠、显示度量值五种方案的对照和选择规则 → 见 display-format-tips.md §1
- **动态格式字符串**: 度量值先 COALESCE 成 0，格式设为 0.0%;-0.0%;"-"，数值不变、只改显示 → 见 display-format-tips.md §2
- **极小负值负号**: 单段格式四舍五入为 0 不显示负号，优先增加小数位数或用三段格式 → 见 display-format-tips.md §3
- **计算组要点**: 计算项改写视觉对象内所有度量值；ISSELECTEDMEASURE 用逗号分隔排除 → 见 display-format-tips.md §4
- **行过滤度量值**: 比较前先加 ISNUMBER，自身只返回 1 或 0；矩阵需固定到合计列判断 → 见 display-format-tips.md §5
- **排序**: 数值列直接排序；带 FORMAT 的显示度量值是文本，需配隐藏数值列 → 见 display-format-tips.md §6
- **矩阵整列为空**: 做法 A 整列 "-" 照常显示，做法 B 加"该列是否有数据"判断 → 见 display-format-tips.md §7

# Power Query 模式库

> 详见 power-query-patterns.md

- **Power BI 增量刷新**: 时间条件写进 SQL 文本（左闭右开）并保留一步 Table.SelectRows；RangeStart/RangeEnd 类型为日期/时间、当前值填固定日期；存档期覆盖全部历史，按月覆盖近 12 个月刷新期填 13 个月；重新发布后第一次刷新全量 → 见 power-query-patterns.md §2
- **数据源表的 SQL 增量更新四种方式**: 按范围重刷、主键 Upsert、仅追加、MERGE INTO；区别在于能否纠正源端的修改和删除；Power BI 增量刷新属于按范围重刷 → 见 power-query-patterns.md §7

# 性能优化技巧

> 详见 performance-tips.md

# 切片器知识库

> 详见 slicer-tips.md

- **参数表规范**: DATATABLE 构建断开维度表的通用字段模板（必选/可选字段）→ 见 slicer-tips.md §1
- **平台切片器**: Slicer_Platform_Selection 完整示例，Platform_ID 用于 SELECTEDVALUE 匹配 → 见 slicer-tips.md §2
- **断开维度列配置**: DIM_ColMetric_Overview 内嵌格式类型、颜色、汇率标记，驱动矩阵多列逻辑 → 见 slicer-tips.md §3
- **格式类型清单**: 所有 Format Type 字符串定义（integer / percent / currency / delta_pct / delta_pt / delta_bp 等）→ 见 slicer-tips.md §4
- **SELECTEDVALUE 读取模式**: SWITCH 格式化分支模板 + 条件颜色度量值标准写法 → 见 slicer-tips.md §5
- **切片器最佳实践**: 命名规范（Slicer\_ / DIM\_ 前缀）、单选/多选配置、默认值处理 → 见 slicer-tips.md §6
- **按列排序函数依赖**: 被排序列→排序列必须多对一（每个值一个排序号，一个排序号可给多个值）；细排粗可以、粗排细报错；排序号按指标全局统一，不按分组压缩编号；附自检 DAX → 见 slicer-tips.md §7，规范见 rules/modeling-standards.md §6

# 业务知识

（随实践积累补充）

# 技术约定

（随实践积累补充）

# 踩坑记录

- **ColType 按 ColName_Sort 排序失败**: TTL 组 9 列、渠道组 5 列分别编号，TAR ACH% / MTD TAR Progress / YTD TAR Progress 各对应两个排序号 → 统一为 700/800/900，空档位不补 → 见 slicer-tips.md §7
- **FORMAT 不显示极小负值的负号**: 负数按格式小数位数四舍五入后等于 0 时不再输出负号（-0.0001 用 #,##0% 显示 0%）→ 优先用三段格式 #,##0%;-#,##0%;0%，拓展做法为显示度量值补负号，见 dax-patterns.md §7
- **显示度量值不能直接用于排序**: 经 FORMAT 后全部是文本，按它排序是文本排序（111 排在 66 前面）→ 用数值度量值排序并把列宽拖到 0，见 dax-patterns.md §7
- **计算组会改写其他度量值内部引用的度量值**: 视觉对象上挂了"空值变横杠"计算组后，没有放进表格的度量值也会被改写 → 行过滤度量值比较前先加 ISNUMBER，并且自身只返回 1 或 0
- **增量刷新不能按文本列划分**: 增量列必须是日期/时间或整数类型；日期为空的记录不会被加载 → 新增仅供增量刷新的日期列，空值取上月 1 日
- **增量刷新条件不能用小于等于**: 相邻分区首尾相接，改成 <= 后交界日期会重复 → 固定用 >= 起点且 < 终点
- **Service 使用 UTC**: 刷新策略和 DAX 的 TODAY/NOW 都按 UTC 计算 → 计划刷新避开北京时间每月 1 日 00:00 到 08:00
- **重新发布后第一次刷新是全量**: 发布会用本地模型替换 Service 上的模型，分区需要重新建立 → 多个改动合并发布
