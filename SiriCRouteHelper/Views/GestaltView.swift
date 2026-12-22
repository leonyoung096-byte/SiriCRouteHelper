import SwiftUI
import UniformTypeIdentifiers
import SiriCRouteCore

/// Read-only MobileGestalt viewer. Direct system-cache read is expected to
/// fail in the sandbox; importing a plist exported by GestaltX / Nugget is
/// the working path in this version. Nothing here writes MobileGestalt.
struct GestaltView: View {
    @EnvironmentObject private var store: ExperimentStore
    @State private var importing = false
    @State private var importError: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("读取方式") {
                    Button("尝试直读系统缓存（预期无权限）") {
                        switch GestaltPlist.attemptSystemCacheRead() {
                        case .success(let inspection):
                            store.gestaltInspection = inspection
                            store.gestaltReadError = nil
                        case .failure(let error):
                            store.gestaltReadError =
                                "直读失败（沙盒预期结果，不是 App 坏了）：\(error.localizedDescription)"
                        }
                    }
                    Button("导入 GestaltX / Nugget 导出的 plist") {
                        importing = true
                    }
                    if let message = store.gestaltReadError {
                        Text(message).font(.footnote).foregroundStyle(.orange)
                    }
                    if let message = importError {
                        Text(message).font(.footnote).foregroundStyle(.red)
                    }
                    Text("路径：\(GestaltPlist.systemCachePath)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                if let inspection = store.gestaltInspection {
                    Section("解析结果（\(inspection.sourceDescription)）") {
                        LabeledContent("顶层键", value: "\(inspection.topLevelKeyCount)")
                        LabeledContent("CacheExtra 键", value: "\(inspection.cacheExtraKeyCount)")
                        ForEach(inspection.rows) { row in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(row.displayName)
                                    Spacer()
                                    Text(row.value ?? "未找到")
                                        .foregroundStyle(row.value == nil ? .secondary : .primary)
                                }
                                Text((row.matchedKey.map { "键：\($0)。" } ?? "") + row.note)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if store.gestaltInspection == nil {
                    Section {
                        Text("还没有解析结果。导入 GestaltX / Nugget 导出的 plist 后，这里会列 Region Code / Sales Region / generative flag / SiriMode 等键；未找到不等于不存在。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("原值记录表（手填，改任何变量前先填）") {
                    ForEach(GestaltPlist.knownKeys) { known in
                        TextField(known.displayName, text: manualBinding(known.displayName))
                    }
                    TextField("来源备注（工具版本/备份文件名）",
                              text: $store.state.gestaltSourceNote, axis: .vertical)
                    Text("CacheExtra 多数键是混淆 hash；只有 Region Code 的 hash 来自 Splork 公开 README。其余键未找到不等于不存在，手填以 GestaltX 界面显示为准。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("MobileGestalt 只读")
            .fileImporter(
                isPresented: $importing,
                allowedContentTypes: [.propertyList, .data],
                allowsMultipleSelection: false
            ) { result in
                handleImport(result)
            }
        }
    }

    private func manualBinding(_ key: String) -> Binding<String> {
        Binding(
            get: { store.state.gestaltManualValues[key] ?? "" },
            set: { store.state.gestaltManualValues[key] = $0 })
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            importError = "导入失败：\(error.localizedDescription)"
        case .success(let urls):
            guard let url = urls.first else {
                importError = "导入失败：没有选中文件"
                return
            }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                store.gestaltInspection = try GestaltPlist.inspect(
                    data: data, sourceDescription: "导入文件 \(url.lastPathComponent)")
                store.gestaltReadError = nil
                importError = nil
            } catch {
                importError = "解析失败：\(error.localizedDescription)"
            }
        }
    }
}
