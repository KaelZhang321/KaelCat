import Foundation
import zlib

/// Locates bundled assets (`assets/`, `sounds/`) whether launched from a `.app` bundle
/// or directly via `swift run` / `.build/release/PawCursor`.
enum ResourceLoader {
    static let resourceRoot: URL = {
        // 1. Inside macOS .app bundle (Contents/Resources)
        if let bundleRes = Bundle.main.resourceURL {
            let candidate = bundleRes.appendingPathComponent("assets/Parts.bin")
            if FileManager.default.fileExists(atPath: candidate.path) {
                return bundleRes
            }
        }
        // 2. Relative to executable (e.g., .build/release/PawCursor -> ../../Resources)
        let exeURL = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
        var dir = exeURL.deletingLastPathComponent()
        for _ in 0..<6 {
            let resDir = dir.appendingPathComponent("Resources")
            if FileManager.default.fileExists(atPath: resDir.appendingPathComponent("assets/Parts.bin").path) {
                return resDir
            }
            dir = dir.deletingLastPathComponent()
        }
        // 3. Current working directory
        let cwdRes = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Resources")
        if FileManager.default.fileExists(atPath: cwdRes.appendingPathComponent("assets/Parts.bin").path) {
            return cwdRes
        }
        return Bundle.main.resourceURL ?? cwdRes
    }()

    static func assetURL(_ filename: String) -> URL {
        return resourceRoot.appendingPathComponent("assets").appendingPathComponent(filename)
    }

    static func soundURL(_ filename: String) -> URL {
        return resourceRoot.appendingPathComponent("sounds").appendingPathComponent(filename)
    }

    static func loadAssetData(_ filename: String) -> Data? {
        return try? Data(contentsOf: assetURL(filename))
    }

    static func loadSoundData(_ filename: String) -> Data? {
        return try? Data(contentsOf: soundURL(filename))
    }

    /// Raw RFC-1951 DEFLATE decompression (matches .NET `DeflateStream` used by `Parts.bin`).
    static func inflateRawDeflate(_ compressed: Data) -> Data? {
        if compressed.isEmpty { return Data() }
        var stream = z_stream()
        let initStatus = inflateInit2_(&stream, -MAX_WBITS, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
        guard initStatus == Z_OK else { return nil }
        defer { inflateEnd(&stream) }

        var output = Data()
        let chunkSize = 65536
        var buffer = [UInt8](repeating: 0, count: chunkSize)

        let ok: Bool = compressed.withUnsafeBytes { rawBuf in
            guard let basePtr = rawBuf.bindMemory(to: Bytef.self).baseAddress else { return false }
            stream.next_in = UnsafeMutablePointer<Bytef>(mutating: basePtr)
            stream.avail_in = uInt(compressed.count)

            while true {
                let status: Int32 = buffer.withUnsafeMutableBytes { outRaw in
                    guard let outPtr = outRaw.bindMemory(to: Bytef.self).baseAddress else { return Z_MEM_ERROR }
                    stream.next_out = outPtr
                    stream.avail_out = uInt(chunkSize)
                    return inflate(&stream, Z_NO_FLUSH)
                }
                let produced = chunkSize - Int(stream.avail_out)
                if produced > 0 {
                    output.append(contentsOf: buffer[0..<produced])
                }
                if status == Z_STREAM_END {
                    return true
                }
                if status != Z_OK {
                    return false
                }
            }
        }
        return ok ? output : nil
    }
}
