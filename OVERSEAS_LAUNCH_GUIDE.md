# KaelCat 海外上架与收款实操指南（Dodo / Waffo 先跑通 + Paddle 同步申请）

> 版本基线：KaelCat 1.3 · 更新日期：2026-12-28
> 适用路线：**个人主体、中国大陆身份、无海外公司**，先通过 Dodo Payments / Waffo Pancake 收款，同时递交 Paddle 审核。

---

## 〇、本次已经为你做好的东西（无需重写）

| 内容 | 本地位置 | 线上地址（推送 `main` 且 Pages 构建完成后生效） |
| --- | --- | --- |
| 英文官网首页（产品卖点、截图、隐私数据流图、价格卡、安装说明、FAQ） | `site/index.html` | `https://kaelzhang321.github.io/KaelCat/en/` |
| 完整英文 EULA（14 节） | `legal/EULA.en.txt` | `https://kaelzhang321.github.io/KaelCat/en/legal/eula/` |
| 英文隐私政策（13 节） | `legal/PRIVACY_POLICY.en.txt` | `https://kaelzhang321.github.io/KaelCat/en/legal/privacy/` |
| 英文退款政策（10 节，默认 14 天退款保证） | `legal/REFUND_POLICY.en.txt` | `https://kaelzhang321.github.io/KaelCat/en/legal/refund/` |
| MIT 与版权双轨声明页 | `LICENSE` + `NOTICE.txt` | `https://kaelzhang321.github.io/KaelCat/en/legal/open-source-notice/` |
| 售后/下载引导页（供支付平台配置跳转） | `site/thanks/index.html` | `https://kaelzhang321.github.io/KaelCat/en/thanks/` |
| 网站配置与自动同步脚本 | `site/assets/site-config.js` + `scripts/sync_legal_and_site.py` | 修改配置后运行脚本，会自动生成并同步到 `docs/en/` |
| 本机构建脚本（扩展版，默认行为不变） | `scripts/build_macos_app.sh` | 继续用 `PawCursor Local Signing` 保证你自己电脑不丢输入监控权限 |
| Developer ID + universal2 公证打包脚本 | `scripts/package_notarized_release.sh` | 一键产出 arm64 + x86_64 双架构、已公证钉票（staple）的 DMG 和 ZIP |

**已经顺手做的产品适配**：
- App 内部已打包 `EULA.en.txt`、`PRIVACY_POLICY.en.txt`、`REFUND_POLICY.en.txt`（以及原有 `LICENSE`、`EULA.txt`、`NOTICE.txt`）。
- 英文界面（`lang >= 2`）点击底部 `Commercial EULA` 会直接打开完整英文 `EULA.en.txt`，中文界面仍打开中文 `EULA.txt`。
- 英文/非中文界面的薪资计算金额显示 `$`，中文界面保持 `¥`；薪资弹牌播报在非中文模式下使用英文单位和 `$`。
- 本地自签 DR 不变（`com.pawcursor.macos` + `PawCursor Local Signing` 指纹），你自己的日常机器权限不受任何影响。

**为什么没有直接把正式安装包放到官网 Download 按钮上？**
因为海外平台（Dodo/Waffo/Paddle）审核员最忌讳“官网宣传收费，下载按钮却给免费未签名包”或者“未签名包触发 Gatekeeper 拦截”。
正式售卖包必须先用你自己的 **Apple Developer ID** 证书签名并经过苹果官方公证，然后**上传到收款平台的商品交付区**（Dodo 的 Digital Files、Waffo 文件交付、Paddle 文件交付），由平台在买家付款成功后自动发下载链接/授权交付。GitHub 现有的免费 `v1.3` Release 保持原样，作为开源信用背书即可（不要拿未公证包覆盖它）。

---

## 一、第 1 步：Apple Developer 账号、Developer ID 证书与公证凭证（约 30–60 分钟，不含苹果身份审核）

