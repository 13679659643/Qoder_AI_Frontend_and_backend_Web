# RL E2E Customer Dashboard 增量刷新方案

> 适用看板：RL E2E Customer Dashboard
> 适用对象：第一次配置增量刷新的同学，按本文顺序从上往下做即可
> 涉及的三张大表：

| 序号 | 表                                        | 粒度                               | 时间列（增量刷新依据）        |
| ---- | ----------------------------------------- | ---------------------------------- | ----------------------------- |
| 1    | `indep_rl_ads.a03_e2e_customer_data_m`  | 财月 × 用户 × 平台 × 店铺       | `data_date`（财月日期）     |
| 2    | `indep_rl_dw.t05_customer_order_data_d` | 日 × 用户 × 平台 × 店铺 × 商品 | `dt`（数据日期）            |
| 3    | `indep_rl_dw.t05_customer_info`         | 用户                               | `register_date`（注册日期） |

> 现有取数逻辑见 `RL E2E Customer Dashboard/维度复用/` 下的 `a03_e2e_customer_data_m.sql`、`t05_customer_order_data_d.sql`、`t05_customer_info.sql`；字段含义见 `RL E2E Customer Dashboard/参考文件/` 下的两份数据字典。本文只在这三段 SQL 上增加时间范围条件，不改任何字段和口径。

---

## 配置一览

| 步骤 | 在哪里做                       | 做什么                                                                         |
| ---- | ------------------------------ | ------------------------------------------------------------------------------ |
| 0    | 数据库客户端                   | 执行 3 条检查 SQL，确认时间列的取值情况                                        |
| 1    | Power BI Desktop → 转换数据   | 新建`RangeStart`、`RangeEnd` 两个参数（类型为日期/时间，当前值填固定日期） |
| 2    | Power BI Desktop → 高级编辑器 | 三张表的 SQL 中加入时间范围条件，并保留一步参数筛选                            |
| 3    | Power BI Desktop → 表视图     | 右键表 → 增量刷新，设置"存档期"和"刷新期"                                     |
| 4    | Power BI Service               | 发布，完成首次刷新（最慢的一次）                                               |
| 5    | Power BI Service               | 配置网关映射和计划刷新（时间尽量避开每月 1 日的北京时间 00:00 到 08:00）                            |

三张表的策略设置（存档期覆盖全部历史；刷新期包含当月）：

| 表                        | 存档数据起始时间 | 增量刷新数据起始时间 | 仅刷新完整天数 |
| ------------------------- | ---------------- | -------------------- | -------------- |
| a03_e2e_customer_data_m   | 10 年            | 13 个月              | 不勾选         |
| t05_customer_order_data_d | 10 年            | 13 个月              | 不勾选         |
| t05_customer_info         | 10 年            | 2 个月               | 不勾选         |

> a03 和订单日表的刷新期填 13 个月，即当月和之前的 12 个完整月，保证每次刷新都覆盖最近 12 个月。会员表按注册日期划分，注册日期不会变化，刷新期填 2 个月即可。刷新期以前的历史数据属于存档期，只在首次刷新时读取一次。存档期的年数按数据库中最早的数据日期确定，见第十节。

---

## 一、增量刷新的原理

### 1.1 现在的问题

目前三张表每次刷新都是整表读取。表越大，刷新越慢，超过 Power BI 的刷新时长上限就会失败。

### 1.2 增量刷新做了什么

配置后，Power BI 服务会把一张表按时间切成若干段，每一段叫做一个分区（partition）：

- **刷新期内的分区**：每次刷新都重新读取，保证最新数据进模型。
- **存档期内的历史分区**：只读取一次，之后的刷新不再碰它。
- **超出存档期的分区**：自动从模型中删除。

存档期是"从当前时间往前算"的一段，窗口会随时间不断向前滚动，早于窗口起点的数据会从模型中删除。所以存档期要设置得足够长，把数据库中的全部历史数据都包含进去。

```
时间轴（存档期覆盖全部历史，a03 和订单日表刷新期 13 个月）

  存档期：读取一次，之后的刷新不再读取        刷新期：每次重新读取（13 个月）
  ┌──────────────────────────────────────┬────────────────────────────┐
  2021 年  2022 年  ...  2025 年 12 月     2026 年 1 月  ...  当月    现在
  └──────────────────────────────────────┴────────────────────────────┘
```

### 1.3 四个概念

| 概念                           | 说明                                                                                                                                                              |
| ------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `RangeStart` / `RangeEnd`  | 两个 Power Query 参数，名称固定、区分大小写。在 Desktop 里，它们的"当前值"决定本机加载多少数据；发布到 Service 后，每次刷新时由服务按分区自动代入，不再使用当前值 |
| 存档期（存档数据起始时间）     | 模型总共保留多长时间的数据，本方案设置为覆盖全部历史                                                                                                              |
| 刷新期（增量刷新数据起始时间） | 每次刷新重新读取多长时间的数据，不能超过存档期。a03 和订单日表设置为 13 个月，会员表设置为 2 个月                                                                 |
| 折叠（Query Folding）          | Power Query 把筛选条件翻译成 SQL 交给数据库执行。条件必须下推到数据库，否则每次刷新仍然整表读取                                                                   |

本文的做法是把时间条件直接写进 SQL 文本（数据库端必定生效），同时保留一步基于参数的筛选（增量刷新策略要求这一步存在）。

### 1.4 增量刷新的完整流程

```
            ┌──────────────────────────────┐
            │ Desktop 中配置                │
            │ 参数、取数条件、刷新策略       │
            └──────────────┬───────────────┘
                           │
                           ▼
            ┌──────────────────────────────┐
            │ 发布到 Service                │
            │ 模型里只有本地加载的数据       │
            └──────────────┬───────────────┘
                           │
                           ▼
            ┌──────────────────────────────┐
            │ 是发布后的第一次刷新吗         │
            │ 按月划分的分区是否已有数据     │
            └───────┬──────────────┬───────┘
                是  │              │  否
                    ▼              ▼
  ┌───────────────────────┐   ┌───────────────────────┐
  │ 首次刷新：读取全部      │   │ 之后的刷新：只读增量    │
  │ 读取存档期内的全部数据， │   │ 只重新读取刷新期内的    │
  │ 建立所有分区            │   │ 分区，并替换其旧数据    │
  └───────────┬───────────┘   └───────────┬───────────┘
              │                           │
              └─────────────┬─────────────┘
                            ▼
            ┌──────────────────────────────┐
            │ 等待下一次刷新                │ ◄──── 计划刷新或手动刷新
            └──────────────────────────────┘        再次触发判断
```

各步骤的说明：

| 步骤 | 内容 |
|---|---|
| 1. Desktop 中配置 | 新建 `RangeStart`、`RangeEnd` 参数，在取数 SQL 中加入时间条件，设置存档期和刷新期 |
| 2. 发布到 Service | 模型被发布到 Service，此时模型里只有本地加载的数据 |
| 3. 判断是否为第一次刷新 | Service 检查按月划分的分区中是否已有数据。重新发布后的第一次刷新也属于这种情况 |
| 4. 首次刷新 | 建立所有分区，读取存档期内的全部数据，这一步耗时最长 |
| 5. 之后的刷新 | 只重新读取刷新期内的分区，并替换这些分区的旧数据；刷新期以外的历史分区不会被读取 |
| 6. 等待下一次刷新 | 计划刷新或手动刷新会再次触发流程，重新判断 |

