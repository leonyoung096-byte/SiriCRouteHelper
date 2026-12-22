import Foundation

/// Builds the Markdown report the user sends back for analysis.
/// Mirrors `c-route/test-log-template.md` fields.
public enum ReportBuilder {

    /// Escape a user-entered value for a Markdown table cell.
    static func cell(_ value: String) -> String {
        value.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "|", with: "\\|")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
    }

    public struct DeviceSummary: Equatable {
        public var machineIdentifier: String
        public var model: String
        public var systemName: String
        public var systemVersion: String
        public var region: String
        public var language: String
        public var timeZone: String

        public init(machineIdentifier: String, model: String, systemName: String,
                    systemVersion: String, region: String, language: String,
                    timeZone: String) {
            self.machineIdentifier = machineIdentifier
            self.model = model
            self.systemName = systemName
            self.systemVersion = systemVersion
            self.region = region
            self.language = language
            self.timeZone = timeZone
        }
    }

    public static func build(
        device: DeviceSummary,
        state: ExperimentState,
        gestaltInspection: GestaltPlist.Inspection?,
        generatedAt: Date = Date()
    ) -> String {
        let formatter = ISO8601DateFormatter()
        var out: [String] = []
        out.append("# C 档实验报告（SiriCRouteHelper 导出）")
        out.append("")
        out.append("目的：解决老机型无法使用 GPT 拓展、卡在 Siri AI 测试名单/waitlist 的问题。waitlist 消失不算成功，必须原生 GPT 拓展真回答才算。")
        out.append("")
        out.append("- 生成时间：\(formatter.string(from: generatedAt))")
        out.append("- 设备标识：\(device.machineIdentifier)（\(device.model)）")
        out.append("- 系统：\(device.systemName) \(device.systemVersion)")
        out.append("- 地区/语言：\(device.region) / \(device.language)；时区 \(device.timeZone)")
        out.append("- Apple Intelligence 占用（手填）：\(state.modelStorageText.isEmpty ? "未填" : state.modelStorageText)")
        if !state.deviceNotes.isEmpty {
            out.append("- 设备备注：\(state.deviceNotes)")
        }
        out.append("")
        out.append("## 设备自检")
        for (key, value) in state.deviceChecklist.sorted(by: { $0.key < $1.key }) {
            out.append("- [\(value ? "x" : " ")] \(key)")
        }
        if state.deviceChecklist.isEmpty {
            out.append("- 未填写")
        }

        out.append("")
        out.append("## MobileGestalt 只读记录")
        if let inspection = gestaltInspection {
            out.append("- 来源：\(inspection.sourceDescription)")
            out.append("- 顶层键 \(inspection.topLevelKeyCount) 个，CacheExtra 键 \(inspection.cacheExtraKeyCount) 个")
            out.append("")
            out.append("| 键 | 匹配键 | 值 |")
            out.append("|---|---|---|")
            for row in inspection.rows {
                out.append("| \(cell(row.displayName)) | \(cell(row.matchedKey ?? "未找到")) | \(cell(row.value ?? "")) |")
            }
        } else {
            out.append("- 未导入 plist（直读无权限时属预期，见安全页说明）")
        }
        if !state.gestaltManualValues.isEmpty {
            out.append("")
            out.append("手填原值：")
            for (key, value) in state.gestaltManualValues.sorted(by: { $0.key < $1.key })
            where !value.isEmpty {
                out.append("- \(key)：\(value)")
            }
        }
        if !state.gestaltSourceNote.isEmpty {
            out.append("- 来源备注：\(state.gestaltSourceNote)")
        }

        out.append("")
        out.append("## 实验组结果")
        out.append("")
        out.append("| 组 | 设备 | 只改的变量 | 完成 | 结果 | 备注 | 更新时间 |")
        out.append("|---|---|---|---|---|---|---|")
        for group in ExperimentCatalog.groups {
            let record = state.groupRecords[group.id] ?? ExperimentState.GroupRecord()
            let notes = cell(record.notes)
            out.append("| \(group.id) \(group.title) | \(group.device) | \(group.onlyVariable) | \(record.done ? "是" : "否") | \(record.result) | \(notes) | \(record.updatedAt) |")
        }

        out.append("")
        out.append("## Waitlist 与 GPT 拓展链接记录")
        out.append("")
        out.append("| 组 | Join Waitlist 状态 | 点了之后 | 模型下载量变化 | GPT 拓展链接结果 |")
        out.append("|---|---|---|---|---|")
        for group in ExperimentCatalog.groups {
            let record = state.groupRecords[group.id] ?? ExperimentState.GroupRecord()
            out.append("| \(group.id) | \(cell(record.waitlistAppeared)) | \(cell(record.waitlistAfterTap)) | \(cell(record.modelDownloadChange)) | \(cell(record.gptLinkResult)) |")
        }
        out.append("")
        out.append("> waitlist 消失、入口出现、模型下载完成都不算成功；只有 GPT 拓展链接结果为真回答才算。")

        out.append("")
        out.append("## 安全清单")
        for (key, value) in state.safetyChecklist.sorted(by: { $0.key < $1.key }) {
            out.append("- [\(value ? "x" : " ")] \(key)")
        }
        if state.safetyChecklist.isEmpty {
            out.append("- 未填写")
        }

        if !state.lastLogMarkdown.isEmpty {
            out.append("")
            out.append("## 最近一次日志分析")
            out.append("")
            out.append(state.lastLogMarkdown)
        }

        out.append("")
        out.append("> 成功只认固定测试题由原生 ChatGPT 拓展真回答（截图含问题、回答、ChatGPT 来源标识）+ 同时间段日志。入口、跑马灯、did connect 不算成功。")
        return out.joined(separator: "\n") + "\n"
    }
}
