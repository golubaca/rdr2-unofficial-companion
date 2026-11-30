import CoreGraphics
import Foundation

/// Maps RDR2 world coordinates to screen points for a north-up, Leaflet-style
/// map. The Rockstar tile fit (from jeanropke/RDR2CollectorsMap) is:
///
///     lng = 0.01552 * x + 111.29
///     lat = 0.01552 * y - 63.6
///
/// A Leaflet "zoom" scales map pixels by 2^zoom, so one world metre is
/// 0.01552 * 2^zoom screen points.
struct MapCamera: Equatable, Sendable {
    var center: WorldPoint
    var zoom: Double

    static let projection = 0.01552
    static let minLayerZoom = 2
    static let maxLayerZoom = 7
    static let maxZoom = 7.2

    static let mapWidthWorld = 176 / projection
    static let mapHeightWorld = 144 / projection
    static let minX = (0 - 111.29) / projection
    static let maxX = (176 - 111.29) / projection
    static let minY = (63.6 - 144) / projection
    static let maxY = 63.6 / projection

    var pointsPerWorldUnit: Double {
        Self.projection * pow(2, zoom)
    }

    func screenPoint(for point: WorldPoint, in size: CGSize) -> CGPoint {
        let scale = pointsPerWorldUnit
        return CGPoint(
            x: size.width / 2 + (point.x - center.x) * scale,
            y: size.height / 2 - (point.y - center.y) * scale
        )
    }

    func worldPoint(at screen: CGPoint, in size: CGSize) -> WorldPoint {
        let scale = pointsPerWorldUnit
        return WorldPoint(
            x: center.x + (screen.x - size.width / 2) / scale,
            y: center.y - (screen.y - size.height / 2) / scale
        )
    }

    func panned(by translation: CGSize) -> MapCamera {
        var camera = self
        let scale = pointsPerWorldUnit
        camera.center.x -= translation.width / scale
        camera.center.y += translation.height / scale
        return camera
    }

    func zoomed(to target: Double, anchor: CGPoint, in size: CGSize) -> MapCamera {
        let anchoredWorld = worldPoint(at: anchor, in: size)
        var camera = self
        camera.zoom = min(Self.maxZoom, max(Self.fitZoom(in: size), target))
        let after = camera.screenPoint(for: anchoredWorld, in: size)
        let scale = camera.pointsPerWorldUnit
        camera.center.x += (after.x - anchor.x) / scale
        camera.center.y += (after.y - anchor.y) / scale
        return camera.clamped(in: size)
    }

    func clamped(in size: CGSize) -> MapCamera {
        var camera = self
        camera.zoom = min(Self.maxZoom, max(Self.fitZoom(in: size), zoom))
        let scale = camera.pointsPerWorldUnit
        let halfWidth = size.width / (2 * scale)
        let halfHeight = size.height / (2 * scale)

        if Self.mapWidthWorld <= halfWidth * 2 {
            camera.center.x = (Self.minX + Self.maxX) / 2
        } else {
            camera.center.x = min(Self.maxX - halfWidth, max(Self.minX + halfWidth, camera.center.x))
        }
        if Self.mapHeightWorld <= halfHeight * 2 {
            camera.center.y = (Self.minY + Self.maxY) / 2
        } else {
            camera.center.y = min(Self.maxY - halfHeight, max(Self.minY + halfHeight, camera.center.y))
        }
        return camera
    }

    func centered(on point: WorldPoint, zoom targetZoom: Double? = nil, in size: CGSize) -> MapCamera {
        var camera = self
        camera.center = point
        if let targetZoom { camera.zoom = targetZoom }
        return camera.clamped(in: size)
    }

    static func fitZoom(in size: CGSize, padding: CGFloat = 24) -> Double {
        let width = max(120, size.width - padding * 2)
        let height = max(120, size.height - padding * 2)
        let scale = min(width / mapWidthWorld, height / mapHeightWorld)
        return max(0.65, log2(scale / projection))
    }

    func tileKeys(in size: CGSize, overscan: Int = 1) -> [TileKey] {
        let sourceZoom = max(Self.minLayerZoom, min(Self.maxLayerZoom, Int(zoom.rounded())))
        let tileScale = pow(2, zoom - Double(sourceZoom))
        let tileSize = 256 * tileScale
        guard tileSize > 2 else { return [] }

        // Screen position of the map's top-left corner; every tile starts from there.
        let mapOrigin = screenPoint(for: WorldPoint(x: Self.minX, y: Self.maxY), in: size)
        let minTileX = max(0, Int(floor((-mapOrigin.x) / tileSize)) - overscan)
        let maxTileX = min(Self.tileCountX(sourceZoom) - 1, Int(floor((Double(size.width) - mapOrigin.x) / tileSize)) + overscan)
        let minTileY = max(0, Int(floor((-mapOrigin.y) / tileSize)) - overscan)
        let maxTileY = min(Self.tileCountY(sourceZoom) - 1, Int(floor((Double(size.height) - mapOrigin.y) / tileSize)) + overscan)

        guard minTileX <= maxTileX, minTileY <= maxTileY else { return [] }
        var keys: [TileKey] = []
        keys.reserveCapacity((maxTileX - minTileX + 1) * (maxTileY - minTileY + 1))
        for y in minTileY...maxTileY {
            for x in minTileX...maxTileX {
                keys.append(TileKey(z: sourceZoom, x: x, y: y))
            }
        }
        return keys
    }

    func screenRect(for key: TileKey, in size: CGSize) -> CGRect {
        let tileScale = pow(2, zoom - Double(key.z))
        let tileSize = 256 * tileScale
        let mapOrigin = screenPoint(for: WorldPoint(x: Self.minX, y: Self.maxY), in: size)
        return CGRect(
            x: mapOrigin.x + Double(key.x) * tileSize,
            y: mapOrigin.y + Double(key.y) * tileSize,
            width: tileSize,
            height: tileSize
        )
    }

    static func tileCountX(_ z: Int) -> Int {
        Int(ceil(176 * pow(2, Double(z)) / 256))
    }

    static func tileCountY(_ z: Int) -> Int {
        Int(ceil(144 * pow(2, Double(z)) / 256))
    }
}

struct TileKey: Hashable, Sendable {
    let z: Int
    let x: Int
    let y: Int

    var url: URL? {
        URL(string: "https://s.rsg.sc/sc/images/games/RDR2/map/game/\(z)/\(x)/\(y).jpg")
    }

    var relativePath: String { "\(z)/\(x)/\(y).jpg" }
}
