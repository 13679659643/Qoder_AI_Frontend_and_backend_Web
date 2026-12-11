# SQL 增量更新的四种方式

> 适用场景：数仓分层表（ODS → DWD → DWS）的日常调度，每次只处理一部分数据，而不是每次全量重刷。
> 一句话原理：四种方式的区别，在于**怎么处理"已经写入目标表、但后来在源端被修改或被删除"的行**。

---

## 一、四种方式总览

| 方式 | 做什么 | 源端数据被修改 | 源端数据被删除 | 任务重跑 | 每次写入量 | 典型场景 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| ① 按范围重刷（先删后插） | 把一段时间的旧数据删掉，再整段重新写入 | 能纠正 | 能纠正 | 结果一致 | 整个回刷窗口 | 按日期分区的明细表 |
| ② 主键 Upsert | 按主键判断：已存在就覆盖，不存在就新增 | 能纠正 | 不能，需删除标记或 CDC | 结果一致 | 仅变化的行 | 订单等状态会变化的表 |
| ③ 仅追加（Append） | 只把水位之后的新数据插入目标表 | 不能纠正 | 不能纠正 | 可能重复或漏数 | 仅新增的行 | 日志、埋点等只增不改的流水 |
| ④ MERGE INTO | 一条语句完成更新、新增、删除 | 能纠正 | 能，需源端带删除标记 | 结果一致 | 仅变化的行 | 维表同步、CDC 数据落地 |

---

## 二、方式①：按范围重刷（先删后插）

### 思路

每次固定重写一段"回刷窗口"。窗口内不管是新增、修改还是删除，重新写入后都与源端保持一致，所以不需要识别"哪些行变了"。

### SQL（StarRocks 写法）

```sql
-- 第 1 步：删除回刷窗口内的旧数据
DELETE FROM dwd_order_d                                          -- 目标表：订单明细表
WHERE data_date >= '2026-11-01';                                 -- 删除条件：只删窗口内的数据，窗口之前的历史数据不动

-- 第 2 步：把窗口内的数据从源表重新写入
INSERT INTO dwd_order_d (order_id, shop_info_id, data_date,      -- 目标表及字段列表，顺序必须与 SELECT 一致
                         net_pay_amt, update_time)
SELECT
    order_id,                                                    -- 订单号
    shop_info_id,                                                -- 店铺 ID
    data_date,                                                   -- 数据日期，字符串格式（如 2025-03-18）
    net_pay_amt,                                                 -- 实付金额
    update_time                                                  -- 源端最后更新时间
FROM ods_order                                                   -- 数据来源：ODS 层订单表
WHERE data_date >= '2026-11-01';                                 -- 取数条件：必须与上面的删除条件完全相同
```

### 逐行说明

| 行 | 含义 |
| :--- | :--- |
| `DELETE FROM dwd_order_d` | 从目标表删除数据。目标表是已经建好的订单明细表 |
| `WHERE data_date >= '2026-11-01'` | 只删除数据日期在 2026-11-01 及之后的行，更早的历史数据不受影响。这个范围就是"回刷窗口" |
| `INSERT INTO dwd_order_d (...)` | 向目标表写入数据。括号里列出要写入的字段，顺序决定了后面 SELECT 出来的每一列落到哪个字段 |
| `SELECT` | 开始从源表取数 |
| `order_id` | 取订单号 |
| `shop_info_id` | 取店铺 ID |
| `data_date` | 取数据日期。字段是字符串，按 ISO 格式（YYYY-MM-DD）直接比较大小即可 |
| `net_pay_amt` | 取实付金额 |
| `update_time` | 取源端最后更新时间 |
| `FROM ods_order` | 数据来源是 ODS 层订单表 |
| `WHERE data_date >= '2026-11-01'` | 只取窗口内的数据。**必须与 DELETE 的条件一致**，否则会出现"删了没补回来"或"重复写入" |

### 分区表的简化写法

目标表如果按日期分区的，可以用一条语句完成"清空分区 + 写入"：

