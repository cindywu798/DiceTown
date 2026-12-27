import Foundation
import CoreGraphics

/// Complete 40-tile storybook cartoon Monopoly board definition + 11×11 tabletop layout math
/// and bilingual Chance & Treasure decks.
public enum BoardDefinition {

    public static let tileCount = 40
    public static let maxBankHouses = 32
    public static let maxBankHotels = 12

    // MARK: - 40 Original Storybook Tiles (0...39 Clockwise from Bottom-Right START Corner)

    public static let tiles: [BoardTile] = [
        // Bottom Row (Right -> Left: 0 ... 10)
        BoardTile(id: 0, kind: .go,
                  name: LocalizedText("起点广场", "START Plaza"),
                  shortName: LocalizedText("起点", "START"),
                  emoji: "🚩", colorGroup: nil, price: 0, rents: [], taxAmount: 0),

        BoardTile(id: 1, kind: .property,
                  name: LocalizedText("曲奇小巷", "Cookie Lane"),
                  shortName: LocalizedText("曲奇巷", "Cookie"),
                  emoji: "🍪", colorGroup: .brown, price: 60,
                  rents: [2, 10, 30, 90, 160, 250], taxAmount: 0),

        BoardTile(id: 2, kind: .treasure,
                  name: LocalizedText("小镇宝藏箱", "Town Treasure"),
                  shortName: LocalizedText("宝藏", "Treasure"),
                  emoji: "🎁", colorGroup: nil, price: 0, rents: [], taxAmount: 0),

        BoardTile(id: 3, kind: .property,
                  name: LocalizedText("焦糖布丁街", "Caramel Street"),
                  shortName: LocalizedText("焦糖街", "Caramel"),
                  emoji: "🍮", colorGroup: .brown, price: 60,
                  rents: [4, 20, 60, 180, 320, 450], taxAmount: 0),

        BoardTile(id: 4, kind: .tax,
                  name: LocalizedText("甜点印花税", "Sweet Tax"),
                  shortName: LocalizedText("印花税", "Sweet Tax"),
                  emoji: "🧾", colorGroup: nil, price: 0, rents: [], taxAmount: 200),

        BoardTile(id: 5, kind: .transit,
                  name: LocalizedText("蒸汽小火车站", "Steam Express"),
                  shortName: LocalizedText("小火车", "Steam Stn"),
                  emoji: "🚂", colorGroup: nil, price: 200,
                  rents: [25, 50, 100, 200], taxAmount: 0),

        BoardTile(id: 6, kind: .property,
                  name: LocalizedText("铃兰码头", "Bellflower Pier"),
                  shortName: LocalizedText("铃兰港", "Bell Pier"),
                  emoji: "⚓️", colorGroup: .lightBlue, price: 100,
                  rents: [6, 30, 90, 270, 400, 550], taxAmount: 0),

        BoardTile(id: 7, kind: .chance,
                  name: LocalizedText("幸运奇遇", "Lucky Chance"),
                  shortName: LocalizedText("奇遇", "Chance"),
                  emoji: "❓", colorGroup: nil, price: 0, rents: [], taxAmount: 0),

        BoardTile(id: 8, kind: .property,
                  name: LocalizedText("苏打冰铺", "Soda Plaza"),
                  shortName: LocalizedText("苏打铺", "Soda Sq"),
                  emoji: "🍧", colorGroup: .lightBlue, price: 100,
                  rents: [6, 30, 90, 270, 400, 550], taxAmount: 0),

        BoardTile(id: 9, kind: .property,
                  name: LocalizedText("薄荷灯塔", "Mint Lighthouse"),
                  shortName: LocalizedText("薄荷塔", "Mint Bay"),
                  emoji: "🗼", colorGroup: .lightBlue, price: 120,
                  rents: [8, 40, 100, 300, 450, 600], taxAmount: 0),

        // Bottom-Left Corner (10)
        BoardTile(id: 10, kind: .jail,
                  name: LocalizedText("泡泡小憩所", "Bubble Jail"),
                  shortName: LocalizedText("泡泡屋", "Jail"),
                  emoji: "🫧", colorGroup: nil, price: 0, rents: [], taxAmount: 0),

        // Left Column (Bottom -> Top: 11 ... 19)
        BoardTile(id: 11, kind: .property,
                  name: LocalizedText("草莓甜品屋", "Berry Cafe"),
                  shortName: LocalizedText("草莓屋", "Berry"),
                  emoji: "🍓", colorGroup: .pink, price: 140,
                  rents: [10, 50, 150, 450, 625, 750], taxAmount: 0),

        BoardTile(id: 12, kind: .utility,
                  name: LocalizedText("阳光风车电厂", "Windmill Power"),
                  shortName: LocalizedText("风车电", "Windmill"),
                  emoji: "⚡️", colorGroup: nil, price: 150,
                  rents: [4, 10], taxAmount: 0),

        BoardTile(id: 13, kind: .property,
                  name: LocalizedText("樱花小剧场", "Sakura Stage"),
                  shortName: LocalizedText("樱花场", "Sakura"),
                  emoji: "🌸", colorGroup: .pink, price: 140,
                  rents: [10, 50, 150, 450, 625, 750], taxAmount: 0),

        BoardTile(id: 14, kind: .property,
                  name: LocalizedText("蜜桃花园", "Peach Garden"),
                  shortName: LocalizedText("蜜桃园", "Peach"),
                  emoji: "🍑", colorGroup: .pink, price: 160,
                  rents: [12, 60, 180, 500, 700, 900], taxAmount: 0),

        BoardTile(id: 15, kind: .transit,
                  name: LocalizedText("热气球港", "Balloon Port"),
                  shortName: LocalizedText("热气球", "Balloon"),
                  emoji: "🎈", colorGroup: nil, price: 200,
                  rents: [25, 50, 100, 200], taxAmount: 0),

        BoardTile(id: 16, kind: .property,
                  name: LocalizedText("奶酪工坊", "Cheese Mill"),
                  shortName: LocalizedText("奶酪坊", "Cheese"),
                  emoji: "🧀", colorGroup: .orange, price: 180,
                  rents: [14, 70, 200, 550, 750, 950], taxAmount: 0),

        BoardTile(id: 17, kind: .treasure,
                  name: LocalizedText("小镇宝藏箱", "Town Treasure"),
                  shortName: LocalizedText("宝藏", "Treasure"),
                  emoji: "🎁", colorGroup: nil, price: 0, rents: [], taxAmount: 0),

        BoardTile(id: 18, kind: .property,
                  name: LocalizedText("南瓜集市", "Pumpkin Market"),
                  shortName: LocalizedText("南瓜市", "Pumpkin"),
                  emoji: "🎃", colorGroup: .orange, price: 180,
                  rents: [14, 70, 200, 550, 750, 950], taxAmount: 0),

        BoardTile(id: 19, kind: .property,
                  name: LocalizedText("橘子钟楼", "Citrus Tower"),
                  shortName: LocalizedText("橘子楼", "Citrus"),
                  emoji: "🍊", colorGroup: .orange, price: 200,
                  rents: [16, 80, 220, 600, 800, 1000], taxAmount: 0),

        // Top-Left Corner (20)
        BoardTile(id: 20, kind: .freeParking,
                  name: LocalizedText("阳光喷泉", "Sunny Fountain"),
                  shortName: LocalizedText("喷泉", "Park"),
                  emoji: "⛲️", colorGroup: nil, price: 0, rents: [], taxAmount: 0),

        // Top Row (Left -> Right: 21 ... 29)
        BoardTile(id: 21, kind: .property,
                  name: LocalizedText("红砖画廊", "Brick Gallery"),
                  shortName: LocalizedText("红砖廊", "Gallery"),
                  emoji: "🎨", colorGroup: .red, price: 220,
                  rents: [18, 90, 250, 700, 875, 1050], taxAmount: 0),

        BoardTile(id: 22, kind: .chance,
                  name: LocalizedText("幸运奇遇", "Lucky Chance"),
                  shortName: LocalizedText("奇遇", "Chance"),
                  emoji: "❓", colorGroup: nil, price: 0, rents: [], taxAmount: 0),

        BoardTile(id: 23, kind: .property,
                  name: LocalizedText("气球广场", "Balloon Square"),
                  shortName: LocalizedText("气球场", "Plaza"),
                  emoji: "🎪", colorGroup: .red, price: 220,
                  rents: [18, 90, 250, 700, 875, 1050], taxAmount: 0),

        BoardTile(id: 24, kind: .property,
                  name: LocalizedText("枫叶大道", "Maple Avenue"),
                  shortName: LocalizedText("枫叶道", "Maple"),
                  emoji: "🍁", colorGroup: .red, price: 240,
                  rents: [20, 100, 300, 750, 925, 1100], taxAmount: 0),

        BoardTile(id: 25, kind: .transit,
                  name: LocalizedText("叮当电车站", "Trolley Depot"),
                  shortName: LocalizedText("叮当站", "Trolley"),
                  emoji: "🚋", colorGroup: nil, price: 200,
                  rents: [25, 50, 100, 200], taxAmount: 0),

        BoardTile(id: 26, kind: .property,
                  name: LocalizedText("向日葵公园", "Sunflower Park"),
                  shortName: LocalizedText("向日葵", "Sun Park"),
                  emoji: "🌻", colorGroup: .yellow, price: 260,
                  rents: [22, 110, 330, 800, 975, 1150], taxAmount: 0),

        BoardTile(id: 27, kind: .property,
                  name: LocalizedText("蜂蜜书屋", "Honey Books"),
                  shortName: LocalizedText("蜂蜜书", "Honey"),
                  emoji: "🍯", colorGroup: .yellow, price: 260,
                  rents: [22, 110, 330, 800, 975, 1150], taxAmount: 0),

        BoardTile(id: 28, kind: .utility,
                  name: LocalizedText("泡泡泉水厂", "Bubble Waterworks"),
                  shortName: LocalizedText("泉水厂", "Water"),
                  emoji: "💧", colorGroup: nil, price: 150,
                  rents: [4, 10], taxAmount: 0),

        BoardTile(id: 29, kind: .property,
                  name: LocalizedText("柠檬观景台", "Lemon Vista"),
                  shortName: LocalizedText("柠檬台", "Lemon"),
                  emoji: "🍋", colorGroup: .yellow, price: 280,
                  rents: [24, 120, 360, 850, 1025, 1200], taxAmount: 0),

        // Top-Right Corner (30)
        BoardTile(id: 30, kind: .goToJail,
                  name: LocalizedText("迷路巡逻站", "Go To Jail"),
                  shortName: LocalizedText("去泡泡屋", "To Jail"),
                  emoji: "🚓", colorGroup: nil, price: 0, rents: [], taxAmount: 0),

        // Right Column (Top -> Bottom: 31 ... 39)
        BoardTile(id: 31, kind: .property,
                  name: LocalizedText("松果庄园", "Pinecone Villa"),
                  shortName: LocalizedText("松果庄", "Pinecone"),
                  emoji: "🌲", colorGroup: .green, price: 300,
                  rents: [26, 130, 390, 900, 1100, 1275], taxAmount: 0),

        BoardTile(id: 32, kind: .property,
                  name: LocalizedText("翡翠温室", "Jade Garden"),
                  shortName: LocalizedText("翡翠室", "Jade"),
                  emoji: "🌿", colorGroup: .green, price: 300,
                  rents: [26, 130, 390, 900, 1100, 1275], taxAmount: 0),

        BoardTile(id: 33, kind: .treasure,
                  name: LocalizedText("小镇宝藏箱", "Town Treasure"),
                  shortName: LocalizedText("宝藏", "Treasure"),
                  emoji: "🎁", colorGroup: nil, price: 0, rents: [], taxAmount: 0),

        BoardTile(id: 34, kind: .property,
                  name: LocalizedText("森林音乐厅", "Forest Hall"),
                  shortName: LocalizedText("音乐厅", "Forest"),
                  emoji: "🎻", colorGroup: .green, price: 320,
                  rents: [28, 150, 450, 1000, 1200, 1400], taxAmount: 0),

        BoardTile(id: 35, kind: .transit,
                  name: LocalizedText("云端缆车站", "Sky Gondola"),
                  shortName: LocalizedText("云缆车", "Gondola"),
                  emoji: "🚡", colorGroup: nil, price: 200,
                  rents: [25, 50, 100, 200], taxAmount: 0),

        BoardTile(id: 36, kind: .chance,
                  name: LocalizedText("幸运奇遇", "Lucky Chance"),
                  shortName: LocalizedText("奇遇", "Chance"),
                  emoji: "❓", colorGroup: nil, price: 0, rents: [], taxAmount: 0),

        BoardTile(id: 37, kind: .property,
                  name: LocalizedText("月光城堡", "Moonlit Castle"),
                  shortName: LocalizedText("月光堡", "Moonlit"),
                  emoji: "🌙", colorGroup: .darkBlue, price: 350,
                  rents: [35, 175, 500, 1100, 1300, 1500], taxAmount: 0),

        BoardTile(id: 38, kind: .tax,
                  name: LocalizedText("皇冠奢侈税", "Crown Tax"),
                  shortName: LocalizedText("奢侈税", "Crown Tax"),
                  emoji: "👑", colorGroup: nil, price: 0, rents: [], taxAmount: 100),

        BoardTile(id: 39, kind: .property,
                  name: LocalizedText("星光皇冠塔", "Starlight Spire"),
                  shortName: LocalizedText("星光塔", "Starlight"),
                  emoji: "⭐️", colorGroup: .darkBlue, price: 400,
                  rents: [50, 200, 600, 1400, 1700, 2000], taxAmount: 0)
    ]

