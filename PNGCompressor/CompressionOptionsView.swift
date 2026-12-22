import SwiftUI

struct CompressionOptionsView: View {
    @Binding var options: CompressionOptions

    private enum Preset: String, CaseIterable {
        case high, balanced, compact, custom

        var settings: CompressionOptions? {
            switch self {
            case .high: .high
            case .balanced: CompressionOptions()
            case .compact: .compact
            case .custom: nil
            }
        }
    }

    private var preset: Binding<Preset> {
        Binding {
            Preset.allCases.first { $0.settings == options } ?? .custom
        } set: { selection in
            if let settings = selection.settings { options = settings }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Label("압축 설정", systemImage: "slider.horizontal.3")
                .font(.headline)
            Picker("프리셋", selection: preset) {
                Text("고화질").tag(Preset.high)
                Text("균형").tag(Preset.balanced)
                Text("최대 압축").tag(Preset.compact)
                if preset.wrappedValue == .custom {
                    Text("사용자 설정").tag(Preset.custom)
                }
            }
            Divider()
            control("압축 품질", $options.quality, 10...90, step: 10)
            control("색상 수", $options.colors, 48...256, step: 16)
            control("디더링", $options.dither, 0...10, divisor: 10)
                .help("색상 간 경계를 부드럽게 만드는 정도입니다.")
            control("압축 속도", $options.speed, 1...11)
            Text("속도가 높을수록 처리 시간이 짧아지지만 화질이 떨어질 수 있습니다.")
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Button("기본값 복원") { options = CompressionOptions() }
                .disabled(options == CompressionOptions())
        }
        .padding(20)
        .frame(width: 260)
    }

    private func control(_ title: LocalizedStringKey, _ value: Binding<Int>,
                         _ range: ClosedRange<Int>, step: Int = 1, divisor: Int = 1) -> some View {
        let scale = Double(divisor)
        let bounds = Double(range.lowerBound) / scale...Double(range.upperBound) / scale
        let number = Binding<Double>(
            get: { Double(value.wrappedValue) / scale },
            set: { newValue in
                guard newValue.isFinite else { return }
                let limited = min(max(newValue, bounds.lowerBound), bounds.upperBound)
                value.wrappedValue = Int((limited * scale).rounded())
            }
        )
        return VStack(spacing: 6) {
            HStack {
                Text(title)
                Spacer()
                TextField(title, value: number, format: .number.precision(.fractionLength(divisor == 1 ? 0 : 1)))
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .frame(width: 58)
            }
            Slider(value: number, in: bounds, step: Double(step) / scale) { Text(title) }
                .labelsHidden()
        }
    }
}
