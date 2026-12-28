import Foundation

enum StudioBreadcrumb {
    private static let lock = NSLock()
    private static var entries: [String] = []

    private static var fileURL: URL {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/PawCursorFusion", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("studio-breadcrumbs.txt")
    }

    static func record(_ text: String) {
        let stamp = String(format: "%.3f", ProcessInfo.processInfo.systemUptime)
        let line = "\(stamp) \(text)"
        lock.lock()
        entries.append(line)
        if entries.count > 32 { entries.removeFirst(entries.count - 32) }
        let snapshot = entries.joined(separator: "\n") + "\n"
        lock.unlock()
        // Keep the last-action trail on disk so an unexpected exit can be traced
        // even if no crash report is produced.
        try? snapshot.write(to: fileURL, atomically: false, encoding: .utf8)
    }
}