三张表在"之后的刷新"中重新读取的范围：

| 表 | 刷新期 |
|---|---|
| `a03_e2e_customer_data_m` | 当月和之前的 12 个完整月 |
| `t05_customer_order_data_d` | 当月和之前的 12 个完整月 |
| `t05_customer_info` | 当月和上个月 |

---

## 二、动手前的检查（在数据库客户端执行）

三条 SQL 都是只读查询，用来确认时间列的实际取值。

### 2.1 a03 表：确认 dt 与 data_date 的对应关系

```sql
-- 检查 a03 表：财月日期(data_date)的取值和每个月的行数
-- data_date 是精确到天的日期，dt 不参与增量刷新
-- 预期：data_date 为 yyyy-MM-dd 格式，每个月一个值；行数用于第九节核对
SELECT
    data_date,
    COUNT(*)           AS row_cnt
FROM indep_rl_ads.a03_e2e_customer_data_m
GROUP BY data_date
ORDER BY data_date DESC
LIMIT 30;
```

结果中最新一个月的日期应与上游最新产出的财月一致。

### 2.2 订单日表：确认 dt 的格式和最近分区

```sql
-- 检查订单日表：最近 15 个分区的日期和行数
-- 预期：dt 为 yyyy-MM-dd 格式，且最新分区日期符合上游产出节奏
SELECT
    dt,
    COUNT(*) AS row_cnt
FROM indep_rl_dw.t05_customer_order_data_d
GROUP BY dt
ORDER BY dt DESC
LIMIT 15;
```

### 2.3 会员表：确认 register_date 的格式和空值

```sql
-- 检查会员表：注册日期的格式、空值数量
-- 预期：min/max 为 yyyy-MM-dd 格式；empty_cnt 为 0 或很小
SELECT
    MIN(register_date)                                             AS min_register_date,
    MAX(register_date)                                             AS max_register_date,
    SUM(IF(register_date IS NULL OR register_date = '', 1, 0))     AS empty_cnt
FROM indep_rl_dw.t05_customer_info;
```

> `register_date` 为空的行按原来的写法会被时间条件排除。本方案增加了 `register_date_key` 列来加载这类行，见 4.5 节。`empty_cnt` 是这类行的数量。

### 2.4 三张表的最早数据日期（用于确定存档期）

```sql
-- 检查三张表各自的最早数据日期，存档期的年数按最早的那个日期确定
SELECT 'a03' AS table_name, MIN(data_date) AS min_date FROM indep_rl_ads.a03_e2e_customer_data_m
UNION ALL
SELECT 'order_d', MIN(dt) FROM indep_rl_dw.t05_customer_order_data_d
UNION ALL
SELECT 'customer_info', MIN(register_date) FROM indep_rl_dw.t05_customer_info;
```

---

## 三、第一步：新建 RangeStart 和 RangeEnd 参数

### 3.1 操作步骤

1. 打开 pbix 文件，点击 **主页 → 转换数据**，进入 Power Query 编辑器。
2. 点击 **主页 → 管理参数 → 新建参数**。
3. 按下表填写第一个参数，点击确定。

| 字段     | RangeStart              | RangeEnd                |
| -------- | ----------------------- | ----------------------- |
| 名称     | `RangeStart`          | `RangeEnd`            |
| 类型     | 日期/时间               | 日期/时间               |
| 建议的值 | 任意值                  | 任意值                  |
| 当前值   | `2025-07-01 00:00:00` | `2028-01-01 00:00:00` |

4. 选中 `RangeEnd`，点击 **编辑参数**，按上表填写，点击确定。
5. 两个参数的公式栏保持"新建参数"自动生成的内容（`#datetime(2025, 7, 1, 0, 0, 0) meta [...]`），不要修改。

### 3.2 当前值为什么填固定日期就可以

当前值只决定 Desktop 本机加载哪些数据，和 Service 上的刷新范围无关。

| 环境    | 加载哪些数据                                                                                                             |
| ------- | ------------------------------------------------------------------------------------------------------------------------ |
| Desktop | 由`RangeStart`、`RangeEnd` 的当前值决定                                                                              |
| Service | 由第三步设置的存档期和刷新期决定。每次刷新时，Service 按"当天的日期"计算范围并自动代入参数，所以刷新范围每天自动向前滚动 |

因此当前值填任意一个日期范围都可以，不需要写成动态公式。

### 3.3 类型说明

类型选择"日期/时间"，格式为 `2027-01-01 00:00:00` 这种形式。

## 四、第二步：改写三张表的取数逻辑

操作方式相同：在 Power Query 编辑器中选中表，点击 **主页 → 高级编辑器**，用下面的代码整体替换。

三段代码结构一致，每段都做三件事：

1. 把 `RangeStart`、`RangeEnd` 转成 `yyyy-MM-dd` 文本。
2. 把这两个文本拼进 SQL 的 WHERE 条件，左闭右开区间：`>= 起点` 且 `< 终点`。
3. 保留一步 `Table.SelectRows`，条件与 SQL 中的 WHERE 完全相同。

> **连接参数**：代码使用 pbix 文件中已有的参数 `DBConnection`（连接串）、`ADS`（库名 indep_rl_ads）、`DW`（库名 indep_rl_dw），和文件内其它查询保持一致。切换环境时按《PBI迁移手册》修改这些参数的值即可，不需要逐条修改 SQL。

> **列清单**：代码中的列与 `维度复用` 目录下的 SQL 一致。如果 pbix 当前的查询里还有别的列（例如 Member 口径中提到的 `member_pay_amt`、`member_net_pay_amt`），保留这些列，只需要增加 WHERE 条件。

### 4.1 a03_e2e_customer_data_m

