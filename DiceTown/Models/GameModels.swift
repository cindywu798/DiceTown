import Foundation
import SwiftUI

// MARK: - Bilingual Support

public enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case zh = "zh"
    case en = "en"

    public var label: String {
        switch self {
        case .zh: return "中文"
        case .en: return "EN"
        }
    }
}

public struct LocalizedText: Hashable, Codable, Sendable {
    public let zh: String
    public let en: String

    public init(_ zh: String, _ en: String) {
        self.zh = zh
        self.en = en
    }

    public func text(_ lang: AppLanguage) -> String {
        lang == .zh ? zh : en
    }
}

// MARK: - Game Mode (Classic Monopoly vs Richman 4 Fun HD)

public enum GameMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case richmanFunHD
    case classicMonopoly

    public var id: String { rawValue }

    public var title: LocalizedText {
        switch self {
        case .richmanFunHD:    return LocalizedText("欢乐大富翁 4 Fun 模式", "Richman Fun HD Mode")
        case .classicMonopoly: return LocalizedText("经典地产大富翁模式", "Classic Monopoly Mode")
        }
    }

    public var subtitle: LocalizedText {
        switch self {
        case .richmanFunHD:
            return LocalizedText("游走神明附身 · 小镇实时股市与红黑卡 · 点券卡片屋 · 3款赚点券小游戏 · 银行派息与商业地标",
                                 "Roaming Spirits · Live Stock Market & Red/Black Cards · Point Ticket Card Shop · 3 Mini-Games · Bank Interest & Landmarks")
        case .classicMonopoly:
            return LocalizedText("原汁原味 40 格色组垄断建房、公开拍卖、抵押赎回与可选策略道具卡",
                                 "Authentic 40-tile color-set monopolies, even building, live auctions, mortgages & optional Strategy Cards")
        }
    }

    public var badge: String {
        switch self {
        case .richmanFunHD:    return "✨ 4 FUN HD"
        case .classicMonopoly: return "🎲 CLASSIC"
        }
    }
}

// MARK: - Board Districts & Tiles

public enum ColorGroup: String, Codable, CaseIterable, Hashable, Sendable {
    case brown
    case lightBlue
    case pink
    case orange
    case red
    case yellow
    case green
    case darkBlue

    public var localizedName: LocalizedText {
        switch self {
        case .brown:     return LocalizedText("焦糖巷", "Caramel Alley")
        case .lightBlue: return LocalizedText("薄荷湾", "Mint Harbor")
        case .pink:      return LocalizedText("蜜桃街", "Peach Walk")
        case .orange:    return LocalizedText("橘子镇", "Citrus Town")
        case .red:       return LocalizedText("红莓区", "Berry Quarter")
        case .yellow:    return LocalizedText("柠檬湾", "Lemon Heights")
        case .green:     return LocalizedText("翡翠园", "Emerald Park")
        case .darkBlue:  return LocalizedText("星光峰", "Starlight Crest")
        }
    }

    public var houseCost: Int {
        switch self {
        case .brown, .lightBlue: return 50
        case .pink, .orange:     return 100
        case .red, .yellow:      return 150
        case .green, .darkBlue:  return 200
        }
    }

    public var expectedCount: Int {
        switch self {
        case .brown, .darkBlue: return 2
        default: return 3
        }
    }

    public var hexColor: String {
        switch self {
        case .brown:     return "#A96E47"
        case .lightBlue: return "#6CCDF2"
        case .pink:      return "#FF7EB6"
        case .orange:    return "#FF9D42"
        case .red:       return "#F95A5A"
        case .yellow:    return "#F6C938"
        case .green:     return "#4CC47D"
        case .darkBlue:  return "#5B73F2"
        }
    }
}

public enum TileKind: String, Codable, Sendable {
    case go
    case property
    case transit
    case utility
    case tax
    case chance
    case treasure
    case jail
    case freeParking
    case goToJail
}

public enum RichmanTileOverlay: String, Codable, Sendable {
    case cardShop
    case arcadeMiniGame
    case townBank
}

public struct BoardTile: Identifiable, Hashable, Codable, Sendable {
    public let id: Int // 0...39 clockwise from bottom-right START corner
    public let kind: TileKind
    public let name: LocalizedText
    public let shortName: LocalizedText
    public let emoji: String
    public let colorGroup: ColorGroup?
    public let price: Int
    public let rents: [Int] // For property: [base, 1H, 2H, 3H, 4H, hotel]. For transit: [25, 50, 100, 200].
    public let taxAmount: Int

    public var isOwnable: Bool {
        kind == .property || kind == .transit || kind == .utility
    }

    public var mortgageValue: Int {
        price / 2
    }

    public var unmortgageCost: Int {
        Int(ceil(Double(mortgageValue) * 1.1))
    }

    public var houseCost: Int {
        colorGroup?.houseCost ?? 0
    }
}

public enum CommercialLandmark: String, Codable, CaseIterable, Hashable, Sendable {
    case shoppingMall
    case researchLab
    case resortHotel
    case energyStation

    public var title: LocalizedText {
        switch self {
        case .shoppingMall:  return LocalizedText("超级购物中心", "Mega Shopping Mall")
        case .researchLab:   return LocalizedText("糖果研究所", "Candy Research Lab")
        case .resortHotel:   return LocalizedText("星级度假酒店", "Grand Resort Hotel")
        case .energyStation: return LocalizedText("阳光能源站", "Solar Energy Station")
        }
    }