    public static func tile(_ id: Int) -> BoardTile {
        let idx = ((id % tileCount) + tileCount) % tileCount
        return tiles[idx]
    }

    public static func tileIds(in group: ColorGroup) -> [Int] {
        tiles.filter { $0.colorGroup == group }.map(\.id)
    }

    public static var transitTileIds: [Int] {
        tiles.filter { $0.kind == .transit }.map(\.id)
    }

    public static var utilityTileIds: [Int] {
        tiles.filter { $0.kind == .utility }.map(\.id)
    }

    /// Maps key non-property tiles into Richman 4 Fun HD special landmarks (Card Shops, Arcade Mini-Games, Town Bank).
    public static func richmanOverlay(for tileId: Int) -> RichmanTileOverlay? {
        switch tileId {
        case 2, 33:     return .cardShop
        case 7, 22, 36: return .arcadeMiniGame
        case 17:        return .townBank
        default:        return nil
        }
    }

    /// 4 iconic Richman 4 Fun HD 2-Tile Big Commercial Lots (占两个格子的大型商业用地), one on each avenue!
    public static let bigCommercialLots: [BigCommercialLot] = [
        BigCommercialLot(primaryTileId: 8,  secondaryTileId: 9,  name: LocalizedText("薄荷商业广场（2格）", "Mint Mega Plaza (2-Tile)"),   price: 220, buildCost: 100),
        BigCommercialLot(primaryTileId: 13, secondaryTileId: 14, name: LocalizedText("樱花商业中心（2格）", "Sakura Trade Center (2-Tile)"), price: 300, buildCost: 120),
        BigCommercialLot(primaryTileId: 23, secondaryTileId: 24, name: LocalizedText("枫叶大商圈（2格）",   "Maple Grand Plaza (2-Tile)"),   price: 440, buildCost: 150),
        BigCommercialLot(primaryTileId: 31, secondaryTileId: 32, name: LocalizedText("翡翠金融中心（2格）", "Jade Sky Plaza (2-Tile)"),      price: 560, buildCost: 180)
    ]

