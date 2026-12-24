# Power Query (M) 常用模式库

> 经过验证的高质量 Power Query 模式，可直接复用。每个模式包含：场景、代码、解释、查询折叠说明。

## 1. 参数化数据源连接

### 场景
通过参数控制数据源连接，方便在开发/测试/生产环境间切换。

### 代码
```m
// 参数定义
// ServerName = "prod-sql-server.database.windows.net"
// DatabaseName = "SalesDB"

let
    Source = Sql.Database(ServerName, DatabaseName),
    Sales_Table = Source{[Schema="dbo", Item="Sales"]}[Data]
in
    Sales_Table
```

### 查询折叠说明
✅ 参数化不影响查询折叠，SQL 语句会在数据源端执行。

---

## 2. 增量加载（Power BI 增量刷新）

### 场景

大表每次刷新只重新读取“刷新期”内的数据，“存档期”内的历史数据只在首次刷新时读取一次，避免每次整表读取。

### 代码

```m
let
    // 增量刷新区间：把日期/时间参数转成 yyyy-MM-dd 文本
    StartDateText = Date.ToText(Date.From(RangeStart), "yyyy-MM-dd"),
    EndDateText = Date.ToText(Date.From(RangeEnd), "yyyy-MM-dd"),
    源 = Odbc.Query(DBConnection, "
SELECT
    order_id,          -- 订单号
    data_date,         -- 数据日期，增量刷新依据列
    net_pay_amt        -- 实付金额
FROM dwd_order
WHERE data_date >= '" & StartDateText & "'      -- 含起点
  AND data_date <  '" & EndDateText & "'        -- 不含终点
"),
    更改的类型 = Table.TransformColumnTypes(源, {{"data_date", type date}}),
    // 增量刷新策略要求存在这一步：按参数筛选，条件与 SQL 中的 WHERE 一致
    筛选的行 = Table.SelectRows(
        更改的类型,
        each [data_date] >= Date.From(RangeStart) and [data_date] < Date.From(RangeEnd)
    )
in
    筛选的行
```

### 配置要点

- **参数**：名称固定为 `RangeStart`、`RangeEnd`，区分大小写，类型选“日期/时间”。当前值填固定的日期范围即可，不要改成动态公式：多行表达式后接 meta 的写法在公式栏会报“应为令牌 Literal”。
- **当前值只影响 Desktop**：本机加载的数据范围由当前值决定。Service 上的刷新范围由存档期和刷新期决定，每次刷新时由 Service 自动代入参数，刷新范围每天自动向前滚动。
- **取数写法**：时间条件直接写进 SQL 文本，用左闭右开区间（`>=` 起点、`<` 终点），数据库端必定生效。同时保留一步 `Table.SelectRows`，增量刷新策略要求这一步存在，没有它“增量刷新此表”开关是灰色。
- **不能用“小于等于”**：相邻两个分区的范围首尾相接，前一个分区的终点就是后一个分区的起点。改成 `<=` 后交界的那一天会被两个分区各读取一次，造成数据重复。
- **存档期**：按年计算，必须覆盖全部历史数据。填小了会漏掉最早的数据，填大了没有影响。存档期的窗口会随时间向前滚动，超出存档期的数据会从模型中删除。
- **刷新期**：不能超过存档期。按整月划分时，要保证每次刷新都覆盖最近 12 个月，需要填 13 个月（当月加之前的 12 个完整月）；填 12 个月时，每月 1 日刷新只能覆盖到 11 个月前。
- **增量列的类型**：必须是日期/时间类型或整数类型，不能是文本列（如 `202708` 这种财月）。
- **日期为空的记录**：这类记录不属于任何一个时间范围，首次刷新和之后的增量刷新都不会加载。处理方法是新增一列只供增量刷新使用的日期列（如 `dt_key`）：日期不为空时等于原日期，为空时取上个月 1 日。上个月一定在刷新期内，这类记录每次都会重新读取，并且只出现在一个分区中。报表仍然使用原来的日期列，新列在模型中隐藏。