```powerquery
let
    // 增量刷新区间：把日期/时间参数转成 yyyy-MM-dd 文本
    StartDateText = Date.ToText(Date.From(RangeStart), "yyyy-MM-dd"),
    EndDateText = Date.ToText(Date.From(RangeEnd), "yyyy-MM-dd"),
    源 = Odbc.Query(DBConnection, "
-- 增量抽取：只读取 data_date 落在 [RangeStart, RangeEnd) 区间内的财月数据
SELECT
    etl_time,                                  -- etl时间
    dt,                                        -- 数据日期
    data_date,                                 -- 数据月份（财月日期）
    data_month,                                -- 数据月份，格式 YYYYMM
    data_month_name,                           -- 数据月份名称
    data_quarter,                              -- 数据季度
    data_quarter_name,                         -- 数据季度名称
    data_year,                                 -- 数据年份
    data_year_name,                            -- 数据年份名称
    user_id               AS user_id_origin,   -- 用户id（原始值）
    MD5(user_id)          AS user_id,          -- 用户id（MD5）
    user_name,                                 -- 用户名
    platform,                                  -- 平台
    register_date,                             -- 注册日期
    is_employee,                               -- 是否员工
    is_member,                                 -- 是否会员
    customer_type,                             -- 用户类型
    shop_info_id,                              -- 店铺唯一键
    shop_id,                                   -- 店铺ID
    shop_name,                                 -- 店铺名称
    shop_name_en,                              -- 店铺英文名称
    shop_code,                                 -- 店铺code
    pay_amt,                                   -- 购买金额（demand sales）
    pay_order_cnt,                             -- 购买订单数
    pay_qty,                                   -- 购买商品数量
    net_pay_amt,                               -- net购买金额
    net_pay_order_cnt,                         -- net购买订单数
    net_pay_qty,                               -- net购买商品数量
    last_12m_net_pay_amt,                      -- 过去12个月net购买金额
    last_12m_net_pay_order_cnt,                -- 过去12个月net购买订单数
    last_12m_net_pay_qty,                      -- 过去12个月net购买商品数量
    last_period_customer_tier,                 -- 上个周期vic等级
    is_last_period_vic,                        -- 是否是上个周期vic
    last_24m_12m_net_pay_amt,                  -- 过去24~12个月net购买金额
    last_24m_12m_net_pay_order_cnt,            -- 过去24~12个月net购买订单数
    last_24m_12m_net_pay_qty,                  -- 过去24~12个月net购买商品数量
    is_vic,                                    -- 是否是vic
    customer_tier,                             -- 用户等级
    is_new_vic,                                -- 是否是new vic
    is_direct_vic,                             -- 是否是direct vic
    is_upgrade_vic,                            -- 是否是upgrade vic
    is_retention_vic,                          -- 是否是retention vic
    lp_12m_pay_amt,                            -- 前12个月购买金额
    lp_12m_pay_order_cnt,                      -- 前12个月购买订单数
    lp_12m_pay_qty,                            -- 前12个月购买商品数量
    lp_12m_net_pay_amt,                        -- 前12个月net购买金额
    lp_12m_net_pay_order_cnt,                  -- 前12个月net购买订单数
    lp_12m_net_pay_qty,                        -- 前12个月net购买商品数量
    last_fy_net_pay_amt,                       -- 上个财年net购买金额
    last_fy_net_pay_order_cnt,                 -- 上个财年net购买订单数
    last_fy_net_pay_qty,                       -- 上个财年net购买商品数量
    last_fy_last_order_month,                  -- 上个财年最后购买月份
    last_fy_last_order_month_type,             -- 上个财年最后购买月份分类
    is_fy_vic,                                 -- 是否是上个财年vic
    is_fy_retention_vic                        -- 是否是上个财年retention vic
FROM " & ADS & ".a03_e2e_customer_data_m
WHERE data_date >= '" & StartDateText & "'      -- 含起点
  AND data_date <  '" & EndDateText & "'       -- 不含终点
"),
    更改的类型 = Table.TransformColumnTypes(源, {{"data_date", type date}, {"register_date", type date}}),
    // 增量刷新策略要求存在这一步：按参数筛选，条件与 SQL 中的 WHERE 一致
    筛选的行 = Table.SelectRows(
        更改的类型,
        each [data_date] >= Date.From(RangeStart) and [data_date] < Date.From(RangeEnd)
    )
in
    筛选的行
```

### 4.2 t05_customer_order_data_d

```powerquery
let
    // 增量刷新区间：把日期/时间参数转成 yyyy-MM-dd 文本
    StartDateText = Date.ToText(Date.From(RangeStart), "yyyy-MM-dd"),
    EndDateText = Date.ToText(Date.From(RangeEnd), "yyyy-MM-dd"),
    源 = Odbc.Query(DBConnection, "
-- 增量抽取：只读取 dt 落在 [RangeStart, RangeEnd) 区间内的日粒度数据
SELECT
    `etl_time`,                        -- etl时间
    `dt`,                              -- 数据日期
    -- 增量刷新用的日期列：dt 为空时取上个月 1 日，这类记录每次刷新都会重新读取
    IF(COALESCE(`dt`, '') = '', DATE_FORMAT(DATE_SUB(CURRENT_DATE(), INTERVAL 1 MONTH), '%Y-%m-01'), `dt`) AS dt_key,
    `user_id`       AS `user_id_origin`,-- 用户id（原始值）
    MD5(`user_id`)  AS `user_id`,      -- 用户id（MD5）
    `user_name`,                       -- 用户名
    `platform`,                        -- 平台
    `shop_info_id`,                    -- 店铺唯一键
    `shop_id`,                         -- 店铺ID
    `shop_name`,                       -- 店铺名称
    `shop_code`,                       -- 店铺code
    `product_id`,                      -- 商品推广主体ID
    `product_name`,                    -- 商品推广主体名称
    `product_img_url`,                 -- 商品图片
    `framework`,                       -- framework
    `brand`,                           -- 品牌名称
    `gender`,                          -- 性别
    `season`,                          -- season
    `category`,                        -- category
    `category_summary`,                -- 品类归纳
    `is_member`,                       -- 是否会员
    `register_time`,                   -- 会员注册日期
    `pay_amt`,                         -- 购买金额
    `pay_order_cnt`,                   -- 购买订单数
    `pay_qty`,                         -- 购买商品数量
    `net_pay_amt`,                     -- net购买金额
    `net_pay_order_cnt`,               -- net购买订单数
    `net_pay_qty`,                     -- net购买商品数量
    `return_amt`,                      -- 退款金额
    `return_order_cnt`,                -- 退款订单数
    `return_qty`,                      -- 退款商品数量
    `cancel_amt`,                      -- 取消金额
    `cancel_order_cnt`,                -- 取消订单数
    `cancel_qty`,                      -- 取消商品数量
    STR_TO_DATE(register_time, '%Y-%m-%d') AS register_date   -- 注册日期
FROM `" & DW & "`.`t05_customer_order_data_d`
WHERE dt_key >= '" & StartDateText & "' -- 含起点（dt 为空的记录按 dt_key 判断）
  AND dt_key <  '" & EndDateText & "'  -- 不含终点
"),
    更改的类型 = Table.TransformColumnTypes(源, {{"dt", type date}, {"dt_key", type date}}),
    // 增量刷新策略要求存在这一步：按参数筛选，条件与 SQL 中的 WHERE 一致
    筛选的行 = Table.SelectRows(
        更改的类型,
        each [dt_key] >= Date.From(RangeStart) and [dt_key] < Date.From(RangeEnd)
    )
in
    筛选的行
```

> 时间条件写在 `dt_key` 上。`dt_key` 是对 `dt` 做了空值处理后的列，处理方法见 4.5 节。

### 4.3 t05_customer_info

