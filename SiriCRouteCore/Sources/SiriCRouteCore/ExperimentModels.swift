import Foundation

/// C-route experiment definitions, mirrored from `c-route/C-PLAN.md`.
/// One variable per group; success is only a real native ChatGPT answer.
public struct ExperimentGroup: Identifiable, Codable, Equatable {
    public var id: String
    public var device: String
    public var title: String
    public var onlyVariable: String
    public var expectation: String
    public var rollback: String
    /// Groups that can cost Face ID / data; require backup + manual confirm.
    public var needsDeviceConfirm: Bool

    public init(id: String, device: String, title: String, onlyVariable: String,
                expectation: String, rollback: String, needsDeviceConfirm: Bool = false) {
        self.id = id
        self.device = device
        self.title = title
        self.onlyVariable = onlyVariable
        self.expectation = expectation
        self.rollback = rollback
        self.needsDeviceConfirm = needsDeviceConfirm
    }
}

public enum ExperimentCatalog {
    public static let fixedQuestions: [String] = [
        "Ask ChatGPT: Who is Jackie Chan? Answer in two sentences.",
        "Ask ChatGPT: Explain quantum entanglement to a 10-year-old in three sentences.",
        "請用 ChatGPT 回答：用三句話解釋量子糾纏。",
    ]

    public static let groups: [ExperimentGroup] = [
        ExperimentGroup(id: "G0", device: "14 Pro", title: "基线",
                        onlyVariable: "无（MITM 关、美国出口）",
                        expectation: "跑马灯在，GPT 拓展大概率报错；拿到基线日志",
                        rollback: "无需回滚"),
        ExperimentGroup(id: "G2", device: "14 Pro", title: "语言/地区",
                        onlyVariable: "设置区域台湾+繁体 → 美国+English (US)，Siri 语言同步",
                        expectation: "界面变英文，入口可能更全",
                        rollback: "改回台湾+繁体，重启"),
        ExperimentGroup(id: "G3", device: "14 Pro", title: "Region Code",
                        onlyVariable: "GestaltX Region Code → LL（不动 Sales Region）",
                        expectation: "地区门最干净的一组",
                        rollback: "GestaltX Revert 该预设，重启"),
        ExperimentGroup(id: "G4", device: "14 Pro", title: "generative flag",
                        onlyVariable: "Apple Intelligence Capability 关→开（已开则跳过）",
                        expectation: "入口/下载出现",
                        rollback: "Revert，重启"),
        ExperimentGroup(id: "G5", device: "14 Pro", title: "SiriMode",
                        onlyVariable: "Siri AI Mode 关→开（SiriMode=2，已开则跳过）",
                        expectation: "Siri AI 界面/waitlist",
                        rollback: "Revert，重启"),
        ExperimentGroup(id: "G6", device: "14 Pro", title: "改包 MITM 测试",
                        onlyVariable: "小火箭对 Siri 域名开 MITM（其余同 G0）",
                        expectation: "预期证书锁定断连；关 MITM 恢复即证明海外 MITM 不通",
                        rollback: "关 MITM，同题复测"),
        ExperimentGroup(id: "G1", device: "14 Pro", title: "台湾出口",
                        onlyVariable: "出口美国→台湾（其余同 G0）",
                        expectation: "若 GPT 看出口，台湾出口更差",
                        rollback: "切回美国节点"),
        ExperimentGroup(id: "G7", device: "14 Pro", title: "Sales Region",
                        onlyVariable: "Sales Region → LL/A（与 GestaltX 建议相反，YumEdit 路线）",
                        expectation: "可能触发地区激活，也可能 Face ID 异常",
                        rollback: "恢复原 Sales Region 并 Apply，重启；Face ID 用同设备备份恢复",
                        needsDeviceConfirm: true),
        ExperimentGroup(id: "G8", device: "14 Pro", title: "临时硬件伪装保持",
                        onlyVariable: "ProductType/Board/CPU → 15 Pro 级，保持伪装测 GPT",
                        expectation: "下载可能完成；Face ID 可能失效",
                        rollback: "恢复真实身份（同设备备份），重启，验 Face ID/听写",
                        needsDeviceConfirm: true),
        ExperimentGroup(id: "G9", device: "14 Pro", title: "恢复后复测",
                        onlyVariable: "G8 恢复真实身份后，不进设置页先问，再进设置页问",
                        expectation: "验证恢复即失效/进设置被打回",
                        rollback: "无（已是真实身份）"),
        ExperimentGroup(id: "N0", device: "iPhone 11", title: "基线",
                        onlyVariable: "无（MITM 关、美国出口、Siri 语言 English US）",
                        expectation: "入口在，复杂题报错，日志服务器断开候选",
                        rollback: "无"),
        ExperimentGroup(id: "N1", device: "iPhone 11", title: "QUIC",
                        onlyVariable: "block-quic → always-allow",
                        expectation: "relay UDP 不再被拦",
                        rollback: "改回原值"),
        ExperimentGroup(id: "N3", device: "iPhone 11", title: "改包 MITM 测试",
                        onlyVariable: "对 Siri 域名开 MITM",
                        expectation: "预期 pinning 断连",
                        rollback: "关 MITM 复测"),
        ExperimentGroup(id: "N2", device: "iPhone 11", title: "繁体语言",
                        onlyVariable: "Siri 语言 English US → 繁体（系统语言同步）",
                        expectation: "18.4 繁中 AI 大概率不可用，属证伪组",
                        rollback: "改回 English US"),
        ExperimentGroup(id: "N4", device: "iPhone 11", title: "保持伪装 16 Plus",
                        onlyVariable: "Nugget 伪装机型保持，不恢复，测 GPT",
                        expectation: "下载/入口最全，Face ID 可能失效",
                        rollback: "Nugget 恢复原机型，重启，验 Face ID",
                        needsDeviceConfirm: true),
        ExperimentGroup(id: "N5", device: "iPhone 11", title: "伪装目标 15 Pro",
                        onlyVariable: "伪装目标 16 Plus → 15 Pro（其余同 N4）",
                        expectation: "验证目标机型是否影响下载/GPT",
                        rollback: "恢复原机型",
                        needsDeviceConfirm: true),
        ExperimentGroup(id: "N6", device: "iPhone 11", title: "恢复后复测",
                        onlyVariable: "恢复真实机型后不进设置页先问，再进设置页问",
                        expectation: "验证恢复即失效",
                        rollback: "无"),
    ]
}

