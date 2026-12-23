# SiriCRouteHelper — C 档实验助手（IPA 工程）

**目的：解决老机型无法使用 GPT 拓展、卡在 Siri AI 测试名单/waitlist 的问题。**
对象是 iPhone 11（iOS 18.4.1）与美版 iPhone 14 Pro（iOS 27.x）这类已强开新 Siri 界面/跑马灯、但原生 GPT 拓展链接不到的机器。本 App 是 C 档实验的配套工具：记录每组单变量实验的 waitlist 状态与 GPT 拓展链接结果、分析小火箭日志、导出报告回传。**waitlist 消失、入口出现、模型下载完成都不算成功，必须原生 GPT 拓展真回答才算。**

第一版只做只读诊断，不写 MobileGestalt、不注入进程、不声称能绕过服务器校验。写入实验仍按 C 档实验计划用 GestaltX/Nugget 手动做（计划文件不在本仓库内）。

## 功能（底部五标签）

1. **设备** — 机型标识/系统/地区/语言，Apple Intelligence 入口自检清单（入口、跑马灯、GPT 入口、Downloading、Face ID、听写、美国出口），模型占用手填。设置项保留英文原名对照（Settings > Apple Intelligence & Siri / ChatGPT / Join Waitlist）。
2. **Gestalt** — MobileGestalt 只读查看：尝试直读系统缓存（沙盒预期无权限，错误原文显示），或导入 GestaltX/Nugget 导出的 plist 解析 Region Code / Sales Region / generative flag / SiriMode / ProductType / Board / CacheUUID；另有原值记录表手填导出。
3. **向导** — G0–G9 / N0–N6 实验组逐组打勾、填结果；每组单独记录 **waitlist 状态**（Join Waitlist 是否出现、点了之后状态、模型下载量变化）与 **GPT 拓展链接结果**；固定测试题一键复制；报告预览/分享。
4. **日志** — 导入小火箭 PacketTunnel 日志文本，本地解析 guzzoni/mask-api/apple-relay、连接时长、断开原因；判定逻辑由 C 档日志分析脚本改写为 Swift，含自测样例一键载入。
5. **安全** — 备份/回滚清单、Face ID 风险、签名说明、停止条件。

报告导出：向导页「预览并导出报告」生成 Markdown（设备、自检、Gestalt 记录、实验组结果、waitlist 与 GPT 链接表、安全清单、最近日志分析），ShareLink 分享/保存。

## UI 参考

界面直接参考现有工具的设计语言：GestaltX / Nugget / WorkTweaks 那种 iOS 原生设置风——分组列表（Form/List）、开关、底部标签栏、系统色深浅色自适应、卡片式状态头。只参考布局与交互习惯，**没有复制任何图片素材或整段代码**；图标为本工程自绘生成。GestaltX 为 GPL-3.0（https://github.com/huami1314/GestaltX），本工程代码自写，未引用其代码；若将来 fork/引用 GestaltX/Splork/hotd0g 代码，分发必须履行 GPL-3.0 义务（保留许可证、开源对应源码）。

## 工程结构

```
ipa/                              ← 以此目录为 GitHub 仓库根
├── project.yml                   XcodeGen 工程描述
├── .github/workflows/build-ipa.yml
├── SiriCRouteCore/               Swift Package（纯 Foundation，可 swift test）
│   ├── Sources/SiriCRouteCore/    LogAnalyzer / GestaltPlist / 实验模型 / 报告生成
│   └── Tests/                    单元测试（与 Python 版自测同口径）
├── SiriCRouteHelper/             SwiftUI App（iOS 17+，覆盖 11 的 18.4.1 与 14 Pro 的 27.x）
│   ├── Views/                    设备/Gestalt/向导/日志/安全
│   ├── Models/                   状态持久化、设备信息
│   └── SiriCRouteHelper.entitlements
└── scripts/static_check.py       Linux 静态自查
```

## 怎么在 GitHub 上构建未签名 IPA

本地开发机是 Linux，没有 Xcode，**没有在此编译出 IPA**，不要把本目录当成已验证可装的包。构建走 GitHub Actions：

1. 把本目录（`ipa/`）作为仓库根推到 GitHub（私有仓库也可以，macOS runner 分钟计费注意）。
2. Actions 页手动运行 **Build unsigned IPA**（或 push 到 main 自动触发）。
3. workflow 在 `macos-15` runner 上：`swift test` 跑核心单元测试 → 装 XcodeGen 生成工程 → `xcodebuild build -sdk iphoneos CODE_SIGNING_ALLOWED=NO` → ad-hoc 签名嵌入 entitlements（供 SideStore/AltStore 识别，参考 GestaltX 分发 IPA 做法）→ 打包 `Payload/*.app` 为 `SiriCRouteHelper-unsigned.ipa` → 上传 artifact（保留 14 天）。
4. 下载 artifact，得到未签名 IPA，再签名安装（见下）。