没有这一步，海外普通用户双击 App 会看到“无法打开，因为无法验证开发者”或“已损坏”。**必须本人付费办理，脚本不能代替你付款和实名认证。**

### 1.1 加入 Apple Developer Program（$99/年）
1. 打开 <https://developer.apple.com/programs/enroll/>，用你常用的 Apple ID 登录并登记个人身份（需身份证/护照、银行卡，姓名拼音与证件一致）。
2. 支付 $99/年，等待苹果邮件确认账号激活（个人账号通常几小时到 2 天）。
3. 激活后在 <https://developer.apple.com/account> 查看 **Membership details → Team ID**（10 位字母数字，记下来）。

> 如果将来软件年流水超过 100 万美元前想省 15% 苹果佣金：本路线走官网直销（MoR 收款）**不走 App Store 内购**，本身就不交苹果 15%/30% 佣金；小企业计划（Small Business Program）只影响 App Store 销售佣金。参考：<https://developer.apple.com/cn/app-store/small-business-program/>

### 1.2 创建并安装 Developer ID Application 证书
1. 在 Mac 上打开 **钥匙串访问（Keychain Access）** → 菜单栏「钥匙串访问」→「证书助理」→「从证书颁发机构请求证书…」：
   - 用户电子邮件地址：填你的 Apple ID 邮箱；
   - 常用名称：填你的英文姓名；
   - 请求类型选「存储到磁盘」，保存 `.certSigningRequest`（CSR）文件。
2. 打开 <https://developer.apple.com/account/resources/certificates/list> → 点 `+` → 在 Software 分类下选择 **Developer ID Application**（注意：不是 Mac App Distribution，Mac App Distribution 只能上架 App Store）→ 上传 CSR → 下载 `.cer`。
3. 双击 `.cer` 导入登录钥匙串。
4. 验证终端能看到证书：
   ```bash
   security find-identity -v | grep "Developer ID Application"
   ```
   记下完整证书名，形如 `Developer ID Application: Your Name (ABCDE12345)`。如果列表里只有证书没有私钥（比如换过电脑），说明私钥不在本机，需要重新用本机 CSR 申请或从原电脑导出 `.p12`。

### 1.3 配置苹果公证凭证（只需做一次，存入本机钥匙串）
1. 登录 <https://account.apple.com/> → 「登录与安全」→「App 专用密码」（App-Specific Passwords）→ 生成一个密码（16 位，格式 `xxxx-xxxx-xxxx-xxxx`），只显示一次，先记在密码管理器里。
2. 在终端执行（把 `TeamID` 换成 1.1 查到的 10 位 Team ID，回车后按提示粘贴 App 专用密码）：
   ```bash
   xcrun notarytool store-credentials KaelCat-Notary \
     --apple-id "你的AppleID邮箱" \
     --team-id "你的TeamID"
   ```
3. 测试凭证是否有效：
   ```bash
   xcrun notarytool history --keychain-profile "KaelCat-Notary"
   ```
   能正常返回历史记录（空列表也算成功）即可。

### 1.4 一键生成 universal2（Intel + Apple Silicon）已公证安装包
```bash
cd /Users/kael/WorkSpaces/OrcaProjects/Kael-Cat/PawCursor-macOS

# 如果钥匙串里只有一张 Developer ID Application 证书，连身份参数都可以省略：
./scripts/package_notarized_release.sh 1.3

# 有多张证书时显式指定：
DEVELOPER_ID_IDENTITY="Developer ID Application: Your Name (ABCDE12345)" \
  ./scripts/package_notarized_release.sh 1.3
```

