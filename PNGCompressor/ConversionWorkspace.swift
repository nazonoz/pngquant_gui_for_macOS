import SwiftUI

struct PNGItem: Identifiable {
    let url: URL
    var id: URL { url }
    var input: Int
    var output: Int?
    var failure: String?

    init(_ url: URL) {
        self.url = url
        input = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
    }

    static func size(_ bytes: Int) -> String {
        Int64(bytes).formatted(.byteCount(style: .file))
    }

    static func savings(_ input: Int, _ output: Int) -> String {
        (1 - Double(output) / Double(max(input, 1))).formatted(.percent.precision(.fractionLength(1)))
    }
}

struct SingleConversionView: View {
    let url: URL
    let compressed: NSImage?
    @State private var original: NSImage?
    @State private var zoom = 1.0
    @State private var offset = CGSize.zero
    @GestureState private var pan = CGSize.zero
    @GestureState private var magnification = 1.0
    @GestureState private var holdingOriginal = false
    @State private var originalPinned = false

    private var comparing: Bool { holdingOriginal || originalPinned }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Canvas { context, size in
                    var squares = Path()
                    for row in 0...Int(size.height / 12) {
                        for column in stride(from: row % 2, through: Int(size.width / 12), by: 2) {
                            squares.addRect(CGRect(x: column * 12, y: row * 12, width: 12, height: 12))
                        }
                    }
                    context.fill(squares, with: .color(.secondary.opacity(0.15)))
                }
                if let image = (comparing ? original : compressed) ?? original {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                        .scaleEffect(min(12, max(0.1, zoom * magnification)))
                        .offset(x: offset.width + pan.width, y: offset.height + pan.height)
                }
            }
            .clipped()
            .contentShape(Rectangle())
            .gesture(DragGesture().updating($pan) { value, state, _ in
                state = value.translation
            }.onEnded { value in
                offset.width += value.translation.width
                offset.height += value.translation.height
            })
            .simultaneousGesture(MagnifyGesture().updating($magnification) { value, state, _ in
                state = value.magnification
            }.onEnded { value in
                zoom = min(12, max(0.1, zoom * value.magnification))
            })
            .overlay(alignment: .topLeading) {
                Text(comparing || compressed == nil ? "원본" : "압축본")
                    .font(.caption.bold())
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(.regularMaterial, in: Capsule())
                    .padding(12)
            }
            Divider()
            HStack(spacing: 12) {
                Label("누르는 동안 원본 보기", systemImage: "eye")
                    .labelStyle(.titleAndIcon)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 7))
                    .gesture(DragGesture(minimumDistance: 0).updating($holdingOriginal) { _, state, _ in state = true })
                    .opacity(compressed == nil ? 0.5 : 1)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel(originalPinned ? "압축본 보기" : "원본 보기")
                    .accessibilityAction { originalPinned.toggle() }
                    .disabled(compressed == nil)
                Spacer()
                Button("축소", systemImage: "minus.magnifyingglass") { zoom = max(0.1, zoom / 1.25) }
                Text(zoom, format: .percent.precision(.fractionLength(0))).monospacedDigit()
                Button("확대", systemImage: "plus.magnifyingglass") { zoom = min(12, zoom * 1.25) }
                Button("화면에 맞추기", systemImage: "arrow.counterclockwise") {
                    zoom = 1
                    offset = .zero
                }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .padding(12)
        }
        .task(id: url) { original = NSImage(contentsOf: url) }
    }
}

struct BatchConversionView: View {
    let items: [PNGItem]
    let active: URL?
    let remove: (URL) -> Void

    var body: some View {
        Table(items) {
            TableColumn("파일명") { item in
                Label(item.url.lastPathComponent, systemImage: "photo")
                    .lineLimit(1).truncationMode(.middle).help(item.url.path)
            }
            TableColumn("원본") { item in Text(PNGItem.size(item.input)) }.width(85)
            TableColumn("압축 후") { item in
                if item.url == active {
                    ProgressView().controlSize(.small)
                } else if let failure = item.failure {
                    Label("실패", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red).help(failure)
                } else {
                    Text(item.output.map(PNGItem.size) ?? "—")
                }
            }.width(85)
            TableColumn("절약률") { item in
                if let output = item.output {
                    Text(PNGItem.savings(item.input, output))
                        .foregroundStyle(output < item.input ? Color.green : Color.secondary)
                }
            }.width(70)
            TableColumn("") { item in
                Button("목록에서 제거", systemImage: "xmark.circle") { remove(item.url) }
                    .labelStyle(.iconOnly).buttonStyle(.borderless)
            }.width(24)
        }
        .monospacedDigit()
    }
}