### Service 的刷新行为

- **首次刷新读取全部数据**：发布后 Service 中的模型只有 Desktop 当前加载的数据。首次刷新会按存档期和刷新期建立所有分区，并读取存档期内的全部数据，是耗时最长的一次。之后的刷新只读取刷新期内的数据，计划刷新和手动刷新都按这个规则执行。
- **重新发布后第一次刷新也是全量**：只要重新发布，发布后的第一次刷新都会重新读取存档期内的全部数据。修改报表页面、度量值、取数 SQL 后都需要重新发布。日常有多个改动时合并在一起发布，可以减少全量读取的次数。
- **“设置 → M 参数”页面**：只列出连接和库名等普通参数，不列出 `RangeStart` 和 `RangeEnd`，属于正常情况。
- **刷新时长上限**：Pro 工作区为 2 小时，Premium 容量为 5 小时。
- **历史数据被修改时重新同步**：刷新期以外的历史数据被上游修改后不会自动进入模型。做法是临时把刷新期改成和存档期相同，发布后手动刷新一次，确认刷新成功后把刷新期改回原值，再次发布。刷新过程中不要重新发布，否则这次刷新会被中断。

### 时区

- **三个时钟**：本机的 Power BI Desktop 用本机时间；Power BI Service 用 UTC，比北京时间慢 8 小时；网关机器用网关操作系统的时区。
- **不要用本地时间函数计算刷新范围**：`DateTime.LocalNow()` 在 Service 中返回的是 UTC 时间。
- **计划刷新时间**：尽量避开北京时间每月 1 日的 00:00 到 08:00。这段时间内 Service 按上个月的最后一天计算窗口，窗口起点会比预期早一个月。
- **DAX 中的 TODAY 和 NOW**：在 Service 中同样按 UTC 计算。北京时间 00:00 到 08:00 之间得到的是前一天的日期。
- **SQL 中的当前日期**：由数据库服务器计算，使用数据库服务器的时区。

### 验证方法

- 首次刷新完成后再手动刷新一次，对比两次刷新的耗时。第二次明显比第一次快，说明增量刷新已经生效。
- 核对模型中各表的最小日期和分月行数与数据库是否一致，确认存档期没有漏掉历史数据。

### 查询折叠说明

ODBC 数据源在保存增量刷新策略时，可能提示“无法确定查询是否会折叠”。时间条件已经写在 SQL 文本中，这个提示可以忽略。

如果刷新时报 SQL 语法错误，可能是最后一步筛选被 Power Query 再次翻译成数据库不支持的 SQL。在筛选之前加一步 `Table.Buffer`，让筛选只在本地执行：

```powerquery
    // 先把 SQL 已筛选的结果读入内存，筛选步骤不再翻译成 SQL
    缓存 = Table.Buffer(更改的类型),
    筛选的行 = Table.SelectRows(
        缓存,
        each [data_date] >= Date.From(RangeStart) and [data_date] < Date.From(RangeEnd)
    )
```

---

## 3. 自定义日期维度表

### 场景
创建标准的日期维度表，包含完整的日期层级和属性。