/// Everything the user records in the app; persisted as JSON in Documents.
public struct ExperimentState: Codable, Equatable {
    public struct GroupRecord: Codable, Equatable {
        public var done: Bool = false
        public var result: String = "未测"
        public var notes: String = ""
        public var updatedAt: String = ""
        // Waitlist tracking, separate from the result: the project goal is
        // getting old devices past the Siri AI waitlist AND linking the
        // GPT extension. Waitlist disappearing is not success on its own.
        public var waitlistAppeared: String = "未记录"
        public var waitlistAfterTap: String = ""
        public var modelDownloadChange: String = ""
        public var gptLinkResult: String = "未测"
        public init() {}

        private enum CodingKeys: String, CodingKey {
            case done, result, notes, updatedAt
            case waitlistAppeared, waitlistAfterTap, modelDownloadChange, gptLinkResult
        }

        // Tolerant decode: JSON saved by an older build (missing newer
        // fields) must not wipe the whole recorded state.
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            done = try c.decodeIfPresent(Bool.self, forKey: .done) ?? false
            result = try c.decodeIfPresent(String.self, forKey: .result) ?? "未测"
            notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
            updatedAt = try c.decodeIfPresent(String.self, forKey: .updatedAt) ?? ""
            waitlistAppeared = try c.decodeIfPresent(String.self, forKey: .waitlistAppeared) ?? "未记录"
            waitlistAfterTap = try c.decodeIfPresent(String.self, forKey: .waitlistAfterTap) ?? ""
            modelDownloadChange = try c.decodeIfPresent(String.self, forKey: .modelDownloadChange) ?? ""
            gptLinkResult = try c.decodeIfPresent(String.self, forKey: .gptLinkResult) ?? "未测"
        }
    }

    public var deviceChecklist: [String: Bool] = [:]
    public var deviceNotes: String = ""
    public var modelStorageText: String = ""
    /// Manual original-value records for Gestalt keys (display name -> value).
    public var gestaltManualValues: [String: String] = [:]
    public var gestaltSourceNote: String = ""
    public var groupRecords: [String: GroupRecord] = [:]
    public var safetyChecklist: [String: Bool] = [:]
    public var lastLogVerdicts: [String] = []
    public var lastLogMarkdown: String = ""

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case deviceChecklist, deviceNotes, modelStorageText
        case gestaltManualValues, gestaltSourceNote, groupRecords
        case safetyChecklist, lastLogVerdicts, lastLogMarkdown
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        deviceChecklist = try c.decodeIfPresent([String: Bool].self, forKey: .deviceChecklist) ?? [:]
        deviceNotes = try c.decodeIfPresent(String.self, forKey: .deviceNotes) ?? ""
        modelStorageText = try c.decodeIfPresent(String.self, forKey: .modelStorageText) ?? ""
        gestaltManualValues = try c.decodeIfPresent([String: String].self, forKey: .gestaltManualValues) ?? [:]
        gestaltSourceNote = try c.decodeIfPresent(String.self, forKey: .gestaltSourceNote) ?? ""
        groupRecords = try c.decodeIfPresent([String: GroupRecord].self, forKey: .groupRecords) ?? [:]
        safetyChecklist = try c.decodeIfPresent([String: Bool].self, forKey: .safetyChecklist) ?? [:]
        lastLogVerdicts = try c.decodeIfPresent([String].self, forKey: .lastLogVerdicts) ?? []
        lastLogMarkdown = try c.decodeIfPresent(String.self, forKey: .lastLogMarkdown) ?? ""
    }

    public static let resultOptions = [
        "未测", "真回答（成功）", "报错", "入口消失", "下载卡住",
        "Face ID/听写失效", "跳过（已开）", "其他",
    ]

    public static let waitlistOptions = [
        "未记录", "Join Waitlist 出现", "无 waitlist 直接可用",
        "点了 Join Waitlist 仍等待", "waitlist 消失但 GPT 仍报错",
        "waitlist 消失且 GPT 真回答",
    ]

    public static let gptLinkOptions = [
        "未测", "真回答（成功）", "Sorry, something went wrong",
        "入口在但链接不到", "入口消失", "其他报错",
    ]
}
