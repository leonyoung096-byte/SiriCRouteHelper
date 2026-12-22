import XCTest
@testable import SiriCRouteCore

/// Mirrors `analyze_packet_tunnel.py --self-test` checks.
final class LogAnalyzerTests: XCTestCase {

    func testSyntheticSample() {
        let (result, events, markdown) = LogAnalyzer.analyze(LogAnalyzer.syntheticSample)
        XCTAssertGreaterThanOrEqual(events.count, 7)
        XCTAssertTrue(events.contains { $0.domain == "guzzoni.apple.com" })
        XCTAssertTrue(events.contains { $0.connectMs == 0.58 })
        XCTAssertEqual(result.relayTxMax, 11864)
        XCTAssertEqual(result.relayRxMax, 3698)
        XCTAssertTrue(result.verdicts.contains { $0.contains("服务器断开候选") })
        XCTAssertTrue(result.verdicts.contains { $0.contains("证书/MITM 失败") })
        XCTAssertTrue(result.verdicts.contains { $0.contains("QUIC 被拦") })
        XCTAssertEqual(result.nodes["United States 02"], 2)
        XCTAssertTrue(markdown.contains("PacketTunnel 日志分析"))
    }

    func testEmptyLog() {
        let result = LogAnalyzer.classify([])
        XCTAssertTrue(result.verdicts.first?.contains("本地没发") == true)
        XCTAssertEqual(result.eventCount, 0)
    }

    func testTimeoutOnly() {
        let text = "2026-12-23 00:53:01 mask-api.icloud.com fail server United States 03 timeout 5027 ms"
        let (result, _, _) = LogAnalyzer.analyze(text)
        XCTAssertTrue(result.verdicts.contains { $0.contains("节点/网络超时") })
    }

    func testGestaltPlistInspection() throws {
        let root: [String: Any] = [
            "CacheUUID": "TEST-UUID",
            "CacheExtra": [
                "h63QSdBCiT/z0WU6rdQv6Q": "LL",
                "DeviceSupportsGenerativeModelSystems": 1,
                "SiriMode": 2,
            ],
        ]
        let data = try PropertyListSerialization.data(
            fromPropertyList: root, format: .binary, options: 0)
        let inspection = try GestaltPlist.inspect(data: data, sourceDescription: "test")
        XCTAssertEqual(inspection.cacheExtraKeyCount, 3)
        let region = inspection.rows.first { $0.displayName == "Region Code" }
        XCTAssertEqual(region?.value, "LL")
        let siriMode = inspection.rows.first { $0.displayName == "SiriMode" }
        XCTAssertEqual(siriMode?.value, "2")
        let sales = inspection.rows.first { $0.displayName == "Sales Region" }
        XCTAssertNil(sales?.value)
    }

    func testReportBuilder() {
        var state = ExperimentState()
        var record = ExperimentState.GroupRecord()
        record.done = true
        record.result = "报错"
        state.groupRecords["G0"] = record
        let device = ReportBuilder.DeviceSummary(
            machineIdentifier: "iPhone15,2", model: "iPhone",
            systemName: "iOS", systemVersion: "27.3",
            region: "TW", language: "zh-Hant", timeZone: "Asia/Taipei")
        let markdown = ReportBuilder.build(
            device: device, state: state, gestaltInspection: nil)
        XCTAssertTrue(markdown.contains("G0 基线"))
        XCTAssertTrue(markdown.contains("报错"))
        XCTAssertTrue(markdown.contains("不算成功"))
    }

    func testLongestDomainMatch() {
        let text = """
        2026-12-23 01:00:01 apple-relay.mask.apple-dns.net did connect 1.00 ms
        2026-12-23 01:00:02 seed.siri.apple.com did connect 1.00 ms
        2026-12-23 01:00:03 api.apple-cloudkit.com did connect 1.00 ms
        """
        let events = LogAnalyzer.parse(text)
        XCTAssertEqual(events.map(\.domain),
                       ["apple-relay.mask.apple-dns.net",
                        "seed.siri.apple.com",
                        "api.apple-cloudkit.com"])
    }

    func testGestaltPlistBoolAndTypeMismatch() throws {
        let root: [String: Any] = [
            "CacheExtra": [
                "DeviceSupportsGenerativeModelSystems": true,
                "SiriMode": "2",
                "RegionCode": 123,
            ] as [String: Any],
        ]
        let data = try PropertyListSerialization.data(
            fromPropertyList: root, format: .xml, options: 0)
        let inspection = try GestaltPlist.inspect(data: data, sourceDescription: "test")
        XCTAssertEqual(inspection.rows.first { $0.displayName == "generative flag" }?.value, "true")
        XCTAssertEqual(inspection.rows.first { $0.displayName == "SiriMode" }?.value, "2")
        XCTAssertEqual(inspection.rows.first { $0.displayName == "Region Code" }?.value, "123")
        XCTAssertNil(inspection.rows.first { $0.displayName == "ProductType" }?.value)
    }

    func testGestaltPlistRejectsNonDictionary() {
        let data = try! PropertyListSerialization.data(
            fromPropertyList: ["a", "b"], format: .xml, options: 0)
        XCTAssertThrowsError(
            try GestaltPlist.inspect(data: data, sourceDescription: "test"))
    }

    func testStateDecodeToleratesMissingFields() throws {
        let old = #"{"groupRecords":{"G0":{"done":true,"result":"报错"}}}"#
        let state = try JSONDecoder().decode(
            ExperimentState.self, from: Data(old.utf8))
        XCTAssertEqual(state.groupRecords["G0"]?.done, true)
        XCTAssertEqual(state.groupRecords["G0"]?.waitlistAppeared, "未记录")
        XCTAssertEqual(state.groupRecords["G0"]?.gptLinkResult, "未测")
    }

    func testReportEscapesTablePipesAndWaitlist() {
        var state = ExperimentState()
        var record = ExperimentState.GroupRecord()
        record.notes = "a|b\nc"
        record.waitlistAppeared = "waitlist 消失但 GPT 仍报错"
        record.gptLinkResult = "入口在但链接不到"
        state.groupRecords["G0"] = record
        let device = ReportBuilder.DeviceSummary(
            machineIdentifier: "iPhone15,2", model: "iPhone",
            systemName: "iOS", systemVersion: "27.3",
            region: "TW", language: "zh-Hant", timeZone: "Asia/Taipei")
        let markdown = ReportBuilder.build(
            device: device, state: state, gestaltInspection: nil)
        XCTAssertTrue(markdown.contains("a\\|b c"))
        XCTAssertTrue(markdown.contains("waitlist 消失但 GPT 仍报错"))
        XCTAssertTrue(markdown.contains("入口在但链接不到"))
    }
}
