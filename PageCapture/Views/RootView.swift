import SwiftUI

struct RootView: View {
    @Environment(PermissionChecker.self) private var permissionChecker
    @AppStorage("setupWizardCompleted") private var setupWizardCompleted = false

    var body: some View {
        Group {
            if setupWizardCompleted && permissionChecker.allGranted {
                MainView()
            } else {
                SetupWizardView(setupWizardCompleted: $setupWizardCompleted)
            }
        }
        .frame(minWidth: 640, minHeight: 720)
        .onAppear {
            permissionChecker.refresh()
        }
    }
}