    public static func bigLot(for tileId: Int) -> BigCommercialLot? {
        bigCommercialLots.first { $0.primaryTileId == tileId || $0.secondaryTileId == tileId }
    }

    public static func isBigLotSecondary(_ tileId: Int) -> Bool {
        bigCommercialLots.contains { $0.secondaryTileId == tileId }
    }

    public static func linkedTileIds(for tileId: Int, mode: GameMode) -> [Int] {
        guard mode == .richmanFunHD, let big = bigLot(for: tileId) else { return [tileId] }
        return [big.primaryTileId, big.secondaryTileId]
    }

    /// Returns which of the 4 avenues (0=South 1..9, 1=West 11..19, 2=North 21..29, 3=East 31..39) a tile belongs to.
    public static func avenueIndex(for tileId: Int) -> Int? {
        switch tileId {
        case 1...9:   return 0
        case 11...19: return 1
        case 21...29: return 2
        case 31...39: return 3
        default:      return nil
        }
    }

    /// Ordered sequence of property slots along an avenue (collapsing 2-tile big commercial lots to their primaryTileId).
    public static func avenuePropertySlots(for avenue: Int, mode: GameMode) -> [Int] {
        let range: ClosedRange<Int>
        switch avenue {
        case 0: range = 1...9
        case 1: range = 11...19
        case 2: range = 21...29
        case 3: range = 31...39
        default: return []
        }
        return range.compactMap { tid -> Int? in
            guard tiles[tid].kind == .property else { return nil }
            if mode == .richmanFunHD && isBigLotSecondary(tid) { return nil }
            return tid
        }
    }