    public var detail: LocalizedText {
        switch self {
        case .shoppingMall:  return LocalizedText("对手踩中转动 1–6 随机转盘，按倍率 1×~6× 狂买消费！", "Visitors spin a 1–6 wheel and pay 1× to 6× shopping spree!")
        case .researchLab:   return LocalizedText("建造升级立刻 +20🎫，并定期研发免费道具卡！", "+20🎫 on build/upgrade + crafts free cards!")
        case .resortHotel:   return LocalizedText("对手踩中转动 1–6 随机转盘，强制住店 1~6 天并按天付房费！", "Visitors spin a 1–6 wheel to stay 1–6 days & pay per night!")
        case .energyStation: return LocalizedText("按对手骰子点数额外加收 $15×步数 能源费！", "Adds +$15 × dice roll fuel surcharge to rent!")
        }
    }

    public var emoji: String {
        switch self {
        case .shoppingMall:  return "🏬"
        case .researchLab:   return "🔬"
        case .resortHotel:   return "🏨"
        case .energyStation: return "⛽️"
        }
    }
}

/// Authentic Richman 4 Fun HD 2-Tile Big Commercial Land Parcel (占两个格子的大型商业用地).
public struct BigCommercialLot: Identifiable, Hashable, Sendable {
    public let id: Int // primaryTileId
    public let primaryTileId: Int
    public let secondaryTileId: Int
    public let name: LocalizedText
    public let price: Int
    public let buildCost: Int

    public init(primaryTileId: Int, secondaryTileId: Int, name: LocalizedText, price: Int, buildCost: Int) {
        self.id = primaryTileId
        self.primaryTileId = primaryTileId
        self.secondaryTileId = secondaryTileId
        self.name = name
        self.price = price
        self.buildCost = buildCost
    }
}

public struct PropertyOwnership: Codable, Hashable, Sendable {
    public var ownerId: Int
    public var houses: Int = 0 // 0...4 houses, 5 == hotel / landmark
    public var isMortgaged: Bool = false
    public var landmark: CommercialLandmark? = nil

    public var hasHotel: Bool { houses >= 5 }

    public init(ownerId: Int, houses: Int = 0, isMortgaged: Bool = false, landmark: CommercialLandmark? = nil) {
        self.ownerId = ownerId
        self.houses = houses
        self.isMortgaged = isMortgaged
        self.landmark = landmark
    }
}

// MARK: - Roaming Town Spirits (Richman 4 Fun God Possession System)

public enum TownSpiritKind: String, Codable, CaseIterable, Hashable, Sendable {
    case wealth      // 大财神: Free land buy & build, +50% rent collected, $0 rent paid & $0 tax
    case blessing    // 小福神: Free +1 house upgrade on own tile, +15 tickets/turn & double GO tickets
    case land        // 土地公: Free claim on unowned land or free takeover of unbuilt rival land
    case misfortune  // 大衰神: Rent & taxes paid DOUBLED, buy/build +50%; transfers when passing rivals!
    case broke       // 小穷神: Leaks $100 cash/turn & +25% rent paid; transfers when passing rivals!

    public var isGood: Bool {
        switch self {
        case .wealth, .blessing, .land: return true
        case .misfortune, .broke:       return false
        }
    }

    public var title: LocalizedText {
        switch self {
        case .wealth:     return LocalizedText("大财神", "Wealth God")
        case .blessing:   return LocalizedText("小福神", "Blessing God")
        case .land:       return LocalizedText("土地公", "Land God")
        case .misfortune: return LocalizedText("大衰神", "Misfortune God")
        case .broke:      return LocalizedText("小穷神", "Broke Imp")
        }
    }

    public var shortLabel: LocalizedText {
        switch self {
        case .wealth:     return LocalizedText("财神", "Wealth")
        case .blessing:   return LocalizedText("福神", "Bless")
        case .land:       return LocalizedText("土地公", "Land")
        case .misfortune: return LocalizedText("衰神", "Jinx")
        case .broke:      return LocalizedText("穷神", "Broke")
        }
    }

    public var detail: LocalizedText {
        switch self {
        case .wealth:     return LocalizedText("附身期间买地建房全免单、免缴过路费与税费，收租还 +50%！", "Free land & upgrades, $0 rent/tax paid, and +50% rent collected!")
        case .blessing:   return LocalizedText("踩自家地免费升 1 级，每回合赠 +15 点券，过起点双倍点券！", "Free +1 upgrade on own land, +15🎫/turn & double START tickets!")
        case .land:       return LocalizedText("踩空地免费白拿，踩对手未建房地皮直接免费强占收编！", "Claim unowned land FREE or take over rival unbuilt land FREE!")
        case .misfortune: return LocalizedText("霉运附体！过路费与税费翻倍、买地建房加价 50%！路过对手可甩给TA或用送神卡！", "2× rent & tax paid, +50% buy/build cost! Pass a rival to transfer or use Banish!")
        case .broke:      return LocalizedText("口袋漏财！每回合自动掉 $100 且多付 25% 租金！路过对手可甩给TA！", "Lose $100 every turn & +25% rent paid! Pass a rival to transfer or Banish!")
        }
    }

    public var emoji: String {
        switch self {
        case .wealth:     return "🧧"
        case .blessing:   return "🍀"
        case .land:       return "⛰️"
        case .misfortune: return "😈"
        case .broke:      return "💨"
        }
    }