### 代码
```m
let
    StartDate = #date(2020, 1, 1),
    EndDate = #date(2030, 12, 31),
    DateCount = Duration.Days(EndDate - StartDate) + 1,
    DateList = List.Dates(StartDate, DateCount, #duration(1, 0, 0, 0)),
    ToTable = Table.FromList(DateList, Splitter.SplitByNothing(), {"Date"}, null, ExtraValues.Error),
    ChangedType = Table.TransformColumnTypes(ToTable, {{"Date", type date}}),
    
    // 添加日期属性
    AddYear = Table.AddColumn(ChangedType, "Year", each Date.Year([Date]), Int64.Type),
    AddQuarter = Table.AddColumn(AddYear, "Quarter", each Date.QuarterOfYear([Date]), Int64.Type),
    AddMonth = Table.AddColumn(AddQuarter, "MonthNumber", each Date.Month([Date]), Int64.Type),
    AddMonthName = Table.AddColumn(AddMonth, "MonthName", each Date.MonthName([Date]), type text),
    AddMonthShort = Table.AddColumn(AddMonthName, "MonthShort", each Text.Start(Date.MonthName([Date]), 3), type text),
    AddWeekOfYear = Table.AddColumn(AddMonthShort, "WeekOfYear", each Date.WeekOfYear([Date]), Int64.Type),
    AddDayOfWeek = Table.AddColumn(AddWeekOfYear, "DayOfWeek", each Date.DayOfWeek([Date], Day.Monday) + 1, Int64.Type),
    AddDayName = Table.AddColumn(AddDayOfWeek, "DayName", each Date.DayOfWeekName([Date]), type text),
    AddIsWeekend = Table.AddColumn(AddDayName, "IsWeekend", each Date.DayOfWeek([Date], Day.Monday) >= 5, type logical),
    
    // 添加排序和显示列
    AddYearMonth = Table.AddColumn(AddIsWeekend, "YearMonth", each [Year] * 100 + [MonthNumber], Int64.Type),
    AddYearQuarter = Table.AddColumn(AddYearMonth, "YearQuarter", each Text.From([Year]) & "Q" & Text.From([Quarter]), type text),
    AddQuarterLabel = Table.AddColumn(AddYearQuarter, "QuarterLabel", each "Q" & Text.From([Quarter]), type text)
in
    AddQuarterLabel
```

### 查询折叠说明
❌ 计算表不支持查询折叠，但日期维度表通常体积很小，无性能影响。

---

## 4. 动态列透视/逆透视

### 场景
处理列数不固定的数据源（如月份列动态增长）。

### 代码
```m
// 动态逆透视：将所有非固定列逆透视为行
let
    Source = Excel.Workbook(File.Contents(FilePath), null, true),
    Sheet = Source{[Item="Sheet1", Kind="Sheet"]}[Data],
    PromotedHeaders = Table.PromoteHeaders(Sheet, [PromoteAllScalars=true]),
    
    // 定义固定列（不参与逆透视的列）
    FixedColumns = {"Product", "Category", "Region"},
    
    // 动态获取所有其他列并逆透视
    AllColumns = Table.ColumnNames(PromotedHeaders),
    DynamicColumns = List.Difference(AllColumns, FixedColumns),
    Unpivoted = Table.UnpivotOtherColumns(PromotedHeaders, FixedColumns, "Period", "Value")
in
    Unpivoted
```

### 查询折叠说明
⚠️ UnpivotOtherColumns 通常会阻断查询折叠，建议在此步骤之前完成所有可折叠的筛选和转换。

---

## 5. 错误处理与数据质量检查

### 场景
在数据加载过程中捕获和处理错误，确保数据质量。

### 代码
```m
// 安全的类型转换（避免因脏数据导致刷新失败）
let
    Source = ...,
    SafeConvert = Table.TransformColumns(Source, {
        {"Amount", each try Number.From(_) otherwise null, type nullable number},
        {"OrderDate", each try Date.From(_) otherwise null, type nullable date}
    }),
    
    // 移除转换失败的行（或标记为异常）
    RemoveErrors = Table.RemoveRowsWithErrors(SafeConvert),
    
    // 数据质量检查 — 添加验证标记
    AddValidation = Table.AddColumn(RemoveErrors, "IsValid", each 
        [Amount] <> null and [Amount] > 0 and [OrderDate] <> null, 
        type logical
    )
in
    AddValidation
```

### 查询折叠说明
❌ try...otherwise 和自定义函数会阻断查询折叠。建议尽量在数据源端处理数据质量。

---

## 6. 文件夹批量导入

### 场景
从文件夹中批量导入多个同结构的文件（CSV/Excel）。

