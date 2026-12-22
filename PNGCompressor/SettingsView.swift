import SwiftUI
import Sparkle

struct SettingsView: View {
    let controller: SPUStandardUpdaterController
    @State private var automatic = false
    @State private var temporaryFiles: [URL] = []
    @State private var failure: String?

    var body: some View {
        Form {
            Section("업데이트") {
                LabeledContent("현재 버전", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—")
                Toggle("업데이트 자동 확인 및 설치", isOn: Binding(get: { automatic }, set: { enabled in
                    controller.updater.automaticallyChecksForUpdates = enabled
                    controller.updater.automaticallyDownloadsUpdates = enabled
                    automatic = controller.updater.automaticallyChecksForUpdates && controller.updater.automaticallyDownloadsUpdates
                }))
                Button("업데이트 확인…") { controller.checkForUpdates(nil) }
            }
            Section("임시 파일") {
                let bytes = temporaryFiles.reduce(0) { $0 + PNGItem($1).input }
                LabeledContent("이전 미리보기 파일", value: PNGItem.size(bytes))
                HStack {
                    Button("폴더 열기") { NSWorkspace.shared.open(FileManager.default.temporaryDirectory) }
                    Button("임시 파일 삭제", role: .destructive) {
                        do {
                            for file in temporaryFiles { try FileManager.default.removeItem(at: file) }
                        } catch { failure = error.localizedDescription }
                        refresh()
                    }.disabled(temporaryFiles.isEmpty)
                }
                if let failure { Text(failure).foregroundStyle(.red) }
            }
            Section("정보") {
                DisclosureGroup("오픈소스 라이선스") {
                    Text("pngquant © 2009–2018 Kornel Lesiński. GNU GPL v3 이상으로 배포됩니다. rwpng.c/h 및 일부 코드에는 BSD 라이선스가 적용됩니다.")
                    if let source = URL(string: "https://github.com/kornelski/pngquant") {
                        Link("pngquant 소스 코드 및 라이선스", destination: source)
                    }
                }
                if let project = URL(string: "https://github.com/nazonoz/pngquant_gui_for_macOS") {
                    Link("GitHub에서 소스 코드 보기", destination: project)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 470, height: 500)
        .onAppear {
            automatic = controller.updater.automaticallyChecksForUpdates && controller.updater.automaticallyDownloadsUpdates
            refresh()
        }
    }

    private func refresh() {
        let manager = FileManager.default
        let files = (try? manager.contentsOfDirectory(at: manager.temporaryDirectory, includingPropertiesForKeys: nil)) ?? []
        temporaryFiles = files.filter {
            $0.lastPathComponent.hasSuffix("_preview.png") || $0.lastPathComponent.hasSuffix("_batch_output.png")
        }
    }
}