```powerquery
let
    // 增量刷新区间：把日期/时间参数转成 yyyy-MM-dd 文本
    StartDateText = Date.ToText(Date.From(RangeStart), "yyyy-MM-dd"),
    EndDateText = Date.ToText(Date.From(RangeEnd), "yyyy-MM-dd"),
    源 = Odbc.Query(DBConnection, "
-- 增量抽取：只读取 register_date 落在 [RangeStart, RangeEnd) 区间内的会员
SELECT
    `etl_time`,                        -- etl时间
    `user_id`       AS `user_id_origin`,-- 用户id（原始值）
    MD5(`user_id`)  AS `user_id`,      -- 用户id（MD5）
    `user_name`,                       -- 用户名
    `customer_id`,                     -- 客户id
    `member_id`,                       -- 会员id
    `mobile`,                          -- 手机号
    `customer_tier`,                   -- 用户等级
    `gender`,                          -- 性别
    `is_employee`,                     -- 是否员工
    `platform`,                        -- 平台
    `shop_info_id`,                    -- 店铺唯一键
    `shop_id`,                         -- 店铺ID
    `shop_name`,                       -- 店铺名称
    `shop_name_en`,                    -- 店铺英文名称
    `shop_code`,                       -- 店铺code
    `create_date`,                     -- 创建日期
    `create_time`,                     -- 创建时间
    `register_date`,                   -- 注册日期
    -- 增量刷新用的日期列：注册日期为空时取上个月 1 日，这类记录每次刷新都会重新读取
    IF(COALESCE(`register_date`, '') = '', DATE_FORMAT(DATE_SUB(CURRENT_DATE(), INTERVAL 1 MONTH), '%Y-%m-01'), `register_date`) AS register_date_key,
    `register_time`,                   -- 注册时间
    `first_login_channel`,             -- 首次登录渠道
    `last_login_channel`,              -- 最近登录渠道
    `first_pay_date`,                  -- 首次购买日期
    `last_pay_date`,                   -- 最近购买日期
    `nearly_7_pay_amt`,                -- 近7天购买金额
    `nearly_7_order_cnt`,              -- 近7天订单数
    `nearly_7_pay_qty`,                -- 近7天购买商品数量
    `nearly_15_pay_amt`,               -- 近15天购买金额
    `nearly_15_order_cnt`,             -- 近15天订单数
    `nearly_15_pay_qty`,               -- 近15天购买商品数量
    `nearly_30_pay_amt`,               -- 近30天购买金额
    `nearly_30_order_cnt`,             -- 近30天订单数
    `nearly_30_pay_qty`,               -- 近30天购买商品数量
    `nearly_60_pay_amt`,               -- 近60天购买金额
    `nearly_60_order_cnt`,             -- 近60天订单数
    `nearly_60_pay_qty`,               -- 近60天购买商品数量
    `nearly_90_pay_amt`,               -- 近90天购买金额
    `nearly_90_order_cnt`,             -- 近90天订单数
    `nearly_90_pay_qty`,               -- 近90天购买商品数量
    `nearly_180_pay_amt`,              -- 近180天购买金额
    `nearly_180_order_cnt`,            -- 近180天订单数
    `nearly_180_pay_qty`,              -- 近180天购买商品数量
    `nearly_365_pay_amt`,              -- 近365天购买金额
    `nearly_365_order_cnt`,            -- 近365天订单数
    `nearly_365_pay_qty`,              -- 近365天购买商品数量
    `total_pay_amt`,                   -- 累计购买金额
    `total_pay_order_cnt`,             -- 累计订单数
    `total_pay_qty`,                   -- 累计购买商品数量
    `total_return_amt`,                -- 累计退款金额
    `total_return_order_cnt`,          -- 累计退款订单数
    `total_return_qty`,                -- 累计退款商品数量
    `total_cancel_amt`,                -- 累计取消金额
    `total_cancel_order_cnt`,          -- 累计取消订单数
    `total_cancel_qty`                  -- 累计取消商品数量
FROM `" & DW & "`.`t05_customer_info`
WHERE register_date_key >= '" & StartDateText & "'   -- 含起点（注册日期为空的记录按 register_date_key 判断）
  AND register_date_key <  '" & EndDateText & "'    -- 不含终点
"),
    更改的类型 = Table.TransformColumnTypes(源, {{"register_date", type date}, {"register_date_key", type date}}),
    // 增量刷新策略要求存在这一步：按参数筛选，条件与 SQL 中的 WHERE 一致
    筛选的行 = Table.SelectRows(
        更改的类型,
        each [register_date_key] >= Date.From(RangeStart) and [register_date_key] < Date.From(RangeEnd)
    )
in
    筛选的行
```

> 这张表没有 `dt` 分区列，按 `register_date` 做增量。注册日期不会变化，所以刷新期以前的历史分区读取一次之后不需要再刷新，每次刷新只重新读取当月和上个月注册的会员。

### 4.4 确认条件已下推到数据库

三张表都做一遍：

1. 在 Power Query 编辑器中选中表，在右侧"查询设置 → 应用的步骤"中右键最后一步 **筛选的行**。
2. 如果菜单中的 **查看本机查询** 可以点击，打开后应能看到带有 `data_date >= ...`（或 `dt >= ...`、`register_date >= ...`）条件的 SQL。
3. 如果 **查看本机查询** 是灰色，不代表条件没生效：时间条件已经写在 SQL 文本里，数据库收到的 SQL 本身就带着 WHERE 条件。最终以第九节的行数核对为准。

### 4.5 日期为空的记录如何处理

订单日表的 `dt` 和会员表的 `register_date` 存在空值。增量刷新按日期划分时间范围，日期为空的记录不属于任何范围，按原来的写法在首次刷新和之后的增量刷新中都不会加载。

处理方法是增加一列只供增量刷新使用的日期列，订单日表为 `dt_key`，会员表为 `register_date_key`：

- 日期不为空的记录，这一列的值等于原日期。
- 日期为空的记录，这一列的值取上个月 1 日。上个月一定在刷新期内，所以这类记录每次刷新都会重新读取，并且只会出现在一个分区中，不会重复。
- 报表中仍然使用原来的 `dt` 和 `register_date`，这两列对空值记录仍为空，与之前整表加载时的结果一致。

增量刷新策略中选择的日期列也要换成新列：订单日表选 `dt_key`，会员表选 `register_date_key`。新列不用于报表，可以在模型中隐藏。

a03 表按 `data_date` 做增量，行数已经与数据库一致，不需要处理。

查询速度：2026-12-16 在数据库中对比过订单日表的两种写法（条件直接写在 `dt` 上、条件写在 `dt_key` 上，范围为一个月），耗时没有明显差别，可以按 `dt_key` 的写法使用。

---

## 五、第三步：在 Desktop 中设置增量刷新策略

### 5.1 操作步骤

1. 点击 **主页 → 关闭并应用**，等待数据加载完成。
2. 切换到左侧 **表视图**。
3. 在 **数据** 窗格中右键表 → **增量刷新**。
4. 在弹出的窗口中按下面的说明设置。

### 5.2 每一项怎么填

| 界面项目                                          | 填写内容                                    | 说明                                           |
| ------------------------------------------------- | ------------------------------------------- | ---------------------------------------------- |
| 选择表                                            | 当前要设置的表                              | 确认表名无误                                   |
| 增量刷新此表                                      | 开                                          | 如果开关是灰色，见第十一节问题 1               |
| 存档数据起始时间                                  | 覆盖全部历史的年数，例如 10，单位选"年"     | 模型保留全部历史数据，年数的确定方法见下方说明 |
| 增量刷新数据起始时间                              | a03 和订单日表填 13，会员表填 2，单位选"月" | 每次刷新重新读取刷新期内的数据，见第十节       |
| 筛选时间范围时选择的日期列                        | a03 选 `data_date`，订单日表选 `dt_key`，会员表选 `register_date_key` | 日期为空的记录按新列参与刷新，见 4.5 节 |
| 使用 DirectQuery 实时获取最新数据（仅限 Premium） | 不勾选                                      | 本方案只使用导入模式                           |
| 仅刷新完整天数                                    | 不勾选                                      | 刷新期是按月计算的，不需要按天截断             |
| 检测数据更改                                      | 不勾选                                      | 仅 Premium 容量支持，本方案不需要              |

存档期的年数：按第二节 2.4 查到的最早数据日期，填一个明显大于数据历史的年数（例如 10 年）。填小了会漏掉最早几年的数据，填大了没有影响。
6. 三张表各做一遍。
7. 保存 pbix 文件。

### 5.3 保存时可能出现的提示

