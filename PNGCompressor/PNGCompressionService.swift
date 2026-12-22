import Foundation

struct CompressionOptions: Codable, Equatable, Sendable {
    var quality = 50
    var colors = 128
    var dither = 5
    var speed = 7

    static let high = Self(quality: 80, colors: 256, dither: 8, speed: 3)
    static let compact = Self(quality: 20, colors: 64, dither: 2, speed: 5)

    var arguments: [String] {
        ["--quality=\(quality)-\(quality + 5)", "--floyd=\(Double(dither) / 10)",
         "--speed=\(speed)", "\(colors)"]
    }
}

enum PNGCompressionService {
    enum Destination: Sendable {
        case preview, overwrite, file(URL), folder(URL)
    }

    struct Result: Sendable {
        let input: Int
        let output: Int
        let preview: Data?
    }

    static func process(_ source: URL, options: CompressionOptions, destination: Destination,
                        includePreview: Bool = false) async throws -> Result {
        try Task.checkCancellation()
        guard let executable = Bundle.main.url(forResource: "pngquant", withExtension: nil) else {
            throw CocoaError(.fileNoSuchFile)
        }
        let manager = FileManager.default
        let temporary = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        defer { try? manager.removeItem(at: temporary) }
        let input = try source.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        let process = Process()
        process.executableURL = executable
        // Xcode's preview library belongs to the app, not the bundled command-line tool.
        process.environment = ProcessInfo.processInfo.environment.filter { $0.key != "DYLD_INSERT_LIBRARIES" }
        // Keep the helper inside the app container even for sandboxed file selections.
        let localInput = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        defer { try? manager.removeItem(at: localInput) }
        try manager.copyItem(at: source, to: localInput)
        process.arguments = ["--output", temporary.path] + options.arguments + ["--", localInput.path]
        try process.run()
        process.waitUntilExit()
        try Task.checkCancellation()
        guard process.terminationReason == .exit, process.terminationStatus == 0 else {
            let reason = process.terminationStatus == 99
                ? String(localized: "최소 품질에 도달하지 못했습니다. 품질 값을 낮춰 보세요.")
                : String(localized: "pngquant 변환 실패 (종료 코드 \(process.terminationStatus))")
            throw NSError(domain: "pngquant", code: Int(process.terminationStatus),
                          userInfo: [NSLocalizedDescriptionKey: reason])
        }
        let data = try Data(contentsOf: temporary)
        guard input > 0, data.starts(with: [137, 80, 78, 71, 13, 10, 26, 10]) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        switch destination {
        case .preview:
            break
        case .overwrite:
            try data.write(to: source, options: .atomic)
        case .file(let url):
            try data.write(to: url, options: .atomic)
        case .folder(let folder):
            let stem = source.deletingPathExtension().lastPathComponent + "_compressed"
            var number = 1
            while true {
                let suffix = number == 1 ? "" : "_\(number)"
                let destination = folder.appendingPathComponent(stem + suffix + ".png")
                do {
                    try manager.copyItem(at: temporary, to: destination)
                    break
                } catch CocoaError.fileWriteFileExists {
                    number += 1
                }
            }
        }
        return Result(input: input, output: data.count, preview: includePreview ? data : nil)
    }
}
