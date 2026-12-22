import SwiftUI
import UIKit
import SiriCRouteCore

/// Experiment wizard: one variable per group, waitlist and GPT-link
/// results recorded separately. Goal: get old devices past the Siri AI
/// waitlist and actually link the GPT extension — waitlist disappearing
/// alone is not success, only a real answer counts.
struct WizardView: View {
    @EnvironmentObject private var store: ExperimentStore
    @State private var copiedQuestion: String?
    @State private var showingReport = false

    private var doneCount: Int {
        ExperimentCatalog.groups.filter {
            store.binding(forGroup: $0.id).done
        }.count
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    StatusCard(
                        title: "实验进度 \(doneCount)/\(ExperimentCatalog.groups.count) 组",
                        subtitle: "waitlist 消失不算成功，真回答才算",
                        systemImage: "list.bullet.clipboard.fill",
                        tint: .blue)
                    ProgressView(
                        value: Double(doneCount),
                        total: Double(ExperimentCatalog.groups.count))
                }
                Section("目的") {
                    Text("解决老机型无法使用 GPT 拓展、卡在 Siri AI 测试名单/waitlist。每组只改一个变量；waitlist 消失不算成功，必须真回答才算。")
                        .font(.footnote)
                    Button("预览并导出报告") { showingReport = true }
                }
                Section("固定测试题（一键复制，每组同题同顺序）") {
                    ForEach(ExperimentCatalog.fixedQuestions, id: \.self) { question in
                        Button {
                            UIPasteboard.general.string = question
                            copiedQuestion = question
                        } label: {
                            HStack {
                                Text(question).foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: copiedQuestion == question
                                      ? "checkmark" : "doc.on.doc")
                            }
                        }
                    }
                }
                Section("14 Pro 组（G）") {
                    ForEach(ExperimentCatalog.groups.filter { $0.device == "14 Pro" }) { group in
                        groupRow(group)
                    }
                }
                Section("iPhone 11 组（N）") {
                    ForEach(ExperimentCatalog.groups.filter { $0.device == "iPhone 11" }) { group in
                        groupRow(group)
                    }
                }
            }
            .navigationTitle("实验向导")
            .sheet(isPresented: $showingReport) {
                ReportView()
            }
        }
    }

    private func groupRow(_ group: ExperimentGroup) -> some View {
        let record = store.binding(forGroup: group.id)
        return NavigationLink {
            GroupDetailView(group: group)
        } label: {
            HStack {
                Image(systemName: record.done ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(record.done ? .green : .secondary)
                VStack(alignment: .leading) {
                    Text("\(group.id) \(group.title)\(group.needsDeviceConfirm ? " ⚠️" : "")")
                    Text("结果：\(record.result) · GPT：\(record.gptLinkResult)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct GroupDetailView: View {
    @EnvironmentObject private var store: ExperimentStore
    let group: ExperimentGroup

    var body: some View {
        Form {
            Section("本组只改的变量") {
                Text(group.onlyVariable)
                LabeledContent("预期", value: group.expectation)
                LabeledContent("回滚", value: group.rollback)
                if group.needsDeviceConfirm {
                    Text("⚠️ 真机确认组：可能掉 Face ID/丢数据。整机备份完成并确认后再手动做，本 App 不执行任何写入。")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
            }
            Section("结果") {
                Toggle("本组已完成", isOn: recordBinding(\.done))
                Picker("结果", selection: recordBinding(\.result)) {
                    ForEach(ExperimentState.resultOptions, id: \.self) { Text($0) }
                }
                TextField("备注（报错原文/截图文件名/提问时间）",
                          text: recordBinding(\.notes), axis: .vertical)
            }
            Section("Waitlist 记录") {
                Picker("Join Waitlist 状态", selection: recordBinding(\.waitlistAppeared)) {
                    ForEach(ExperimentState.waitlistOptions, id: \.self) { Text($0) }
                }
                TextField("点了 Join Waitlist 之后的状态",
                          text: recordBinding(\.waitlistAfterTap), axis: .vertical)
                TextField("模型下载量变化（如 37.9 MB → 2.5 GB）",
                          text: recordBinding(\.modelDownloadChange), axis: .vertical)
            }
            Section("GPT 拓展链接") {
                Picker("链接结果", selection: recordBinding(\.gptLinkResult)) {
                    ForEach(ExperimentState.gptLinkOptions, id: \.self) { Text($0) }
                }
                Text("waitlist 消失、入口出现、下载完成都不算成功；只有真回答才算。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("\(group.id) \(group.title)")
    }

    private func recordBinding<Value>(
        _ keyPath: WritableKeyPath<ExperimentState.GroupRecord, Value>
    ) -> Binding<Value> {
        Binding(
            get: { store.binding(forGroup: group.id)[keyPath: keyPath] },
            set: { newValue in
                store.updateGroup(group.id) { $0[keyPath: keyPath] = newValue }
            })
    }
}

struct ReportView: View {
    @EnvironmentObject private var store: ExperimentStore
    @Environment(\.dismiss) private var dismiss
    @State private var reportFileURL: URL?

    private var markdown: String {
        ReportBuilder.build(
            device: DeviceInfo.summary,
            state: store.state,
            gestaltInspection: store.gestaltInspection)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(markdown)
                    .font(.system(.footnote, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .textSelection(.enabled)
            }
            .navigationTitle("报告预览")
            .onAppear {
                store.saveNow()
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent("siri-c-route-report.md")
                if (try? markdown.write(to: url, atomically: true, encoding: .utf8)) != nil {
                    reportFileURL = url
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    // Share a real .md file (not just text) so it can be
                    // saved / sent back as-is for analysis.
                    if let reportFileURL {
                        ShareLink(item: reportFileURL) {
                            Label("分享 .md", systemImage: "square.and.arrow.up")
                        }
                    } else {
                        ShareLink(item: markdown) {
                            Label("分享/保存", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
        }
    }
}