    public static func displayEmoji(for tile: BoardTile, mode: GameMode) -> String {
        guard mode == .richmanFunHD else { return tile.emoji }
        if tile.id == 10 { return "🏥" }
        switch richmanOverlay(for: tile.id) {
        case .cardShop:       return "🏪"
        case .arcadeMiniGame: return "🕹️"
        case .townBank:       return "🏦"
        case .none:           return tile.emoji
        }
    }

    public static func displayShortName(for tile: BoardTile, mode: GameMode, lang: AppLanguage) -> String {
        guard mode == .richmanFunHD else { return tile.shortName.text(lang) }
        if tile.id == 10 { return lang == .zh ? "诊所/屋" : "Clinic" }
        switch richmanOverlay(for: tile.id) {
        case .cardShop:       return lang == .zh ? "卡片屋" : "Cards"
        case .arcadeMiniGame: return lang == .zh ? "游乐场" : "Arcade"
        case .townBank:       return lang == .zh ? "银行" : "Bank"
        case .none:           return tile.shortName.text(lang)
        }
    }

    public static func displayFullName(for tile: BoardTile, mode: GameMode, lang: AppLanguage) -> String {
        guard mode == .richmanFunHD else { return tile.name.text(lang) }
        if tile.id == 10 { return lang == .zh ? "小镇诊所 / 泡泡屋" : "Town Clinic / Jail" }
        switch richmanOverlay(for: tile.id) {
        case .cardShop:       return lang == .zh ? "奇妙卡片屋" : "Wonder Card Shop"
        case .arcadeMiniGame: return lang == .zh ? "欢乐游乐场" : "Fun Mini-Game Arcade"
        case .townBank:       return lang == .zh ? "糖果小镇银行" : "Candy Town Bank"
        case .none:           return tile.name.text(lang)
        }
    }

