# 多轮测试 / 修改 / 优化记录

目的：解决老机型无法使用 GPT 拓展、卡在 Siri AI 测试名单/waitlist。
本地 Linux 无 Swift/Xcode，以下复测均为静态检查 + Python 镜像逻辑验证，
**不等于真机/Xcode 编译通过**；真编译以 GitHub Actions `swift test` +
`xcodebuild` 为准，真机效果以设备实测为准。

运用的 skill：`diagnosis_and_fix_iteration_discipline`（先读一手证据、
查能力上限、单变量、交付前全量审计 diff/兼容/未验项）、
`real_code_preview_verification`（UI 只按真实代码结构自查，不用模拟图
冒充真机截图）、`muse-active-learning`（卡住时先查已有方法/一手来源，
本轮问题均在本地证据内解决，未需外部搜索）。

## 第 1 轮 静态/工程

问题 → 修复 → 复测：
- 图标 PNG 为 RGBA 带 alpha，actool/App Store 规范不接受 → 压平为 RGB
  白底 1024×1024 → static_check 新增 color type 检查 PASS。
- project.yml 无 scheme，`xcodebuild -scheme` 可能找不到共享 scheme →
  新增 schemes 定义 → static_check 校验 PASS。
- sources 把 .entitlements / 将生成的 Info.plist 当源文件 → 加 excludes。
- `UILaunchStoryboardName: ""` 无启动屏 → 改 `UILaunchScreen: {}`。
- TARGETED_DEVICE_FAMILY 含 iPad 但只做 iPhone 竖屏 → 改 "1"。
- 部署版本 iOS 17.0，覆盖 11 的 18.4.1 与 14 Pro 的 27.x；所用 API
  （NavigationStack/LabeledContent/ShareLink/fileImporter/foregroundStyle/
  Locale.region 等）均为 iOS 16/17 级，无超版本 API（grep 核对）。
- static_check 依赖上级目录 analyze_packet_tunnel.py，清仓进 VCam 后会崩
  → 改为可选（standalone 跳过 Python 侧）。

## 第 2 轮 逻辑

- 域名匹配取列表首个命中：apple-relay.mask.apple-dns.net 被误读为
  mask.apple-dns.net，seed.siri.apple.com 被误读为 siri.apple.com，
  api.apple-cloudkit.com 被误读为 apple-cloudkit.com → Swift 与 Python
  版都改最长匹配 → logic_check 三例 PASS，新增 Swift 单元测试。
- Gestalt 值 Bool 桥接 NSNumber，true 会显示 1 → 先判 CFBoolean 类型，
  true/false 与整数 1/2 分开 → 新增单元测试（bool/字符串/整数/缺键/
  非字典 plist）。
- 报告表格用户输入含 `|`/换行会破表 → 新增 cell() 转义并应用到
  Gestalt 行、实验备注、waitlist/GPT 行 → logic_check + 单元测试 PASS。
- ExperimentState 旧 JSON 缺新字段时整表解码失败、记录全丢 → 自定义
  tolerant decode（decodeIfPresent + 默认值，17 处）→ 单元测试覆盖。
- 日志判定六例合成日志（guzzoni 正常、relay 服务器断开、节点超时、
  MITM 证书失败、QUIC 被拦、空日志）Python 版全 PASS；Swift/Python
  域名表 38 个完全一致（logic_check 对照）。
- ExperimentStore 每敲一个字写全量 JSON → 0.5 秒防抖 + saveNow()；
  LogAnalyzerView 重复 parse 两遍 → 用 analyze() 一次结果；
  日志导入只认 UTF-8 → usedEncoding 自动探测。

## 第 3 轮 UI/体验（真实代码结构自查，无模拟图）

- 五页均为原生设置风：Form/List 分组、Toggle、Picker、底部五标签、
  系统色（.secondary/.orange/.red/.green）深浅色自适应，无硬编码背景。
- Gestalt 页无解析结果时空白 → 加空状态说明（未找到≠不存在）。
- 日志页无结果时空白 → 加空状态；导入没选文件静默无反应 → 两处
  fileImporter 都补错误提示。
- 安全页 `.font(.footnote)` 挂在 NavigationStack 上连标题/开关一起变小
  → 移除，恢复系统字号（Dynamic Type）。
- 报告分享只是纯文本 → 写临时 .md 文件分享，可直接保存回传；
  打开报告时 saveNow() 落盘。
- 中文文案 + 英文原名对照保留（Apple Intelligence & Siri / ChatGPT /
  Join Waitlist / Region Code / Sales Region）。

## 第 4 轮 构建 workflow

- `on:` 加引号（YAML 1.1 会把 on 解析成布尔 true）；加
  permissions: contents: read、concurrency 取消旧跑、push 不再用
  paths "**"（漏 dotfile 且无意义）。
- swift test / xcodebuild 输出 tee 到日志，失败时 upload-artifact
  上传 build-logs；pipefail 保证管道失败不被吞。
- 打包前验可执行文件存在、Info.plist plutil -lint；打包后 unzip -l
  验 Payload 内 app 与 Info.plist；artifact 名带 run_number + sha，
  if-no-files-found: error。
- 未做 DerivedData 缓存：未签名构建缓存收益小、污染风险大，明确不加。

## 复测结果

- `python3 scripts/static_check.py`：PASS（见 README 自查记录更新）。
- `python3 scripts/logic_check.py`：LOGIC-CHECK PASS。
- `python3 ../analyze_packet_tunnel.py --self-test`：SELF-TEST PASS。
- Swift 单元测试已扩充（最长域名、Gestalt bool/类型/非字典、容错解码、
  报告转义/waitlist），但本地无 Swift，未实际运行。

## 未验项（只能 GitHub Actions / 真机验证）

- XcodeGen 生成工程、swift test、xcodebuild 未签名构建、ad-hoc 签名、
  IPA 打包与 SideStore/AltStore 重签安装。
- 真机五页布局、深浅色、Dynamic Type、fileImporter 选文件、
  ShareLink 分享 .md、状态持久化跨重启。
- 直读系统 Gestalt 缓存的实际报错文案（预期沙盒无权限）。
- 原生 GPT 拓展能否链接成功：App 只记录实验结果，不证明、不绕过。
