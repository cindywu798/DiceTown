import Foundation
import CoreGraphics

public struct RichmanMapNode: Identifiable, Hashable, Sendable {
    public let id: Int
    public let road: CGPoint
    public let plot: CGPoint
}

public struct RichmanSceneryProp: Identifiable, Sendable {
    public let id: Int
    public let kind: String // "pine", "sakura", "palm", "boat", "flower", "lamp"
    public let position: CGPoint
    public let scale: CGFloat
}

/// Scenic 2.5D Isometric Island-Town layout for Richman 4 Fun HD Mode (2200 x 1540 logical canvas).
public enum RichmanMapLayout {

    public static let canvasWidth: CGFloat = 2200
    public static let canvasHeight: CGFloat = 1540
    public static let islandCenter = CGPoint(x: 1100, y: 765)

    /// 40 evenly arc-length spaced road stepping stones + inner-curb 2.5D building plots.
    public static let nodes: [RichmanMapNode] = [
        RichmanMapNode(id: 0,  road: CGPoint(x: 1680, y: 1080), plot: CGPoint(x: 1635, y: 1004)),
        RichmanMapNode(id: 1,  road: CGPoint(x: 1588, y: 1135), plot: CGPoint(x: 1544, y: 1059)),
        RichmanMapNode(id: 2,  road: CGPoint(x: 1493, y: 1187), plot: CGPoint(x: 1454, y: 1108)),
        RichmanMapNode(id: 3,  road: CGPoint(x: 1395, y: 1230), plot: CGPoint(x: 1363, y: 1148)),
        RichmanMapNode(id: 4,  road: CGPoint(x: 1294, y: 1266), plot: CGPoint(x: 1269, y: 1182)),
        RichmanMapNode(id: 5,  road: CGPoint(x: 1189, y: 1292), plot: CGPoint(x: 1175, y: 1205)),
        RichmanMapNode(id: 6,  road: CGPoint(x: 1082, y: 1301), plot: CGPoint(x: 1082, y: 1213)),
        RichmanMapNode(id: 7,  road: CGPoint(x: 975,  y: 1291), plot: CGPoint(x: 988,  y: 1204)),
        RichmanMapNode(id: 8,  road: CGPoint(x: 870,  y: 1269), plot: CGPoint(x: 891,  y: 1184)),
        RichmanMapNode(id: 9,  road: CGPoint(x: 767,  y: 1239), plot: CGPoint(x: 795,  y: 1156)),
        RichmanMapNode(id: 10, road: CGPoint(x: 667,  y: 1200), plot: CGPoint(x: 703,  y: 1120)),
        RichmanMapNode(id: 11, road: CGPoint(x: 571,  y: 1151), plot: CGPoint(x: 614,  y: 1074)),
        RichmanMapNode(id: 12, road: CGPoint(x: 480,  y: 1094), plot: CGPoint(x: 530,  y: 1022)),
        RichmanMapNode(id: 13, road: CGPoint(x: 394,  y: 1029), plot: CGPoint(x: 452,  y: 963)),
        RichmanMapNode(id: 14, road: CGPoint(x: 319,  y: 953),  plot: CGPoint(x: 390,  y: 901)),
        RichmanMapNode(id: 15, road: CGPoint(x: 270,  y: 858),  plot: CGPoint(x: 354,  y: 832)),
        RichmanMapNode(id: 16, road: CGPoint(x: 257,  y: 751),  plot: CGPoint(x: 344,  y: 761)),
        RichmanMapNode(id: 17, road: CGPoint(x: 293,  y: 651),  plot: CGPoint(x: 371,  y: 693)),
        RichmanMapNode(id: 18, road: CGPoint(x: 357,  y: 565),  plot: CGPoint(x: 423,  y: 623)),
        RichmanMapNode(id: 19, road: CGPoint(x: 433,  y: 490),  plot: CGPoint(x: 491,  y: 557)),
        RichmanMapNode(id: 20, road: CGPoint(x: 519,  y: 425),  plot: CGPoint(x: 568,  y: 498)),
        RichmanMapNode(id: 21, road: CGPoint(x: 611,  y: 369),  plot: CGPoint(x: 654,  y: 446)),
        RichmanMapNode(id: 22, road: CGPoint(x: 707,  y: 321),  plot: CGPoint(x: 743,  y: 401)),
        RichmanMapNode(id: 23, road: CGPoint(x: 807,  y: 282),  plot: CGPoint(x: 835,  y: 365)),
        RichmanMapNode(id: 24, road: CGPoint(x: 911,  y: 253),  plot: CGPoint(x: 930,  y: 339)),
        RichmanMapNode(id: 25, road: CGPoint(x: 1017, y: 235),  plot: CGPoint(x: 1027, y: 322)),
        RichmanMapNode(id: 26, road: CGPoint(x: 1124, y: 229),  plot: CGPoint(x: 1123, y: 317)),
        RichmanMapNode(id: 27, road: CGPoint(x: 1231, y: 237),  plot: CGPoint(x: 1220, y: 324)),
        RichmanMapNode(id: 28, road: CGPoint(x: 1337, y: 257),  plot: CGPoint(x: 1317, y: 343)),
        RichmanMapNode(id: 29, road: CGPoint(x: 1440, y: 287),  plot: CGPoint(x: 1412, y: 370)),
        RichmanMapNode(id: 30, road: CGPoint(x: 1540, y: 326),  plot: CGPoint(x: 1504, y: 406)),
        RichmanMapNode(id: 31, road: CGPoint(x: 1636, y: 374),  plot: CGPoint(x: 1593, y: 451)),
        RichmanMapNode(id: 32, road: CGPoint(x: 1727, y: 432),  plot: CGPoint(x: 1676, y: 504)),
        RichmanMapNode(id: 33, road: CGPoint(x: 1811, y: 499),  plot: CGPoint(x: 1752, y: 564)),
        RichmanMapNode(id: 34, road: CGPoint(x: 1886, y: 576),  plot: CGPoint(x: 1815, y: 628)),
        RichmanMapNode(id: 35, road: CGPoint(x: 1937, y: 670),  plot: CGPoint(x: 1854, y: 698)),
        RichmanMapNode(id: 36, road: CGPoint(x: 1954, y: 775),  plot: CGPoint(x: 1866, y: 770)),
        RichmanMapNode(id: 37, road: CGPoint(x: 1926, y: 877),  plot: CGPoint(x: 1848, y: 836)),
        RichmanMapNode(id: 38, road: CGPoint(x: 1857, y: 959),  plot: CGPoint(x: 1796, y: 896)),
        RichmanMapNode(id: 39, road: CGPoint(x: 1773, y: 1026), plot: CGPoint(x: 1723, y: 953))
    ]

