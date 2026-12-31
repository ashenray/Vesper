import Foundation
import AppKit

struct UpdateRelease: Equatable {
    let tag: String
    let version: String
    let url: URL
}

enum UpdateCheckStatus: Equatable {
    case idle
    case checking
    case upToDate
    case available(UpdateRelease)
    case failed
}

/// Zero-dependency, non-intrusive GitHub Releases update checker.
/// Checks `ashenray/Vesper` latest release silently at most once every 24 hours,
/// or immediately on manual user request from the Settings drawer.
final class UpdateChecker: ObservableObject {
    static let latestAPIURL = URL(string: "https://api.github.com/repos/ashenray/Vesper/releases/latest")!
    static let releasesFallbackURL = URL(string: "https://github.com/ashenray/Vesper/releases/latest")!
    private static let allowedReleaseURLPrefix = "https://github.com/ashenray/Vesper/releases"

    private let checkInterval: TimeInterval = 24 * 60 * 60
    private let lastCheckKey = "vesper.lastUpdateCheckTimestamp"
    private let cachedTagKey = "vesper.cachedLatestReleaseTag"
    private let cachedURLKey = "vesper.cachedLatestReleaseURL"

    @Published private(set) var availableUpdate: UpdateRelease? = nil
    @Published private(set) var status: UpdateCheckStatus = .idle

    private var isRequestInFlight = false
    private var periodicTimer: Timer?
    private var clearStatusWorkItem: DispatchWorkItem?
    private let session: URLSession

    let currentVersion: String

    init(currentVersion: String? = nil) {
        self.currentVersion = currentVersion
            ?? (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
            ?? "1.3.1"

        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 12
        cfg.timeoutIntervalForResource = 15
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: cfg)

        restoreCachedUpdateIfStillNewer()
    }

    deinit {
        periodicTimer?.invalidate()
        clearStatusWorkItem?.cancel()
        session.invalidateAndCancel()
    }

    func scheduleAutoCheck() {
        // Delay 5 seconds after launch so startup stays instantaneous
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) { [weak self] in
            self?.checkForUpdates(manual: false)
        }
        periodicTimer?.invalidate()
        periodicTimer = Timer.scheduledTimer(withTimeInterval: checkInterval, repeats: true) { [weak self] _ in
            self?.checkForUpdates(manual: false)
        }
    }

    func checkForUpdates(manual: Bool) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.checkForUpdates(manual: manual)
            }
            return
        }

        guard !isRequestInFlight else { return }

        if !manual {
            let lastCheck = UserDefaults.standard.double(forKey: lastCheckKey)
            if lastCheck > 0 && (Date().timeIntervalSince1970 - lastCheck) < checkInterval {
                return
            }
        }

        clearStatusWorkItem?.cancel()
        isRequestInFlight = true
        if manual {
            status = .checking
        }

        var request = URLRequest(url: Self.latestAPIURL)
        request.httpMethod = "GET"
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Vesper/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        session.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }
            let httpStatus = (response as? HTTPURLResponse)?.statusCode ?? 0

            guard error == nil,
                  httpStatus == 200,
                  let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let rawTag = json["tag_name"] as? String else {
                DispatchQueue.main.async {
                    self.isRequestInFlight = false
                    if manual {
                        self.status = .failed
                        self.scheduleTransientStatusClear()
                    }
                }
                return
            }

            let isDraft = (json["draft"] as? Bool) ?? false
            let isPrerelease = (json["prerelease"] as? Bool) ?? false
            let htmlURLString = json["html_url"] as? String

            let parsedURL: URL
            if let s = htmlURLString,
               s.hasPrefix(Self.allowedReleaseURLPrefix),
               let u = URL(string: s) {
                parsedURL = u
            } else {
                parsedURL = Self.releasesFallbackURL
            }

            let cleanTag = rawTag.trimmingCharacters(in: .whitespacesAndNewlines)
            let remoteVersion = Self.normalizeVersion(cleanTag)
            let hasNewer = !isDraft && !isPrerelease && Self.isVersion(remoteVersion, newerThan: self.currentVersion)

            DispatchQueue.main.async {
                self.isRequestInFlight = false
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: self.lastCheckKey)

                if hasNewer {
                    let release = UpdateRelease(tag: cleanTag, version: remoteVersion, url: parsedURL)
                    self.availableUpdate = release
                    self.status = .available(release)
                    UserDefaults.standard.set(cleanTag, forKey: self.cachedTagKey)
                    UserDefaults.standard.set(parsedURL.absoluteString, forKey: self.cachedURLKey)
                } else {
                    self.availableUpdate = nil
                    UserDefaults.standard.removeObject(forKey: self.cachedTagKey)
                    UserDefaults.standard.removeObject(forKey: self.cachedURLKey)
                    if manual {
                        self.status = .upToDate
                        self.scheduleTransientStatusClear()
                    } else {
                        self.status = .idle
                    }
                }
            }
        }.resume()
    }

    func openReleasePage() {
        let target = availableUpdate?.url ?? Self.releasesFallbackURL
        NSWorkspace.shared.open(target)
    }

    private func restoreCachedUpdateIfStillNewer() {
        guard let tag = UserDefaults.standard.string(forKey: cachedTagKey), !tag.isEmpty else { return }
        let remoteVersion = Self.normalizeVersion(tag)
        if Self.isVersion(remoteVersion, newerThan: currentVersion) {
            let urlStr = UserDefaults.standard.string(forKey: cachedURLKey) ?? ""
            let url: URL
            if urlStr.hasPrefix(Self.allowedReleaseURLPrefix), let u = URL(string: urlStr) {
                url = u
            } else {
                url = Self.releasesFallbackURL
            }
            let release = UpdateRelease(tag: tag, version: remoteVersion, url: url)
            self.availableUpdate = release
            self.status = .available(release)
        } else {
            UserDefaults.standard.removeObject(forKey: cachedTagKey)
            UserDefaults.standard.removeObject(forKey: cachedURLKey)
        }
    }

    private func scheduleTransientStatusClear() {
        clearStatusWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            if case .available = self.status { return }
            self.status = .idle
        }
        clearStatusWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5, execute: work)
    }

    // MARK: - Strict Numeric SemVer Comparison

    static func normalizeVersion(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("v") || s.hasPrefix("V") {
            s.removeFirst()
        }
        if let dash = s.firstIndex(of: "-") {
            s = String(s[..<dash])
        }
        if let plus = s.firstIndex(of: "+") {
            s = String(s[..<plus])
        }
        return s
    }

    static func isVersion(_ remote: String, newerThan current: String) -> Bool {
        let rParts = parseComponents(remote)
        let cParts = parseComponents(current)
        guard !rParts.isEmpty else { return false }
        let count = max(rParts.count, cParts.count)
        for i in 0..<count {
            let rv = i < rParts.count ? rParts[i] : 0
            let cv = i < cParts.count ? cParts[i] : 0
            if rv != cv { return rv > cv }
        }
        return false
    }

    private static func parseComponents(_ version: String) -> [Int] {
        let norm = normalizeVersion(version)
        guard !norm.isEmpty else { return [] }
        return norm.split(separator: ".").compactMap { Int($0) }
    }
}
