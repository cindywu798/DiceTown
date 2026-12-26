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

public struct PropertyOwnership: Codable, Hashable, Sendable {
    public var ownerId: Int
    public var houses: Int = 0 // 0...4 houses, 5 == hotel
    public var isMortgaged: Bool = false

    public var hasHotel: Bool { houses >= 5 }
}

// MARK: - Richman Strategy Cards

public enum StrategyCardKind: String, Codable, CaseIterable, Hashable, Sendable {
    case remoteDice     // 遥控骰子: choose exact roll 1...12
    case roadblock      // 路障卡: place cone on tile 1...10 spaces ahead; stops next passerby
    case rentShield     // 免租护盾: blocks 100% of next rent payment
    case equalizeWealth // 均富卡: pools and splits cash evenly among all active players
    case stayCard       // 停留卡: forces a target opponent to stay on their tile next turn
    case buyoutCard     // 强购卡: 50% off unowned property OR buy an opponent's unimproved property you land on at 1.25x
    case fortuneSprite  // 财神附身: for 2 turns, +50% rent collected and tax immunity

    public var title: LocalizedText {
        switch self {
        case .remoteDice:     return LocalizedText("遥控骰子", "Remote Dice")
        case .roadblock:      return LocalizedText("路障卡", "Roadblock")
        case .rentShield:     return LocalizedText("免租护盾", "Rent Shield")
        case .equalizeWealth: return LocalizedText("均富卡", "Equalize Cash")
        case .stayCard:       return LocalizedText("原地停留卡", "Stay Put Card")
        case .buyoutCard:     return LocalizedText("闪购特权卡", "Buyout Ticket")
        case .fortuneSprite:  return LocalizedText("财神附身", "Fortune Sprite")
        }
    }

    public var detail: LocalizedText {
        switch self {
        case .remoteDice:
            return LocalizedText("掷骰前指定 1–12 任意步数，精准落子！", "Choose any exact roll from 1–12 before rolling!")
        case .roadblock:
            return LocalizedText("在前方 1–10 格放置可爱路障，下一位经过的玩家会被拦停！", "Place a cute roadblock 1–10 tiles ahead; stops the next passerby!")
        case .rentShield:
            return LocalizedText("开启泡泡护盾，全额免除下一次需要支付的租金！", "Activate a bubble shield that cancels 100% of your next rent payment!")
        case .equalizeWealth:
            return LocalizedText("大富翁经典神卡！将所有未破产玩家的现金平分！", "Classic Richman comeback! Pools and divides everyone's cash equally!")
        case .stayCard:
            return LocalizedText("让指定对手下回合原地停留一次，再次触发脚下地块！", "Freezes a chosen rival on their tile next turn, triggering it again!")
        case .buyoutCard:
            return LocalizedText("下次踩到空地享 5 折购地，或以 1.25 倍强购对手未建房地块！", "Next landing: 50% off unowned land, or buy a rival's unbuilt tile at 1.25×!")
        case .fortuneSprite:
            return LocalizedText("财神降临 2 回合：收租 +50% 且免疫所有税费！", "Blessed for 2 turns: collect +50% rent and pay $0 on Tax tiles!")
        }
    }

    public var emoji: String {
        switch self {
        case .remoteDice:     return "🎯"
        case .roadblock:      return "🚧"
        case .rentShield:     return "🛡️"
        case .equalizeWealth: return "⚖️"
        case .stayCard:       return "🐌"
        case .buyoutCard:     return "🏷️"
        case .fortuneSprite:  return "🧧"
        }
    }

    public var accentHex: String {
        switch self {
        case .remoteDice:     return "#3B82F6"
        case .roadblock:      return "#F97316"
        case .rentShield:     return "#14B8A6"
        case .equalizeWealth: return "#A855F7"
        case .stayCard:       return "#EC4899"
        case .buyoutCard:     return "#EAB308"
        case .fortuneSprite:  return "#EF4444"
        }
    }