    public var defaultDuration: Int {
        switch self {
        case .wealth, .blessing: return 5
        case .land, .misfortune, .broke: return 4
        }
    }

    public var accentHex: String {
        switch self {
        case .wealth:     return "#EF4444"
        case .blessing:   return "#10B981"
        case .land:       return "#D97706"
        case .misfortune: return "#7C3AED"
        case .broke:      return "#64748B"
        }
    }
}

public struct AttachedSpirit: Codable, Hashable, Sendable {
    public let kind: TownSpiritKind
    public var remainingTurns: Int

    public init(kind: TownSpiritKind, remainingTurns: Int? = nil) {
        self.kind = kind
        self.remainingTurns = remainingTurns ?? kind.defaultDuration
    }
}

/// Dramatic on-screen banner triggered when a deity attaches, kicks out a bad spirit, or transfers on pass-by.
public struct SpiritPossessionNotice: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let spirit: TownSpiritKind
    public let playerName: String
    public let headline: String
    public let subline: String
    public let turnsLeft: Int

    public init(id: UUID = UUID(), spirit: TownSpiritKind, playerName: String, headline: String, subline: String, turnsLeft: Int) {
        self.id = id
        self.spirit = spirit
        self.playerName = playerName
        self.headline = headline
        self.subline = subline
        self.turnsLeft = turnsLeft
    }
}

// MARK: - Richman 4 Fun Vehicles (Foot = 1 Die, Motorcycle = 2 Dice, Car = 3 Dice)

public enum VehicleKind: String, Codable, CaseIterable, Hashable, Sendable {
    case foot
    case motorcycle
    case car

    public var maxDice: Int {
        switch self {
        case .foot:       return 1
        case .motorcycle: return 2
        case .car:        return 3
        }
    }

    public var title: LocalizedText {
        switch self {
        case .foot:       return LocalizedText("步行", "On Foot")
        case .motorcycle: return LocalizedText("摩托车", "Motorcycle")
        case .car:        return LocalizedText("小汽车", "Sports Car")
        }
    }

    public var emoji: String {
        switch self {
        case .foot:       return "👟"
        case .motorcycle: return "🏍️"
        case .car:        return "🚗"
        }
    }

    public var accentHex: String {
        switch self {
        case .foot:       return "#64748B"
        case .motorcycle: return "#F97316"
        case .car:        return "#EF4444"
        }
    }
}

// MARK: - Live Town Stock Market

public struct StockItem: Identifiable, Codable, Hashable, Sendable {
    public let id: String // ticker symbol
    public let name: LocalizedText
    public let emoji: String
    public let accentHex: String
    public var price: Int
    public var previousPrice: Int
    public var history: [Int]
    public var redCardTurns: Int = 0   // Forced +10% limit-up turns
    public var blackCardTurns: Int = 0 // Forced -10% limit-down turns
    public var holdings: [Int: Int] = [:] // playerId -> share count

    public var delta: Int { price - previousPrice }
    public var deltaPercent: Double {
        guard previousPrice > 0 else { return 0 }
        return (Double(delta) / Double(previousPrice)) * 100.0
    }

    public func shares(for playerId: Int) -> Int {
        holdings[playerId] ?? 0
    }
}

// MARK: - Built-in Richman 4 Fun Mini-Games

public enum MiniGameKind: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case coinCatch
    case spiritPop
    case hidingRabbit

    public var id: String { rawValue }

    public var title: LocalizedText {
        switch self {
        case .coinCatch:    return LocalizedText("天降金币雨", "Coin Catching")
        case .spiritPop:    return LocalizedText("欢乐射神明", "Spirit Pop")
        case .hidingRabbit: return LocalizedText("猜猜萌兔兔", "Hiding Rabbit")
        }
    }

    public var subtitle: LocalizedText {
        switch self {
        case .coinCatch:    return LocalizedText("拖动小篮子接金币钻石，避开炸弹赢点券！", "Slide your basket to catch gold coins & dodge bombs!")
        case .spiritPop:    return LocalizedText("快手点击冒出的福神财神，别点到小衰神！", "Tap popping Wealth & Blessing spirits fast, skip bad imps!")
        case .hidingRabbit: return LocalizedText("盯紧飞速互换的三顶草帽，找出藏着胡萝卜的小兔兔！", "Track the shuffling straw hats to find the hidden bunny's prize!")
        }
    }

    public var emoji: String {
        switch self {
        case .coinCatch:    return "🪙"
        case .spiritPop:    return "🎯"
        case .hidingRabbit: return "🐰"
        }
    }

    public var accentHex: String {
        switch self {
        case .coinCatch:    return "#F59E0B"
        case .spiritPop:    return "#EF4444"
        case .hidingRabbit: return "#EC4899"
        }
    }
}

// MARK: - Richman Strategy Cards (Expanded 16-Card Library incl. Motorcycle & Car)

