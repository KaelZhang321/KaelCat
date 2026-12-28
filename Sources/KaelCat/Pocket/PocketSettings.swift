import Foundation
import CoreGraphics

enum Pocket {
    final class Settings {
        var figure: Int = 0
        var size: Int = 1
        var corner: Int = 3
        var location: CGPoint = .zero
        var exclude: Bool = false
        var paused: Bool = false
        var follow: Bool = true
        var mute: Bool = true

        init() {}

        func parse(_ text: String) -> Bool {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || text.count > 256 { return false }
            let fields = trimmed.split(separator: ",", omittingEmptySubsequences: false)
            if fields.count != 10 { return false }
            var v = [Int](repeating: 0, count: 10)
            for i in 0..<10 {
                let s = fields[i].trimmingCharacters(in: .whitespaces)
                guard let parsed = Int(s) else { return false }
                v[i] = parsed
            }
            if v[0] != 4 || v[1] < 0 || v[1] >= Shelf.count || v[2] < 0 || v[2] > 2 ||
                v[3] < 0 || v[3] > 4 {
                return false
            }
            for i in 6..<10 {
                if v[i] != 0 && v[i] != 1 { return false }
            }
            if abs(Int64(v[4])) > 1_000_000 || abs(Int64(v[5])) > 1_000_000 { return false }

            // Commit only after validating the complete record. Secondary screens can have negative coordinates.
            figure = Shelf.character(v[1])
            size = v[2]
            corner = v[3]
            location = CGPoint(x: v[4], y: v[5])
            exclude = v[6] == 1
            paused = v[7] == 1
            follow = v[8] == 1
            mute = v[9] == 1
            return true
        }

        static func preferencesURL() -> URL? {
            guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
                return nil
            }
            return appSupport
                .appendingPathComponent("PawPocketLive", isDirectory: true)
                .appendingPathComponent("preferences.txt")
        }

        func read() -> Bool {
            guard let url = Settings.preferencesURL() else { return false }
            guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
                  let fileSize = attrs[.size] as? NSNumber,
                  fileSize.int64Value <= 256,
                  let text = try? String(contentsOf: url, encoding: .utf8) else {
                return false
            }
            return parse(text)
        }
    }
}