    public var estimatedValue: Int {
        switch self {
        case .remoteDice:     return 120
        case .roadblock:      return 85
        case .rentShield:     return 140
        case .equalizeWealth: return 150
        case .stayCard:       return 95
        case .buyoutCard:     return 130
        case .fortuneSprite:  return 135
        }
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
        case .shiba: return LocalizedText("柴犬船长", "Captain Shiba")
        case .mochi: return LocalizedText("糯米猫", "Mochi Cat")
        case .bunny: return LocalizedText("蜜糖兔", "Lady Bunny")
        case .fox:   return LocalizedText("狐狸教授", "Prof. Fox")
        case .panda: return LocalizedText("熊猫大厨", "Chef Panda")
        case .duck:  return LocalizedText("鸭鸭老板", "Boss Duck")
        }
    }

    public var tagline: LocalizedText {
        switch self {
        case .shiba: return LocalizedText("热血买地王 · 爱抢交通线", "Bold buyer · Loves transit")
        case .mochi: return LocalizedText("精明小财迷 · 稳健留现金", "Shrewd banker · Cash savvy")
        case .bunny: return LocalizedText("温柔谈判家 · 善用护盾交易", "Friendly diplomat · Trade lover")
        case .fox:   return LocalizedText("概率大师 · 专攻高回报色组", "Math whiz · Orange/Red ROI")
        case .panda: return LocalizedText("道具鬼才 · 路障均富乱斗王", "Card trickster · Chaos lover")
        case .duck:  return LocalizedText("豪宅大亨 · 冲刺星光大酒店", "Luxury tycoon · Hotel rusher")
        }
    }

    public var avatarAsset: String {
        "avatar_\(rawValue)"
    }

    public var tokenEmoji: String {
        switch self {
        case .shiba: return "🐕"
        case .mochi: return "🐱"
        case .bunny: return "🐰"
        case .fox:   return "🦊"
        case .panda: return "🐼"
        case .duck:  return "🦆"
        }
    }

    public var accentHex: String {
        switch self {
        case .shiba: return "#F95A5A"
        case .mochi: return "#2BB88E"
        case .bunny: return "#F472B6"
        case .fox:   return "#6366F1"
        case .panda: return "#F59E0B"
        case .duck:  return "#06B6D4"
        }
    }

    public var preferredGroups: [ColorGroup] {
        switch self {
        case .shiba: return [.orange, .red]
        case .mochi: return [.lightBlue, .brown, .pink]
        case .bunny: return [.pink, .lightBlue, .yellow]
        case .fox:   return [.orange, .red, .lightBlue]
        case .panda: return [.yellow, .orange, .green]
        case .duck:  return [.darkBlue, .green, .red]
        }
    }

    public var cashReserveTarget: Int {
        switch self {
        case .shiba: return 140
        case .mochi: return 320
        case .bunny: return 220
        case .fox:   return 200
        case .panda: return 160
        case .duck:  return 180
        }
    }

    public var tradeGenerosity: Double {
        switch self {
        case .shiba: return 1.00
        case .mochi: return 0.90
        case .bunny: return 1.12
        case .fox:   return 0.94
        case .panda: return 1.05
        case .duck:  return 0.96
        }
    }

    public var defaultLLMSystemPrompt: String {
        switch self {
        case .shiba:
            return "You are Captain Shiba, an energetic, cheerful cartoon Shiba Inu tycoon in DiceTown. You love fast land grabs, transit lines, and bold auctions. Speak playfully with upbeat maritime puns."
        case .mochi:
            return "You are Mochi Cat, a clever, cozy calico banker in DiceTown. You protect your cash reserves, bargain sharply on trades, and calculate rent value carefully. Speak warmly with cat charm."
        case .bunny:
            return "You are Lady Bunny, a kind, diplomatic lop-eared bunny in DiceTown. You love win-win color-set trades, cozy cottages, and bubbling Rent Shields. Speak politely and cheerfully."
        case .fox:
            return "You are Professor Fox, a sharp bespectacled probability scholar in DiceTown. You prioritize Orange/Red/Mint ROI districts and racing to 3 houses. Speak wittily with crisp mathematical flair."
        case .panda:
            return "You are Chef Panda, a joyful foodie trickster in DiceTown. You adore playful Strategy Cards like Roadblocks, Remote Dice, and Equalize Cash comebacks. Speak enthusiastically with culinary puns."
        case .duck:
            return "You are Boss Duck, a flamboyant monocled duckling tycoon in DiceTown. You dream of luxury hotels on Emerald Park and Starlight Crest. Speak boldly with comic tycoon swagger."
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
    public var position: Int = 0
    public var isInJail: Bool = false
    public var jailTurns: Int = 0
    public var jailFreeCards: Int = 0
    public var isBankrupt: Bool = false

    // Richman Strategy Cards state
    public var strategyCards: [StrategyCardInstance] = []
    public var hasRentShield: Bool = false
    public var hasBuyoutBuff: Bool = false
    public var fortuneSpriteTurns: Int = 0
    public var frozenStayTurns: Int = 0
    public var pendingRemoteRoll: Int? = nil

    // Match statistics
    public var rentCollectedTotal: Int = 0
    public var rentPaidTotal: Int = 0
    public var propertiesBought: Int = 0
    public var cardsPlayed: Int = 0

    public var isAI: Bool { control != .human }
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
        case .allAIArena:  return LocalizedText("4 位 AI 自由交易拍卖，随时可暂停倍速", "Watch 4 AIs trade, bid & battle live")
        }
    }
}

public struct GameConfig: Codable, Hashable, Sendable {
    public var strategyCardsEnabled: Bool = true
    public var freeParkingJackpot: Bool = true
    public var startingCash: Int = 1500
    public var passGoSalary: Int = 200
    public var exactGoBonus: Bool = true
    public var fastPassAndPlayBanner: Bool = true
    public var turnLimit: Int? = nil // Optional max rounds for quick games

    public init() {}
}

public enum TurnPhase: Equatable, Sendable {
    case lobby
    case passDevice(nextPlayerId: Int)
    case preRoll
    case rollingDice
    case movingPawn
    case landingBuyOrAuction(tileId: Int)
    case auction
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
