import Foundation
import CoreGraphics

public struct RichmanMapNode: Identifiable, Hashable, Sendable {
    public let id: Int
    public let roadGX: Int
    public let roadGY: Int
    public let plotGX: Int
    public let plotGY: Int
    public let road: CGPoint
    public let plot: CGPoint

    /// Painter's-algorithm depth key along the 2:1 isometric diagonal (back-to-front).
    public var roadDepth: Double { Double(roadGX + roadGY) }
    public var plotDepth: Double { Double(plotGX + plotGY) }

    /// Which outer edge of the road diamond faces this tile's square land plot.
    /// 0 = bottom-left (gy+1), 1 = top-left (gx-1), 2 = top-right (gy-1), 3 = bottom-right (gx+1)
    public var plotSide: Int {
        if plotGY > roadGY && plotGX == roadGX { return 0 }
        if plotGX < roadGX && plotGY == roadGY { return 1 }
        if plotGY < roadGY && plotGX == roadGX { return 2 }
        if plotGX > roadGX && plotGY == roadGY { return 3 }
        return 0
    }
}

public struct RichmanSceneryProp: Identifiable, Sendable {
    public let id: Int
    public let kind: String // "pine", "sakura", "palm", "boat", "flower", "tower", "ferris", "lamp"
    public let position: CGPoint
    public let depth: Double
    public let scale: CGFloat
}

/// Authentic Richman 4 Fun HD 2:1 Isometric Square-Grid City Island layout (2400 x 1560 canvas).
/// Every road tile is a true 2:1 isometric square diamond arranged around a crisp 10x10 square
/// city-block loop with 90° street corners, paired with flush edge-sharing square land plots.
public enum RichmanMapLayout {

    public static let canvasWidth: CGFloat = 2400
    public static let canvasHeight: CGFloat = 1560

    // Classic 2:1 isometric tile dimensions (true square in isometric projection)
    public static let tileW: CGFloat = 148
    public static let tileH: CGFloat = 74
    public static let halfW: CGFloat = 74
    public static let halfH: CGFloat = 37

    // Origin placed so grid center (5, 5) sits squarely at (1200, 780)
    public static let originX: CGFloat = 1200
    public static let originY: CGFloat = 410
    public static let islandCenter = CGPoint(x: 1200, y: 780)

    /// Converts continuous isometric grid coordinates (gx, gy) into 2D canvas screen space.
    public static func isoPoint(gx: CGFloat, gy: CGFloat) -> CGPoint {
        CGPoint(
            x: originX + (gx - gy) * halfW,
            y: originY + (gx + gy) * halfH
        )
    }

    /// 40 crisp isometric square road tiles around the 10x10 city perimeter (0...39),
    /// each paired with a dedicated, non-overlapping flush square building plot on the outer curb.
    public static let nodes: [RichmanMapNode] = {
        var result: [RichmanMapNode] = []
        result.reserveCapacity(40)

        for i in 0..<40 {
            let rgx: Int
            let rgy: Int
            let pgx: Int
            let pgy: Int

            switch i {
            case 0:
                // South corner (START)
                rgx = 10; rgy = 10
                pgx = 11; pgy = 11
            case 1...9:
                // SW avenue going NW
                rgx = 10 - i; rgy = 10
                pgx = rgx;    pgy = 11
            case 10:
                // West corner (Town Clinic)
                rgx = 0;  rgy = 10
                pgx = -1; pgy = 11
            case 11...19:
                // NW avenue going NE
                rgx = 0;  rgy = 10 - (i - 10)
                pgx = -1; pgy = rgy
            case 20:
                // North corner (Fountain Park)
                rgx = 0;  rgy = 0
                pgx = -1; pgy = -1
            case 21...29:
                // NE avenue going SE
                rgx = i - 20; rgy = 0
                pgx = rgx;    pgy = -1
            case 30:
                // East corner (Patrol Station)
                rgx = 10; rgy = 0
                pgx = 11; pgy = -1
            default:
                // SE avenue going SW (31...39)
                rgx = 10; rgy = i - 30
                pgx = 11; pgy = rgy
            }

            result.append(RichmanMapNode(
                id: i,
                roadGX: rgx,
                roadGY: rgy,
                plotGX: pgx,
                plotGY: pgy,
                road: isoPoint(gx: CGFloat(rgx), gy: CGFloat(rgy)),
                plot: isoPoint(gx: CGFloat(pgx), gy: CGFloat(pgy))
            ))
        }
        return result
    }()

    public static func node(_ id: Int) -> RichmanMapNode {
        let idx = ((id % 40) + 40) % 40
        return nodes[idx]
    }

    /// True when stepping clockwise from `id` to `(id + 1) % 40` moves to the right on screen (tiles 10...29).
    public static func movesRight(from id: Int) -> Bool {
        let cur = node(id)
        let nxt = node(id + 1)
        return nxt.road.x > cur.road.x
    }

    /// Richman-style city landmarks, sakura trees, pines, harbor sailboats, and park flowers.
    public static let sceneryProps: [RichmanSceneryProp] = {
        func make(_ id: Int, _ kind: String, _ gx: CGFloat, _ gy: CGFloat, _ scale: CGFloat = 1.0) -> RichmanSceneryProp {
            RichmanSceneryProp(id: id, kind: kind, position: isoPoint(gx: gx, gy: gy), depth: Double(gx + gy), scale: scale)
        }
        return [
            // Harbor Sailboats around the square city island
            make(1,  "boat",   -3.4,  4.2, 1.15),
            make(2,  "boat",   13.6,  5.5, 1.20),
            make(3,  "boat",    4.0, -3.4, 1.00),
            make(4,  "boat",    6.2, 13.6, 1.10),

            // Iconic City Park Landmarks inside the central 9x9 square plaza
            make(10, "ferris",  2.6,  2.5, 1.18),
            make(11, "tower",   7.4,  2.4, 1.18),

            // Sakura Cherry-Blossom & Pine Groves framing the central park & koi pond
            make(20, "sakura",  2.0,  4.2, 1.12),
            make(21, "sakura",  3.2,  1.8, 1.02),
            make(22, "sakura",  8.1,  3.7, 1.15),
            make(23, "sakura",  6.4,  1.9, 1.00),
            make(24, "sakura",  7.9,  7.5, 1.10),
            make(25, "pine",    2.2,  7.8, 1.15),
            make(26, "pine",    3.4,  8.3, 1.02),
            make(27, "pine",    6.8,  8.2, 1.12),
            make(28, "pine",    8.3,  6.1, 1.05),
            make(29, "pine",    1.8,  6.0, 1.05),

            // Park Flowerbeds
            make(40, "flower",  4.2,  3.5, 1.00),
            make(41, "flower",  6.0,  3.6, 1.00),
            make(42, "flower",  6.5,  6.2, 1.00),
            make(43, "flower",  3.6,  6.8, 1.00)
        ]
    }()
}
