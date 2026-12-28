import SwiftUI

extension View {
    @ViewBuilder
    func onModeChange(_ batch: Bool, perform action: @escaping () -> Void) -> some View {
        if #available(macOS 14, *) {
            onChange(of: batch) { _, _ in action() }
        } else {
            onChange(of: batch) { _ in action() }
        }
    }

    @ViewBuilder
    func previewMagnification(_ scale: GestureState<CGFloat>, onEnded: @escaping (CGFloat) -> Void) -> some View {
        if #available(macOS 14, *) {
            simultaneousGesture(MagnifyGesture().updating(scale) { value, state, _ in
                state = value.magnification
            }.onEnded { onEnded($0.magnification) })
        } else {
            simultaneousGesture(MagnificationGesture().updating(scale) { value, state, _ in
                state = value
            }.onEnded(onEnded))
        }
    }
}

struct SettingsToolbarButton: View {
    var body: some View {
        if #available(macOS 14, *) {
            SettingsLink { Label("설정", systemImage: "gearshape") }
        } else {
            Button {
                // Ventura exposes the SwiftUI Settings scene through the app menu action.
                NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
            } label: {
                Label("설정", systemImage: "gearshape")
            }
        }
    }
}

struct EmptyWorkspace: View {
    let batch: Bool
    let open: () -> Void

    var body: some View {
        if #available(macOS 14, *) {
            ContentUnavailableView {
                Label(batch ? "PNG 파일 추가" : "PNG 파일 열기", systemImage: batch ? "photo.stack" : "photo")
            } description: {
                Text("PNG 파일을 여기로 드래그하거나 아래 버튼을 누르세요.")
            } actions: {
                Button(batch ? "파일 추가…" : "파일 열기…") { open() }
            }
        } else {
            VStack(spacing: 12) {
                Image(systemName: batch ? "photo.stack" : "photo")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(batch ? "PNG 파일 추가" : "PNG 파일 열기").font(.headline)
                Text("PNG 파일을 여기로 드래그하거나 아래 버튼을 누르세요.")
                    .foregroundStyle(.secondary)
                Button(batch ? "파일 추가…" : "파일 열기…", action: open)
            }
            .multilineTextAlignment(.center)
            .padding()
        }
    }
}
