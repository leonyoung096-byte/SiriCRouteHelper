# 清仓覆盖 VCam 步骤（leonyoung096-byte/VCam）

用户原话：「仓库用现有的vcam」「你直接清仓修改」。
本目录（ipa/）即覆盖后的仓库根。**本地整理完成，实际推送由主聊执行
并读回验证**；推送前确认目标仓库就是 leonyoung096-byte/VCam。

## 要删除的旧文件（VCam 现有内容，全部清掉）

- `.github/`（旧 workflow 目录，整个删；新 workflow 在同路径新增）
- `.gitignore`（旧版删，新版同名新增）
- `Makefile`
- `MediaManager.h`
- `MediaManager.m`
- `README.md`（旧版删，新版同名新增）
- `Tweak.xm`
- `VCam.plist`
- `control`
- `layout/`（整个目录）
- `setup.sh`
- `vcamsettings/`（整个目录）
- 仓库里其余一切旧文件/目录（清仓 = 根目录只剩下面新增清单）

## 要新增的文件（本包全部 28 个文件，原样放到仓库根）

- `.github/workflows/build-ipa.yml`
- `.gitignore`
- `ITERATION-LOG.md`
- `README.md`
- `SiriCRouteCore/Package.swift`
- `SiriCRouteCore/Sources/SiriCRouteCore/ExperimentModels.swift`
- `SiriCRouteCore/Sources/SiriCRouteCore/GestaltPlist.swift`
- `SiriCRouteCore/Sources/SiriCRouteCore/LogAnalyzer.swift`
- `SiriCRouteCore/Sources/SiriCRouteCore/ReportBuilder.swift`
- `SiriCRouteCore/Tests/SiriCRouteCoreTests/LogAnalyzerTests.swift`
- `SiriCRouteHelper/Assets.xcassets/AppIcon.appiconset/Contents.json`
- `SiriCRouteHelper/Assets.xcassets/AppIcon.appiconset/Icon-1024.png`
- `SiriCRouteHelper/Assets.xcassets/Contents.json`
- `SiriCRouteHelper/ContentView.swift`
- `SiriCRouteHelper/Models/DeviceInfo.swift`
- `SiriCRouteHelper/Models/ExperimentStore.swift`
- `SiriCRouteHelper/SiriCRouteHelper.entitlements`
- `SiriCRouteHelper/SiriCRouteHelperApp.swift`
- `SiriCRouteHelper/Views/DeviceView.swift`
- `SiriCRouteHelper/Views/GestaltView.swift`
- `SiriCRouteHelper/Views/LogAnalyzerView.swift`
- `SiriCRouteHelper/Views/SafetyView.swift`
- `SiriCRouteHelper/Views/StatusCard.swift`
- `SiriCRouteHelper/Views/WizardView.swift`
- `VCAM-OVERWRITE.md`
- `project.yml`
- `scripts/logic_check.py`
- `scripts/static_check.py`

## 覆盖步骤（主聊执行）

1. 克隆/打开 leonyoung096-byte/VCam，确认仓库名与 owner 无误。
2. 删除上面旧清单全部内容（保留 .git 历史，不 force-push 改历史，
   用一个清仓提交完成删除+新增）。
3. 把本目录全部文件复制到仓库根（注意 `.github/workflows/build-ipa.yml`
   必须在仓库根 .github 下，Actions 才认）。
4. 提交并推送 main；推送后读回仓库文件清单，与上面新增清单逐项对齐，
   确认旧文件（Makefile/Tweak.xm/VCam.plist/control/layout/vcamsettings
   等）已不在仓库。
5. Actions 页确认 Build unsigned IPA 被触发/可手动运行；构建结果
   （swift test + xcodebuild + artifact）以 Actions 实际日志为准，
   本地未编译、未生成 IPA，不要把推送成功当构建成功。
6. 下载 artifact 未签名 IPA 后，SideStore/AltStore 重签安装真机验。

## 注意

- Bundle ID `com.example.SiriCRouteHelper` 与 App Group
  `group.com.example.siricroutehelper` 是占位，签名时换证书真实值。
- 本 App 第一版只读诊断，不写 MobileGestalt、不声称绕过服务器校验；
  目的与实验方法见 README.md / ITERATION-LOG.md。
