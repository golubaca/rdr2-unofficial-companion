import CryptoKit
import Foundation
import Observation

/// The game data JSON (data/v1 in the repo). The app bundles a copy; `update()` downloads newer files from GitHub Pages
/// and swaps them in. `StaticData` and `GuideData` read through `shared`, so SwiftUI redraws when the data changes.
/// Downloads live in a folder tied to this build, so an app update always starts from its own bundled data.
@Observable
final class DataFiles: @unchecked Sendable {  // replaced only on the main actor (see reload)
    static let shared = DataFiles()
    static let baseURL = URL(string: "https://golubaca.github.io/rdr2-unofficial-companion/data/v1/")!
    /// Bundled game data at least this new must win over an older Pages copy.
    /// Raise this together with DATA_VERSION in tools/build_manifest.py.
    static let minimumDataVersion = 2

    private(set) var staticData = StaticData.Loaded()
    private(set) var guideData = GuideData.Loaded()

    @ObservationIgnored private var lastCheck = Date.distantPast
    @ObservationIgnored private var checking = false

    private static let prefix = "data-v1-"
    private static let dir: URL = {
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
        return URL.applicationSupportDirectory.appending(path: prefix + build, directoryHint: .isDirectory)
    }()

    private init() {
        let parent = Self.dir.deletingLastPathComponent()
        let folders = (try? FileManager.default.contentsOfDirectory(at: parent, includingPropertiesForKeys: nil)) ?? []
        for folder in folders where folder.lastPathComponent.hasPrefix(Self.prefix) && folder.lastPathComponent != Self.dir.lastPathComponent {
            try? FileManager.default.removeItem(at: folder)
        }
    }

    /// The downloaded copy of a file if there is one, else the bundled copy.
    static func data(_ name: String) -> Data? {
        if let data = try? Data(contentsOf: dir.appending(path: name)) { return data }
        guard let url = Bundle.main.url(forResource: name, withExtension: nil) else { return nil }
        return try? Data(contentsOf: url)
    }

    /// Decodes the downloaded copy of a file, falling back to the bundled copy if that fails.
    static func decode<T: Decodable>(_ type: T.Type, _ name: String) -> T? {
        if let data = try? Data(contentsOf: dir.appending(path: name)), let value = try? JSONDecoder().decode(T.self, from: data) {
            return value
        }
        guard let url = Bundle.main.url(forResource: name, withExtension: nil), let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    /// Downloads every file whose hash differs from the manifest on GitHub Pages and swaps the new data in.
    /// Checks at most once an hour; failures (offline, bad file) keep the current data.
    @MainActor func update() async {
        guard !checking, Date().timeIntervalSince(lastCheck) > 3600 else { return }
        checking = true
        defer { checking = false }
        do {
            struct Manifest: Decodable {
                let version: Int?
                let files: [String: String]
            }
            let manifest = try JSONDecoder().decode(Manifest.self, from: await fetch("manifest.json"))
            lastCheck = Date()  // only once online; offline launches try again next time the app opens
            // A live copy from before this app's bundled data is older, even if
            // its hashes differ. Keep the bundled files until Pages catches up.
            guard (manifest.version ?? 0) >= Self.minimumDataVersion else { return }
            var changed: [(name: String, data: Data)] = []
            for (name, hash) in manifest.files.sorted(by: { $0.key < $1.key }) {
                guard name.wholeMatch(of: /[a-z_]+\.json/) != nil,
                      // Files this build doesn't bundle are for newer app versions; it wouldn't read them.
                      let current = Self.data(name), Self.sha256(current) != hash else { continue }
                let data = try await fetch(name)
                guard Self.sha256(data) == hash else { throw URLError(.cannotDecodeContentData) }
                changed.append((name, data))
            }
            guard !changed.isEmpty else { return }
            // Everything is downloaded and checked before the first write, so a failed download changes nothing.
            try FileManager.default.createDirectory(at: Self.dir, withIntermediateDirectories: true)
            for file in changed {
                try file.data.write(to: Self.dir.appending(path: file.name), options: .atomic)
            }
            reload()
        } catch {
            // Keep the current data.
        }
    }

    @MainActor private func reload() {
        staticData = StaticData.Loaded()
        guideData = GuideData.Loaded()
    }

    private func fetch(_ name: String) async throws -> Data {
        let request = URLRequest(url: Self.baseURL.appending(path: name), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    private static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