public enum StrategyCardKind: String, Codable, CaseIterable, Hashable, Sendable {
    case motorcycleCard // 机车卡: equips Motorcycle (roll 1–2 dice)
    case carCard        // 汽车卡: equips Sports Car (roll 1–3 dice)
    case remoteDice     // 遥控骰子
    case turtleCard     // 乌龟卡: target moves 1 step per turn for 3 turns
    case roadblock      // 路障卡
    case timeBomb       // 定时炸弹: sends next passerby to Town Clinic for 2 turns
    case rentShield     // 免租护盾
    case equalizeWealth // 均富卡
    case stayCard       // 停留卡
    case buyoutCard     // 闪购特权卡
    case monsterCard    // 怪兽拆屋卡: stomps a rival's upgraded building -2 levels
    case upgradeCard    // 免费建屋卡: upgrades your own property +1 level free
    case redStockCard   // 股市红卡: forces a stock +10% limit-up for 2 rounds
    case blackStockCard // 股市黑卡: forces a stock -10% limit-down for 2 rounds
    case banishSpirit   // 送神卡: banishes your bad spirit or a rival's good spirit
    case fortuneSprite  // 财神卡: summons Wealth Spirit directly

    public var title: LocalizedText {
        switch self {
        case .motorcycleCard: return LocalizedText("机车卡", "Motorcycle")
        case .carCard:        return LocalizedText("汽车卡", "Sports Car")
        case .remoteDice:     return LocalizedText("遥控骰子", "Remote Dice")
        case .turtleCard:     return LocalizedText("乌龟慢步卡", "Turtle Card")
        case .roadblock:      return LocalizedText("路障卡", "Roadblock")
        case .timeBomb:       return LocalizedText("定时炸弹", "Time Bomb")
        case .rentShield:     return LocalizedText("免租护盾", "Rent Shield")
        case .equalizeWealth: return LocalizedText("均富卡", "Equalize Cash")
        case .stayCard:       return LocalizedText("原地停留卡", "Stay Put Card")
        case .buyoutCard:     return LocalizedText("购地特权卡", "Buyout Ticket")
        case .monsterCard:    return LocalizedText("怪兽拆屋卡", "Dino Stomp")
        case .upgradeCard:    return LocalizedText("免费建屋卡", "Free Upgrade")
        case .redStockCard:   return LocalizedText("股市红卡", "Red Bull Card")
        case .blackStockCard: return LocalizedText("股市黑卡", "Black Bear Card")
        case .banishSpirit:   return LocalizedText("送神铃铛卡", "Banish Spirit")
        case .fortuneSprite:  return LocalizedText("招财请神卡", "Wealth God")
        }
    }

    public var detail: LocalizedText {
        switch self {
        case .motorcycleCard:
            return LocalizedText("装备酷炫摩托车！每次掷骰可自由选择 1–2 颗骰子（默认 2 颗）！", "Ride a Motorcycle! Choose 1 or 2 dice before every roll (default 2)!")
        case .carCard:
            return LocalizedText("升级拉风小汽车！每次掷骰可自由选择 1–3 颗骰子（默认 3 颗），全图疾驰！", "Drive a Sports Car! Choose 1, 2, or 3 dice before every roll (default 3)!")
        case .remoteDice:
            return LocalizedText("直接在地图上点选目标格子（1–12 步，汽车可达 18 步），精准落子！", "Tap any reachable road tile directly on the map (1–12, up to 18 with Car)!")
        case .turtleCard:
            return LocalizedText("让指定玩家（或自己）连续 3 回合每次只走 1 步！", "Slow a target player (or yourself!) to 1 step/turn for 3 turns!")
        case .roadblock:
            return LocalizedText("直接在地图上点击前后 10 格内任意马路放置路障，拦停下一位路过者！", "Tap any road tile within ±10 steps on the map to drop a Roadblock!")
        case .timeBomb:
            return LocalizedText("直接在地图上点击前后 10 格内任意马路埋放炸弹，踩中者进诊所休养 2 回合！", "Tap any road tile within ±10 steps on the map to plant a Time Bomb!")
        case .rentShield:
            return LocalizedText("开启泡泡护盾，全额免除下一次需要支付的租金！", "Activate a bubble shield canceling 100% of your next rent payment!")
        case .equalizeWealth:
            return LocalizedText("大富翁经典神卡！将所有未破产玩家的现金平分！", "Classic Richman comeback! Pools and divides everyone's cash equally!")
        case .stayCard:
            return LocalizedText("点击对手让其下回合原地停留一次，再次触发脚下地块！", "Tap a rival to freeze them on their tile next turn, triggering it again!")
        case .buyoutCard:
            return LocalizedText("下次踩到空地享 5 折购地，或以 1.25 倍强购对手未建房地块！", "Next landing: 50% off unowned land, or buy a rival's unbuilt tile at 1.25×!")
        case .monsterCard:
            return LocalizedText("直接点击对手建筑召唤小恐龙，踩低 2 级（拆毁地标）！", "Tap a rival's building on the map to stomp it down by 2 levels!")
        case .upgradeCard:
            return LocalizedText("直接点击自己名下任意未满级地块，免费加盖 1 级建筑！", "Tap one of your owned plots on the map to upgrade it +1 level FREE!")
        case .redStockCard:
            return LocalizedText("指定一支小镇股票连续 2 轮强力 +10% 涨停！", "Force any chosen town stock to surge +10% Limit-Up for 2 rounds!")
        case .blackStockCard:
            return LocalizedText("指定一支小镇股票连续 2 轮 -10% 跌停砸盘！", "Force any chosen town stock to plunge -10% Limit-Down for 2 rounds!")
        case .banishSpirit:
            return LocalizedText("摇响清风铃铛：立刻驱散附在自己身上的衰神/穷神，或点对手赶走其财神！", "Ring the bell: banish your own bad god OR tap a rival to shoo their good god!")
        case .fortuneSprite:
            return LocalizedText("请出大财神附身！买地建房免单、免缴租金与税费、收租 +50%！", "Summon the Wealth God! Free land & upgrades, $0 rent/tax, +50% rent!")
        }
    }