如果弹出"无法确定查询是否会折叠"之类的提示，属于正常现象：增量刷新功能无法自动验证 ODBC 数据源的折叠情况。由于时间条件已经直接写在 SQL 文本中，这个提示可以忽略，继续保存。

### 5.4 Desktop 里的数据和 Service 里的数据不一样

| 环境    | 加载哪些数据                                                                                                        |
| ------- | ------------------------------------------------------------------------------------------------------------------- |
| Desktop | 由`RangeStart`、`RangeEnd` 的当前值决定，当前值是固定的日期。本地开发需要多大范围的数据，就把当前值设成多大范围 |
| Service | 由策略中的存档期和刷新期决定，参数的当前值不生效                                                                    |

当前值的终点当天不包含在内。例如终点填 `2027-12-31 00:00:00`，加载到 2027-12-30 为止；要包含 2027-12-31，终点填 `2028-01-01 00:00:00`。

---

## 六、第四步：发布并完成首次刷新

### 6.1 发布

按《PBI迁移手册》操作：

1. 把 pbix 文件上传到开发机（手册第 3 步）。
2. 打开文件，确认连接串指向目标环境（手册第 4、5、9 步）。
3. 保存并发布到对应环境的工作区（手册第 7、8 步）。

### 6.2 网关

- 三张表的连接串和文件内其它查询相同，所以它们会使用同一个网关数据源，不需要新建。
- 如果这次修改了连接串，需要在网关上新增对应的数据源，并在语义模型设置中把凭据映射到这个网关数据源（手册第 10 步）。
- 网关机器上需要安装 64 位的 MySQL ODBC 驱动；使用 DSN 方式连接时，网关机器上需要有同名的系统 DSN。

### 6.3 首次刷新

发布不会自动触发刷新。发布后，Service 中的模型里只有 Desktop 当前加载的那部分数据（由参数当前值决定），不是完整数据。

1. 在 Service 中打开语义模型 → **设置 → 刷新**（或语义模型的"更多"菜单 → **立即刷新**），手动刷新一次。发布后不需要停止任何操作，直接刷新即可。
2. 首次刷新会读取存档期内的全部数据并建立所有分区，是耗时最长的一次。之后每次刷新只重新读取刷新期内的数据，刷新期以外的历史分区不再读取。
3. 刷新时长上限：Pro 工作区为 2 小时，Premium 容量为 5 小时。如果首次刷新超时，见第十一节问题 3。

### 6.4 历史数据被修改时如何重新同步

每次刷新只重新读取刷新期内的数据。如果上游修改了刷新期以外的历史数据（例如上游重刷了历史数据，或者补录了注册日期较早的会员），修改不会自动进入模型，需要让看板完整地重新读取一次，有两种做法。

**做法一：在 Desktop 中修改刷新期（所有许可证都可以用）**

1. 在 Desktop 中打开增量刷新窗口，把三张表的 **增量刷新数据起始时间** 临时改成和存档期相同（例如存档期是 10 年，刷新期也填 10 年，单位选"年"）。
2. 发布到 Service，手动刷新一次。这次刷新会重新读取存档期内的全部数据，效果等同于全量同步。在 Service 的刷新历史中看到这次刷新的状态为成功之后，再进行下一步。刷新过程中不要重新发布，否则这次刷新会被中断，需要重新开始。
3. 把三张表的 **增量刷新数据起始时间** 改回原来的值（a03 和订单日表 13 个月，会员表 2 个月），再次发布。
4. 手动刷新一次，然后按第九节核对最大日期、最小日期和分月行数。

**做法二：用 SQL Server Management Studio（仅 Premium 容量或 Premium Per User 可用）**

SQL Server Management Studio（简称 SSMS）是微软的数据库管理工具，可以连接 Power BI Service 上的语义模型，在不重新发布的情况下直接对表执行完整刷新。

1. 在 Service 中打开语义模型的 **设置**，复制服务器地址，形如 `powerbi://api.powerbi.com/v1.0/myorg/工作区名称`。
2. 打开 SSMS，服务器类型选择 **Analysis Services**，服务器名称粘贴上面的地址，用 Power BI 账号登录。
3. 展开数据库，右键单击需要重新同步的表 → **处理表** → **确定**。对三张表分别执行一次。

---

## 七、第五步：配置计划刷新

1. 语义模型 → **设置 → 刷新**，打开计划刷新开关。

Service 的设置中没有单独的"增量刷新"选项，不需要在 Service 中再开启。增量刷新策略随 pbix 文件一起发布到 Service，之后计划刷新和手动刷新都会自动按这个策略执行。

2. 刷新时间选在两个时间点之后：
   - 上游 ETL 产出完成之后；
   - 尽量避开北京时间每月 1 日的 00:00 到 08:00（这是为了避开月初的日期边界，不是硬性条件，原因见第八节）。
3. 刷新频率：每天一次即可。

配置增量刷新并发布后，Service 的 **设置 → M 参数** 页面（菜单中显示为"参数"）列出的是 `DBConnection`、`ADS`、`DIM`、`DW` 四个参数，没有列出 `RangeStart` 和 `RangeEnd`，属于正常情况。`RangeStart` 和 `RangeEnd` 由增量刷新策略在刷新时自动取值，不需要在 Service 中查看或修改。

这个页面只用于切换环境：按《PBI迁移手册》修改这四个参数的值，修改后点击 **应用**。

---

## 八、北京时间说明

### 8.1 三个不同的时钟

| 位置                           | 时钟                     | 对 Power Query 函数的影响                                                               |
| ------------------------------ | ------------------------ | --------------------------------------------------------------------------------------- |
| 自己的电脑（Power BI Desktop） | 本机时间，通常是北京时间 | `DateTime.LocalNow()` 返回北京时间                                                    |
| Power BI Service（云端刷新）   | UTC                      | `DateTime.LocalNow()`、`DateTimeZone.LocalNow()` 返回 UTC 时间，比北京时间慢 8 小时 |
| 网关机器                       | 网关服务器操作系统的时区 | 取决于服务器设置，可能与本机不一致                                                      |

所以不要用 `DateTime.LocalNow()` 这类"本地时间"函数计算刷新期的起点。本文的 `RangeStart`、`RangeEnd` 当前值填固定的日期，不使用时间函数；刷新期由 Service 的刷新策略自动滚动，见下一节。

### 8.2 策略中的时间窗口不受参数当前值影响

存档期和刷新期由 Service 在每次刷新时自行计算，计算时使用的是服务端自己的时钟（UTC），与 `RangeStart`、`RangeEnd` 参数的当前值无关。参数当前值只影响 Desktop 本机加载的数据。

### 8.3 对本方案的影响

- **按月划分时**：只有每个月 1 日的北京时间 00:00 到 08:00 这个时间段内，Service 认为的日期还是上个月的最后一天。
- **举例**：北京时间 12 月 1 日 07:00 刷新，此时 UTC 时间是 11 月 30 日 23:00，Service 会按 11 月 30 日计算窗口，窗口起点比预期早一个月。同一天 08:00 之后刷新，结果就正常。
- **做法**：计划刷新时间尽量避开每月 1 日的北京时间 00:00 到 08:00。其他日期的刷新时间不受影响，以上游 ETL 的完成时间为准。

### 8.4 DAX 中的 TODAY 和 NOW

`TODAY()`、`NOW()` 在 Service 中同样按 UTC 计算。如果模型里用这两个函数计算"今天"，北京时间 00:00 到 08:00 之间会得到前一天的日期。