### 代码
```m
let
    Source = Folder.Files(FolderPath),
    FilteredFiles = Table.SelectRows(Source, each Text.EndsWith([Name], ".csv")),
    
    // 定义文件解析函数
    ParseFile = (fileContent as binary) as table =>
        let
            Content = Csv.Document(fileContent, [Delimiter=",", Encoding=65001]),
            Headers = Table.PromoteHeaders(Content, [PromoteAllScalars=true])
        in
            Headers,
    
    // 批量解析并合并
    AddContent = Table.AddColumn(FilteredFiles, "ParsedData", each ParseFile([Content])),
    Expanded = Table.ExpandTableColumn(AddContent, "ParsedData", 
        Table.ColumnNames(AddContent{0}[ParsedData])),
    
    // 清理辅助列
    RemovedColumns = Table.RemoveColumns(Expanded, {"Content", "Name", "Extension", "Date accessed", "Date modified", "Date created", "Attributes", "Folder Path"})
in
    RemovedColumns
```

### 查询折叠说明
❌ 文件夹查询不支持查询折叠，但可以通过筛选文件名/日期减少处理的文件数量。

---

## 7. 数据源表的增量更新方式（SQL）

### 场景

数仓分层表（ODS → DWD → DWS）的日常调度，每次只处理一部分数据。四种方式的区别在于怎么处理“已经写入目标表、后来在源端被修改或被删除”的行。

### 四种方式

| 方式 | 做法 | 源端数据被修改 | 源端数据被删除 | 任务重跑 | 每次写入量 | 典型场景 |
| --- | --- | --- | --- | --- | --- | --- |
| ① 按范围重刷（先删后插） | 删除一段时间的旧数据，再整段重新写入 | 能纠正 | 能纠正 | 结果一致 | 整个回刷窗口 | 按日期分区的明细表 |
| ② 主键 Upsert | 按主键判断，已存在就覆盖，不存在就新增 | 能纠正 | 不能，需删除标记或 CDC | 结果一致 | 仅变化的行 | 订单等状态会变化的表 |
| ③ 仅追加（Append） | 只把水位之后的新数据插入目标表 | 不能纠正 | 不能纠正 | 可能重复或漏数 | 仅新增的行 | 日志、埋点等只增不改的流水 |
| ④ MERGE INTO | 一条语句完成更新、新增、删除 | 能纠正 | 能，需源端带删除标记 | 结果一致 | 仅变化的行 | 维表同步、CDC 数据落地 |

### 选型规则

- **按范围重刷**：删除和插入的条件必须一致，通常把回刷窗口的起止日期定义成同一个调度参数。窗口必须覆盖数据最晚可能发生变化的时间。
- **主键 Upsert**：必须按“更新时间”而不是“创建时间”取增量，才能同时拿到新增的行和被修改的行。覆盖是整行覆盖，新数据里为空的列不会保留旧值。StarRocks 主键模型的 `INSERT INTO` 本身就是 Upsert 语义。
- **仅追加**：只适用于不会修改、不会删除的数据。水位与数据写入必须保持一致：写入成功但水位没推进，重跑会重复写入；水位推进但数据没写成功，会漏数据。水位依据选只增不减、与写入顺序一致的字段，自增 ID 优于事件时间。
- **MERGE INTO**：分支按从上到下的顺序判断，一行数据只命中第一个满足条件的分支，带附加条件的分支要写在前面。删除依赖来源表的操作类型字段（如 `op`，I 为新增、U 为修改、D 为删除）。各引擎语法有差异，使用前确认集群版本是否支持。

### 与 Power BI 增量刷新的关系

Power BI 导入模式的增量刷新属于方式①：按 `RangeStart` / `RangeEnd` 对应的分区做整段替换。作为数据源的 SQL 表只需要能按时间范围重新查询，不要求有主键。表本身的 SQL 增量更新方式与 Power BI 的增量刷新是两个独立的环节，可以分别选择。