若把工程放进已有仓库的子目录，workflow 里的路径要相应改（GitHub 只认仓库根 `.github/workflows/`）。

## 怎么签名安装

- **免费 Apple ID + SideStore/AltStore/Sideloadly**：导入未签名 IPA 用自己的 Apple ID 重签安装，约 7 天过期需续签；免费 ID 能装的 App 数量有限。第一版是普通沙盒 App，这样签就能跑全部功能（直读 Gestalt 缓存本来就预期失败，导入 plist 不受影响）。
- **App Group**：entitlements 里 `group.com.example.siricroutehelper` 是占位。GestaltX 的要求是证书与描述文件带至少一个可用 App Group、主 App 与分享扩展共用同一组；本 App 第一版无扩展、运行时不用 App Group。将来加分享扩展或写入功能时，必须换成你证书里真实存在的 App Group（指定 ID 证书），免费 ID 能否拿到以签名工具实际结果为准，不要假设。
- **Bundle ID**：`com.example.SiriCRouteHelper` 是占位，签名时按你的证书改（SideStore 通常会自动改）。
- **LiveContainer**：本 App 是普通 App，放 LiveContainer 能跑但没必要。注意 Splork 本体不要在 LiveContainer 里运行（会破坏其 App Group 容器）；GestaltX 1.2.3 有条件支持 LiveContainer（iOS 27.3+ 需额外空 App Group）。
- **iOS 27.3+ 写入路线**（下一版才涉及）：Splork 要求 App Group，hotd0g 连接还需 `com.apple.developer.siri` 或 VoiceShortcuts mach-lookup exception；这些不是免费 ID 随便能签的 entitlement。

## 为什么第一版只读、不写 MobileGestalt

1. 写入需要 hotd0g/Splork/worse_query 通道 + 带 App Group（27.3+ 还要 Siri entitlement）的签名，权限没在真机验证前写进去只会误导。
2. 写错标记/硬件身份可能掉 Face ID、听写失效、需恢复设备；先把记录、日志、报告这条证据链跑通，G0 基线先拿到。
3. 现有工具 GestaltX（14 Pro）/Nugget（11）已经能写，本 App 不重复造写入，先补它们没有的 waitlist/GPT 链接记录与日志判定。

下一版写入功能需要先验证：① 签名证书确实带可用 App Group（及 27.3+ 的 Siri entitlement）；② Splork 通道在目标机型/iOS 上能读到 MG cache（先只读验证，再谈写）；③ 原始备份导出与逐键回滚在真机演练过；④ Face ID/听写恢复路径确认。满足后才加写入，且默认关、逐项确认。

## 静态自查结果

在 Linux 上运行 `python3 scripts/static_check.py`（文件完整性、YAML/plist 解析、Swift 括号平衡、Swift 与 Python 判定文案一致、waitlist 目标文案存在）。结果见下方「自查记录」；这不等于编译通过，编译以 GitHub Actions 的 `swift test` + `xcodebuild` 为准。

### 自查记录

2026-12-23 多轮迭代后在 Linux 运行 `python3 scripts/static_check.py` 与 `python3 scripts/logic_check.py`：均 PASS（必需文件齐全含 ITERATION-LOG/VCAM-OVERWRITE；project.yml scheme/部署版本/sources 排除项校验；workflow 引号 on、只读权限、concurrency、失败日志；图标 1024×1024 RGB 无 alpha；Swift 括号平衡；判定文案一致；域名最长匹配、Gestalt bool、报告转义、容错解码等逻辑镜像验证）。详见 `ITERATION-LOG.md`。本地无 Swift/Xcode，未编译、未生成 IPA；真编译以 GitHub Actions 为准。

## 第一版能测什么 / 不能测什么

能测：App 能否签名安装打开；设备信息是否正确；导入 GestaltX 导出的 plist 能否解析关键键；向导记录/waitlist 表/报告导出是否完整；日志分析对真实 PacketTunnel 日志的判定是否与电脑上 Python 版一致。

不能测：原生 GPT 拓展能否链接成功（那是实验组本身的结果，App 只记录）；直读系统 Gestalt 缓存（沙盒预期失败）；任何写入效果（第一版不写）。

## 清仓覆盖到现有仓库 VCam

本目录即覆盖后的仓库根，目标仓库 leonyoung096-byte/VCam。
要删除的旧文件清单、要新增的全部文件清单与覆盖步骤见
`VCAM-OVERWRITE.md`；多轮测试修改记录见 `ITERATION-LOG.md`。

<!-- build retry 2026-12-23 -->
