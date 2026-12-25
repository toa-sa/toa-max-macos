import SwiftUI

/// Branded delete confirmation that follows the app theme (not the system alert).
struct DeleteSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Localization.self) private var loc
    @Environment(\.dismiss) private var dismiss
    let job: DownloadJob

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 9) {
                Image(systemName: "trash")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(ToaCharcoal.error)
                    .frame(width: 28, height: 28)
                    .background(ToaCharcoal.error.opacity(0.1), in: .circle)
                Text(loc.t(.deleteTitle))
                    .font(TOAFont.font(15, .bold))
                    .foregroundStyle(ToaCharcoal.textPrimary)
                Spacer()
            }

            Text(job.video.title)
                .font(TOAFont.font(11))
                .foregroundStyle(ToaCharcoal.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Text(loc.t(.deleteMessage))
                .font(TOAFont.font(10))
                .foregroundStyle(ToaCharcoal.textSecondary)

            VStack(spacing: 7) {
                Button {
                    model.trash(job)
                    dismiss()
                } label: {
                    Label(loc.t(.actionTrash), systemImage: "trash")
                        .font(TOAFont.font(11.5, .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .foregroundStyle(ToaCharcoal.error)
                        .background(ToaCharcoal.error.opacity(0.07), in: .rect(cornerRadius: 8))
                        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(ToaCharcoal.error.opacity(0.3), lineWidth: 1) }
                }
                .buttonStyle(.plain)

                Button {
                    model.remove(job)
                    dismiss()
                } label: {
                    Label(loc.t(.actionRemove), systemImage: "list.bullet")
                        .font(TOAFont.font(11.5))
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .foregroundStyle(ToaCharcoal.textPrimary)
                        .background(ToaCharcoal.background.opacity(0.6), in: .rect(cornerRadius: 8))
                        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(ToaCharcoal.border, lineWidth: 1) }
                }
                .buttonStyle(.plain)

                Button(loc.t(.actionCancel)) { dismiss() }
                    .buttonStyle(.plain)
                    .font(TOAFont.font(10.5))
                    .foregroundStyle(ToaCharcoal.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 26)
            }
        }
        .padding(20)
        .frame(width: 340)
        .background(ToaCharcoal.surface)
    }
}