    public var emoji: String {
        switch self {
        case .motorcycleCard: return "🏍️"
        case .carCard:        return "🚗"
        case .remoteDice:     return "🎯"
        case .turtleCard:     return "🐢"
        case .roadblock:      return "🚧"
        case .timeBomb:       return "💣"
        case .rentShield:     return "🛡️"
        case .equalizeWealth: return "⚖️"
        case .stayCard:       return "🐌"
        case .buyoutCard:     return "🏷️"
        case .monsterCard:    return "🦖"
        case .upgradeCard:    return "🏗️"
        case .redStockCard:   return "📈"
        case .blackStockCard: return "📉"
        case .banishSpirit:   return "🔔"
        case .fortuneSprite:  return "🧧"
        }
    }

    public var accentHex: String {
        switch self {
        case .motorcycleCard: return "#F97316"
        case .carCard:        return "#EF4444"
        case .remoteDice:     return "#3B82F6"
        case .turtleCard:     return "#22C55E"
        case .roadblock:      return "#F97316"
        case .timeBomb:       return "#DC2626"
        case .rentShield:     return "#14B8A6"
        case .equalizeWealth: return "#A855F7"
        case .stayCard:       return "#EC4899"
        case .buyoutCard:     return "#EAB308"
        case .monsterCard:    return "#65A30D"
        case .upgradeCard:    return "#0EA5E9"
        case .redStockCard:   return "#F43F5E"
        case .blackStockCard: return "#475569"
        case .banishSpirit:   return "#8B5CF6"
        case .fortuneSprite:  return "#EF4444"
        }
    }

    /// Cost in Point Tickets (点券) inside the Richman Fun HD Card Shop.
    public var ticketCost: Int {
        switch self {
        case .roadblock, .banishSpirit:                                    return 20
        case .turtleCard, .stayCard:                                       return 25
        case .motorcycleCard, .remoteDice, .rentShield, .redStockCard, .blackStockCard: return 30
        case .timeBomb, .upgradeCard:                                      return 35
        case .buyoutCard, .fortuneSprite:                                  return 40
        case .equalizeWealth, .monsterCard:                                return 45
        case .carCard:                                                     return 50
        }
    }

    public var estimatedValue: Int {
        ticketCost * 4
    }

    public static var classicModePool: [StrategyCardKind] {
        [.remoteDice, .roadblock, .rentShield, .equalizeWealth, .stayCard, .buyoutCard, .fortuneSprite]
    }

    public static var richmanShopCatalog: [StrategyCardKind] {
        allCases
    }
}

public struct StrategyCardInstance: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let kind: StrategyCardKind

    public init(id: UUID = UUID(), kind: StrategyCardKind) {
        self.id = id
        self.kind = kind
    }
}

// MARK: - Chance & Treasure Event Cards

public enum EventDeckKind: String, Codable, Sendable {
    case chance
    case treasure
}

public enum EventCardEffect: Codable, Hashable, Sendable {
    case gainCash(Int)
    case payCash(Int)
    case advanceToTile(Int, collectGo: Bool)
    case moveRelative(Int)
    case advanceNearestTransit(doubleRent: Bool)
    case advanceNearestUtility
    case collectFromEachPlayer(Int)
    case payEachPlayer(Int)
    case repairBuildings(perHouse: Int, perHotel: Int)
    case goToJail
    case getOutOfJailFree
    case drawStrategyCard
}

public struct EventCard: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let deck: EventDeckKind
    public let title: LocalizedText
    public let subtitle: LocalizedText
    public let emoji: String
    public let effect: EventCardEffect
}

// MARK: - Player Personas & AI Configuration

public enum SeatControl: String, Codable, CaseIterable, Sendable {
    case human
    case localAI
    case llmAgent

    public var localizedLabel: LocalizedText {
        switch self {
        case .human:    return LocalizedText("玩家", "Human")
        case .localAI:  return LocalizedText("内置 AI", "Local AI")
        case .llmAgent: return LocalizedText("LLM Agent", "LLM Agent")
        }
    }
}

public enum AIDifficulty: String, Codable, CaseIterable, Sendable {
    case casual
    case tactician
    case master

    public var localizedLabel: LocalizedText {
        switch self {
        case .casual:    return LocalizedText("轻松", "Casual")
        case .tactician: return LocalizedText("策略", "Tactician")
        case .master:    return LocalizedText("大师", "Master")
        }
    }
}

public enum AIPersona: String, Codable, CaseIterable, Identifiable, Sendable {
    case shiba
    case mochi
    case bunny
    case fox
    case panda
    case duck

    public var id: String { rawValue }

    public var defaultName: LocalizedText {
        switch self {
        case .shiba: return LocalizedText("糖小美", "Sunny Mei")
        case .mochi: return LocalizedText("阿土叔", "Uncle Tu")
        case .bunny: return LocalizedText("珠夫人", "Lady Gold")
        case .fox:   return LocalizedText("萨隆王子", "Prince Salon")
        case .panda: return LocalizedText("金宝宝", "Baby Bao")
        case .duck:  return LocalizedText("忍丸子", "Ninja Maru")
        }
    }

