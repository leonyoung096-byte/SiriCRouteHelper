import Foundation

/// PacketTunnel log analysis for Siri / GPT-extension experiments.
///
/// Ported from `c-route/analyze_packet_tunnel.py` (same domains, reason
/// patterns and verdict wording). Pure Foundation so it can be unit-tested
/// with `swift test` on macOS and reused by the SwiftUI app.
///
/// It only classifies what the log shows. It cannot prove Apple's
/// server-side eligibility check and cannot decrypt PCC traffic.
public enum LogAnalyzer {

    public static let siriDomains: [String] = [
        "guzzoni.apple.com",
        "guzzoni-apple-com.v.aaplimg.com",
        "mask-api.fe.apple-dns.net",
        "mask-api.fe2.apple-dns.net",
        "mask-api.icloud.com",
        "mask-t.apple-dns.net",
        "mask.apple-dns.net",
        "mask-h2.icloud.com",
        "mask.icloud.com",
        "smoot.apple.com",
        "apple-relay.apple.com",
        "apple-relay.cloudflare.com",
        "apple-relay.fastly-edge.com",
        "apple-relay.akamaized.net",
        "apple-relay.mask.apple-dns.net",
        "apple-carry-relay.cloudflare.com",
        "cp4.cloudflare.com",
        "gspe1-ssl.ls.apple.com",
        "gateway.icloud.com",
        "gateway.fe2.apple-dns.net",
        "ls.apple.com",
        "apps.mzstatic.com",
        "api-siri-prod.apple.com",
        "siri.apple.com",
        "seed.siri.apple.com",
        "weatherkit.apple.com",
        "amp-api.apps.apple.com",
        "sf-api-token-service.itunes.apple.com",
        "wps.apple.com",
        "probe.icloud.com",
        "metrics.icloud.com",
        "apple-cloudkit.com",
        "api.apple-cloudkit.com",
        "cdn.openai.com",
        "api.openai.com",
        "chatgpt.com",
        "prod-yabuli.qianwen.com",
        "oauth2-open.qianwen.com",
    ]

    public struct Event: Codable, Equatable {
        public var lineNo: Int
        public var time: String?
        public var domain: String
        public var node: String?
        public var ip: String?
        public var connectMs: Double?
        public var costMs: Double?
        public var transmit: Int?
        public var receive: Int?
        public var reasons: [String]
        public var raw: String
    }

    public struct Result: Codable, Equatable {
        public var verdicts: [String]
        public var evidence: [String]
        public var domains: [String: Int]
        public var reasons: [String: Int]
        public var nodes: [String: Int]
        public var ips: [String: Int]
        public var eventCount: Int
        public var connectMsMin: Double?
        public var costMsMax: Double?
        public var relayTxMax: Int
        public var relayRxMax: Int
    }

    // MARK: - Regex helpers

    private static func regex(_ pattern: String) -> NSRegularExpression {
        // Patterns are compile-time constants mirrored from the Python script.
        // swiftlint:disable:next force_try
        return try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }

    private static func firstMatch(_ pattern: String, in line: String) -> String? {
        let range = NSRange(line.startIndex..., in: line)
        guard let match = regex(pattern).firstMatch(in: line, range: range),
              match.numberOfRanges > 1,
              let r = Range(match.range(at: 1), in: line) else { return nil }
        return String(line[r])
    }

    private static func matches(_ pattern: String, in line: String) -> Bool {
        let range = NSRange(line.startIndex..., in: line)
        return regex(pattern).firstMatch(in: line, range: range) != nil
    }