脚本会自动完成（产物全部输出在 `dist/notarized/`，绝不覆盖你本机 `/Applications/KaelCat.app` 和 GitHub `dist/` 现有 arm64 安装包）：
- 编译 `arm64` + `x86_64` 两份 Release 二进制并 `lipo` 合并，校验两切片最低系统均为 macOS 13.0；
- 写入准确的 `Info.plist`（含 `NSInputMonitoringUsageDescription` 英文用途说明、`1.3` 版本号）；
- 打包全部 11 个基础音效、动物资源、7 份法律文件（含 3 份英文法律文件）；
- 先签内层二进制再签外层 App（Hardened Runtime + Apple 安全时间戳）；
- 上传苹果公证（`notarytool submit --wait`），公证通过后 `stapler staple` 钉票；
- 打成 DMG → 用 Developer ID 签 DMG → 再公证 DMG → 再 staple DMG；
- 额外给已 stapler 的 App 生成一份 ZIP（供偏好 ZIP 的用户/交付渠道使用），并生成 `SHA256SUMS.txt`。

**自检（公证完成后跑这两条应分别输出 `accepted` 和 `The staple and ticket are good.`）**：
```bash
spctl -a -vvv dist/notarized/KaelCat-1.3-macOS-universal.dmg
xcrun stapler validate dist/notarized/KaelCat-1.3-macOS-universal.dmg

# 验证 App 二进制包含双架构（把挂载后的 App 路径换成实际路径）：
# hdiutil attach dist/notarized/KaelCat-1.3-macOS-universal.dmg
# lipo -archs /Volumes/KaelCat*/KaelCat.app/Contents/MacOS/KaelCat
# 应输出：x86_64 arm64
```

> **权限提示（官网安装说明中已写给海外用户）**：正式版签名证书从 `PawCursor Local Signing` 变成你的 `Developer ID Application` 后，代码指定要求（DR）里的证书指纹会变化。首次运行正式版时，macOS 可能会要求重新勾选一次「输入监控」权限（系统设置 → 隐私与安全性 → 输入监控），这是正常现象。之后只要所有正式版本都固定用**同一张 Developer ID 证书**签名，后续覆盖安装升级不会再丢权限。

---

## 二、第 2 步：Dodo Payments 建品（官方准入国家含中国）

官方依据：Dodo 官方「可接受国家与地区」列表明确包含 **China**（以及 Hong Kong）；个人账户主体资格按**政府签发身份证件的国家**判定（自 2026-03-23 规则起），也就是说中国大陆身份证个人可以申请，不以是否有海外公司为前提。
参考文档：
- 准入国家列表：<https://docs.dodopayments.com/miscellaneous/accepted-countries-and-territories>
- 入门与模式说明：<https://docs.dodopayments.com/introduction>
- 一次性产品与数字文件交付：<https://docs.dodopayments.com/features/one-time-payment-products>

操作步骤：
1. 注册并登录 Dodo Payments 后台，创建 Business（个人主体选 Individual / Sole Proprietor，按页面要求填写拼音姓名、身份证与收款账户信息）。
2. 先用 **Test Mode**（测试模式）建品：
   - 进入 **Products → Add Product**，类型选 **One-time payment**（一次性买断，正好对应 EULA 里的 1.x 买断授权）；
   - 名称建议：`KaelCat for Mac — Desktop Pet (Lifetime 1.x License)`；
   - 定价建议：`US$14.99`（这是当前官网模板默认价格，你可以自定；上线前保持官网 `priceDisplay` 与平台价格完全一致）；
   - **Tax Category**（必填）：选软件/数字商品对应类别（如 `Software` / `Digital Goods`），MoR 会按这个类别代算各地 VAT/GST/销售税；
   - **Product Image**：上传 `site/assets/images/icon.png`（PNG/JPG/WebP 均可，文件大小 ≤ 3MB）；
   - **Entitlements → Digital Files**：上传你在第一节生成的 `dist/notarized/KaelCat-1.3-macOS-universal.dmg`（同时可把 `.zip` 作为第二个附件文件上传）。这样买家付款成功后由 Dodo 自动交付安装包，不需要你手动发邮件。
3. 用 Dodo 文档提供的测试卡跑一笔测试订单，确认：
   - 收银台页面能正常填写邮箱并支付；
   - 支付成功后能收到带下载链接的邮件、Digital Files 能下载到 DMG。
