import SwiftUI

/// Card-style status header, in the native-settings design language used
/// by tools like GestaltX / Nugget / WorkTweaks: grouped lists, switches,
/// tab bar, system colors that adapt to light/dark mode.
/// Layout habit only — no assets or code copied from those projects.
struct StatusCard: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let tint: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(tint, in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }
}