```sql
INSERT OVERWRITE dwd_order_d PARTITION (p202611, p202612)         -- 覆盖写：先清空这两个分区，再写入查询结果
SELECT ...                                                        -- 查询内容与上面相同
FROM ods_order
WHERE data_date >= '2026-11-01';                                  -- 取数范围必须与被覆盖的分区完全对应
```

| 行 | 含义 |
| :--- | :--- |
| `INSERT OVERWRITE dwd_order_d PARTITION (p202611, p202612)` | `OVERWRITE` 表示覆盖写：先删除括号里列出的分区（2026-11、2026-12 两个月分区）的数据，再写入 |
| `SELECT ... FROM ods_order WHERE data_date >= '2026-11-01'` | 查询结果的日期范围必须正好等于被覆盖的分区范围。查少了会丢数据，查多了会因超出分区范围而报错 |

需要避免"删完还没插完"的中间状态时，StarRocks 还可以先建临时分区承装新数据，再用 `ALTER TABLE ... REPLACE WITH TEMPORARY PARTITION` 整体替换正式分区，替换过程对查询不可见中间状态。具体语法以集群版本为准。

### 注意事项

- **删除和插入的条件必须一致**，通常把回刷窗口的起止日期定义成同一个调度参数，两处引用同一个值。
- **回刷窗口要够长**：窗口必须覆盖数据最晚可能发生变化的时间。例如订单在创建后 30 天内都可能被修改，窗口就至少要 30 天。
- **窗口之外的数据不会被纠正**，超过窗口的迟到修改或删除会残留。
- **窗口越大，每次写入量越大**，需要在"数据正确性"和"处理成本"之间取平衡。

---

## 三、方式②：主键 Upsert

### 思路

目标表带主键。写入时由数据库按主键判断：主键已存在就整行覆盖，不存在就新增一行。每次只需要找出"本轮有变化的行"，写入量比按范围重刷小。

### SQL（StarRocks 主键模型）

StarRocks 主键模型的 `INSERT INTO` 本身就是 Upsert 语义，不需要额外关键字。

```sql
INSERT INTO dwd_order_pki (order_id, shop_info_id, data_date,    -- 目标表：主键模型的订单表，括号内为字段列表
                           net_pay_amt, update_time)
SELECT
    order_id,                                                    -- 主键：数据库用它判断是覆盖还是新增
    shop_info_id,                                                -- 店铺 ID
    data_date,                                                   -- 数据日期
    net_pay_amt,                                                 -- 实付金额
    update_time                                                  -- 最后更新时间
FROM ods_order                                                   -- 数据来源：ODS 层订单表
WHERE update_time >= '2026-12-10 00:00:00';                      -- 增量条件：只取本轮更新过的行
```

### 逐行说明

| 行 | 含义 |
| :--- | :--- |
| `INSERT INTO dwd_order_pki (...)` | 向主键表写入数据。因为是主键模型，主键重复的行会被新数据覆盖 |
| `SELECT` | 开始取数 |
| `order_id` | 订单号，是目标表的主键。它是判断"覆盖还是新增"的依据 |
| `shop_info_id` | 取店铺 ID |
| `data_date` | 取数据日期 |
| `net_pay_amt` | 取实付金额 |
| `update_time` | 取最后更新时间 |
| `FROM ods_order` | 数据来源是 ODS 层订单表 |
| `WHERE update_time >= '2026-12-10 00:00:00'` | 增量条件：只取最后更新时间在本轮调度起点之后的行。按更新时间而不是创建时间取数，才能同时拿到"新增的订单"和"被修改的订单" |

### 注意事项

- **必须按"更新时间"取增量**。按创建时间取只能拿到新订单，拿不到状态发生变化的旧订单。
- **处理不了源端的物理删除**：源表删掉的行，目标表里仍然存在。需要处理删除时，源端要带删除标记（软删除），或者通过 CDC（变更数据捕获）把删除事件同步过来。
- **覆盖是整行覆盖**，新数据里某列为空，目标表对应列也会被写成空，不会保留旧值。
- 明细模型、聚合模型的表不具备主键 Upsert 能力，这类表适合用方式①。

---

## 四、方式③：仅追加（Append）

### 思路

记住上次处理到的位置（水位），每次只把水位之后的新数据插入目标表。适用于只增不改的流水数据，写入量最小。