    public var tagline: LocalizedText {
        switch self {
        case .shiba: return LocalizedText("元气小财神 · 爱抢旺铺好地段", "Cheerful buyer · Loves prime lots")
        case .mochi: return LocalizedText("憨厚地主伯 · 稳健存钱盖大楼", "Kind farmer · Steady builder")
        case .bunny: return LocalizedText("摩登贵妇人 · 炒股收租一把手", "Glamorous tycoon · Stock & rent pro")
        case .fox:   return LocalizedText("豪爽石油王 · 拍卖加价不手软", "Bold prince · Auction & landmark fan")
        case .panda: return LocalizedText("萌娃小锦鲤 · 道具卡片运气爆棚", "Lucky toddler · Card & spirit star")
        case .duck:  return LocalizedText("疾风小忍者 · 路障炸弹战术奇才", "Swift ninja · Trap & speed master")
        }
    }

    public var avatarAsset: String {
        "avatar_\(rawValue)"
    }

    public var pawnAsset: String {
        "pawn_\(rawValue)"
    }

    /// True when the source chibi sprite artwork faces right (e.g. Sunny Mei & Prince Salon);
    /// false when it naturally faces left (Uncle Tu, Lady Gold, Baby Bao, Ninja Maru).
    public var naturallyFacesRight: Bool {
        switch self {
        case .shiba, .fox: return true
        case .mochi, .bunny, .panda, .duck: return false
        }
    }

    public var tokenEmoji: String {
        switch self {
        case .shiba: return "🎀"
        case .mochi: return "👒"
        case .bunny: return "💎"
        case .fox:   return "👳"
        case .panda: return "🍼"
        case .duck:  return "🥷"
        }
    }

    public var accentHex: String {
        switch self {
        case .shiba: return "#F43F5E"
        case .mochi: return "#2BB88E"
        case .bunny: return "#EC4899"
        case .fox:   return "#6366F1"
        case .panda: return "#F59E0B"
        case .duck:  return "#06B6D4"
        }
    }

    public var voicePitch: Float {
        switch self {
        case .shiba: return 1.32
        case .mochi: return 0.90
        case .bunny: return 1.18
        case .fox:   return 0.96
        case .panda: return 1.48
        case .duck:  return 1.20
        }
    }

    public var voiceRate: Float {
        switch self {
        case .shiba: return 0.54
        case .mochi: return 0.49
        case .bunny: return 0.51
        case .fox:   return 0.51
        case .panda: return 0.54
        case .duck:  return 0.55
        }
    }

    public var preferredGroups: [ColorGroup] {
        switch self {
        case .shiba: return [.orange, .red]
        case .mochi: return [.lightBlue, .brown, .green]
        case .bunny: return [.pink, .darkBlue, .yellow]
        case .fox:   return [.darkBlue, .red, .orange]
        case .panda: return [.yellow, .pink, .lightBlue]
        case .duck:  return [.green, .orange, .red]
        }
    }

    public var cashReserveTarget: Int {
        switch self {
        case .shiba: return 150
        case .mochi: return 300
        case .bunny: return 240
        case .fox:   return 170
        case .panda: return 180
        case .duck:  return 160
        }
    }

    public var tradeGenerosity: Double {
        switch self {
        case .shiba: return 1.05
        case .mochi: return 1.08
        case .bunny: return 0.90
        case .fox:   return 0.95
        case .panda: return 1.10
        case .duck:  return 0.94
        }
    }

    public var defaultLLMSystemPrompt: String {
        switch self {
        case .shiba:
            return "You are Sunny Mei, a cheerful twin-bun chibi girl in DiceTown Richman 4 Fun HD. You are energetic, warm, and love grabbing sunny prime streets and cheering on everyone."
        case .mochi:
            return "You are Uncle Tu, a kindhearted straw-hat farmer tycoon in DiceTown Richman 4 Fun HD. You value honest land building, bank savings, and friendly hometown warmth."
        case .bunny:
            return "You are Lady Gold, a glamorous pearl-wearing socialite in DiceTown Richman 4 Fun HD. You excel at stock trading, luxury landmarks, and witty billionaire banter."
        case .fox:
            return "You are Prince Salon, a jolly jeweled-turban desert prince in DiceTown Richman 4 Fun HD. You bid boldly in auctions and dream of golden skyscrapers."
        case .panda:
            return "You are Baby Bao, a super cute lucky toddler in DiceTown Richman 4 Fun HD. You giggle joyfully and pull off playful surprises with Fortune Spirits and Strategy Cards."
        case .duck:
            return "You are Ninja Maru, a swift red-scarf chibi ninja in DiceTown Richman 4 Fun HD. You love clever Roadblocks, Remote Dice combos, and lightning-fast comebacks."
        }
    }
}

// MARK: - LLM Provider Configuration

public enum LLMProvider: String, Codable, CaseIterable, Identifiable, Sendable {
    case gemini
    case openai
    case claude
    case customOpenAI

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .gemini:       return "Google Gemini"
        case .openai:       return "OpenAI"
        case .claude:       return "Anthropic Claude"
        case .customOpenAI: return "Custom / Ollama"
        }
    }

    public var defaultModel: String {
        switch self {
        case .gemini:       return "gemini-2.5-flash"
        case .openai:       return "gpt-4o-mini"
        case .claude:       return "claude-3-5-haiku-latest"
        case .customOpenAI: return "llama3.2"
        }
    }

    public var defaultEndpoint: String {
        switch self {
        case .gemini:       return "https://generativelanguage.googleapis.com/v1beta"
        case .openai:       return "https://api.openai.com/v1/chat/completions"
        case .claude:       return "https://api.anthropic.com/v1/messages"
        case .customOpenAI: return "http://localhost:11434/v1/chat/completions"
        }
    }
}

