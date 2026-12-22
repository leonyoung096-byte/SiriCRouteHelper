import SwiftUI
import SiriCRouteCore

struct DeviceView: View {
    @EnvironmentObject private var store: ExperimentStore

    private let checklistItems = [
        "Apple Intelligence 入口出现",
        "新 Siri 界面/跑马灯出现",
        "GPT 拓展入口出现",
        "模型 Downloading 已消失",
        "Face ID 正常",
        "听写正常",
        "小火箭美国出口已验证",
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    StatusCard(
                        title: "C 档实验助手",
                        subtitle: "目标：过 Siri AI waitlist + GPT 拓展真回答",
                        systemImage: "sparkles",
                        tint: .orange)
                }
                Section("设备信息 Device") {
                    LabeledContent("机型标识", value: DeviceInfo.machineIdentifier)
                    LabeledContent("型号", value: DeviceInfo.summary.model)
                    LabeledContent("系统", value: "\(DeviceInfo.summary.systemName) \(DeviceInfo.summary.systemVersion)")
                    LabeledContent("地区", value: DeviceInfo.summary.region)
                    LabeledContent("语言", value: DeviceInfo.summary.language)
                    LabeledContent("时区", value: DeviceInfo.summary.timeZone)
                    LabeledContent("可用空间", value: DeviceInfo.freeDiskText)
                }
                Section("Apple Intelligence 入口自检（手动确认）") {
                    Text("对照英文原名：Settings > Apple Intelligence & Siri / ChatGPT / Join Waitlist")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ForEach(checklistItems, id: \.self) { item in
                        Toggle(item, isOn: checklistBinding(item))
                    }
                    TextField("模型占用大小（如 5.56 GB，看设置里现查）",
                              text: $store.state.modelStorageText)
                    TextField("备注（Apple ID 地区/商店地区/Siri 语言）",
                              text: $store.state.deviceNotes, axis: .vertical)
                }
                Section {
                    Text("入口出现、跑马灯、开关能开都不等于 GPT 拓展成功。成功只认固定测试题真回答加同时间段日志。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设备")
        }
    }

    private func checklistBinding(_ item: String) -> Binding<Bool> {
        Binding(
            get: { store.state.deviceChecklist[item] ?? false },
            set: { store.state.deviceChecklist[item] = $0 })
    }
}
