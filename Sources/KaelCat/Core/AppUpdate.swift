import Foundation

/// KaelCat's own release checker. Points ONLY at KaelCat's GitHub repository (never upstream PawCursor).
/// Download is never automatic: checking only reads public release metadata, and the user clicks
/// a button in Studio to open the official KaelCat release page in their browser.
enum AppUpdate {
    static let owner = "KaelZhang321"
    static let repo = "KaelCat"
    static let apiURL = URL(string: "https://api.github.com/repos/KaelZhang321/KaelCat/releases/latest")!
    static let releasesPageURL = URL(string: "https://github.com/KaelZhang321/KaelCat/releases")!

    struct ReleaseInfo: Equatable {
        var tag: String
        var version: String
        var pageURL: URL
        var macAssetName: String?
        var macAssetURL: URL?
        var macAssetSize: Int64
    }

    private struct GitHubAsset: Decodable {
        let name: String
        let browser_download_url: String
        let size: Int64
    }

    private struct GitHubRelease: Decodable {
        let tag_name: String
        let html_url: String
        let draft: Bool?
        let prerelease: Bool?
        let assets: [GitHubAsset]?
    }

    /// Numeric components of a version string (`v1.3` -> `[1, 3, 0]`, prerelease suffix ignored).
    static func versionParts(_ raw: String) -> [Int] {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("v") || s.hasPrefix("V") { s = String(s.dropFirst()) }
        let core = s.split(separator: "-", maxSplits: 1).first.map(String.init) ?? s
        let parts = core.split(separator: ".", omittingEmptySubsequences: false).map { part -> Int in
            let digits = part.prefix(while: { $0.isNumber })
            return Int(digits) ?? 0
        }
        var out = Array(parts.prefix(4))
        while out.count < 3 { out.append(0) }
        return out
    }

    static func isNewer(remote: String, than local: String) -> Bool {
        let r = versionParts(remote), l = versionParts(local)
        for i in 0..<max(r.count, l.count) {
            let rv = i < r.count ? r[i] : 0
            let lv = i < l.count ? l[i] : 0
            if rv != lv { return rv > lv }
        }
        return false
    }

    /// Parses GitHub's latest-release JSON and validates that the release page belongs to KaelCat's repo.
    static func parseLatestRelease(json: Data) -> ReleaseInfo? {
        guard let decoded = try? JSONDecoder().decode(GitHubRelease.self, from: json) else { return nil }
        if decoded.draft == true || decoded.prerelease == true { return nil }
        let tag = decoded.tag_name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tag.isEmpty, tag.count <= 64 else { return nil }
        guard let page = URL(string: decoded.html_url),
              page.scheme == "https",
              page.host?.lowercased() == "github.com",
              page.path.hasPrefix("/\(owner)/\(repo)/releases/") else {
            return nil
        }
        // Prefer a macOS universal DMG, then any macOS zip/dmg, then generic dmg/zip.
        let assets = decoded.assets ?? []
        func score(_ a: GitHubAsset) -> Int {
            let lower = a.name.lowercased()
            guard lower.hasSuffix(".dmg") || lower.hasSuffix(".zip") else { return -1 }
            var s = lower.hasSuffix(".dmg") ? 10 : 0
            if lower.contains("mac") || lower.contains("darwin") || lower.contains("universal") { s += 20 }
            if lower.contains("windows") || lower.contains("win-") || lower.contains("linux") { s -= 100 }
            return s
        }
        let best = assets.map { ($0, score($0)) }.filter { $0.1 >= 0 }.sorted { $0.1 > $1.1 }.first?.0
        var assetURL: URL? = nil
        if let raw = best?.browser_download_url, let u = URL(string: raw), u.scheme == "https",
           u.host?.lowercased() == "github.com", u.path.hasPrefix("/\(owner)/\(repo)/") {
            assetURL = u
        }
        let version = tag.hasPrefix("v") || tag.hasPrefix("V") ? String(tag.dropFirst()) : tag
        return ReleaseInfo(
            tag: tag,
            version: version,
            pageURL: page,
            macAssetName: best?.name,
            macAssetURL: assetURL,
            macAssetSize: best?.size ?? 0
        )
    }

    /// Fetches the latest published release once (12s timeout). Result delivered on the main queue.
    static func fetchLatest(completion: @escaping (Result<ReleaseInfo, Error>) -> Void) {
        var req = URLRequest(url: apiURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("KaelCat-Update-Checker", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { data, response, error in
            DispatchQueue.main.async {
                if let error = error {
                    completion(.failure(error))
                    return
                }
                guard let http = response as? HTTPURLResponse, http.statusCode == 200, let data = data else {
                    let code = (response as? HTTPURLResponse)?.statusCode ?? -1
                    completion(.failure(NSError(domain: "KaelCat.Update", code: code, userInfo: [NSLocalizedDescriptionKey: "HTTP \(code)"])))
                    return
                }
                guard let info = Self.parseLatestRelease(json: data) else {
                    completion(.failure(NSError(domain: "KaelCat.Update", code: -2, userInfo: [NSLocalizedDescriptionKey: "Invalid release payload"])))
                    return
                }
                completion(.success(info))
            }
        }.resume()
    }

    static func currentVersionString() -> String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.3"
    }
}