### SQL（StarRocks 写法）

```sql
-- 第 1 步：查看本任务当前的水位
SELECT last_watermark                                            -- 当前水位：上次处理到的最大 log_id
FROM etl_watermark                                               -- 水位记录表：每个任务一条记录
WHERE job_name = 'dwd_log_d';                                    -- 按任务名取出本任务的水位

-- 第 2 步：把水位之后的新数据追加进目标表
INSERT INTO dwd_log_d (log_id, event_time, user_id, event_type)  -- 目标表：日志明细表，括号内为字段列表
SELECT
    log_id,                                                      -- 日志 ID，自增，作为水位依据
    event_time,                                                  -- 事件时间
    user_id,                                                     -- 用户 ID
    event_type                                                   -- 事件类型
FROM ods_log                                                     -- 数据来源：ODS 层日志表
WHERE log_id > 1000000;                                          -- 增量条件：只取水位之后的数据（1000000 为当前水位的示例值）

-- 第 3 步：写入成功后推进水位
UPDATE etl_watermark                                             -- 更新水位记录表（需为主键表）
SET last_watermark = 2000000                                     -- 新水位 = 本批数据的最大 log_id（示例值）
WHERE job_name = 'dwd_log_d';                                    -- 只更新本任务的水位
```

### 逐行说明

| 行 | 含义 |
| :--- | :--- |
| `SELECT last_watermark FROM etl_watermark WHERE job_name = 'dwd_log_d'` | 从水位记录表里读出本任务上一次处理到的位置 |
| `INSERT INTO dwd_log_d (...)` | 向日志明细表追加数据，不会改动已有的行 |
| `log_id` | 日志 ID，自增且不会变化，适合作为水位依据 |
| `event_time` | 取事件时间 |
| `user_id` | 取用户 ID |
| `event_type` | 取事件类型 |
| `FROM ods_log` | 数据来源是 ODS 层日志表 |
| `WHERE log_id > 1000000` | 只取 ID 大于水位的记录，即上次处理之后新产生的数据 |
| `UPDATE etl_watermark SET last_watermark = 2000000 WHERE job_name = 'dwd_log_d'` | 写入成功后，把水位更新为本批数据的最大 ID，下一轮从这里继续 |

### 注意事项

- **只适用于不会修改、不会删除的数据**。已经写入的行之后发生变化，目标表无法纠正。
- **水位与数据写入必须保持一致**：数据写入成功但水位没推进，重跑会重复写入；水位推进了但数据没写成功，会漏数据。
- 水位依据要选**只增不减、且与写入顺序一致**的字段（自增 ID 优于事件时间）。
- 日志、埋点类数据可以用这种方式；订单、库存这类会变化的数据不能用。

---

## 五、方式④：MERGE INTO

### 思路

把来源数据和目标表按一个条件关联起来，再根据关联结果分别处理：能关联上的做更新或删除，关联不上的做新增。一条语句完成方式②的全部工作，并且能处理删除。

### 与主键 Upsert 的关系

两者"更新"的动作是同一件事：**都是先按键找到目标表里的那一行，再用新数据覆盖它**，MERGE INTO 里写 `ON t.product_id = s.product_id`，用的就是主键。区别有两点：

| 对比项 | 主键 Upsert | MERGE INTO |
| :--- | :--- | :--- |
| 用什么找行 | 固定用目标表的主键，由数据库决定 | 由 `ON` 条件自己写，通常就是主键，也可以是其他关联条件 |
| 能做的动作 | 只有新增和覆盖 | 新增、覆盖，还可以删除 |

所以源端只有新增和修改时，两者效果相同，用主键 Upsert 更简单；需要同时处理删除时，才用 MERGE INTO。

### SQL（通用写法）

