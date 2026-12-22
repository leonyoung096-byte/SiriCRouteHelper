import Foundation
import UIKit
import SiriCRouteCore

enum DeviceInfo {
    static var machineIdentifier: String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let mirror = Mirror(reflecting: systemInfo.machine)
        var identifier = ""
        for child in mirror.children {
            if let value = child.value as? Int8, value != 0 {
                identifier.append(Character(UnicodeScalar(UInt8(value))))
            }
        }
        return identifier.isEmpty ? "unknown" : identifier
    }

    static var summary: ReportBuilder.DeviceSummary {
        let device = UIDevice.current
        let locale = Locale.current
        return ReportBuilder.DeviceSummary(
            machineIdentifier: machineIdentifier,
            model: device.model,
            systemName: device.systemName,
            systemVersion: device.systemVersion,
            region: locale.region?.identifier ?? "unknown",
            language: locale.language.languageCode?.identifier ?? "unknown",
            timeZone: TimeZone.current.identifier)
    }

    static var freeDiskText: String {
        let url = URL(fileURLWithPath: NSHomeDirectory())
        guard let values = try? url.resourceValues(
            forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
              let capacity = values.volumeAvailableCapacityForImportantUsage
        else { return "未知" }
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: capacity)
    }
}
