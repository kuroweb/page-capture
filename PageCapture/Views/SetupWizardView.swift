import SwiftUI

struct SetupWizardView: View {
    @Environment(PermissionChecker.self) private var permissionChecker
    @Binding var setupWizardCompleted: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("セットアップ")
                .font(.title2.bold())

            Text("page-capture には次の macOS 権限が必要です。")
                .foregroundStyle(.secondary)

            permissionRow(
                title: "画面収録",
                granted: permissionChecker.screenRecordingGranted,
                request: { permissionChecker.requestScreenRecording() },
                openSettings: { permissionChecker.openScreenRecordingSettings() }
            )

            permissionRow(
                title: "アクセシビリティ",
                granted: permissionChecker.accessibilityGranted,
                request: { permissionChecker.requestAccessibility() },
                openSettings: { permissionChecker.openAccessibilitySettings() }
            )

            Text("権限を付与したあと、アプリを再起動する必要がある場合があります。")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                Button("状態を更新") {
                    permissionChecker.refresh()
                }

                Spacer()

                Button("続ける") {
                    setupWizardCompleted = true
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!permissionChecker.allGranted)
            }
        }
        .padding(24)
    }

    @ViewBuilder
    private func permissionRow(
        title: String,
        granted: Bool,
        request: @escaping () -> Void,
        openSettings: @escaping () -> Void
    ) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(granted ? "許可済み" : "未許可")
                    .foregroundStyle(granted ? .green : .orange)
            }

            Spacer()

            if !granted {
                Button("許可を要求", action: request)
                Button("設定を開く", action: openSettings)
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
    }
}
