import AppKit

/// Asks GitHub for the latest release, and can install it in place. Only runs when you click "Check now" or turn on
/// update checks — the app makes no other network requests.
enum Updates {
    static let repo = "ryan-helou/MacMemoryMonitor"
    static var current: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0" }

    struct Release { let version: String; let page: URL; let zip: URL? }

    static func check(_ done: @escaping (Release?) -> Void) {
        let api = URL(string: "https://api.github.com/repos/\(repo)/releases/latest")!
        URLSession.shared.dataTask(with: api) { data, _, _ in
            var r: Release?
            if let data, let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let tag = j["tag_name"] as? String, let page = (j["html_url"] as? String).flatMap(URL.init(string:)) {
                let zip = (j["assets"] as? [[String: Any]])?
                    .first { ($0["name"] as? String)?.hasSuffix(".zip") == true }
                    .flatMap { ($0["browser_download_url"] as? String).flatMap(URL.init(string:)) }
                r = Release(version: tag.hasPrefix("v") ? String(tag.dropFirst()) : tag, page: page, zip: zip)
            }
            DispatchQueue.main.async { done(r) }
        }.resume()
    }

    /// Downloads the release zip, checks it really is this app at the new version, swaps it in and relaunches.
    /// Calls `failed` (on the main thread) with a reason if anything is off; the running copy is never touched then.
    static func install(_ r: Release, failed: @escaping (String) -> Void) {
        guard let zip = r.zip else { failed("No download in this release."); return }
        URLSession.shared.downloadTask(with: zip) { file, _, err in
            let fail = { (why: String) in DispatchQueue.main.async { failed(why) } }
            guard let file, err == nil else { return fail("Download failed.") }
            let fm = FileManager.default
            let work = fm.temporaryDirectory.appendingPathComponent("mmm-update-\(UUID().uuidString)")
            try? fm.createDirectory(at: work, withIntermediateDirectories: true)
            let unzip = Process()
            unzip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            unzip.arguments = ["-x", "-k", file.path, work.path]
            guard (try? unzip.run()) != nil else { return fail("Couldn't unpack the update.") }
            unzip.waitUntilExit()
            guard let app = (try? fm.contentsOfDirectory(at: work, includingPropertiesForKeys: nil))?.first(where: { $0.pathExtension == "app" }),
                  let b = Bundle(url: app), b.bundleIdentifier == Bundle.main.bundleIdentifier,
                  let v = b.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String, isNewer(v, than: current)
            else { return fail("The download didn't look right, so nothing was changed.") }
            let target = Bundle.main.bundleURL
            let old = work.appendingPathComponent("old.app")
            do {
                try fm.moveItem(at: target, to: old)
                do { try fm.moveItem(at: app, to: target) } catch { try? fm.moveItem(at: old, to: target); throw error }
            } catch { return fail("Couldn't replace the app (no permission?). Download it from GitHub instead.") }
            DispatchQueue.main.async {
                let relaunch = Process()
                relaunch.executableURL = URL(fileURLWithPath: "/bin/sh")
                relaunch.arguments = ["-c", "sleep 1; open \"$0\"", target.path]
                try? relaunch.run()
                NSApp.terminate(nil)
            }
        }.resume()
    }

    static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").compactMap { Int($0) }, y = b.split(separator: ".").compactMap { Int($0) }
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }
}