4. 完成 **Account Verification（账户验证/KYC）**：提交个人身份证件、地址证明与提现银行账户（按后台指引）。验证通过后才可切换 **Live Mode（正式模式）**。
5. 切到 **Live Mode**，确认商品已激活（Live 与 Test 是两套独立商品/链接，**别把测试链接填进正式官网**）。
6. 复制正式 **Payment Link**（形如 `https://checkout.dodopayments.com/buy/...` 或后台提供的正式支付链接），留作第四节填入官网配置。

---

## 三、第 3 步：Waffo Pancake 建品（无需海外公司、个人身份可收款）

官方依据与注意事项：
- 简介：<https://docs.waffo.ai/zh>
- 快速入门（注册、上线清单、永久链接、测试卡）：<https://docs.waffo.ai/zh/quickstart>
- 产品字段说明（重点：**只有一个跳转 URL，支付成功与失败共用**）：<https://docs.waffo.ai/zh/features/products>
- MoR 与费率说明（页面公示费率 **3.9% + $0.50**，法定卖方为香港的 Waffo.com Limited）：<https://www.waffo.ai/zh/features/mor>

操作步骤：
1. 打开 <https://pancake.waffo.ai/merchant/auth/signin>，用 Google / GitHub 账号或邮箱 Magic Link 登录（无需绑定信用卡即可注册）。
2. 创建商店（Store）：商店名称建议用 `KaelCat`，记下你的 **store-slug**。
3. 在 **测试环境** 新建一次性产品：
   - 类别：选「软件」或「数字商品」；
   - 币种与价格：USD `$14.99`（一次性产品最低 `$1`；Waffo 一次性产品也支持 CNY，但面向海外买家建议用 USD）；
   - 上传安装包文件（按后台文件交付字段上传公证后的 `KaelCat-1.3-macOS-universal.dmg`）。
   - **⚠️「跳转 URL」怎么填（关键坑位）**：Waffo 产品设置里的跳转 URL 是**付款成功后与付款失败/取消后都会跳转到的同一个地址**，所以**绝对不要直接填 DMG 下载直链或收银台链接**，否则付款失败的用户会被引导去下载。请填我们专门做好的兼容引导页：
     ```
     https://kaelzhang321.github.io/KaelCat/en/thanks/
     ```
     这个页面会引导已付款用户去查收 Waffo 的收据邮件/订单页下载文件，同时温和提示未付款或支付失败的用户重新点击购买。
4. 测试与发布：
   - 测试环境商品链接带 `?test=true`（形如 `https://pancake.waffo.ai/store/{store-slug}/product/{productId}?test=true`），可用官方测试卡跑通支付流程。
   - 按官方 quickstart 上线清单完成：
     1) 测试环境跑通收银台；
     2) 添加**打款账户**（提现银行卡/收款账户）；
     3) 填写 **Business Details**（商户/个人主体资料，税务表单按要求填写）；
     4) 确认正式定价；
     5) 将产品从测试**发布（Publish）到生产**。一次性产品首次发布前如果停留在草稿状态，前台正式链接不会正常售卖；发布后产品 ID 不变。
5. 拿到**正式购买链接**（注意：**不带 `?test=true`**）：
   `https://pancake.waffo.ai/store/{你的store-slug}/product/{正式productId}`

> 官网的 `site.js` 内置了安全拦截：只要链接带 `?test=true`、或者不是 `https://` 开头，就**不会**当成正式购买按钮展示（除非你手动把 `allowTestLinks` 改成 `true` 做预览），避免误把测试收银台开放给真实客户。

---

## 四、第 4 步：同时递交 Paddle 审核（MoR 备用与长期主力候选）

Paddle 同样支持个人/个体主体申请（具体以 Paddle 当期 KYC 审核为准），审核比 Dodo/Waffo 更重视**官网完整度与合规页面**，所以我们已经把审核员要看的页面全部准备好了。