    public static func node(_ id: Int) -> RichmanMapNode {
        let idx = ((id % 40) + 40) % 40
        return nodes[idx]
    }

    /// Hand-placed storybook trees, blossom groves, sailboats, and park flowers around Candy Bay Island.
    public static let sceneryProps: [RichmanSceneryProp] = [
        // Ocean sailboats & buoys
        RichmanSceneryProp(id: 1,  kind: "boat",   position: CGPoint(x: 210,  y: 255),  scale: 1.15),
        RichmanSceneryProp(id: 2,  kind: "boat",   position: CGPoint(x: 1960, y: 1265), scale: 1.25),
        RichmanSceneryProp(id: 3,  kind: "boat",   position: CGPoint(x: 1920, y: 245),  scale: 0.95),
        RichmanSceneryProp(id: 4,  kind: "boat",   position: CGPoint(x: 230,  y: 1280), scale: 1.05),

        // Central Park Blossom & Pine Groves around the Lake
        RichmanSceneryProp(id: 10, kind: "sakura", position: CGPoint(x: 785,  y: 660),  scale: 1.2),
        RichmanSceneryProp(id: 11, kind: "sakura", position: CGPoint(x: 865,  y: 590),  scale: 1.0),
        RichmanSceneryProp(id: 12, kind: "sakura", position: CGPoint(x: 1380, y: 635),  scale: 1.25),
        RichmanSceneryProp(id: 13, kind: "sakura", position: CGPoint(x: 1450, y: 715),  scale: 1.05),
        RichmanSceneryProp(id: 14, kind: "pine",   position: CGPoint(x: 760,  y: 845),  scale: 1.15),
        RichmanSceneryProp(id: 15, kind: "pine",   position: CGPoint(x: 840,  y: 910),  scale: 1.0),
        RichmanSceneryProp(id: 16, kind: "pine",   position: CGPoint(x: 1390, y: 875),  scale: 1.2),
        RichmanSceneryProp(id: 17, kind: "pine",   position: CGPoint(x: 1295, y: 940),  scale: 1.0),
        RichmanSceneryProp(id: 18, kind: "pine",   position: CGPoint(x: 1085, y: 530),  scale: 1.1),
        RichmanSceneryProp(id: 19, kind: "sakura", position: CGPoint(x: 1175, y: 540),  scale: 0.95),

        // Coastal palm trees near beaches
        RichmanSceneryProp(id: 20, kind: "palm",   position: CGPoint(x: 110,  y: 780),  scale: 1.15),
        RichmanSceneryProp(id: 21, kind: "palm",   position: CGPoint(x: 170,  y: 995),  scale: 1.05),
        RichmanSceneryProp(id: 22, kind: "palm",   position: CGPoint(x: 1650, y: 1245), scale: 1.15),
        RichmanSceneryProp(id: 23, kind: "palm",   position: CGPoint(x: 2065, y: 720),  scale: 1.1),
        RichmanSceneryProp(id: 24, kind: "palm",   position: CGPoint(x: 980,  y: 1415), scale: 1.1),
        RichmanSceneryProp(id: 25, kind: "palm",   position: CGPoint(x: 1120, y: 110),  scale: 1.05),

        // Park flower patches
        RichmanSceneryProp(id: 30, kind: "flower", position: CGPoint(x: 925,  y: 890),  scale: 1.0),
        RichmanSceneryProp(id: 31, kind: "flower", position: CGPoint(x: 1245, y: 880),  scale: 1.0),
        RichmanSceneryProp(id: 32, kind: "flower", position: CGPoint(x: 960,  y: 600),  scale: 1.0),
        RichmanSceneryProp(id: 33, kind: "flower", position: CGPoint(x: 1280, y: 605),  scale: 1.0)
    ]
}
