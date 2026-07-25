import SwiftUI

@main
struct PageCaptureApp: App {
    @State private var settingsStore = ScanSettingsStore()
    @State private var permissionChecker = PermissionChecker()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settingsStore)
                .environment(permissionChecker)
        }
        .defaultSize(width: 720, height: 900)
    }
}