    private static let reasonPatterns: [(String, String)] = [
        ("certificate_pinning_or_mitm",
         #"certificate pinning|pinning|mitm.*(fail|closed|reject)|client closed connection without sending|tls.*(handshake|alert)|ssl.*(fail|error|handshake)|certificate.*(invalid|untrusted|verify)"#),
        ("block_quic", #"block[-_ ]?quic|quic.*(block|reject)"#),
        ("node_timeout", #"fail server|fallback no available|timed?\s*out|timeout|did not connect|connection.*timed"#),
        ("remote_close",
         #"socket closed by remote|closed by remote peer|local tcp error|state\s*=>\s*4|connection reset|reset by peer|icmp unreachable"#),
        ("disconnect", #"disconnect|closed|close"#),
        ("connected", #"did connect|connected|connect success"#),
    ]

    private static func findDomain(in line: String) -> String? {
        let low = line.lowercased()
        // Longest match wins: apple-relay.mask.apple-dns.net must not be
        // misread as mask.apple-dns.net, seed.siri.apple.com not siri.apple.com.
        if let domain = siriDomains.filter({ low.contains($0) })
            .max(by: { $0.count < $1.count }) {
            return domain
        }
        // Keyword subdomains not in the list (siri / apple-relay / guzzoni / mask).
        let range = NSRange(low.startIndex..., in: low)
        let domainRegex = regex(#"\b(?:[a-z0-9-]+\.)+(?:com|net|org|io|cn)\b"#)
        for match in domainRegex.matches(in: low, range: range) {
            guard let r = Range(match.range, in: low) else { continue }
            let dom = String(low[r])
            if dom.contains("siri") || dom.contains("apple-relay")
                || dom.contains("guzzoni") || dom.contains("mask") {
                return dom
            }
        }
        return nil
    }

    private static func findNode(in line: String) -> String? {
        let patterns = [
            #"(United States\s*\d{2}|Hong Kong\s*\d{2}|Siri美国|US\s*\d{2}|HK\s*\d{2})"#,
            #"(?:policy|server|node|via|to)\s*[:=]?\s*([^\s,;]+(?:\s+\d{2})?)"#,
        ]
        for pattern in patterns {
            if let value = firstMatch(pattern, in: line) {
                let trimmed = value.trimmingCharacters(in: CharacterSet(charactersIn: " ,;[]()"))
                if !trimmed.isEmpty && trimmed.lowercased() != "to"
                    && trimmed.lowercased() != "via" && !trimmed.contains(".") {
                    return trimmed
                }
            }
        }
        return nil
    }

    // MARK: - Parse

    public static func parse(_ text: String) -> [Event] {
        var events: [Event] = []
        let lines = text.components(separatedBy: .newlines)
        for (index, line) in lines.enumerated() {
            guard let domain = findDomain(in: line) else { continue }
            let reasons = reasonPatterns.compactMap { name, pattern in
                matches(pattern, in: line) ? name : nil
            }
            let time = firstMatch(
                #"(\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}:\d{2}(?:\.\d+)?|\b\d{2}:\d{2}:\d{2}(?:\.\d+)?\b)"#,
                in: line)
            let ip = firstMatch(#"(\b(?:\d{1,3}\.){3}\d{1,3}(?::\d+)?\b)"#, in: line)
            let connectMs = firstMatch(#"did connect[^0-9]*([0-9]+(?:\.[0-9]+)?)\s*ms"#, in: line)
                .flatMap(Double.init)
            let costMs = firstMatch(#"cost[^0-9]*([0-9]+(?:\.[0-9]+)?)\s*ms"#, in: line)
                .flatMap(Double.init)
            let transmit = firstMatch(#"transmit(?:ted)?[^0-9]*([0-9]+)"#, in: line)
                .flatMap(Int.init)
            let receive = firstMatch(#"receive(?:d)?[^0-9]*([0-9]+)"#, in: line)
                .flatMap(Int.init)
            events.append(Event(
                lineNo: index + 1, time: time, domain: domain,
                node: findNode(in: line), ip: ip,
                connectMs: connectMs, costMs: costMs,
                transmit: transmit, receive: receive,
                reasons: reasons,
                raw: String(line.trimmingCharacters(in: .whitespaces).prefix(300))))
        }
        return events
    }

    // MARK: - Classify (same verdicts as the Python script)

    public static func classify(_ events: [Event]) -> Result {
        func counter(_ values: [String]) -> [String: Int] {
            var dict: [String: Int] = [:]
            for value in values { dict[value, default: 0] += 1 }
            return dict
        }

        if events.isEmpty {
            return Result(
                verdicts: ["本地没发/未触发：日志窗口内没有 Siri 相关域名。先确认日志时间覆盖提问时刻、隧道开着、规则命中；这不能证明服务器拒绝。"],
                evidence: [], domains: [:], reasons: [:], nodes: [:], ips: [:],
                eventCount: 0, connectMsMin: nil, costMsMax: nil,
                relayTxMax: 0, relayRxMax: 0)
        }

        var verdicts: [String] = []
        var evidence: [String] = []
        let connected = events.filter { $0.reasons.contains("connected") }
        let fast = connected.filter { ($0.connectMs ?? .infinity) < 100 }
        let relay = events.filter {
            $0.domain.contains("apple-relay") || $0.domain.contains("carry-relay")
        }
        let relayData = relay.filter { ($0.transmit ?? 0) > 0 || ($0.receive ?? 0) > 0 }
        let remote = events.filter { $0.reasons.contains("remote_close") }
        let timeouts = events.filter { $0.reasons.contains("node_timeout") }
        let pinning = events.filter { $0.reasons.contains("certificate_pinning_or_mitm") }
        let quic = events.filter { $0.reasons.contains("block_quic") }

        if !pinning.isEmpty {
            verdicts.append("证书/MITM 失败：出现 pinning/TLS/MITM 断连特征。海外 Siri 链路预期如此；关 MITM 后同题复测，若恢复连接即证明是 MITM 导致。")
            evidence += pinning.prefix(3).map { "L\($0.lineNo) \($0.domain): \($0.raw)" }
        }
        if !quic.isEmpty {
            verdicts.append("QUIC 被拦：apple-relay UDP 被 BLOCK-QUIC 拒绝。改 block-quic=always-allow 后只改这一个变量复测。")
            evidence += quic.prefix(3).map { "L\($0.lineNo) \($0.domain): \($0.raw)" }
        }
        if !timeouts.isEmpty && connected.isEmpty {
            verdicts.append("节点/网络超时：只有超时/fail server，没有成功连接。先换已验证美国节点，不要改 Gestalt 变量。")
            evidence += timeouts.prefix(3).map { "L\($0.lineNo) \($0.domain): \($0.raw)" }
        }
        if !fast.isEmpty && (!remote.isEmpty || !relayData.isEmpty) {
            verdicts.append("服务器断开候选：域名已快速连上美国节点（<100ms），随后 apple-relay/远端关闭或有数据后超时。规则与节点基本通，失败更像应用层/资格层拒绝；日志本身不能证明具体校验项（机型/序列号/attestation）。")
            evidence += fast.prefix(3).map {
                "L\($0.lineNo) \($0.domain) connect=\(format($0.connectMs))ms node=\($0.node ?? "nil") ip=\($0.ip ?? "nil")"
            }
            evidence += (remote.isEmpty ? relayData : remote).prefix(3).map {
                "L\($0.lineNo) \($0.domain) tx=\($0.transmit.map(String.init) ?? "nil") rx=\($0.receive.map(String.init) ?? "nil") cost=\(format($0.costMs))ms: \($0.raw)"
            }
        } else if !connected.isEmpty && remote.isEmpty && pinning.isEmpty {
            verdicts.append("连接层正常：日志只证明连上，不证明 GPT 真回答。必须以固定测试题的真回答截图为成功判据。")
        }
        if verdicts.isEmpty {
            verdicts.append("证据不足：有 Siri 域名但无明确连接/断开特征。扩大日志窗口，记录提问准确时间后重抓。")
        }

        return Result(
            verdicts: verdicts, evidence: evidence,
            domains: counter(events.map(\.domain)),
            reasons: counter(events.flatMap(\.reasons)),
            nodes: counter(events.compactMap(\.node)),
            ips: counter(events.compactMap(\.ip)),
            eventCount: events.count,
            connectMsMin: connected.compactMap(\.connectMs).min(),
            costMsMax: events.compactMap(\.costMs).max(),
            relayTxMax: relay.map { $0.transmit ?? 0 }.max() ?? 0,
            relayRxMax: relay.map { $0.receive ?? 0 }.max() ?? 0)
    }

    private static func format(_ value: Double?) -> String {
        guard let value else { return "nil" }
        return value == value.rounded() ? String(Int(value)) : String(value)
    }

    private static func describe(_ dict: [String: Int]) -> String {
        if dict.isEmpty { return "无" }
        return dict.sorted { $0.value > $1.value }
            .map { "\($0.key): \($0.value)" }.joined(separator: ", ")
    }

    public static func renderMarkdown(result: Result, events: [Event]) -> String {
        var out: [String] = ["# PacketTunnel 日志分析", ""]
        out.append("- Siri 相关事件：\(result.eventCount)")
        out.append("- 域名：\(describe(result.domains))")
        out.append("- 节点：\(result.nodes.isEmpty ? "未识别" : describe(result.nodes))")
        out.append("- IP：\(result.ips.isEmpty ? "未识别" : describe(result.ips))")
        out.append("- 断开/连接特征：\(describe(result.reasons))")
        out.append("- 最快 did connect：\(format(result.connectMsMin)) ms；最大 cost：\(format(result.costMsMax)) ms")
        out.append("- apple-relay 最大 transmit/receive：\(result.relayTxMax)/\(result.relayRxMax)")
        out += ["", "## 判断"]
        out += result.verdicts.map { "- \($0)" }
        if !result.evidence.isEmpty {
            out += ["", "## 证据行"] + result.evidence.map { "- \($0)" }
        }
        out += ["", "## 事件明细（前 50 条）",
                "| 行 | 时间 | 域名 | 节点 | IP | connect ms | cost ms | tx/rx | 特征 |",
                "|---|---|---|---|---|---|---|---|---|"]
        for event in events.prefix(50) {
            let txRx = "\(event.transmit.map(String.init) ?? "")/\(event.receive.map(String.init) ?? "")"
            out.append("| \(event.lineNo) | \(event.time ?? "") | \(event.domain) | \(event.node ?? "") | \(event.ip ?? "") | \(event.connectMs.map { format($0) } ?? "") | \(event.costMs.map { format($0) } ?? "") | \(txRx) | \(event.reasons.joined(separator: ",")) |")
        }
        out += ["", "> 注意：入口出现、跑马灯、did connect 都不等于 GPT 拓展成功；成功只认固定测试题真回答。"]
        return out.joined(separator: "\n") + "\n"
    }

    public static func analyze(_ text: String) -> (result: Result, events: [Event], markdown: String) {
        let events = parse(text)
        let result = classify(events)
        return (result, events, renderMarkdown(result: result, events: events))
    }

    /// Same synthetic sample as `analyze_packet_tunnel.py --self-test`.
    public static let syntheticSample = """
    2026-12-23 00:50:01 guzzoni.apple.com policy United States 02 172.236.231.109 did connect 0.58 ms
    2026-12-23 00:50:02 mask-api.icloud.com policy United States 02 172.236.231.109 did connect 0.47 ms
    2026-12-23 00:50:03 apple-relay.apple.com UDP transmit 11864 receive 3698 disconnect reason timeout cost 30000 ms
    2026-12-23 00:50:04 cdn.openai.com Socket closed by remote peer cost 91505 ms
    2026-12-23 00:51:01 apple-relay.apple.com BLOCK-QUIC reject
    2026-12-23 00:52:01 guzzoni.apple.com MITM certificate pinning client closed connection without sending any request
    2026-12-23 00:53:01 mask-api.icloud.com fail server United States 03 timeout 5027 ms
    """
}