public struct LLMAgentConfig: Codable, Hashable, Sendable {
    public var provider: LLMProvider = .gemini
    public var modelName: String = LLMProvider.gemini.defaultModel
    public var customEndpoint: String = LLMProvider.customOpenAI.defaultEndpoint
    public var customPrompt: String = ""
    public var seatSlotIndex: Int = 0

    public var keychainAccountID: String {
        "dicetown_seat_\(seatSlotIndex)_\(provider.rawValue)"
    }

    public init(seatSlotIndex: Int = 0) {
        self.seatSlotIndex = seatSlotIndex
    }
}

public struct SeatSetup: Identifiable, Hashable, Codable, Sendable {
    public let id: Int
    public var name: String
    public var control: SeatControl
    public var persona: AIPersona
    public var difficulty: AIDifficulty
    public var llmConfig: LLMAgentConfig

    public init(id: Int, name: String, control: SeatControl, persona: AIPersona, difficulty: AIDifficulty = .tactician) {
        self.id = id
        self.name = name
        self.control = control
        self.persona = persona
        self.difficulty = difficulty
        self.llmConfig = LLMAgentConfig(seatSlotIndex: id)
    }
}

// MARK: - Live Player State

public struct PlayerState: Identifiable, Codable, Hashable, Sendable {
    public let id: Int
    public var name: String
    public var control: SeatControl
    public var persona: AIPersona
    public var difficulty: AIDifficulty
    public var llmConfig: LLMAgentConfig

    public var cash: Int
    public var bankDeposit: Int = 0
    public var pointTickets: Int = 0
    public var position: Int = 0
    public var isInJail: Bool = false
    public var jailTurns: Int = 0
    public var clinicTurns: Int = 0
    public var jailFreeCards: Int = 0
    public var isBankrupt: Bool = false

    // Richman Strategy Cards, Vehicles & Spirit state
    public var vehicle: VehicleKind = .foot
    public var selectedDiceCount: Int = 1
    public var strategyCards: [StrategyCardInstance] = []
    public var attachedSpirit: AttachedSpirit? = nil
    public var hasRentShield: Bool = false
    public var hasBuyoutBuff: Bool = false
    public var fortuneSpriteTurns: Int = 0
    public var frozenStayTurns: Int = 0
    public var hotelStayTurns: Int = 0
    public var hotelStayTileId: Int? = nil
    public var turtleTurns: Int = 0
    public var pendingRemoteRoll: Int? = nil

    // Match statistics
    public var rentCollectedTotal: Int = 0
    public var rentPaidTotal: Int = 0
    public var propertiesBought: Int = 0
    public var cardsPlayed: Int = 0

    public var isAI: Bool { control != .human }
    public var hasWealthProtection: Bool {
        fortuneSpriteTurns > 0 || attachedSpirit?.kind == .wealth
    }
}

// MARK: - Auction, Debt, Trade, and Event Models

public struct AuctionState: Codable, Hashable, Sendable {
    public let tileId: Int
    public var currentBid: Int
    public var highestBidderId: Int?
    public var activeBidderIds: [Int]
    public var currentTurnIndex: Int

    public var currentBidderId: Int? {
        guard !activeBidderIds.isEmpty else { return nil }
        return activeBidderIds[currentTurnIndex % activeBidderIds.count]
    }
}

public struct DebtObligation: Codable, Hashable, Sendable {
    public let debtorId: Int
    public let creditorId: Int? // nil == Bank / Tax / Town Fund
    public let amount: Int
    public let reason: LocalizedText
    public let isRent: Bool
    public let tileId: Int?
}

public struct TradeProposal: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let fromPlayerId: Int
    public let toPlayerId: Int
    public var offeredCash: Int
    public var requestedCash: Int
    public var offeredTileIds: [Int]
    public var requestedTileIds: [Int]
    public var offeredJailCards: Int
    public var requestedJailCards: Int
    public var offeredCardIds: [UUID]
    public var requestedCardIds: [UUID]
    public var message: String

    public init(
        id: UUID = UUID(),
        fromPlayerId: Int,
        toPlayerId: Int,
        offeredCash: Int = 0,
        requestedCash: Int = 0,
        offeredTileIds: [Int] = [],
        requestedTileIds: [Int] = [],
        offeredJailCards: Int = 0,
        requestedJailCards: Int = 0,
        offeredCardIds: [UUID] = [],
        requestedCardIds: [UUID] = [],
        message: String = ""
    ) {
        self.id = id
        self.fromPlayerId = fromPlayerId
        self.toPlayerId = toPlayerId
        self.offeredCash = offeredCash
        self.requestedCash = requestedCash
        self.offeredTileIds = offeredTileIds
        self.requestedTileIds = requestedTileIds
        self.offeredJailCards = offeredJailCards
        self.requestedJailCards = requestedJailCards
        self.offeredCardIds = offeredCardIds
        self.requestedCardIds = requestedCardIds
        self.message = message
    }

    public var isEmpty: Bool {
        offeredCash == 0 && requestedCash == 0
            && offeredTileIds.isEmpty && requestedTileIds.isEmpty
            && offeredJailCards == 0 && requestedJailCards == 0
            && offeredCardIds.isEmpty && requestedCardIds.isEmpty
    }
}

