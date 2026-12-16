# PBIVizEdit 自定义视觉对象许可证购买指南

> 一句话理解：PBIVizEdit（pbivizedit.com）是 Power BI 第三方自定义视觉对象供应商，Pro 版视觉对象需要付费购买许可证，按年付费，本文说明怎么选档位、怎么填信息、国内银行卡能否支付。

---

## 一、购买入口

官网定价页：https://pbivizedit.com/pricing

购买流程共四步：

1. 选择许可证类型（License type）。
2. 选择用户数档位。
3. 点击 **Buy**，填写账单信息。
4. 点击 **Continue to payment**，进入付款页面完成付款。

---

## 二、许可证类型怎么选

规则是：所选类型必须覆盖所有最终用户访问报表的平台。

| 使用平台 | Single User | Team | Enterprise | External Users |
|---------|:-----------:|:----:|:----------:|:--------------:|
| Power BI Desktop | ✔ | ✔ | ✔ | ✔ |
| Power BI Web Service（app.powerbi.com） | ✘ | ✔ | ✔ | ✔ |
| Power BI Mobile | ✘ | ✔ | ✔ | ✘ |
| SharePoint | ✘ | ✔ | ✔ | ✘ |
| Internal Applications | ✘ | ✘ | ✔ | ✘ |
| Power BI Report Server（本地部署） | ✘ | ✘ | ✔ | ✘ |
| External Applications | ✘ | ✘ | ✔ | ✔ |
| Public Website | ✘ | ✘ | ✔ | ✔ |
| 导出 PPT / PDF（仅 Pro 版） | ✔ | ✔ | ✔ | ✔ |

选择方法：

- 报表发布在 Power BI Service 上 → 选 **Enterprise**。RL E2E 相关报表都发布在 Service 上，对应 Enterprise 档。
- 只在个人电脑上用 Power BI Desktop 制作和查看 → Single User 即可。
- 有外部客户访问（External Users 只覆盖对外场景）→ 仍然选 Enterprise，它的覆盖范围最全。

---

## 三、用户数档位怎么选

- 按**会创建或查看**该视觉对象报表的**总人数**选，不是同时在线人数。
- 档位分为：up to 100、up to 500、up to 2500、Unlimited Users。
- 价格按档位内的用户数计算，乘以 12 个月，**按年付费**。

以 Clustered Stacked Column Chart (Pro) 为例，Enterprise 档、up to 100：

| 单价（每人每月） | 用户数 | 月数 | 年付金额 |
|-----------------|-------|------|---------|
| $0.27 | 100 | 12 | $324 |

---

## 四、账单信息怎么填

| 字段 | 填写内容 |
|------|---------|
| Name | 购买人或账单联系人的姓名 |
| Email | 工作邮箱，许可证和收据会发送到这个邮箱 |
| Company | 公司英文全称，与营业执照或对外合同上的名称一致 |
| Company Address | 公司英文地址 |
| Company website（选填） | 公司官网 |
| License Owner | 许可证持有者名称，至少 5 个字符 |

注意事项：

- Email 务必填写常用邮箱，后续许可证邮件、续费通知都发到这里。
- License Owner 是许可证的归属标识，填写公司英文名或管理员姓名均可，但需记录下来，后续管理许可证时要用。
- 填写完成后点击 **Continue to payment** 进入付款页面，在付款页面确认前不会扣款。

---

## 五、国内银行卡能否支付

取决于卡面上有没有国际卡组织标志：

| 卡类型 | 能否支付 | 说明 |
|--------|---------|------|
| 仅银联标志（卡号通常以 62 开头） | 大概率不能 | 海外软件网站通常不走银联通道 |
| 带 Visa / Mastercard 标志的双币卡或全币种卡 | 可以 | 国内银行发行的即可，需开通境外网上支付和外币支付 |
| 带 Visa / Mastercard 标志的借记卡 | 可以 | 卡内需有足额美元或人民币，人民币自动购汇 |

补充说明：

- 人民币入账的卡可能被银行收取货币转换费，该费用由银行收取，与卖家无关。
- 定价页为动态加载页面，具体支持的付款方式以点击 **Continue to payment** 后的付款页面为准。
- 如需先试用，可点击 **Get Trial License** 获取 30 天免费试用，试用不需要绑定信用卡，到期也不会自动扣费。

---

## 六、替代方案：从 Microsoft AppSource 购买

Pro 版视觉对象同时支持在 Microsoft AppSource 上购买 Microsoft 管理的许可证，费用走微软账单。

| 对比项 | Microsoft 许可证（AppSource） | PBIVizEdit 许可证（官网） |
|--------|------------------------------|--------------------------|
| 支持平台 | Desktop、Web、Mobile、SharePoint、内部应用嵌入 | 全部平台 |
| 最小购买数量 | 1 人，按人头递增 | 按档位整批购买 |
| 付费周期 | 按月 / 按年 | 仅按年 |
| 付款方式 | 微软账单（信用卡，企业账户可走发票） | 官网付款页面提供的方式 |
| 购买入口 | AppSource 视觉对象页面 → Buy now | pbivizedit.com/pricing |

适用情况：

- 公司已有 Microsoft 365 或 Azure 企业账单 → 可走公司账单付款，不需要个人垫付外币。购买前先向公司 IT 或财务确认是否已有企业账单。
- 没有企业账单 → 仍需 Visa / Mastercard 卡，且不支持预付卡。

---

## 七、购买前检查清单

- [ ] 确认报表发布平台，据此选许可证类型（Service 上发布选 Enterprise）
- [ ] 统计会查看报表的总人数，选择覆盖的档位
- [ ] 准备公司英文名称、英文地址
- [ ] 确认银行卡带 Visa / Mastercard 标志，并已开通境外网上支付
- [ ] 确认是公司采购还是个人购买，公司采购优先确认是否走微软企业账单
