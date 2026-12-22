#!/usr/bin/env python3
"""Static checks for the SiriCRouteHelper project (Linux-friendly).

No Swift/Xcode on this machine, so this does NOT compile anything. It
checks: required files exist, YAML parses, plist/entitlements parse,
Swift brace/paren balance (string/comment aware enough for this code),
and that the Python log analyzer verdict strings match the Swift port.
"""
import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FAILURES = []


def check(name, ok, detail=""):
    print(f"{'PASS' if ok else 'FAIL'} {name}" + (f" — {detail}" if detail else ""))
    if not ok:
        FAILURES.append(name)


REQUIRED = [
    "README.md",
    "project.yml",
    ".github/workflows/build-ipa.yml",
    "SiriCRouteCore/Package.swift",
    "SiriCRouteCore/Sources/SiriCRouteCore/LogAnalyzer.swift",
    "SiriCRouteCore/Sources/SiriCRouteCore/GestaltPlist.swift",
    "SiriCRouteCore/Sources/SiriCRouteCore/ExperimentModels.swift",
    "SiriCRouteCore/Sources/SiriCRouteCore/ReportBuilder.swift",
    "SiriCRouteCore/Tests/SiriCRouteCoreTests/LogAnalyzerTests.swift",
    "SiriCRouteHelper/SiriCRouteHelperApp.swift",
    "SiriCRouteHelper/ContentView.swift",
    "SiriCRouteHelper/Models/ExperimentStore.swift",
    "SiriCRouteHelper/Models/DeviceInfo.swift",
    "SiriCRouteHelper/Views/DeviceView.swift",
    "SiriCRouteHelper/Views/GestaltView.swift",
    "SiriCRouteHelper/Views/WizardView.swift",
    "SiriCRouteHelper/Views/LogAnalyzerView.swift",
    "SiriCRouteHelper/Views/SafetyView.swift",
    "SiriCRouteHelper/Views/StatusCard.swift",
    "SiriCRouteHelper/SiriCRouteHelper.entitlements",
    "SiriCRouteHelper/Assets.xcassets/AppIcon.appiconset/Contents.json",
    "SiriCRouteHelper/Assets.xcassets/AppIcon.appiconset/Icon-1024.png",
    "scripts/logic_check.py",
    "ITERATION-LOG.md",
    "VCAM-OVERWRITE.md",
]
for rel in REQUIRED:
    check(f"exists {rel}", (ROOT / rel).is_file())

try:
    import yaml
    for rel in ["project.yml", ".github/workflows/build-ipa.yml"]:
        doc = yaml.safe_load((ROOT / rel).read_text())
        check(f"yaml parses {rel}", isinstance(doc, dict))
    workflow = yaml.safe_load((ROOT / ".github/workflows/build-ipa.yml").read_text())
    steps = workflow["jobs"]["build"]["steps"]
    runs = " ".join(s.get("run", "") for s in steps)
    check("workflow builds unsigned", "CODE_SIGNING_ALLOWED=NO" in runs)
    check("workflow packages Payload IPA", "Payload" in runs and ".ipa" in runs)
    check("workflow runs swift test", "swift test" in runs)
    check("workflow macos runner", "macos" in workflow["jobs"]["build"]["runs-on"])
    check("workflow quoted on key", "on" in workflow)
    check("workflow permissions read-only", workflow.get("permissions", {}).get("contents") == "read")
    check("workflow concurrency", "concurrency" in workflow)
    check("workflow failure logs", "failure()" in str(workflow))
    proj = yaml.safe_load((ROOT / "project.yml").read_text())
    check("project scheme defined", "SiriCRouteHelper" in proj.get("schemes", {}))
    check("deployment iOS 17 covers 18.4.1/27.x",
          proj["options"]["deploymentTarget"]["iOS"] == "17.0")
    src = proj["targets"]["SiriCRouteHelper"]["sources"][0]
    check("sources exclude entitlements/Info.plist",
          set(src.get("excludes", [])) >= {"SiriCRouteHelper.entitlements", "Info.plist"})
except Exception as exc:  # noqa: BLE001
    check("yaml checks", False, str(exc))

try:
    ent = plistlib.loads((ROOT / "SiriCRouteHelper/SiriCRouteHelper.entitlements").read_bytes())
    check("entitlements parses + app group",
          bool(ent.get("com.apple.security.application-groups")))
except Exception as exc:  # noqa: BLE001
    check("entitlements parses", False, str(exc))

# Icon is a real 1024 PNG
icon = (ROOT / "SiriCRouteHelper/Assets.xcassets/AppIcon.appiconset/Icon-1024.png").read_bytes()
check("icon PNG magic", icon[:8] == b"\x89PNG\r\n\x1a\n")
if len(icon) > 24:
    w = int.from_bytes(icon[16:20], "big")
    h = int.from_bytes(icon[20:24], "big")
    check("icon 1024x1024", (w, h) == (1024, 1024), f"{w}x{h}")
    check("icon no alpha (color type 2 RGB)", icon[25] == 2, f"color type {icon[25]}")


def strip_swift_noise(src):
    src = re.sub(r'"""(?:.|\n)*?"""', '""', src)          # multiline strings
    src = re.sub(r'#"(?:[^"]*)"#', '""', src)              # raw strings
    src = re.sub(r'"(?:\\.|[^"\\])*"', '""', src)          # normal strings
    src = re.sub(r"//[^\n]*", "", src)                     # line comments
    src = re.sub(r"/\*(?:.|\n)*?\*/", "", src)             # block comments
    return src


for swift in sorted(ROOT.rglob("*.swift")):
    src = strip_swift_noise(swift.read_text())
    ok = all(src.count(a) == src.count(b) for a, b in [("{", "}"), ("(", ")"), ("[", "]")])
    check(f"swift balance {swift.relative_to(ROOT)}", ok,
          f"{{}}={src.count('{')}/{src.count('}')} ()={src.count('(')}/{src.count(')')}")

# Swift verdict strings must match the Python analyzer they were ported from
_py_path = ROOT.parent / "analyze_packet_tunnel.py"
py = _py_path.read_text() if _py_path.is_file() else ""  # standalone repo: skip py side
swift_log = (ROOT / "SiriCRouteCore/Sources/SiriCRouteCore/LogAnalyzer.swift").read_text()
for phrase in ["本地没发/未触发", "证书/MITM 失败", "QUIC 被拦", "节点/网络超时",
               "服务器断开候选", "连接层正常", "证据不足"]:
    check(f"verdict parity '{phrase}'", phrase in swift_log and (not py or phrase in py))

# Waitlist goal wording present in wizard + report
wizard = (ROOT / "SiriCRouteHelper/Views/WizardView.swift").read_text()
report = (ROOT / "SiriCRouteCore/Sources/SiriCRouteCore/ReportBuilder.swift").read_text()
check("waitlist goal in wizard", "waitlist" in wizard and "真回答才算" in wizard)
check("waitlist table in report", "Waitlist 与 GPT 拓展链接记录" in report)

print("STATIC-CHECK", "PASS" if not FAILURES else f"FAIL ({len(FAILURES)})")
sys.exit(1 if FAILURES else 0)
