import Foundation

/// Read-only MobileGestalt plist inspection.
///
/// This first version never writes MobileGestalt. A normally signed app
/// cannot read the SystemGroup cache path (sandbox); that is expected and
/// reported as "no permission", not hidden. The user can import a plist
/// exported by GestaltX / Nugget through the file picker instead.
public enum GestaltPlist {

    /// SystemGroup cache path, for display / attempted read only.
    public static let systemCachePath =
        "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/com.apple.MobileGestalt.plist"

    public struct KnownKey: Identifiable, Equatable {
        public var id: String { displayName }
        public let displayName: String
        /// Candidate plist keys, most specific first. CacheExtra keys are
        /// often obfuscated hashes; only the region-code hash below is
        /// taken from a public README (Splork). The rest are readable
        /// names — "not found" does not prove the flag is absent.
        public let candidates: [String]
        public let note: String

        public init(displayName: String, candidates: [String], note: String) {
            self.displayName = displayName
            self.candidates = candidates
            self.note = note
        }
    }

    public static let knownKeys: [KnownKey] = [
        KnownKey(
            displayName: "Region Code",
            candidates: ["RegionCode", "h63QSdBCiT/z0WU6rdQv6Q"],
            note: "GestaltX 选美国时设为 LL；hash 键来自 Splork README 公开说明"),
        KnownKey(
            displayName: "Sales Region",
            candidates: ["SalesRegion", "RegionInfo"],
            note: "GestaltX 建议通常不要改；hash 键未核实，未找到≠不存在"),
        KnownKey(
            displayName: "generative flag",
            candidates: ["DeviceSupportsGenerativeModelSystems"],
            note: "GestaltX Apple Intelligence Capability 设为 1，实验标记"),
        KnownKey(
            displayName: "SiriMode",
            candidates: ["SiriMode"],
            note: "GestaltX Siri AI Mode 设为 2，实验标记"),
        KnownKey(
            displayName: "ProductType",
            candidates: ["ProductType"],
            note: "硬件身份，伪装组才动；第一版只读记录"),
        KnownKey(
            displayName: "Board / HardwareModel",
            candidates: ["BoardId", "HardwareModel", "HWModelStr"],
            note: "硬件身份，恢复 Face ID 时只恢复这一类原值"),
        KnownKey(
            displayName: "CacheUUID",
            candidates: ["CacheUUID"],
            note: "备份是否同设备可信的校验项之一（GestaltX 恢复要求）"),
    ]

    public struct Row: Identifiable, Equatable {
        public var id: String { displayName }
        public let displayName: String
        public let matchedKey: String?
        public let value: String?
        public let note: String
    }

    public struct Inspection: Equatable {
        public var rows: [Row]
        public var topLevelKeyCount: Int
        public var cacheExtraKeyCount: Int
        public var sourceDescription: String
    }

    public enum InspectionError: Error, LocalizedError {
        case notAPlistDictionary
        public var errorDescription: String? {
            "文件不是字典结构的 plist，无法解析"
        }
    }

    /// Parse plist data (binary or XML) and extract the known keys from the
    /// top level and from `CacheExtra`.
    public static func inspect(data: Data, sourceDescription: String) throws -> Inspection {
        let object = try PropertyListSerialization.propertyList(
            from: data, options: [], format: nil)
        guard let root = object as? [String: Any] else {
            throw InspectionError.notAPlistDictionary
        }
        let cacheExtra = root["CacheExtra"] as? [String: Any] ?? [:]

        let rows = knownKeys.map { known -> Row in
            for candidate in known.candidates {
                if let value = cacheExtra[candidate] {
                    return Row(displayName: known.displayName, matchedKey: candidate,
                               value: describe(value), note: known.note)
                }
                if let value = root[candidate] {
                    return Row(displayName: known.displayName, matchedKey: candidate,
                               value: describe(value), note: known.note)
                }
            }
            return Row(displayName: known.displayName, matchedKey: nil,
                       value: nil, note: known.note)
        }

        return Inspection(
            rows: rows,
            topLevelKeyCount: root.count,
            cacheExtraKeyCount: cacheExtra.count,
            sourceDescription: sourceDescription)
    }

    static func describe(_ value: Any) -> String {
        // Bool bridges to NSNumber; check the CF type first so a real
        // boolean flag is not reported as 1/0 (and vice versa).
        if CFGetTypeID(value as CFTypeRef) == CFBooleanGetTypeID() {
            return (value as? Bool) == true ? "true" : "false"
        }
        switch value {
        case let string as String:
            return string
        case let number as NSNumber:
            return number.stringValue
        case let data as Data:
            return "Data(\(data.count) bytes)"
        case let date as Date:
            return ISO8601DateFormatter().string(from: date)
        case let array as [Any]:
            return "Array(\(array.count))"
        case let dict as [String: Any]:
            return "Dictionary(\(dict.count) keys)"
        default:
            return String(describing: value)
        }
    }

    /// Attempt a direct read of the SystemGroup cache. Expected to fail in
    /// the sandbox for a normally signed build; the error text is shown to
    /// the user verbatim instead of pretending success.
    public static func attemptSystemCacheRead() -> Result<Inspection, Error> {
        do {
            let data = try Data(contentsOf: URL(fileURLWithPath: systemCachePath))
            return .success(try inspect(data: data, sourceDescription: "系统缓存路径直读"))
        } catch {
            return .failure(error)
        }
    }
}