```sql
MERGE INTO dim_product AS t                                      -- t = 目标表（要被更新的商品维表）
USING cdc_product AS s                                           -- s = 来源表（源端的变更流水）
ON t.product_id = s.product_id                                   -- 关联条件：按商品 ID 匹配，这里用的就是主键
WHEN MATCHED AND s.op = 'D' THEN DELETE                          -- 匹配成功，且源端操作是删除 → 删除目标表的这一行
WHEN MATCHED THEN UPDATE SET                                     -- 匹配成功，其余情况 → 更新目标表的这一行
    t.category     = s.category,                                 -- 分类：用源端的值覆盖
    t.product_type = s.product_type,                             -- 商品类型：用源端的值覆盖
    t.update_time  = s.update_time                               -- 更新时间：用源端的值覆盖
WHEN NOT MATCHED THEN INSERT                                     -- 匹配失败，说明目标表里还没有这行 → 新增
    (product_id, category, product_type, update_time)            -- 新增时写入目标表的字段
    VALUES (s.product_id, s.category, s.product_type, s.update_time);  -- 各字段取来源表对应的值
```

### 逐行说明

| 行 | 含义 |
| :--- | :--- |
| `MERGE INTO dim_product AS t` | 指定目标表，并起别名 `t`。目标表是被更新的一方 |
| `USING cdc_product AS s` | 指定来源表，并起别名 `s`。来源表存放源端发生的变化 |
| `ON t.product_id = s.product_id` | 关联条件：商品 ID 相等的行视为同一行。后面的分支都基于"是否关联成功"来判断 |
| `WHEN MATCHED AND s.op = 'D' THEN DELETE` | 关联成功，并且来源表的操作类型是 D（Delete），就把目标表的这一行删除 |
| `WHEN MATCHED THEN UPDATE SET` | 关联成功，并且不属于前面的情况（即源端是修改），就更新目标表的这一行 |
| `t.category = s.category` | 把目标表的分类更新为来源表的分类 |
| `t.product_type = s.product_type` | 把目标表的商品类型更新为来源表的商品类型 |
| `t.update_time = s.update_time` | 把目标表的更新时间更新为来源表的更新时间 |
| `WHEN NOT MATCHED THEN INSERT` | 关联不上，说明目标表里没有这个商品，执行新增 |
| `(product_id, category, product_type, update_time)` | 新增时要写入的目标表字段 |
| `VALUES (s.product_id, ...)` | 各字段对应的值，全部取自来源表 |

### 注意事项

- **分支按从上到下的顺序判断**，一行数据只会命中第一个满足条件的分支，所以带附加条件的分支要写在前面。
- **删除依赖来源表的操作类型字段**（如 `op`，I = 新增、U = 修改、D = 删除）。来源表没有这个字段时，无法识别删除。
- 部分引擎（如 Databricks）支持 `WHEN NOT MATCHED BY SOURCE THEN DELETE`，可以直接删除"目标表有、来源表没有"的行，不依赖删除标记。
- 各引擎的 MERGE INTO 语法有差异，StarRocks 能否使用取决于集群版本，使用前需确认。

---

## 六、怎么选

| 情况 | 适用方式 |
| :--- | :--- |
| 目标表按日期分区，源表可以按时间范围重新查询 | ① 按范围重刷 |
| 数据会变化，且变化分散在很长时间内，按范围重刷成本太高 | ② 主键 Upsert |
| 源端存在物理删除，需要同步到目标表 | ④ MERGE INTO，或 CDC + 删除标记 |
| 日志、埋点等只增不改的数据 | ③ 仅追加 |

选型时看三点：

1. **任务重跑后结果是否一致**。方式①②④重跑后结果不变，调度失败后直接重跑即可；方式③依赖水位，重跑前要确认水位与数据是否一致。
2. **源端数据是否会修改或删除**。会修改的，不能用方式③；会删除的，方式②需要额外的删除标记。
3. **回刷窗口或增量条件的覆盖范围**。按范围重刷时，窗口要覆盖数据最晚可能变化的时间；按主键 Upsert 时，要按更新时间而不是创建时间取增量。

---

## 七、与 Power BI 增量刷新的关系

Power BI 导入模式的增量刷新属于方式①：它按 `RangeStart` / `RangeEnd` 对应的分区做整段替换。因此作为数据源的 SQL 表只需要能按时间范围重新查询出来，不要求有主键。表本身的 SQL 增量更新方式（①～④）与 Power BI 的增量刷新是两个独立的环节，可以分别选择。

Power BI 侧的配置方法见《RL E2E Customer Dashboard 增量刷新方案》。
