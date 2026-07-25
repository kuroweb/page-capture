import AppKit
import SwiftUI

struct MainView: View {
    @Environment(ScanSettingsStore.self) private var settings
    @State private var viewModel = ScanViewModel()

    var body: some View {
        @Bindable var settings = settings

        VStack(alignment: .leading, spacing: 16) {
            statusSection
            controlSection
            settingsSection(settings: settings)
            CropEditorView(viewModel: viewModel)
                .layoutPriority(1)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            viewModel.refreshKindleStatus()
        }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
            guard !viewModel.isScanning else { return }
            viewModel.refreshKindleStatus()
        }
    }

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("page-capture")
                .font(.title.bold())

            LabeledContent("Kindle") {
                Text(viewModel.kindleStatus.label)
            }

            LabeledContent("状態") {
                Text(viewModel.statusMessage.isEmpty ? "待機中" : viewModel.statusMessage)
            }

            if viewModel.pageCount > 0 {
                LabeledContent("ページ数") {
                    Text("\(viewModel.pageCount)")
                }
            }
        }
    }

    private var controlSection: some View {
        HStack {
            Button("Kindle を起動") {
                viewModel.prepareKindle()
            }
            .disabled(viewModel.isScanning)

            Button("更新") {
                viewModel.refreshKindleStatus()
            }
            .disabled(viewModel.isScanning)

            Spacer()

            if viewModel.isScanning {
                Button("Stop", role: .destructive) {
                    viewModel.stopScan()
                }
            } else {
                Button("Start") {
                    viewModel.startScan(settings: settings)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!viewModel.canStart)
            }
        }
    }

    private func settingsSection(settings: ScanSettingsStore) -> some View {
        @Bindable var settings = settings

        return VStack(alignment: .leading, spacing: 12) {
            Text("設定")
                .font(.headline)

            HStack {
                Text(settings.outputDirectory.path)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Button("保存先を選択…") {
                    chooseOutputDirectory()
                }
                .disabled(viewModel.isScanning)
            }

            VStack(alignment: .leading, spacing: 4) {
                LabeledContent("ページめくり方向") {
                    Picker("", selection: $settings.pageTurnDirectionMode) {
                        ForEach(PageTurnDirectionMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 320)
                }
            }
            .disabled(viewModel.isScanning)

            VStack(alignment: .leading, spacing: 4) {
                LabeledContent("ページめくり間隔") {
                    Text(String(format: "%.1f 秒", settings.pageTurnDelaySeconds))
                }
                Slider(value: $settings.pageTurnDelaySeconds, in: 0.3...3.0, step: 0.1)
                    .disabled(viewModel.isScanning)
            }

            VStack(alignment: .leading, spacing: 4) {
                LabeledContent("描画安定待機") {
                    Text(String(format: "%.1f 秒", settings.pageSettleDelaySeconds))
                }
                Slider(value: $settings.pageSettleDelaySeconds, in: 0.1...2.0, step: 0.1)
                    .disabled(viewModel.isScanning)
            }

            Stepper(
                "最終ページ確認: \(settings.endConfirmationsRequired) 回",
                value: $settings.endConfirmationsRequired,
                in: 1...5
            )
            .disabled(viewModel.isScanning)
        }
    }

    private func chooseOutputDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "選択"

        if panel.runModal() == .OK, let url = panel.url {
            settings.outputDirectory = url
        }
    }
}