    public static func initialStocks() -> [StockItem] {
        [
            StockItem(id: "SWEET", name: LocalizedText("糖果食品", "SweetCo"), emoji: "🍬", accentHex: "#F472B6", price: 40, previousPrice: 40, history: [38, 39, 41, 40]),
            StockItem(id: "RAIL",  name: LocalizedText("云端电车", "CloudRail"), emoji: "🚂", accentHex: "#3B82F6", price: 55, previousPrice: 55, history: [52, 54, 53, 55]),
            StockItem(id: "BERRY", name: LocalizedText("草莓甜品", "BerryPop"), emoji: "🍓", accentHex: "#F95A5A", price: 32, previousPrice: 32, history: [30, 31, 33, 32]),
            StockItem(id: "WIND",  name: LocalizedText("阳光能源", "SunWind"), emoji: "⚡️", accentHex: "#F59E0B", price: 48, previousPrice: 48, history: [46, 47, 49, 48]),
            StockItem(id: "STAR",  name: LocalizedText("星光地产", "StarLand"), emoji: "⭐️", accentHex: "#6366F1", price: 75, previousPrice: 75, history: [71, 73, 74, 75]),
            StockItem(id: "TOY",   name: LocalizedText("彩虹玩具", "ToyBox"), emoji: "🧸", accentHex: "#10B981", price: 26, previousPrice: 26, history: [25, 27, 25, 26])
        ]
    }

    // MARK: - 11x11 Square Tabletop Geometry
    // Corner ratio: corners are 1.45× wider than edge tiles so corners feel plush and legible.

    public enum BoardSide: Sendable {
        case corner
        case bottom
        case left
        case top
        case right
    }

    public static func side(for tileId: Int) -> BoardSide {
        switch tileId {
        case 0, 10, 20, 30: return .corner
        case 1...9:         return .bottom
        case 11...19:       return .left
        case 21...29:       return .top
        default:            return .right
        }
    }