### 8.5 SQL 中的 current_date()

取数 SQL 中的 `current_date()` 由数据库服务器计算，使用的是数据库服务器的时区。它与北京时间是否一致，需要和数仓确认。

---

## 九、验证清单

首次刷新完成后逐项核对。

### 9.1 各表的数据范围

新建三个临时度量值，放在卡片图中查看，核对后删除。

```dax
-- a03 表最大财月日期
A03 Max DataDate = CALCULATE ( MAX ( 'a03_e2e_customer_data_m'[data_date] ), ALL ( 'a03_e2e_customer_data_m' ) )

-- 订单日表最大数据日期
Order Max Dt = CALCULATE ( MAX ( 't05_customer_order_data_d'[dt] ), ALL ( 't05_customer_order_data_d' ) )

-- 会员表最大注册日期
Customer Max RegisterDate = CALCULATE ( MAX ( 't05_customer_info'[register_date] ), ALL ( 't05_customer_info' ) )
```

| 检查项   | 通过标准                                                        |
| -------- | --------------------------------------------------------------- |
| 最大日期 | 与数据库中的最新数据日期一致（可用第二节 2.1、2.2 的 SQL 查看） |
| 最小日期 | 与数据库中最早的数据日期一致（第二节 2.4 的查询结果）           |

### 9.2 分月行数与数据库一致

在数据库中执行下面的 SQL，把每个月的行数与模型中按月统计的行数逐一对比。SQL 中的时间范围是示例值，需要替换成实际值：起点填数据库中最早的数据日期（第二节 2.4 的查询结果），终点填刷新当天加一天。这些日期和本地 `RangeStart`、`RangeEnd` 的当前值无关，核对的是 Service 中模型的数据。

```sql
-- a03 按财月统计行数（时间范围按实际刷新日期调整）
SELECT
    data_date,
    COUNT(*) AS row_cnt
FROM indep_rl_ads.a03_e2e_customer_data_m
WHERE data_date >= '2025-12-01'   -- 起点
  AND data_date <  '2026-12-11'   -- 终点（不含）
GROUP BY data_date
ORDER BY data_date;
```

```sql
-- 订单日表按月统计行数（时间范围按实际刷新日期调整）
SELECT
    SUBSTR(dt, 1, 7) AS data_month,
    COUNT(*)         AS row_cnt
FROM indep_rl_dw.t05_customer_order_data_d
WHERE dt >= '2025-12-01'         -- 起点
  AND dt <  '2026-12-11'         -- 终点（不含）
GROUP BY SUBSTR(dt, 1, 7)
ORDER BY data_month;
```

```sql
-- 会员表按注册月份统计行数（时间范围按实际刷新日期调整）
SELECT
    SUBSTR(register_date, 1, 7) AS register_month,
    COUNT(*)                    AS row_cnt
FROM indep_rl_dw.t05_customer_info
WHERE register_date >= '2025-12-01'   -- 起点
  AND register_date <  '2026-12-11'   -- 终点（不含）
GROUP BY SUBSTR(register_date, 1, 7)
ORDER BY register_month;
```

模型一侧，在表格视觉对象中把时间列放在行上，再放一个行数度量值。三张表各建一个临时度量值：

```dax
-- a03 表行数
A03 Row Count = COUNTROWS ( 'a03_e2e_customer_data_m' )

-- 订单日表行数
Order Row Count = COUNTROWS ( 't05_customer_order_data_d' )

-- 会员表行数
Customer Row Count = COUNTROWS ( 't05_customer_info' )
```

每个月的行数两边应当相同。

### 9.3 报表数值与刷新前一致

选择一个完全落在刷新期范围内的时间段（例如最近一个完整财月），对比刷新前后的主要指标，数值应当相同。

### 9.4 第二次刷新明显变快

在 Service 中再手动刷新一次，然后打开 **刷新历史** 查看两次刷新的耗时。第二次刷新的耗时应明显低于第一次。如果两次耗时接近，说明每次仍在整表读取，需要检查第四步的 SQL 是否带有 WHERE 条件。

### 9.5 一个度量值查看三张表的汇总信息

只需要在卡片图中查看三张表的最大日期、最小日期和总行数时，新建下面这一个度量值，放到卡片图中即可。度量值不受页面筛选器和切片器影响，显示的始终是整张表的汇总结果。核对完成后删除。

```dax
增量刷新核对信息 =
-- 增量刷新核对：三张表的最大日期、最小日期和总行数（忽略页面上的筛选条件）
-- a03 表
VAR __A03_MaxDate =
    CALCULATE ( MAX ( 'a03_e2e_customer_data_m'[data_date] ), ALL ( 'a03_e2e_customer_data_m' ) )
VAR __A03_MinDate =
    CALCULATE ( MIN ( 'a03_e2e_customer_data_m'[data_date] ), ALL ( 'a03_e2e_customer_data_m' ) )
VAR __A03_RowCount =
    CALCULATE ( COUNTROWS ( 'a03_e2e_customer_data_m' ), ALL ( 'a03_e2e_customer_data_m' ) )
-- 订单日表
VAR __Order_MaxDate =
    CALCULATE ( MAX ( 't05_customer_order_data_d'[dt] ), ALL ( 't05_customer_order_data_d' ) )
VAR __Order_MinDate =
    CALCULATE ( MIN ( 't05_customer_order_data_d'[dt] ), ALL ( 't05_customer_order_data_d' ) )
VAR __Order_RowCount =
    CALCULATE ( COUNTROWS ( 't05_customer_order_data_d' ), ALL ( 't05_customer_order_data_d' ) )
-- 会员表
VAR __Customer_MaxDate =
    CALCULATE ( MAX ( 't05_customer_info'[register_date] ), ALL ( 't05_customer_info' ) )
VAR __Customer_MinDate =
    CALCULATE ( MIN ( 't05_customer_info'[register_date] ), ALL ( 't05_customer_info' ) )
VAR __Customer_RowCount =
    CALCULATE ( COUNTROWS ( 't05_customer_info' ), ALL ( 't05_customer_info' ) )
-- 拼接输出文本，UNICHAR ( 10 ) 为换行符
VAR __Result =
    "a03_e2e_customer_data_m[data_date]：最大日期为：" & FORMAT ( __A03_MaxDate, "yyyy-MM-dd" )
        & "；最小日期为：" & FORMAT ( __A03_MinDate, "yyyy-MM-dd" )
        & "；表行数为：" & FORMAT ( __A03_RowCount, "#,##0" )
        & UNICHAR ( 10 )
        & "t05_customer_order_data_d[dt]：最大日期为：" & FORMAT ( __Order_MaxDate, "yyyy-MM-dd" )
        & "；最小日期为：" & FORMAT ( __Order_MinDate, "yyyy-MM-dd" )
        & "；表行数为：" & FORMAT ( __Order_RowCount, "#,##0" )
        & UNICHAR ( 10 )
        & "t05_customer_info[register_date]：最大日期为：" & FORMAT ( __Customer_MaxDate, "yyyy-MM-dd" )
        & "；最小日期为：" & FORMAT ( __Customer_MinDate, "yyyy-MM-dd" )
        & "；表行数为：" & FORMAT ( __Customer_RowCount, "#,##0" )
RETURN
    __Result
```

显示效果示例（日期和行数为示例值）：