public struct TradeResponse: Sendable {
    public enum Verdict: String, Sendable {
        case accept
        case decline
        case counter
    }
    public let verdict: Verdict
    public let tableTalk: String
    public let reasoning: String
    public let counterProposal: TradeProposal?
    public let usedLLM: Bool
}

public struct DiplomacyMessage: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let playerId: Int?
    public let speakerName: String
    public let avatarAsset: String?
    public let accentHex: String
    public let text: String
    public let reasoning: String?
    public let usedLLM: Bool
    public let timestamp: Date

    public init(
        id: UUID = UUID(),
        playerId: Int?,
        speakerName: String,
        avatarAsset: String?,
        accentHex: String,
        text: String,
        reasoning: String? = nil,
        usedLLM: Bool = false,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.playerId = playerId
        self.speakerName = speakerName
        self.avatarAsset = avatarAsset
        self.accentHex = accentHex
        self.text = text
        self.reasoning = reasoning
        self.usedLLM = usedLLM
        self.timestamp = timestamp
    }
}

public struct FloatingToast: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let text: String
    public let emoji: String
    public let accentHex: String
    public let tileId: Int?

    public init(id: UUID = UUID(), text: String, emoji: String, accentHex: String, tileId: Int? = nil) {
        self.id = id
        self.text = text
        self.emoji = emoji
        self.accentHex = accentHex
        self.tileId = tileId
    }
}

// MARK: - Game Settings & Turn State Machine

public enum MatchPreset: String, Codable, CaseIterable, Sendable {
    case soloVs3AI
    case quickDuel
    case passAndPlay
    case allAIArena

    public var title: LocalizedText {
        switch self {
        case .soloVs3AI:   return LocalizedText("单人战 3 AI", "Solo vs 3 AI")
        case .quickDuel:   return LocalizedText("三人快局", "Quick Trio")
        case .passAndPlay: return LocalizedText("同屏热座派对", "Pass & Play")
        case .allAIArena:  return LocalizedText("全 AI 观战赛", "AI Arena")
        }
    }

    public var subtitle: LocalizedText {
        switch self {
        case .soloVs3AI:   return LocalizedText("1 人对战 3 位性格迥异的萌系大亨", "1 Human vs 3 quirky cartoon tycoons")
        case .quickDuel:   return LocalizedText("3 人紧凑节奏，更快凑齐垄断建酒店", "Fast 3-player match, quicker monopolies")
        case .passAndPlay: return LocalizedText("iPad 平放桌面，2–4 位亲友轮流畅玩", "2–4 friends sharing one iPad tabletop")
        case .allAIArena:  return LocalizedText("4 位 AI 自由交易炒股，随时可暂停倍速", "Watch 4 AIs trade, invest & battle live")
        }
    }
}

public struct GameConfig: Codable, Hashable, Sendable {
    public var gameMode: GameMode = .richmanFunHD
    public var strategyCardsEnabled: Bool = true
    public var freeParkingJackpot: Bool = true
    public var startingCash: Int = 1500
    public var startingBankDeposit: Int = 1000
    public var startingPointTickets: Int = 60
    public var passGoSalary: Int = 200
    public var exactGoBonus: Bool = true
    public var fastPassAndPlayBanner: Bool = true
    public var turnLimit: Int? = nil

    public var isRichmanFunHD: Bool {
        gameMode == .richmanFunHD
    }

    public init() {}
}

/// Interactive 1–6 random spin wheel triggered when landing on a rival's 2-tile Hotel (stay 1–6 days) or Shopping Mall (1×–6× spree).
public struct CommercialWheelState: Equatable, Sendable {
    public let tileId: Int
    public let visitorId: Int
    public let ownerId: Int
    public let landmark: CommercialLandmark
    public let level: Int
    public let unitAmount: Int
    public let diceTotal: Int
    public var spunValue: Int? = nil
    public var isSpinning: Bool = false

    public init(tileId: Int, visitorId: Int, ownerId: Int, landmark: CommercialLandmark, level: Int, unitAmount: Int, diceTotal: Int, spunValue: Int? = nil, isSpinning: Bool = false) {
        self.tileId = tileId
        self.visitorId = visitorId
        self.ownerId = ownerId
        self.landmark = landmark
        self.level = level
        self.unitAmount = unitAmount
        self.diceTotal = diceTotal
        self.spunValue = spunValue
        self.isSpinning = isSpinning
    }
}

public enum TurnPhase: Equatable, Sendable {
    case lobby
    case passDevice(nextPlayerId: Int)
    case preRoll
    case rollingDice
    case movingPawn
    case landingBuyOrAuction(tileId: Int)
    case landingOwnUpgrade(tileId: Int)
    case landmarkChoice(tileId: Int)
    case commercialWheel(CommercialWheelState)
    case auction
    case cardShop
    case bankCounter
    case miniGame(MiniGameKind)
    case eventCardReveal(EventCard)
    case debtResolution(DebtObligation)
    case incomingHumanTrade(TradeProposal)
    case postRoll
    case gameOver(winnerId: Int)
}

// MARK: - Sound Effects

public enum DiceTownSoundEffect: Hashable, Sendable {
    case popTap
    case diceClatter
    case pawnHop
    case coinChime
    case buyStamp
    case houseBuild
    case hotelFanfare
    case cardWhoosh
    case shieldDing
    case jailBoing
    case gavelTap
    case victoryFanfare
    case softError
}