    /// Computes the exact frame of tile `tileId` inside a square board of side `boardSize`.
    public static func tileFrame(for tileId: Int, boardSize: CGFloat) -> CGRect {
        let cornerRatio: CGFloat = 1.42
        let units = 9.0 + 2.0 * cornerRatio
        let edgeW = boardSize / units
        let cornerS = edgeW * cornerRatio

        switch tileId {
        case 0:
            return CGRect(x: boardSize - cornerS, y: boardSize - cornerS, width: cornerS, height: cornerS)
        case 1...9:
            let step = CGFloat(tileId) // 1 is rightmost next to GO
            let x = boardSize - cornerS - step * edgeW
            return CGRect(x: x, y: boardSize - cornerS, width: edgeW, height: cornerS)
        case 10:
            return CGRect(x: 0, y: boardSize - cornerS, width: cornerS, height: cornerS)
        case 11...19:
            let step = CGFloat(tileId - 10)
            let y = boardSize - cornerS - step * edgeW
            return CGRect(x: 0, y: y, width: cornerS, height: edgeW)
        case 20:
            return CGRect(x: 0, y: 0, width: cornerS, height: cornerS)
        case 21...29:
            let step = CGFloat(tileId - 21)
            let x = cornerS + step * edgeW
            return CGRect(x: x, y: 0, width: edgeW, height: cornerS)
        case 30:
            return CGRect(x: boardSize - cornerS, y: 0, width: cornerS, height: cornerS)
        default: // 31...39
            let step = CGFloat(tileId - 31)
            let y = cornerS + step * edgeW
            return CGRect(x: boardSize - cornerS, y: y, width: cornerS, height: edgeW)
        }
    }

    public static func centerParkRect(boardSize: CGFloat) -> CGRect {
        let cornerRatio: CGFloat = 1.42
        let units = 9.0 + 2.0 * cornerRatio
        let edgeW = boardSize / units
        let cornerS = edgeW * cornerRatio
        return CGRect(x: cornerS, y: cornerS, width: boardSize - 2 * cornerS, height: boardSize - 2 * cornerS)
    }

    // MARK: - Chance & Treasure Decks (14 rich cards each)

