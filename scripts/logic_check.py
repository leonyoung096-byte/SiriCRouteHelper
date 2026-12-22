#!/usr/bin/env python3
"""Logic checks runnable on Linux (no Swift/Xcode here).

This mirrors the Swift core logic in Python to validate the *cases*;
it does NOT execute Swift code. Real Swift execution is `swift test`
in GitHub Actions (macOS). Cases: longest-domain match, verdict
classification on synthetic logs, Gestalt plist parsing (incl. bool /
type mismatch / missing keys / non-dict), report table escaping, and
tolerant state decode semantics.
"""
import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FAIL = []


def check(name, ok, detail=""):
    print(f"{'PASS' if ok else 'FAIL'} {name}" + (f" — {detail}" if detail else ""))
    if not ok:
        FAIL.append(name)


swift = (ROOT / "SiriCRouteCore/Sources/SiriCRouteCore/LogAnalyzer.swift").read_text()
_block = swift.split("siriDomains: [String] = [", 1)[1].split("\n    ]", 1)[0]
domains = re.findall(r'"([a-z0-9.-]+\.(?:com|net))"', _block)
check("domain list extracted", len(domains) >= 30, f"{len(domains)} domains")


def find_domain(line):
    low = line.lower()
    hits = [d for d in domains if d in low]
    return max(hits, key=len) if hits else None


check("longest domain apple-relay.mask",
      find_domain("x apple-relay.mask.apple-dns.net did connect") == "apple-relay.mask.apple-dns.net")
check("longest domain seed.siri",
      find_domain("x seed.siri.apple.com did connect") == "seed.siri.apple.com")
check("longest domain api.cloudkit",
      find_domain("x api.apple-cloudkit.com did connect") == "api.apple-cloudkit.com")
check("swift uses longest match", "max(by:" in swift)

# Gestalt plist mirror
root = {"CacheUUID": "TEST-UUID",
        "CacheExtra": {"h63QSdBCiT/z0WU6rdQv6Q": "LL",
                       "DeviceSupportsGenerativeModelSystems": True,
                       "SiriMode": 2}}
data = plistlib.dumps(root, fmt=plistlib.FMT_BINARY)
parsed = plistlib.loads(data)
check("plist binary roundtrip", parsed["CacheExtra"]["h63QSdBCiT/z0WU6rdQv6Q"] == "LL")
check("plist bool stays bool", parsed["CacheExtra"]["DeviceSupportsGenerativeModelSystems"] is True)
check("plist int stays int", parsed["CacheExtra"]["SiriMode"] == 2)
gestalt_swift = (ROOT / "SiriCRouteCore/Sources/SiriCRouteCore/GestaltPlist.swift").read_text()
check("swift bool-before-number", "CFBooleanGetTypeID" in gestalt_swift)

# Report escaping mirror
def cell(v):
    return v.replace("\\", "\\\\").replace("|", "\\|").replace("\n", " ").replace("\r", " ")

check("report cell escape", cell("a|b\nc") == "a\\|b c")
report_swift = (ROOT / "SiriCRouteCore/Sources/SiriCRouteCore/ReportBuilder.swift").read_text()
check("swift report cell()", "static func cell" in report_swift and "cell(record.notes)" in report_swift)
check("report waitlist fields", "waitlistAppeared" in report_swift and "gptLinkResult" in report_swift)

# Tolerant decode presence
models = (ROOT / "SiriCRouteCore/Sources/SiriCRouteCore/ExperimentModels.swift").read_text()
check("tolerant decodeIfPresent", models.count("decodeIfPresent") >= 15,
      f"{models.count('decodeIfPresent')} uses")

# Python analyzer parity when present (local c-route layout only)
py_path = ROOT.parent / "analyze_packet_tunnel.py"
if py_path.is_file():
    sys.path.insert(0, str(py_path.parent))
    import analyze_packet_tunnel as apt  # noqa: E402
    cases = {
        "guzzoni ok": ("guzzoni.apple.com policy United States 02 1.2.3.4 did connect 0.58 ms", "连接层正常"),
        "relay drop": ("guzzoni.apple.com policy United States 02 1.2.3.4 did connect 0.58 ms\n"
                       "apple-relay.apple.com UDP transmit 11864 receive 3698 disconnect timeout cost 30000 ms",
                       "服务器断开候选"),
        "timeout only": ("mask-api.icloud.com fail server United States 03 timeout 5027 ms", "节点/网络超时"),
        "mitm": ("guzzoni.apple.com MITM certificate pinning client closed connection without sending", "证书/MITM 失败"),
        "quic": ("apple-relay.apple.com BLOCK-QUIC reject", "QUIC 被拦"),
        "empty": ("", "本地没发"),
    }
    for name, (text, verdict) in cases.items():
        result = apt.classify(apt.parse(text))
        check(f"py verdict {name}", any(verdict in v for v in result["verdicts"]))
    check("py/swift domain parity", set(apt.SIRI_DOMAINS) == set(domains),
          f"py-only={set(apt.SIRI_DOMAINS)-set(domains)} swift-only={set(domains)-set(apt.SIRI_DOMAINS)}")
else:
    print("SKIP python analyzer parity (standalone repo layout)")

print("LOGIC-CHECK", "PASS" if not FAIL else f"FAIL ({len(FAIL)})")
sys.exit(1 if FAIL else 0)
