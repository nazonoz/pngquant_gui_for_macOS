import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    private typealias Destination = PNGCompressionService.Destination
    @AppStorage("compressionOptions") private var savedOptions = Data()
    @State private var batch = false
    @State private var single: [PNGItem] = []
    @State private var multiple: [PNGItem] = []
    @State private var preview: NSImage?
    @State private var targeted = false
    @State private var saving = false
    @State private var active: URL?
    @State private var completed = 0
    @State private var choosingSave = false
    @State private var message: String?
    @State private var revision = UUID()
    @State private var readyRequest: Request?

    private var options: CompressionOptions {
        get { (try? JSONDecoder().decode(CompressionOptions.self, from: savedOptions)) ?? CompressionOptions() }
        nonmutating set {
            if let encoded = try? JSONEncoder().encode(newValue) { savedOptions = encoded }
        }
    }

    private var items: [PNGItem] {
        get { batch ? multiple : single }
        nonmutating set {
            if batch { multiple = newValue } else { single = newValue }
        }
    }

    private struct Request: Equatable {
        let revision: UUID
        let batch: Bool
        let options: CompressionOptions
    }

    private var request: Request { Request(revision: revision, batch: batch, options: options) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                VStack(spacing: 14) {
                    workspace
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.background, in: RoundedRectangle(cornerRadius: 12))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(targeted ? Color.accentColor : Color.secondary.opacity(0.2),
                                              lineWidth: targeted ? 2 : 1)
                        }
                        .dropDestination(for: URL.self) { urls, _ in
                            guard !saving else { return false }
                            return add(urls)
                        } isTargeted: { targeted = $0 }
                    summary
                }
                .padding(20)
                Divider()
                CompressionOptionsView(options: Binding(get: { options }, set: { options = $0 }))
                    .background(.bar)
            }
            .disabled(saving)
            Divider()
            actions
                .padding(.horizontal, 20).padding(.vertical, 14)
                .disabled(saving)
        }
        .frame(minWidth: 820, minHeight: 580)
        .navigationTitle("PNGCompressor")
        .onModeChange(batch) { preview = nil }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("변환 방식", selection: $batch) {
                    Text("단일 변환").tag(false)
                    Text("일괄 변환").tag(true)
                }
                .pickerStyle(.segmented).frame(width: 210).disabled(saving)
            }
            ToolbarItem {
                SettingsToolbarButton()
            }
        }
        .task(id: request) {
            guard !saving else { return }
            let current = request
            readyRequest = nil
            preview = nil
            active = nil
            completed = 0
            for index in items.indices {
                items[index].output = nil
                items[index].failure = nil
            }
            guard !items.isEmpty else { return }
            do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
            await process(.preview, current)
        }
        .confirmationDialog("저장 방법 선택", isPresented: $choosingSave, titleVisibility: .visible) {
            Button(batch ? "새 폴더에 모두 저장…" : "다른 이름으로 저장…") { chooseDestination() }
            Button(batch ? "원본 모두 덮어쓰기" : "원본 덮어쓰기", role: .destructive) { save(.overwrite) }
            Button("취소", role: .cancel) {}
        }
        .alert("PNGCompressor", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("확인", role: .cancel) {}
        } message: { Text(message ?? "") }
    }

    @ViewBuilder private var workspace: some View {
        if items.isEmpty {
            EmptyWorkspace(batch: batch, open: open)
        } else if batch {
            BatchConversionView(items: items, active: active) { url in
                multiple.removeAll { $0.url == url }
                revision = UUID()
            }
        } else if let file = single.first {
            SingleConversionView(url: file.url, compressed: preview).id(file.url)
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                if batch {
                    Text("총 \(items.count)개 파일")
                } else if let first = items.first {
                    Text(first.url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                } else {
                    Text("선택한 파일이 없습니다").foregroundStyle(.secondary)
                }
                Spacer()
                if active != nil {
                    Text(saving ? "저장 중 \(completed)/\(items.count)" : "압축 중 \(completed)/\(items.count)")
                        .monospacedDigit()
                }
            }.font(.headline)
            if active != nil {
                if items.count > 1 {
                    ProgressView(value: Double(completed), total: Double(items.count))
                } else {
                    ProgressView().progressViewStyle(.linear)
                }
            } else if let failure = items.first(where: { $0.failure != nil })?.failure {
                Text(failure).foregroundStyle(.red).lineLimit(2).help(failure)
            } else if !items.isEmpty {
                let before = items.reduce(0) { $0 + $1.input }
                let after = items.reduce(0) { $0 + ($1.output ?? 0) }
                HStack {
                    Text(PNGItem.size(before))
                    if after > 0 {
                        Image(systemName: "arrow.right").foregroundStyle(.secondary)
                        Text(PNGItem.size(after))
                        Text("\(PNGItem.savings(before, after)) 절약")
                            .foregroundStyle(after < before ? Color.green : Color.secondary)
                    }
                }.monospacedDigit()
            }
        }
        .frame(minHeight: 46, alignment: .top)
    }

    private var actions: some View {
        HStack(spacing: 12) {
            Button(batch ? "파일 추가…" : "파일 열기…", systemImage: "plus") { open() }
                .keyboardShortcut("o")
            Spacer()
            Button(batch ? "목록 비우기" : "초기화") {
                items = []
                preview = nil
                revision = UUID()
            }.disabled(items.isEmpty)
            Button(batch ? "모두 저장…" : "저장…") { choosingSave = true }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut("s")
                .disabled(readyRequest != request || active != nil || !items.contains { $0.output != nil })
        }
        .controlSize(.large)
    }

    private func open() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png]
        panel.allowsMultipleSelection = batch
        if panel.runModal() == .OK { _ = add(panel.urls) }
    }

    private func add(_ urls: [URL]) -> Bool {
        let files = urls.filter { $0.isFileURL && $0.pathExtension.lowercased() == "png" }
        guard let first = files.first else {
            message = String(localized: "PNG 파일만 열 수 있습니다.")
            return false
        }
        if batch {
            var known = Set(multiple.map(\.url))
            multiple += files.filter { known.insert($0).inserted }.map(PNGItem.init)
        } else {
            single = [PNGItem(first)]
            preview = nil
        }
        revision = UUID()
        return true
    }

    private func chooseDestination() {
        if batch {
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.canCreateDirectories = true
            if panel.runModal() == .OK, let url = panel.url { save(.folder(url)) }
        } else if let item = single.first {
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.png]
            panel.nameFieldStringValue = item.url.deletingPathExtension().lastPathComponent + "_compressed.png"
            if panel.runModal() == .OK, let url = panel.url { save(.file(url)) }
        }
    }

    private func save(_ destination: Destination) {
        guard !saving, readyRequest == request, active == nil else { return }
        saving = true
        let current = request
        Task {
            await process(destination, current)
            saving = false
            if current.options != options { revision = UUID() }
        }
    }

    private func process(_ destination: Destination, _ current: Request) async {
        let isPreview: Bool
        if case .preview = destination { isPreview = true } else { isPreview = false }
        let files = items
        var errors: [String] = []
        completed = 0
        for (index, file) in files.enumerated() {
            active = file.url
            do {
                let result = try await PNGCompressionService.process(
                    file.url, options: current.options, destination: destination, includePreview: !current.batch
                )
                guard !isPreview || (!Task.isCancelled && current == request) else { return }
                items[index].input = result.input
                items[index].output = result.output
                items[index].failure = nil
                if let data = result.preview { preview = NSImage(data: data) }
            } catch {
                guard !isPreview || (!Task.isCancelled && current == request) else { return }
                items[index].failure = error.localizedDescription
                errors.append("\(file.url.lastPathComponent) — \(error.localizedDescription)")
            }
            completed = index + 1
        }
        active = nil
        if isPreview {
            readyRequest = current
        } else {
            message = errors.isEmpty ? String(localized: "\(files.count)개 파일을 저장했습니다.")
                : String(localized: "\(files.count)개 중 \(errors.count)개 저장 실패") + "\n" + errors.prefix(5).joined(separator: "\n")
            if case .file(let url) = destination, errors.isEmpty, url == files.first?.url {
                single = []
                revision = UUID()
            } else if case .overwrite = destination {
                items.removeAll { $0.failure == nil }
                revision = UUID()
            }
        }
    }
}

#Preview {
    ContentView().frame(width: 1060, height: 680)
}