1. 去 <https://www.paddle.com/> 申请成为卖家（Seller），选择个人/独资或对应主体类型，填写真实身份、地址与税务信息。
2. 官网/产品信息填写以下链接（推送代码并确认 Pages 生效后再提交，先自己用浏览器无痕模式打开确认返回 200）：
   - Website / Homepage：`https://kaelzhang321.github.io/KaelCat/en/`
   - Terms / EULA：`https://kaelzhang321.github.io/KaelCat/en/legal/eula/`
   - Privacy Policy：`https://kaelzhang321.github.io/KaelCat/en/legal/privacy/`
   - Refund Policy：`https://kaelzhang321.github.io/KaelCat/en/legal/refund/`
3. 产品描述要点（可直接复制给 Paddle 审核说明）：
   - 产品名：KaelCat for Mac
   - 类型：One-time purchase software license（桌面宠物软件，macOS 13+）
   - 交付方式：Downloadable DMG/ZIP installer delivered digitally after purchase
   - 支持渠道：官网列出的支持邮箱（拿到 Paddle 审核反馈前建议先在 `site-config.js` 填上你的真实客服邮箱并同步）
   - 退款政策：14-day money-back guarantee（与 `/en/legal/refund/` 保持一致）
4. 审核通过后，在 Paddle 后台创建 Catalog Product（一次性买断，价格与官网一致），获取正式 Checkout 链接（或 Paddle.js 结账链接）。
5. 若 Paddle 要求官网展示支持邮箱：把邮箱填进 `site/assets/site-config.js` 的 `supportEmail`，运行同步脚本后官网页脚与联系区会自动显示（未填邮箱时页面不会编造虚假邮箱，而是提示“购买收据上的 support email”）。

---

## 五、第 5 步：把支付链接填进英文官网并上线（2 分钟）

编辑唯一需要改的配置文件：`site/assets/site-config.js`。当前内容结构如下：

```js
window.KAELCAT_SITE_CONFIG = {
  priceDisplay: "US$14.99",          // 改成与你平台后台完全一致的价格展示
  checkoutLive: true,                // 拿到正式支付链接后改为 true
  allowTestLinks: false,             // 正式环境必须保持 false
  checkout: {
    dodo: "https://...",             // Dodo 正式 Payment Link（没有则留空字符串 ""）
    waffo: "https://pancake.waffo.ai/store/xxx/product/yyy",  // Waffo 正式链接（不带 ?test=true）
    paddle: ""                       // Paddle 审核下来后填上；留空的渠道按钮不会展示
  },
  supportEmail: "support@你的域名.com", // 填你真实用来收售后邮件的邮箱
  publicSiteUrl: "https://kaelzhang321.github.io/KaelCat/en/"  // 若换了独立域名，改这里
};
```

然后运行同步脚本（会自动重新生成 4 个法律 HTML 页、校验所有本地链接与锚点、同步镜像到 `docs/en/`）：

```bash
python3 scripts/sync_legal_and_site.py
git add site docs/en legal scripts Sources EULA.txt NOTICE.txt OVERSEAS_LAUNCH_GUIDE.md
git commit -m "Configure live checkout links and support contact"
git push origin main
```

推送后用 `gh api repos/KaelZhang321/KaelCat/pages/builds/latest` 确认最新 Pages 构建状态为 `built`，再打开 `https://kaelzhang321.github.io/KaelCat/en/` 无痕窗口确认购买按钮可点击并跳到正式收银台。

> 注意：GitHub Pages 的源当前配置为 `main` 分支的 `/docs` 目录，根路径 `/` 仍然是原来的中文介绍页 `docs/index.html`，英文官网放在 `/en/` 下，互不冲突。

---

## 六、可选：绑定独立域名（如 `kaelcat.com`）

