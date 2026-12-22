import SwiftUI
import SiriCRouteCore

struct SafetyView: View {
    @EnvironmentObject private var store: ExperimentStore

    private let checklistItems = [
        "整机备份已完成并记录时间",
        "MobileGestalt 原始备份已导出到手机外",
        "改前原值已截图/填入 Gestalt 页",
        "Face ID 与听写改前正常",
        "回滚路径已确认（Revert/恢复原机型）",
        "不在 iOS 27 设备上用 Nugget",
        "Splork 不放进 LiveContainer 运行",
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("备份与回滚清单") {
                    ForEach(checklistItems, id: \.self) { item in
                        Toggle(item, isOn: checklistBinding(item))
                    }
                }
                Section("风险说明") {
                    Text("改 MobileGestalt/硬件伪装可能丢 Face ID、听写失效、系统不稳定，严重时需恢复设备丢数据。保持伪装即使 GPT 可用、Face ID 坏或恢复即失效，结论记不可日常用，不算成功。")
                    Text("本 App 第一版只做只读诊断：不写 MobileGestalt、不注入任何进程、不声称能绕过服务器校验。写入实验仍用 GestaltX/Nugget 按清单手动做。")
                }
                Section("签名说明（摘要）") {
                    Text("免费 Apple ID / SideStore 签名约 7 天过期需续签；App Group 需要证书与描述文件里有可用 App Group，免费 ID 能否拿到以签名工具实际结果为准。GestaltX 要求主 App 与分享扩展共用同一 App Group；本 App 第一版无扩展，entitlements 里的 App Group 是占位，签名时换成你证书里的。")
                    Text("Splork 本体不要在 LiveContainer 里运行，会破坏其 App Group 容器；GestaltX 1.2.3 有条件支持 LiveContainer（27.3+ 需额外空 App Group）。本 App 是普通沙盒 App，放哪都能跑，但也因此读不到系统 Gestalt 缓存。")
                }
                Section("停止条件") {
                    Text("任一组出现 Face ID 失效且恢复后不回来、系统不稳定、数据异常，立即停 C 档并回滚，不做下一组。")
                }
            }
            .navigationTitle("安全")
        }
    }

    private func checklistBinding(_ item: String) -> Binding<Bool> {
        Binding(
            get: { store.state.safetyChecklist[item] ?? false },
            set: { store.state.safetyChecklist[item] = $0 })
    }
}