    public static let chanceDeck: [EventCard] = [
        EventCard(id: "ch_go", deck: .chance,
                  title: LocalizedText("直达起点广场！", "Zoom to START Plaza!"),
                  subtitle: LocalizedText("搭乘顺风热气球飞回起点，领取工资 $200！", "Catch a tailwind to START and collect $200 salary!"),
                  emoji: "🚩", effect: .advanceToTile(0, collectGo: true)),
        EventCard(id: "ch_starlight", deck: .chance,
                  title: LocalizedText("星光塔观光邀请", "Starlight Spire Invite"),
                  subtitle: LocalizedText("前往全镇最高的星光皇冠塔参观！", "Take a glamorous stroll straight to Starlight Spire!"),
                  emoji: "⭐️", effect: .advanceToTile(39, collectGo: true)),
        EventCard(id: "ch_maple", deck: .chance,
                  title: LocalizedText("枫叶大道秋游", "Maple Avenue Stroll"),
                  subtitle: LocalizedText("前往枫叶大道；若经过起点可领 $200！", "Head to Maple Avenue; collect $200 if you pass START!"),
                  emoji: "🍁", effect: .advanceToTile(24, collectGo: true)),
        EventCard(id: "ch_berry", deck: .chance,
                  title: LocalizedText("草莓甜品节", "Berry Cafe Festival"),
                  subtitle: LocalizedText("前往草莓甜品屋品尝限定蛋糕，经过起点领 $200！", "Visit Berry Cafe for strawberry tarts; collect $200 if passing START!"),
                  emoji: "🍓", effect: .advanceToTile(11, collectGo: true)),
        EventCard(id: "ch_transit1", deck: .chance,
                  title: LocalizedText("特快列车直通车", "Express Transit Hop"),
                  subtitle: LocalizedText("前往最近交通站；若已被他人拥有则支付双倍车票！", "Advance to nearest Transit; if owned, pay double fare!"),
                  emoji: "🚂", effect: .advanceNearestTransit(doubleRent: true)),
        EventCard(id: "ch_utility", deck: .chance,
                  title: LocalizedText("环保能源考察", "Green Energy Tour"),
                  subtitle: LocalizedText("前往最近公共设施（风车电厂或泉水厂）！", "Advance to the nearest town utility!"),
                  emoji: "⚡️", effect: .advanceNearestUtility),
        EventCard(id: "ch_back3", deck: .chance,
                  title: LocalizedText("追蝴蝶跑过头啦", "Chased a Butterfly!"),
                  subtitle: LocalizedText("哇呀！不小心向后退了 3 格！", "Oops! Wander backward 3 spaces chasing a shiny butterfly!"),
                  emoji: "🦋", effect: .moveRelative(-3)),
        EventCard(id: "ch_dividend", deck: .chance,
                  title: LocalizedText("小镇银行分红", "Town Bank Dividend"),
                  subtitle: LocalizedText("理财小能手！获得额外红利 $100！", "Smart saving pays off! Receive a $100 dividend!"),
                  emoji: "💰", effect: .gainCash(100)),
        EventCard(id: "ch_crossword", deck: .chance,
                  title: LocalizedText("猜谜大赛冠军", "Puzzle Contest Winner"),
                  subtitle: LocalizedText("赢得小镇周末头脑风暴冠军，奖金 $150！", "First prize in the Town Quiz Show! Collect $150!"),
                  emoji: "🏆", effect: .gainCash(150)),
        EventCard(id: "ch_speeding", deck: .chance,
                  title: LocalizedText("滑板车超速罚单", "Scooter Speeding Ticket"),
                  subtitle: LocalizedText("在商业街骑太快了，缴纳小额罚款 $50！", "Zoomed too fast on Main Street! Pay a $50 fine."),
                  emoji: "🛴", effect: .payCash(50)),
        EventCard(id: "ch_repairs", deck: .chance,
                  title: LocalizedText("屋顶彩绘翻新", "Roof Paint Makeover"),
                  subtitle: LocalizedText("每栋小屋 $25，每座大酒店 $100 维护费。", "Fresh pastel paint! Pay $25 per house & $100 per hotel."),
                  emoji: "🎨", effect: .repairBuildings(perHouse: 25, perHotel: 100)),
        EventCard(id: "ch_chair", deck: .chance,
                  title: LocalizedText("当选小镇庆典主席", "Festival Host Honor"),
                  subtitle: LocalizedText("请每位小伙伴喝奶茶！向每人赠送 $50。", "Treat everyone to boba tea! Pay each active player $50."),
                  emoji: "🧋", effect: .payEachPlayer(50)),
        EventCard(id: "ch_jailfree", deck: .chance,
                  title: LocalizedText("泡泡屋通行证", "Bubble Jail Free Pass"),
                  subtitle: LocalizedText("可免费离开泡泡小憩所一次，也能拿来交易哦！", "Keep this ticket to exit Bubble Jail free — or trade it!"),
                  emoji: "🎟️", effect: .getOutOfJailFree),
        EventCard(id: "ch_jail", deck: .chance,
                  title: LocalizedText("迷路进了泡泡屋", "Bubble Detour!"),
                  subtitle: LocalizedText("直达泡泡小憩所休息一下，本次不经过起点。", "Go directly to Bubble Jail without passing START."),
                  emoji: "🫧", effect: .goToJail)
    ]