```
a03_e2e_customer_data_m[data_date]：最大日期为：2026-11-30；最小日期为：2021-02-26；表行数为：12,345,678
t05_customer_order_data_d[dt]：最大日期为：2026-12-10；最小日期为：2021-02-26；表行数为：98,765,432
t05_customer_info[register_date]：最大日期为：2026-12-10；最小日期为：2021-01-01；表行数为：2,345,678
```

使用时注意三点：

- 把度量值拖到 **卡片图** 中，并在卡片图的格式设置中打开 **文本自动换行**，否则三行内容会显示在同一行。
- 度量值返回的是文本，日期按 `yyyy-MM-dd` 显示，行数带千位分隔符。
- 最大日期应当与数据库中的最新数据日期一致，最小日期应当与数据库中最早的数据日期一致（第二节 2.4 的查询结果）。

### 9.6 数据库一侧的汇总查询

在数据库中执行下面的 SQL，结果与 9.5 的度量值逐项对比。三张表各返回一行，依次是表名、增量依据的列名、最大日期、最小日期和总行数。

```sql
-- 增量刷新核对：三张表的最大日期、最小日期和总行数，与度量值"增量刷新核对信息"对比
SELECT
    'a03_e2e_customer_data_m'        AS table_name,   -- 表名
    'data_date'                     AS column_name,  -- 增量刷新依据的列
    MAX(data_date)                  AS max_date,     -- 最大日期
    MIN(data_date)                  AS min_date,     -- 最小日期
    COUNT(*)                        AS row_cnt       -- 总行数
FROM indep_rl_ads.a03_e2e_customer_data_m

UNION ALL

SELECT
    't05_customer_order_data_d'     AS table_name,
    'dt'                            AS column_name,
    MAX(dt)                         AS max_date,
    MIN(dt)                         AS min_date,
    COUNT(*)                        AS row_cnt
FROM indep_rl_dw.t05_customer_order_data_d

UNION ALL

SELECT
    't05_customer_info'             AS table_name,
    'register_date'                 AS column_name,
    MAX(register_date)              AS max_date,
    MIN(register_date)              AS min_date,
    COUNT(*)                        AS row_cnt
FROM indep_rl_dw.t05_customer_info;
```

对比时注意三点：

- **行数**：SQL 的 `row_cnt` 应当等于度量值中对应表的“表行数”。
- **最大日期**：SQL 的 `max_date` 应当等于度量值中对应表的“最大日期”。刷新当天数据库里新增了数据时，数据库的结果会比模型新，刷新一次模型后再次对比。
- **最小日期**：如果数据库的最小日期明显异常（例如为空或者是很早的年份），说明源表中存在日期为空或者异常的记录，需要把现象记录下来再排查。

如果这条 SQL 在数据库中报类型不一致的错误，把三段 SELECT 拆开分别执行即可，结果相同。

---

## 十、刷新期与存档期的关系

### 10.1 两个期间各管什么

| 期间                           | 本方案的设置                          | 作用                                                                                              |
| ------------------------------ | ------------------------------------- | ------------------------------------------------------------------------------------------------- |
| 刷新期（增量刷新数据起始时间） | a03 和订单日表 13 个月，会员表 2 个月 | 每次刷新都重新读取刷新期内的数据。a03 和订单日表的刷新期包含本期和去年同期，同比（vs LY）正常计算 |
| 存档期（存档数据起始时间）     | 覆盖全部历史的年数                    | 刷新期以前的历史数据只在首次刷新时读取一次，之后的刷新不再读取                                    |

举例：假设在 2026-12 刷新，数据库中最早的数据在 2023-03。a03 和订单日表每次重新读取 2026-01-01 至刷新当天的数据。

| 时间段                  | 读取方式                       |
| ----------------------- | ------------------------------ |
| 2026-01 至今（13 个月） | 每次刷新都重新读取             |
| 2023-03 至 2025-12      | 首次刷新读取一次，之后不再读取 |

### 10.2 a03 和订单日表的刷新期为什么填 13 个月

刷新期按整月划分，包含当月。填 13 个月时，每次刷新重新读取当月和之前的 12 个完整月。例如在 2026-12 刷新时，读取范围从 2026-01-01 开始，到刷新当天为止。

按整月划分时，填 12 个月只能保证往回覆盖 11 到 12 个月：每月 1 日刷新时最短，只到 11 个月前的 1 日。填 13 个月可以保证每次刷新都覆盖最近 12 个月。增量刷新窗口里会显示范围，Service 每次刷新时按当天的日期重新计算。

### 10.3 会员表的刷新期为什么填 2 个月

会员表按注册日期划分，注册日期不会变化，所以注册时间较早的会员读取一次之后不需要再刷新。刷新期填 2 个月时，每次刷新重新读取当月和上个月注册的会员。

如果上游补录了注册日期更早的会员，这部分数据不会自动进入模型，需要按 6.4 节的步骤重新同步。

### 10.4 存档期的年数

- 存档期按年计算，窗口从整年的 1 月 1 日开始。
- 年数按第二节 2.4 查到的最早数据日期确定，填一个明显大于数据历史的数（例如 10 年）。填小了会漏掉最早几年的数据，填大了没有影响。
- 窗口每年向前滚动。年数留有余量时，全部历史数据始终在窗口内。
- 首次刷新后按第九节核对模型中的最早日期，确认没有漏数据。

### 10.5 a03 和订单日表刷新期的大小

每次刷新读取的数据量就是刷新期内的数据量。

| 刷新期  | 每次刷新重新读取的范围   | 适用情况                               |
| ------- | ------------------------ | -------------------------------------- |
| 13 个月 | 当月和之前的 12 个完整月 | 上游可能改动一年内任意月份的数据       |
| 3 个月  | 当月和之前的 2 个完整月  | 上游只会改动最近几个月的数据，刷新更快 |

刷新期以外的历史数据被修改时，修改不会自动进入模型，处理方法见 6.4 节。

---

## 十一、常见问题

### 问题 1："增量刷新此表"开关是灰色

原因：Power BI 没有在查询中识别到基于 `RangeStart`、`RangeEnd` 的筛选。检查以下几点：

- 两个参数的名称是 `RangeStart`、`RangeEnd`，大小写完全一致；
- 参数类型是"日期/时间"；
- 查询的最后几步中包含 `Table.SelectRows(..., each [时间列] >= ... RangeStart ... and [时间列] < ... RangeEnd ...)`；
- 筛选步骤中的时间列类型已经是日期（放在"更改的类型"步骤之后）。

### 问题 2：保存策略时提示无法确认查询折叠

这是增量刷新功能无法自动验证 ODBC 数据源时的提示。时间条件已经写在 SQL 文本中，可以直接忽略。

### 问题 3：首次刷新超时

- 确认第四步的 SQL 中带有 WHERE 条件。
- 确认计划刷新时间没有和其他大型模型重叠。
- 如果工作区是 Premium 容量，可以在首次刷新前开启大型模型存储格式（语义模型设置中的"大型语义模型存储格式"）。

### 问题 4：刷新时报 SQL 语法错误

可能是最后一步筛选被 Power Query 再次翻译成 SQL 时，生成的语法数据库不支持。在 `筛选的行` 之前增加一步，让筛选只在本地执行（下面以订单日表为例，其他表把 `[dt]` 换成对应的时间列）：

```powerquery
    // 先把 SQL 已筛选的结果读入内存，筛选步骤不再翻译成 SQL
    缓存 = Table.Buffer(更改的类型),
    筛选的行 = Table.SelectRows(
        缓存,
        each [dt] >= Date.From(RangeStart) and [dt] < Date.From(RangeEnd)
    )
```

