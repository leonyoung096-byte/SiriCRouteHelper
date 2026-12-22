import SwiftUI
import UniformTypeIdentifiers
import SiriCRouteCore

struct LogAnalyzerView: View {
    @EnvironmentObject private var store: ExperimentStore
    @State private var logText = ""
    @State private var importing = false
    @State private var importError: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("导入小火箭 PacketTunnel 日志") {
                    Button("从文件导入 .log") { importing = true }
                    Button("载入自测样例") {
                        logText = LogAnalyzer.syntheticSample
                        analyze()
                    }
                    if let importError {
                        Text(importError).font(.footnote).foregroundStyle(.red)
                    }
                    TextEditor(text: $logText)
                        .frame(minHeight: 160)
                        .font(.system(.caption, design: .monospaced))
                    Button("分析") { analyze() }
                        .disabled(logText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                if store.state.lastLogVerdicts.isEmpty {
                    Section {
                        Text("还没有分析结果。导入日志或载入自测样例后点「分析」。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                if !store.state.lastLogVerdicts.isEmpty {
                    Section("判断") {
                        ForEach(store.state.lastLogVerdicts, id: \.self) { verdict in
                            Text(verdict).font(.footnote)
                        }
                    }
                }
                if !store.state.lastLogMarkdown.isEmpty {
                    Section("分析报告（随实验报告一起导出）") {
                        Text(store.state.lastLogMarkdown)
                            .font(.system(.caption2, design: .monospaced))
                            .textSelection(.enabled)
                        ShareLink(item: store.state.lastLogMarkdown) {
                            Label("分享日志分析", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .navigationTitle("日志分析")
            .fileImporter(
                isPresented: $importing,
                allowedContentTypes: [.plainText, .data],
                allowsMultipleSelection: false
            ) { result in
                handleImport(result)
            }
        }
    }

    private func analyze() {
        let (result, _, markdown) = LogAnalyzer.analyze(logText)
        store.state.lastLogVerdicts = result.verdicts
        store.state.lastLogMarkdown = markdown
        store.saveNow()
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
                // PacketTunnel logs are usually UTF-8, but fall back to
                // system-detected encoding instead of failing outright.
                var detected: String.Encoding = .utf8
                logText = try String(contentsOf: url, usedEncoding: &detected)
                importError = nil
                analyze()
            } catch {
                importError = "读取失败：\(error.localizedDescription)"
            }
        }
    }
}