    public static let treasureDeck: [EventCard] = [
        EventCard(id: "tr_bankerr", deck: .treasure,
                  title: LocalizedText("糖果银行多算账", "Bank Bonus Surprise"),
                  subtitle: LocalizedText("恭喜！银行结算多返还你 $200！", "Sweet surprise! Bank error in your favor — collect $200!"),
                  emoji: "🏦", effect: .gainCash(200)),
        EventCard(id: "tr_bday", deck: .treasure,
                  title: LocalizedText("今天是你的小镇纪念日", "Town Birthday Party"),
                  subtitle: LocalizedText("大家纷纷送上红包，向每位玩家收取 $30！", "Happy celebration! Collect $30 from every active player!"),
                  emoji: "🎂", effect: .collectFromEachPlayer(30)),
        EventCard(id: "tr_bakery", deck: .treasure,
                  title: LocalizedText("手工曲奇大卖", "Cookie Stall Sellout"),
                  subtitle: LocalizedText("周末集市人气爆棚，赚取 $100！", "Your weekend cookie booth sold out! Collect $100!"),
                  emoji: "🍪", effect: .gainCash(100)),
        EventCard(id: "tr_taxrefund", deck: .treasure,
                  title: LocalizedText("环保退税奖励", "Eco Tax Refund"),
                  subtitle: LocalizedText("获颁绿色小镇徽章，收到退税 $60！", "Green citizen award! Collect a $60 tax refund!"),
                  emoji: "🌱", effect: .gainCash(60)),
        EventCard(id: "tr_stock", deck: .treasure,
                  title: LocalizedText("奶茶铺股权分红", "Tea Shop Payout"),
                  subtitle: LocalizedText("早期投资大丰收，领取分红 $120！", "Your early tea-shop shares soared! Collect $120!"),
                  emoji: "📈", effect: .gainCash(120)),
        EventCard(id: "tr_artprize", deck: .treasure,
                  title: LocalizedText("最佳橱窗布置奖", "Best Window Award"),
                  subtitle: LocalizedText("你的店铺萌翻全街，赢得奖金 $50！", "Cutest storefront in DiceTown! Collect $50!"),
                  emoji: "✨", effect: .gainCash(50)),
        EventCard(id: "tr_vet", deck: .treasure,
                  title: LocalizedText("宠物美容账单", "Fluffy Spa Bill"),
                  subtitle: LocalizedText("泡泡浴加香香造型，支付 $50。", "Deluxe bubble bath and bow grooming! Pay $50."),
                  emoji: "🛁", effect: .payCash(50)),
        EventCard(id: "tr_party", deck: .treasure,
                  title: LocalizedText("夏日烟火赞助", "Fireworks Sponsor"),
                  subtitle: LocalizedText("赞助小镇湖畔烟火秀，支付 $100。", "Sponsor the lakeside fireworks show! Pay $100."),
                  emoji: "🎆", effect: .payCash(100)),
        EventCard(id: "tr_school", deck: .treasure,
                  title: LocalizedText("烘焙进修课程", "Pastry Workshop Fee"),
                  subtitle: LocalizedText("报名甜点大师班，支付学费 $75。", "Enroll in master pastry school! Pay $75."),
                  emoji: "🧁", effect: .payCash(75)),
        EventCard(id: "tr_street", deck: .treasure,
                  title: LocalizedText("小镇街道绿化基金", "Street Bloom Fund"),
                  subtitle: LocalizedText("每栋小屋 $40，每座大酒店 $115 花坛费。", "Plant flowers! Pay $40 per house & $115 per hotel."),
                  emoji: "🌷", effect: .repairBuildings(perHouse: 40, perHotel: 115)),
        EventCard(id: "tr_go", deck: .treasure,
                  title: LocalizedText("顺风巴士回起点", "Sunny Bus to START"),
                  subtitle: LocalizedText("直接回到起点广场，领取工资 $200！", "Ride the sunny shuttle to START and collect $200!"),
                  emoji: "🚌", effect: .advanceToTile(0, collectGo: true)),
        EventCard(id: "tr_card", deck: .treasure,
                  title: LocalizedText("神秘道具礼包", "Mystery Card Box"),
                  subtitle: LocalizedText("获得 1 张随机策略道具卡（若未开启道具模式则获得 $100）！", "Draw a bonus Strategy Card (or +$100 in Classic Mode)!"),
                  emoji: "🎴", effect: .drawStrategyCard),
        EventCard(id: "tr_jailfree", deck: .treasure,
                  title: LocalizedText("泡泡屋通行证", "Bubble Jail Free Pass"),
                  subtitle: LocalizedText("保留此券，随时免罚离开泡泡小憩所！", "Keep this pass to leave Bubble Jail free anytime!"),
                  emoji: "🎟️", effect: .getOutOfJailFree),
        EventCard(id: "tr_jail", deck: .treasure,
                  title: LocalizedText("误闯泡泡迷宫", "Bubble Maze Detour"),
                  subtitle: LocalizedText("直接前往泡泡小憩所休息，不领取起点工资。", "Go directly to Bubble Jail without passing START."),
                  emoji: "🫧", effect: .goToJail)
    ]
}