### 问题 5：上游修改了刷新期以外的历史数据

刷新期以外的历史分区不会自动重新读取，上游修改了这部分数据时，按 6.4 节的步骤重新同步一次。

### 问题 6：Desktop 本机加载数据太慢

Desktop 加载的数据量由参数当前值决定。日常开发时，可以把 `RangeStart`、`RangeEnd` 的当前值改成相隔一两个月的日期，只加载少量数据，加快本机刷新速度。这个改动不影响 Service 中的刷新范围。

### 问题 7：修改了取数 SQL 之后怎么办

增量刷新策略保存在 pbix 文件中。修改 SQL 后重新发布，然后手动刷新一次。

### 问题 8：如何恢复为整表刷新

删除三张表查询中的 WHERE 条件和"筛选的行"步骤，恢复为原来的 SQL；在表视图中把"增量刷新此表"设为关；重新发布并刷新。

### 问题 9：增量刷新能按文本列（例如 202708 这种财月）划分吗

不能。增量刷新依据的列需要是日期/时间类型，或者整数类型（整数需要通过函数把参数换算成整数后再比较）。本文三张表都使用日期列（`data_date`、`dt`、`register_date`），没有这个问题。

### 问题 10：Desktop 里设置的时间范围是只加载这部分，还是只增量这部分

只是加载这部分。Desktop 每次刷新都会按 `RangeStart`、`RangeEnd` 的当前值重新读取这个范围内的全部数据，没有增量的概念。要在 Desktop 中加载完整的月份，把 `RangeEnd` 设为下个月的 1 日，因为条件是"小于终点"，终点当天不包含在内。

### 问题 11：不同表的增量时间不一样怎么办

- Service：每张表单独设置存档期和刷新期，在增量刷新窗口的"选择表"中切换表后分别填写。
- Desktop：`RangeStart`、`RangeEnd` 是所有表共用的两个参数，所有增量刷新表都按同一个当前值加载。需要查看其他范围时，临时修改参数的当前值即可。

### 问题 12：时间条件能不能改成小于等于

不能。Service 中相邻两个分区的范围是首尾相接的，前一个分区的终点就是后一个分区的起点。改成"小于等于"后，交界的那一天会被两个分区各读取一次，造成数据重复。

### 问题 13：第一次刷新读取全部数据、之后只读取增量，是 Power BI Service 自带的行为吗

是。这是 Service 自带的行为，不需要额外设置。

- 第一次刷新：刚发布的模型里还没有增量分区，Service 按策略中的存档期和刷新期把表划分成分区，并读取存档期内的全部数据。
- 之后的刷新：分区已经存在，Service 只重新读取刷新期范围内的分区，存档期的历史分区不再读取。

计划刷新和手动刷新都按这个规则执行。

### 问题 14：Service 上已有同名的未配置增量刷新的看板，发布后会怎样

发布时，如果同一个工作区里已有同名的语义模型，Power BI 会提示是否替换。确认替换后按下面的顺序执行：

1. Service 上的旧模型被新模型覆盖，此时新模型里只有 Desktop 本地加载的那部分数据。
2. 手动刷新一次，这次相当于第一次刷新，会读取存档期内的全部数据。
3. 之后的刷新都只读取刷新期内的数据。

旧模型上的计划刷新设置可能不会保留，替换后到语义模型的 **设置 → 刷新** 中检查一次。网关连接和凭据如果提示需要重新配置，按 6.2 节处理。

### 问题 15：如何确认增量刷新已经生效

第一次刷新完成后，再手动刷新一次，对比两次刷新的耗时。第二次明显比第一次快，说明增量刷新已经生效。

### 问题 16：register_date 或 dt 为空的记录能加载到模型中吗

直接按原日期列做增量时不能加载：这类记录不属于任何一个时间范围，首次刷新和之后的增量刷新都不会加载。

本方案的处理方法是增加只供增量刷新使用的日期列（`dt_key`、`register_date_key`），日期为空的记录按上个月 1 日参与刷新，每次刷新都会重新读取，见 4.5 节。按这个方案配置后，模型中三张表的行数与数据库的总行数一致。

### 问题 17：修改本地 pbix 文件后重新发布，第一次刷新会重新读取全部数据吗

会。只要重新发布，发布后的第一次刷新都会读取存档期内的全部数据，之后的刷新才是增量。

原因：重新发布会用本地 pbix 文件里的模型替换 Service 上的模型。替换后，Service 上的模型里只有本地当前加载的数据（由 `RangeStart`、`RangeEnd` 的当前值决定），之前按月建立的分区不再存在，所以第一次刷新需要重新建立所有分区，并读取存档期内的数据。

| 改动类型 | 是否需要重新发布 | 发布后的第一次刷新 |
|---|---|---|
| 修改报表页面、视觉对象 | 需要 | 读取存档期内的全部数据 |
| 修改度量值、新增列或表 | 需要 | 读取存档期内的全部数据 |
| 修改取数 SQL | 需要 | 读取存档期内的全部数据 |
| 只修改 Service 上的设置（计划刷新时间、网关等） | 不需要 | 不受影响 |

日常有多个改动时，可以合并在一起发布，减少全量读取的次数。

验证方法：发布并刷新一次后，用 9.5 节的度量值查看三张表的最小日期和行数。会员表的最小日期在 2018 年，并且行数与数据库一致，说明存档期的历史数据已经重新读取。

---

## 相关文件

| 文件                                                                         | 说明                           |
| ---------------------------------------------------------------------------- | ------------------------------ |
| `RL E2E Customer Dashboard/维度复用/a03_e2e_customer_data_m.sql`           | a03 表现有取数逻辑             |
| `RL E2E Customer Dashboard/维度复用/t05_customer_order_data_d.sql`         | 订单日表现有取数逻辑           |
| `RL E2E Customer Dashboard/维度复用/t05_customer_info.sql`                 | 会员表现有取数逻辑             |
| `RL E2E Customer Dashboard/参考文件/a03_e2e_customer_data_m_数据字典.md`   | a03 表字段说明                 |
| `RL E2E Customer Dashboard/参考文件/t05_customer_order_data_d_数据字典.md` | 订单日表字段说明               |
| `模版复用/资源库/知识库/PBI迁移.pdf`                                       | 发布到 Service 的操作步骤      |
| `模版复用/Power BI 常见踩坑与避坑指南.md`                                  | 第 32、35、36 条与增量刷新相关 |

| Microsoft Learn 文档                                                                                            | 内容                            |
| --------------------------------------------------------------------------------------------------------------- | ------------------------------- |
| [配置增量刷新](https://learn.microsoft.com/zh-cn/power-bi/connect-data/incremental-refresh-configure)            | 参数、筛选、策略的设置方法      |
| [增量刷新和实时数据](https://learn.microsoft.com/zh-cn/power-bi/connect-data/incremental-refresh-overview)       | 原理、支持的数据源、时间限制    |
| [增量刷新故障排除](https://learn.microsoft.com/zh-cn/power-bi/connect-data/incremental-refresh-troubleshoot)     | 常见问题                        |
| [当前时间函数的本地、固定和 UTC 变体](https://learn.microsoft.com/zh-cn/powerquery-m/m-local-fixed-utc-variants) | 时间函数在 Desktop 和云端的差异 |
