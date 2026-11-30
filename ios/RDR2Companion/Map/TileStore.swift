import CoreGraphics
import Observation
import UIKit

/// Rockstar's Social Club map tiles, cached in memory and on disk so the map
/// keeps working after the first look and during short connection drops.
@MainActor
@Observable
final class TileStore {
    /// Bumped whenever a new tile lands; the map observes this to redraw.
    private(set) var revision = 0

    @ObservationIgnored private var memory: [TileKey: CGImage] = [:]
    @ObservationIgnored private var lru: [TileKey] = []
    @ObservationIgnored private var loading: Set<TileKey> = []
    @ObservationIgnored private var failed: [TileKey: Date] = [:]
    @ObservationIgnored private var pending: [TileKey] = []
    @ObservationIgnored private var lowPriority: [TileKey] = []
    @ObservationIgnored private var queued: Set<TileKey> = []
    @ObservationIgnored private var active = 0
    @ObservationIgnored private var requestedOverview = false
    @ObservationIgnored private let cacheDirectory: URL
    @ObservationIgnored private let session: URLSession

    private let maxConcurrent = 6
    private let maxPending = 240
    private let maxImages = 200

    init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        cacheDirectory = caches.appendingPathComponent("MapTiles", isDirectory: true)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 40
        configuration.httpMaximumConnectionsPerHost = 6
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    // MARK: Lookup

    func image(for key: TileKey) -> CGImage? {
        guard let image = memory[key] else { return nil }
        touch(key)
        return image
    }

    /// The best cached ancestor for a tile, used to fill in while detail loads.
    func ancestor(for key: TileKey) -> (image: CGImage, key: TileKey)? {
        guard key.z > MapCamera.minLayerZoom else { return nil }
        for levels in 1...4 {
            let z = key.z - levels
            guard z >= MapCamera.minLayerZoom else { return nil }
            let parent = TileKey(z: z, x: key.x >> levels, y: key.y >> levels)
            if let image = memory[parent] {
                touch(parent)
                return (image, parent)
            }
        }
        return nil
    }

    // MARK: Requests

    func request(_ keys: [TileKey], includeParents: Bool = true) {
        var additions: [TileKey] = []
        for key in keys {
            guard valid(key) else { continue }
            additions.append(key)
            if includeParents, key.z > MapCamera.minLayerZoom {
                additions.append(TileKey(z: key.z - 1, x: key.x >> 1, y: key.y >> 1))
            }
        }
        for key in additions where shouldQueue(key) {
            pending.append(key)
            queued.insert(key)
        }
        if pending.count > maxPending {
            let excess = pending.count - maxPending
            for key in pending.prefix(excess) { queued.remove(key) }
            pending.removeFirst(excess)
        }
        pump()
    }

    /// Warm the whole map at the coarsest zooms so it is usable offline.
    func prefetchOverview() {
        guard !requestedOverview else { return }
        requestedOverview = true
        for z in MapCamera.minLayerZoom...4 {
            for y in 0..<MapCamera.tileCountY(z) {
                for x in 0..<MapCamera.tileCountX(z) {
                    let key = TileKey(z: z, x: x, y: y)
                    guard shouldQueue(key) else { continue }
                    lowPriority.append(key)
                    queued.insert(key)
                }
            }
        }
        pump()
    }

    private func shouldQueue(_ key: TileKey) -> Bool {
        guard memory[key] == nil, !loading.contains(key), !queued.contains(key) else { return false }
        if let date = failed[key], Date().timeIntervalSince(date) < 90 { return false }
        return true
    }

    private func pump() {
        while active < maxConcurrent {
            let next: TileKey?
            if !pending.isEmpty {
                next = pending.removeFirst()
            } else if !lowPriority.isEmpty {
                next = lowPriority.removeFirst()
            } else {
                return
            }
            guard let key = next else { return }
            queued.remove(key)
            guard memory[key] == nil, valid(key) else { continue }
            active += 1
            loading.insert(key)
            Task { await load(key) }
        }
    }

    private func load(_ key: TileKey) async {
        defer {
            active -= 1
            loading.remove(key)
            pump()
        }

        if let data = await readFromDisk(key), let image = decode(data) {
            store(image, for: key)
            return
        }
        guard let url = key.url else {
            failed[key] = Date()
            return
        }
        do {
            let (data, response) = try await session.data(from: url)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200, let image = decode(data) else {
                failed[key] = Date()
                return
            }
            store(image, for: key)
            let destination = diskURL(for: key)
            Task.detached(priority: .utility) {
                try? FileManager.default.createDirectory(
                    at: destination.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try? data.write(to: destination, options: .atomic)
            }
        } catch {
            failed[key] = Date()
        }
    }

    private func decode(_ data: Data) -> CGImage? {
        UIImage(data: data)?.cgImage
    }

    private func store(_ image: CGImage, for key: TileKey) {
        memory[key] = image
        lru.removeAll { $0 == key }
        lru.append(key)
        while lru.count > maxImages {
            let evicted = lru.removeFirst()
            memory.removeValue(forKey: evicted)
        }
        revision &+= 1
    }

    private func touch(_ key: TileKey) {
        guard let index = lru.lastIndex(of: key), index != lru.count - 1 else { return }
        lru.remove(at: index)
        lru.append(key)
    }

    private func valid(_ key: TileKey) -> Bool {
        guard key.z >= MapCamera.minLayerZoom, key.z <= MapCamera.maxLayerZoom else { return false }
        return key.x >= 0 && key.y >= 0
            && key.x < MapCamera.tileCountX(key.z)
            && key.y < MapCamera.tileCountY(key.z)
    }

    // MARK: Disk

    private func diskURL(for key: TileKey) -> URL {
        cacheDirectory.appendingPathComponent(key.relativePath)
    }

    private func readFromDisk(_ key: TileKey) async -> Data? {
        let url = diskURL(for: key)
        return await Task.detached(priority: .utility) {
            try? Data(contentsOf: url)
        }.value
    }

    func cacheSize() async -> Int64 {
        let directory = cacheDirectory
        return await Task.detached(priority: .utility) {
            Self.directorySize(at: directory)
        }.value
    }

    nonisolated private static func directorySize(at directory: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(
            at: directory,
            includingPropertiesForKeys: [.fileSizeKey]
        ) else { return 0 }
        var total: Int64 = 0
        for case let url as URL in enumerator {
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            total += Int64(size)
        }
        return total
    }

    func clearCache() async {
        memory.removeAll()
        lru.removeAll()
        failed.removeAll()
        pending.removeAll()
        lowPriority.removeAll()
        queued.removeAll()
        requestedOverview = false
        revision &+= 1
        let directory = cacheDirectory
        await Task.detached(priority: .utility) {
            try? FileManager.default.removeItem(at: directory)
        }.value
    }
}