1. 购买域名后，如果域名直接绑在 GitHub Pages 上（Cloudflare / Vercel 同理）：
   - 在仓库根目录或 `docs/` 放 `CNAME` 文件（内容为 `kaelcat.com`），并在 GitHub 仓库 Settings → Pages 填入 Custom domain，在域名 DNS 服务商添加 CNAME/A 记录指向 GitHub Pages（参考 `site/CNAME.example`）。
   - 把 `site/assets/site-config.js` 的 `publicSiteUrl` 改成 `https://kaelcat.com/`。`site/` 内资源与法律页链接均使用相对路径（`legal/...`、`assets/...`、`./`），所以只要把 `site/` 目录里的全部内容部署到独立域名根目录即可直接正常工作（同步脚本也会更新 canonical / og:url / `sitemap.xml` / `robots.txt`）。
   - 运行 `python3 scripts/sync_legal_and_site.py` 更新 canonical / og:url / `sitemap.xml` / `robots.txt` 后提交推送。
2. 域名邮箱：海外用户很看重客服邮箱域名（`support@你的域名.com` 比 `qq.com` 可信度高很多），可用 Cloudflare Email Routing 免费把 `support@你的域名.com` 转发到你现有邮箱，再配 SMTP 发信即可。

---

## 七、税务、收汇与合规注意（中国大陆个人出海）

1. **海外消费税/VAT/GST**：Dodo、Waffo、Paddle 都属于 **Merchant of Record（MoR，记录商户）** 模式——海外买家账单上的法定卖方是平台，销售税/VAT/GST 由平台代收代缴，你不需要自己去注册欧美税号。
2. **美国税务表单**：平台给中国大陆个人打款前通常会要求在线填写 **W-8BEN**（个人非美国税务居民声明表），如实填写中国税收居民身份和身份证号（Foreign TIN）即可。
3. **结汇回国**：按平台支持绑定你的本人银行卡或跨境收款账户（不同平台支持人民币电汇、Payoneer、PingPong、Wise 等的方式不同，以后台 Payout / Balance 页面列出的渠道为准）。保留好平台结算单与交易明细。
4. **国内个人所得税**：海外平台代扣代缴的是**海外买家的间接税**，不免除你在中国境内的个人所得税纳税义务。个人取得经营/特许权使用费类收入应依法办理申报（可咨询当地税务局或专业会计，年度个税汇算时主动申报境外所得）。
5. **EULA 默认参数提醒（你有权随时改）**：目前英文与中文 EULA 默认写的是「单个个人授权最多 **3 台** Mac」「**1.x** 版本内免费更新」、退款政策默认「**14 个自然日**无理由退款保证」、官网默认标价「**US$14.99**」。这四项都是可商业决策的默认值，如果你想改成 2 台设备、或者 30 天退款、或者调价到 $19.99，告诉我一声即可全渠道同步改掉。

---

## 八、开卖前最后一张自检清单

- [ ] Apple Developer Program 已激活，`security find-identity -v` 能看到 Developer ID Application 证书
- [ ] `KaelCat-Notary` keychain profile 测试通过
- [ ] `./scripts/package_notarized_release.sh 1.3` 跑通，`spctl -a -vvv` 对 DMG 输出 `accepted`
- [ ] Dodo 或 Waffo 至少一家完成正式产品发布 + 打款账户 + 主体 KYC 验证
- [ ] 已在测试环境用测试卡完整跑通一笔付款并下载安装包验证安装
- [ ] `site-config.js` 填入正式链接、价格、`checkoutLive: true`、真实客服邮箱
- [ ] 运行 `sync_legal_and_site.py` 并 push，无痕窗口验证英文官网和各法律链接全部返回 200
- [ ] （可选）处理公开仓库 git 历史里已删除素材的问题：当前 `main` 与 `v1.3` 工作树已干净，但旧 commit 历史里仍存有早期已删除的未授权素材。如想彻底清掉公开历史，需要 `git filter-repo` 重写历史并强推（会改变所有 commit hash，执行前务必备份仓库并先确认是否要这么做）。
