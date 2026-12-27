import Foundation
import SwiftUI

/// Core authoritative state machine for DiceTown supporting both Classic 40-tile Monopoly
/// and Richman 4 Fun HD Mode (Roaming Spirits, Live Stock Market, Point Ticket Card Shop,
/// 3 Mini-Games, Bank Deposits & Interest, Time Bombs / Town Clinic, and Commercial Landmarks).
@MainActor
public final class GameEngine: ObservableObject {

    // MARK: - Published State

    @Published public var language: AppLanguage = .zh
    @Published public var soundEnabled: Bool = true
    @Published public var voiceEnabled: Bool = true
    @Published public var hapticsEnabled: Bool = true
    @Published public var config: GameConfig = GameConfig()

    @Published public var phase: TurnPhase = .lobby
    @Published public var players: [PlayerState] = []
    @Published public var currentPlayerIndex: Int = 0
    @Published public var roundNumber: Int = 1

    @Published public var ownership: [Int: PropertyOwnership] = [:]
    @Published public var roadblocks: Set<Int> = []
    @Published public var timeBombs: Set<Int> = []
    @Published public var boardSpirits: [Int: TownSpiritKind] = [:]
    @Published public var freeParkingPot: Int = 100

    // Live Stock Market (Richman Fun HD)
    @Published public var stocks: [StockItem] = BoardDefinition.initialStocks()
    @Published public var lastMarketHeadline: String = ""

    @Published public var dice: (Int, Int) = (3, 4)
    @Published public var diceValues: [Int] = [3]
    @Published public var isDiceRolling: Bool = false
    @Published public var consecutiveDoubles: Int = 0
    @Published public var canRollAgain: Bool = false
    @Published public var usedStrategyCardThisTurn: Bool = false
    @Published public var upgradedThisTurn: Bool = false

    @Published public var auction: AuctionState? = nil
    @Published public var pendingChanceDoubleTransitRent: Bool = false
    @Published public var pendingChanceUtility10x: Bool = false

    @Published public var feed: [DiplomacyMessage] = []
    @Published public var activeToast: FloatingToast? = nil
    @Published public var activeSpiritNotice: SpiritPossessionNotice? = nil
    @Published public var selectedTileId: Int? = nil
    @Published public var lastPurchasedTileId: Int? = nil

    // Spectator / AI pacing
    @Published public var isAIPaused: Bool = false
    @Published public var aiSpeedMultiplier: Double = 1.0

    // Internal shuffled decks
    private var chanceQueue: [EventCard] = []
    private var treasureQueue: [EventCard] = []
    private var toastTask: Task<Void, Never>? = nil
    private var spiritNoticeTask: Task<Void, Never>? = nil
    private var animationTask: Task<Void, Never>? = nil

    public var maxHandSize: Int {
        config.isRichmanFunHD ? 20 : 5
    }

    // MARK: - Lobby Seat Setup Helpers

    public static func defaultSeats(for preset: MatchPreset, language: AppLanguage) -> [SeatSetup] {
        switch preset {
        case .soloVs3AI:
            return [
                SeatSetup(id: 0, name: language == .zh ? "你（糖小美）" : "You (Sunny Mei)", control: .human, persona: .shiba, difficulty: .tactician),
                SeatSetup(id: 1, name: AIPersona.mochi.defaultName.text(language), control: .localAI, persona: .mochi, difficulty: .tactician),
                SeatSetup(id: 2, name: AIPersona.bunny.defaultName.text(language), control: .localAI, persona: .bunny, difficulty: .tactician),
                SeatSetup(id: 3, name: AIPersona.fox.defaultName.text(language), control: .localAI, persona: .fox, difficulty: .master)
            ]
        case .quickDuel:
            return [
                SeatSetup(id: 0, name: language == .zh ? "你（糖小美）" : "You (Sunny Mei)", control: .human, persona: .shiba, difficulty: .tactician),
                SeatSetup(id: 1, name: AIPersona.panda.defaultName.text(language), control: .localAI, persona: .panda, difficulty: .tactician),
                SeatSetup(id: 2, name: AIPersona.duck.defaultName.text(language), control: .localAI, persona: .duck, difficulty: .tactician)
            ]
        case .passAndPlay:
            return [
                SeatSetup(id: 0, name: language == .zh ? "玩家 1 · 糖小美" : "Player 1 · Mei", control: .human, persona: .shiba),
                SeatSetup(id: 1, name: language == .zh ? "玩家 2 · 阿土叔" : "Player 2 · Uncle Tu", control: .human, persona: .mochi),
                SeatSetup(id: 2, name: language == .zh ? "玩家 3 · 珠夫人" : "Player 3 · Lady Gold", control: .human, persona: .bunny),
                SeatSetup(id: 3, name: AIPersona.panda.defaultName.text(language), control: .localAI, persona: .panda, difficulty: .tactician)
            ]
        case .allAIArena:
            return [
                SeatSetup(id: 0, name: AIPersona.shiba.defaultName.text(language), control: .localAI, persona: .shiba, difficulty: .master),
                SeatSetup(id: 1, name: AIPersona.mochi.defaultName.text(language), control: .localAI, persona: .mochi, difficulty: .master),
                SeatSetup(id: 2, name: AIPersona.panda.defaultName.text(language), control: .localAI, persona: .panda, difficulty: .tactician),
                SeatSetup(id: 3, name: AIPersona.duck.defaultName.text(language), control: .localAI, persona: .duck, difficulty: .master)
            ]
        }
    }

    public init() {}

    // MARK: - Derived Properties

    public var currentPlayer: PlayerState {
        guard players.indices.contains(currentPlayerIndex) else {
            return PlayerState(id: 0, name: "Player", control: .human, persona: .shiba, difficulty: .tactician, llmConfig: LLMAgentConfig(), cash: 1500)
        }
        return players[currentPlayerIndex]
    }

    public var activePlayers: [PlayerState] {
        players.filter { !$0.isBankrupt }
    }

    public var humanPlayersCount: Int {
        players.filter { !$0.isAI && !$0.isBankrupt }.count
    }

    public var isSpectatorMode: Bool {
        !players.isEmpty && players.allSatisfy(\.isAI)
    }

    public var remainingBankHouses: Int {
        let used = ownership.values.reduce(0) { acc, prop in
            acc + (prop.houses < 5 ? prop.houses : 0)
        }
        return max(0, BoardDefinition.maxBankHouses - used)
    }

    public var remainingBankHotels: Int {
        let used = ownership.values.filter(\.hasHotel).count
        return max(0, BoardDefinition.maxBankHotels - used)
    }

    public func ownedTileIds(for playerId: Int) -> [Int] {
        ownership.compactMap { $0.value.ownerId == playerId ? $0.key : nil }.sorted()
    }

    public func ownsFullColorSet(_ group: ColorGroup, playerId: Int) -> Bool {
        let ids = BoardDefinition.tileIds(in: group)
        return ids.allSatisfy { ownership[$0]?.ownerId == playerId }
    }

    public func ownedTransitCount(for playerId: Int) -> Int {
        BoardDefinition.transitTileIds.filter { ownership[$0]?.ownerId == playerId && ownership[$0]?.isMortgaged == false }.count
    }

    public func ownedUtilityCount(for playerId: Int) -> Int {
        BoardDefinition.utilityTileIds.filter { ownership[$0]?.ownerId == playerId && ownership[$0]?.isMortgaged == false }.count
    }

    public func portfolioValue(for playerId: Int) -> Int {
        stocks.reduce(0) { acc, item in
            acc + item.shares(for: playerId) * item.price
        }
    }

    public func netWorth(of playerId: Int) -> Int {
        guard players.indices.contains(playerId) else { return 0 }
        let player = players[playerId]
        if player.isBankrupt { return 0 }
        var total = player.cash + player.bankDeposit + portfolioValue(for: playerId)
        for (tileId, prop) in ownership where prop.ownerId == playerId {
            let tile = BoardDefinition.tile(tileId)
            total += prop.isMortgaged ? tile.mortgageValue : tile.price
            if prop.houses > 0 {
                total += prop.houses * tile.houseCost
            }
        }
        total += player.jailFreeCards * 50
        return total
    }

    public func liquidatableCash(for playerId: Int) -> Int {
        guard players.indices.contains(playerId) else { return 0 }
        var total = players[playerId].cash + players[playerId].bankDeposit + portfolioValue(for: playerId)
        for (tileId, prop) in ownership where prop.ownerId == playerId {
            let tile = BoardDefinition.tile(tileId)
            if prop.houses > 0 {
                total += prop.houses * (tile.houseCost / 2)
            }
            if !prop.isMortgaged {
                total += tile.mortgageValue
            }
        }
        return total
    }

    /// Returns the contiguous same-avenue chain of non-mortgaged 1-tile residential properties owned by the same player containing `tileId`.
    public func connectedStreetChain(for tileId: Int) -> [Int] {
        guard config.isRichmanFunHD else { return [tileId] }
        guard BoardDefinition.bigLot(for: tileId) == nil else { return [tileId] }
        guard let prop = ownership[tileId], !prop.isMortgaged,
              BoardDefinition.tile(tileId).kind == .property,
              let ave = BoardDefinition.avenueIndex(for: tileId) else { return [tileId] }
        let slots = BoardDefinition.avenuePropertySlots(for: ave, mode: .richmanFunHD)
        guard let idx = slots.firstIndex(of: tileId) else { return [tileId] }
        let ownerId = prop.ownerId

        var left = idx
        while left > 0 {
            let prevId = slots[left - 1]
            if BoardDefinition.bigLot(for: prevId) == nil,
               let prevProp = ownership[prevId],
               prevProp.ownerId == ownerId,
               !prevProp.isMortgaged {
                left -= 1
            } else {
                break
            }
        }
        var right = idx
        while right + 1 < slots.count {
            let nextId = slots[right + 1]
            if BoardDefinition.bigLot(for: nextId) == nil,
               let nextProp = ownership[nextId],
               nextProp.ownerId == ownerId,
               !nextProp.isMortgaged {
                right += 1
            } else {
                break
            }
        }
        return Array(slots[left...right])
    }

    /// Computes rent for a single tile (before same-street contiguous chain summation).
    public func singleTileRent(for tileId: Int, diceTotal: Int, forceDoubleTransit: Bool = false, forceUtility10x: Bool = false) -> Int {
        guard let prop = ownership[tileId], !prop.isMortgaged else { return 0 }
        let tile = BoardDefinition.tile(tileId)
        let ownerId = prop.ownerId
        var baseRent = 0

        switch tile.kind {
        case .property:
            if prop.houses == 0 {
                baseRent = tile.rents.first ?? 0
                if !config.isRichmanFunHD, let group = tile.colorGroup, ownsFullColorSet(group, playerId: ownerId) {
                    baseRent *= 2
                }
            } else {
                let idx = min(prop.houses, tile.rents.count - 1)
                baseRent = tile.rents[idx]
                let isBigLot = config.isRichmanFunHD && BoardDefinition.bigLot(for: tileId) != nil
                if isBigLot {
                    baseRent = Int(ceil(Double(baseRent) * 1.35))
                }
                if prop.landmark == .shoppingMall {
                    baseRent = Int(ceil(Double(baseRent) * 1.25))
                } else if prop.landmark == .energyStation {
                    baseRent += max(2, diceTotal) * 15
                }
            }
        case .transit:
            let count = max(1, ownedTransitCount(for: ownerId))
            let idx = min(count - 1, tile.rents.count - 1)
            baseRent = tile.rents[idx]
            if forceDoubleTransit { baseRent *= 2 }
        case .utility:
            let count = ownedUtilityCount(for: ownerId)
            let mult = (forceUtility10x || count >= 2) ? 10 : 4
            baseRent = max(2, diceTotal) * mult
        default:
            baseRent = 0
        }

        if players.indices.contains(ownerId), players[ownerId].hasWealthProtection, baseRent > 0 {
            baseRent = Int(ceil(Double(baseRent) * 1.5))
        }
        return baseRent
    }

    /// Base per-night (Hotel) or per-multiplier (Shopping Mall) unit fee for the 2-tile Commercial 1–6 Spin Wheel.
    public func commercialWheelUnitRate(for tileId: Int, landmark: CommercialLandmark, level: Int, ownerId: Int, visitorId: Int) -> Int {
        let tile = BoardDefinition.tile(tileId)
        let lv = max(1, min(level, tile.rents.count - 1))
        let refRent = tile.rents[lv]
        let factor = (landmark == .shoppingMall) ? 0.55 : 0.45
        let floorMin = (landmark == .shoppingMall) ? 45 : 35
        var unit = max(floorMin, Int((Double(refRent) * factor / 5.0).rounded()) * 5)
        if players.indices.contains(ownerId), players[ownerId].hasWealthProtection {
            unit = Int(ceil(Double(unit) * 1.5))
        }
        if players.indices.contains(visitorId), players[visitorId].attachedSpirit?.kind == .misfortune {
            unit *= 2
        }
        return unit
    }

    public func calculateRent(for tileId: Int, diceTotal: Int, forceDoubleTransit: Bool = false, forceUtility10x: Bool = false) -> Int {
        guard let prop = ownership[tileId], !prop.isMortgaged else { return 0 }
        let chain = connectedStreetChain(for: tileId)
        if config.isRichmanFunHD && chain.count > 1 {
            return chain.reduce(0) { sum, tid in
                sum + singleTileRent(for: tid, diceTotal: diceTotal, forceDoubleTransit: forceDoubleTransit, forceUtility10x: forceUtility10x)
            }
        }
        return singleTileRent(for: tileId, diceTotal: diceTotal, forceDoubleTransit: forceDoubleTransit, forceUtility10x: forceUtility10x)
    }

    // MARK: - Match Lifecycle

    public func startMatch(seats: [SeatSetup], config: GameConfig? = nil) {
        animationTask?.cancel()
        toastTask?.cancel()
        spiritNoticeTask?.cancel()
        activeSpiritNotice = nil
        VoiceManager.shared.stop()

        if let cfg = config {
            self.config = cfg
        }
        if self.config.isRichmanFunHD {
            self.config.strategyCardsEnabled = true
        }

        let validSeats = Array(seats.prefix(4))
        precondition(validSeats.count >= 2, "DiceTown requires at least 2 players")

        self.players = validSeats.enumerated().map { idx, seat in
            var llm = seat.llmConfig
            llm.seatSlotIndex = idx
            var p = PlayerState(
                id: idx,
                name: seat.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? seat.persona.defaultName.text(language)
                    : seat.name,
                control: seat.control,
                persona: seat.persona,
                difficulty: seat.difficulty,
                llmConfig: llm,
                cash: self.config.startingCash
            )
            if self.config.isRichmanFunHD {
                p.bankDeposit = self.config.startingBankDeposit
                p.pointTickets = self.config.startingPointTickets
                p.vehicle = .foot
                p.selectedDiceCount = 1
                p.strategyCards = [
                    StrategyCardInstance(kind: .roadblock),
                    StrategyCardInstance(kind: .motorcycleCard),
                    StrategyCardInstance(kind: randomStarterCard(index: idx + 2))
                ]
            } else if self.config.strategyCardsEnabled {
                p.vehicle = .motorcycle
                p.selectedDiceCount = 2
                p.strategyCards = [
                    StrategyCardInstance(kind: randomStarterCard(index: idx * 2)),
                    StrategyCardInstance(kind: randomStarterCard(index: idx * 2 + 1))
                ]
            } else {
                p.vehicle = .motorcycle
                p.selectedDiceCount = 2
            }
            return p
        }

        self.currentPlayerIndex = 0
        self.roundNumber = 1
        self.ownership = [:]
        self.roadblocks = []
        self.timeBombs = []
        self.boardSpirits = [:]
        self.stocks = BoardDefinition.initialStocks()
        self.lastMarketHeadline = language == .zh ? "📈 小镇交易所鸣锣开市！" : "📈 DiceTown Stock Exchange is OPEN!"
        self.freeParkingPot = self.config.freeParkingJackpot ? 100 : 0
        self.syncDiceDisplay(self.config.isRichmanFunHD ? [3] : [3, 4])
        self.isDiceRolling = false
        self.consecutiveDoubles = 0
        self.canRollAgain = false
        self.usedStrategyCardThisTurn = false
        self.upgradedThisTurn = false
        self.auction = nil
        self.pendingChanceDoubleTransitRent = false
        self.pendingChanceUtility10x = false
        self.selectedTileId = nil
        self.isAIPaused = false
        self.feed = []

        self.chanceQueue = BoardDefinition.chanceDeck.shuffled()
        self.treasureQueue = BoardDefinition.treasureDeck.shuffled()

        if self.config.isRichmanFunHD {
            spawnInitialBoardSpirits()
        }

        let modeDesc: LocalizedText
        if self.config.isRichmanFunHD {
            modeDesc = LocalizedText("✨ 欢乐大富翁 4 Fun 模式开局！步行 1 骰 · 摩托 2 骰 · 汽车 3 骰，神明附身与地图直点道具全开！",
                                     "✨ Richman Fun HD started! Foot 1🎲 · Moto 2🎲 · Car 3🎲, Roaming Gods & Direct Tap Cards!")
        } else if self.config.strategyCardsEnabled {
            modeDesc = LocalizedText("经典地产 + 策略道具卡模式开局！祝各位小镇大亨好运！",
                                     "Classic Monopoly + Strategy Cards match started! Good luck, tycoons!")
        } else {
            modeDesc = LocalizedText("经典 40 格地产大富翁模式开局！祝各位小镇大亨好运！",
                                     "Pure Classic 40-tile Monopoly match started! Good luck, tycoons!")
        }
        appendSystemLog(modeDesc.text(language))

        self.phase = .preRoll
        playEffect(.buyStamp)
        if let first = players.first {
            speakVoice(language == .zh ? "出发吧，向小镇首富冲刺！" : "Let's roll! Time to build our town!", persona: first.persona)
        }
    }

    public func returnToLobby() {
        animationTask?.cancel()
        toastTask?.cancel()
        spiritNoticeTask?.cancel()
        activeSpiritNotice = nil
        VoiceManager.shared.stop()
        phase = .lobby
        auction = nil
        selectedTileId = nil
        isDiceRolling = false
    }

    // MARK: - Vehicle & Dynamic Dice Count Helpers (Foot 1🎲 / Motorcycle 2🎲 / Car 3🎲)

    public func effectiveDiceCount(for playerId: Int) -> Int {
        guard config.isRichmanFunHD else { return 2 }
        guard players.indices.contains(playerId) else { return 1 }
        if players[playerId].turtleTurns > 0 { return 1 }
        return max(1, min(players[playerId].vehicle.maxDice, players[playerId].selectedDiceCount))
    }

    public func maxRemoteDiceSteps(for playerId: Int) -> Int {
        guard config.isRichmanFunHD, players.indices.contains(playerId) else { return 12 }
        return max(12, players[playerId].vehicle.maxDice * 6)
    }

    public func setSelectedDiceCount(_ count: Int, for playerId: Int) {
        guard config.isRichmanFunHD, players.indices.contains(playerId) else { return }
        let clamped = max(1, min(players[playerId].vehicle.maxDice, count))
        players[playerId].selectedDiceCount = clamped
        playEffect(.popTap)
        if playerId == currentPlayerIndex && !isDiceRolling {
            refreshIdleDicePreview(for: playerId)
        }
    }

    public func equipVehicle(_ vehicle: VehicleKind, for playerId: Int) {
        guard players.indices.contains(playerId) else { return }
        players[playerId].vehicle = vehicle
        players[playerId].selectedDiceCount = vehicle.maxDice
        if playerId == currentPlayerIndex && !isDiceRolling {
            refreshIdleDicePreview(for: playerId)
        }
        playEffect(.buyStamp)
        let msg = language == .zh
            ? "\(vehicle.emoji) \(players[playerId].name) 装备了【\(vehicle.title.zh)】！每次掷骰可选 1–\(vehicle.maxDice) 颗骰子！"
            : "\(vehicle.emoji) \(players[playerId].name) equipped \(vehicle.title.en)! Roll 1–\(vehicle.maxDice) dice!"
        appendSystemLog(msg)
        showToast(language == .zh ? "\(vehicle.emoji) \(vehicle.title.zh) (\(vehicle.maxDice)骰)!" : "\(vehicle.emoji) \(vehicle.title.en) (\(vehicle.maxDice)🎲)!", emoji: vehicle.emoji, accentHex: vehicle.accentHex, tileId: players[playerId].position)
        speakVoice(
            vehicle == .car
                ? (language == .zh ? "嘀嘀！开上小汽车，三颗骰子全速冲刺！" : "Beep beep! Sports car unlocked — three dice full speed!")
                : (language == .zh ? "骑上小摩托，两颗骰子出发咯！" : "Vroom! Motorcycle ready — two dice rolling!"),
            persona: players[playerId].persona
        )
    }

    private func syncDiceDisplay(_ values: [Int]) {
        let clean = values.isEmpty ? [1] : values.map { max(1, min(6, $0)) }
        self.diceValues = clean
        self.dice = (clean[0], clean.count > 1 ? clean[1] : clean[0])
    }

    private func refreshIdleDicePreview(for playerId: Int) {
        let count = effectiveDiceCount(for: playerId)
        if diceValues.count != count {
            var next = Array(diceValues.prefix(count))
            while next.count < count {
                next.append([3, 4, 5][next.count % 3])
            }
            syncDiceDisplay(next)
        }
    }

    /// Authoritative valid target tile IDs for direct on-map UI card tapping.
    public func validMapTargetTiles(for cardKind: StrategyCardKind, playerId: Int) -> Set<Int> {
        guard players.indices.contains(playerId) else { return [] }
        let pos = players[playerId].position
        let n = BoardDefinition.tileCount

        switch cardKind {
        case .roadblock:
            var set = Set<Int>()
            for offset in 1...10 {
                let fwd = (pos + offset) % n
                let bwd = (pos - offset + n) % n
                if !roadblocks.contains(fwd) { set.insert(fwd) }
                if !roadblocks.contains(bwd) { set.insert(bwd) }
            }
            set.remove(pos)
            return set

        case .timeBomb:
            var set = Set<Int>()
            for offset in 1...10 {
                let fwd = (pos + offset) % n
                let bwd = (pos - offset + n) % n
                if !timeBombs.contains(fwd) { set.insert(fwd) }
                if !timeBombs.contains(bwd) { set.insert(bwd) }
            }
            set.remove(pos)
            return set

        case .remoteDice:
            let maxStep = maxRemoteDiceSteps(for: playerId)
            return Set((1...maxStep).map { (pos + $0) % n })

        case .monsterCard:
            return Set(ownership.compactMap { ($0.value.ownerId != playerId && $0.value.houses > 0) ? $0.key : nil })

        case .upgradeCard:
            return Set(ownedTileIds(for: playerId).filter {
                BoardDefinition.tile($0).kind == .property && (ownership[$0]?.houses ?? 5) < 5 && ownership[$0]?.isMortgaged == false
            })

        default:
            return []
        }
    }

    private func randomStarterCard(index: Int) -> StrategyCardKind {
        let pool = config.isRichmanFunHD ? StrategyCardKind.richmanShopCatalog : StrategyCardKind.classicModePool
        return pool.randomElement() ?? pool[index % pool.count]
    }

    public func drawStrategyCard(for playerId: Int, forcedKind: StrategyCardKind? = nil) {
        guard config.strategyCardsEnabled, players.indices.contains(playerId) else { return }
        guard players[playerId].strategyCards.count < maxHandSize else { return }
        let pool = config.isRichmanFunHD ? StrategyCardKind.richmanShopCatalog : StrategyCardKind.classicModePool
        let kind = forcedKind ?? pool.randomElement() ?? .remoteDice
        players[playerId].strategyCards.append(StrategyCardInstance(kind: kind))
        playEffect(.cardWhoosh)
        let msg = language == .zh
            ? "\(players[playerId].name) 获得道具卡【\(kind.title.zh)】\(kind.emoji)"
            : "\(players[playerId].name) drew [\(kind.title.en)] \(kind.emoji)"
        appendSystemLog(msg)
    }

    // MARK: - Roaming Spirits (Richman 4 Fun HD God Possession System)

    private func spawnInitialBoardSpirits() {
        boardSpirits = [:]
        // Place guaranteed Wealth God (大财神) & Misfortune God (大衰神) early + 3 more gods around the island!
        let earlySlots = [3, 4, 6, 8, 9].shuffled()
        let midLateSlots = [13, 18, 23, 28, 34, 37].shuffled()
        boardSpirits[earlySlots[0]] = .wealth
        boardSpirits[earlySlots[1]] = .misfortune
        let restKinds: [TownSpiritKind] = [.blessing, .land, .broke].shuffled()
        for i in 0..<min(restKinds.count, midLateSlots.count) {
            boardSpirits[midLateSlots[i]] = restKinds[i]
        }
    }

    private func moveAndReplenishBoardSpirits() {
        guard config.isRichmanFunHD else { return }
        var updated: [Int: TownSpiritKind] = [:]
        let forbidden: Set<Int> = [0, 10, 20, 30]
        for (tileId, spirit) in boardSpirits {
            let step = Int.random(in: 1...3)
            var next = (tileId + step) % BoardDefinition.tileCount
            if forbidden.contains(next) || updated[next] != nil {
                next = (next + 1) % BoardDefinition.tileCount
            }
            if !forbidden.contains(next) && updated[next] == nil {
                updated[next] = spirit
            }
        }
        // Keep 5 lively spirits roaming (ensuring both Wealth/good gods and Misfortune/bad gods stay active!)
        var attempts = 0
        while updated.count < 5 && attempts < 40 {
            attempts += 1
            let tile = Int.random(in: 1..<BoardDefinition.tileCount)
            if !forbidden.contains(tile) && updated[tile] == nil {
                let hasWealth = updated.values.contains(.wealth)
                let hasMisfortune = updated.values.contains(.misfortune)
                let nextKind: TownSpiritKind
                if !hasWealth { nextKind = .wealth }
                else if !hasMisfortune { nextKind = .misfortune }
                else { nextKind = TownSpiritKind.allCases.randomElement() ?? .wealth }
                updated[tile] = nextKind
            }
        }
        boardSpirits = updated
    }

    public func showSpiritNotice(spirit: TownSpiritKind, playerName: String, headline: String, subline: String, turnsLeft: Int) {
        spiritNoticeTask?.cancel()
        activeSpiritNotice = SpiritPossessionNotice(
            spirit: spirit,
            playerName: playerName,
            headline: headline,
            subline: subline,
            turnsLeft: turnsLeft
        )
        spiritNoticeTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_200_000_000)
            guard !Task.isCancelled else { return }
            self?.activeSpiritNotice = nil
        }
    }

    public func attachSpirit(_ kind: TownSpiritKind, to playerId: Int, duration: Int? = nil, transferredFrom: String? = nil) {
        guard players.indices.contains(playerId) else { return }
        let oldSpirit = players[playerId].attachedSpirit
        let dur = duration ?? kind.defaultDuration
        players[playerId].attachedSpirit = AttachedSpirit(kind: kind, remainingTurns: dur)

        let pName = players[playerId].name
        let headline: String
        if let fromName = transferredFrom {
            headline = language == .zh
                ? "祸水东引！\(fromName) 把【\(kind.title.zh)】传给了 \(pName)！"
                : "Passed On! \(fromName) dumped \(kind.title.en) onto \(pName)!"
        } else if let old = oldSpirit, !old.kind.isGood && kind.isGood {
            headline = language == .zh
                ? "【\(kind.title.zh)】驾到！一脚踢飞了 \(pName) 身上的【\(old.kind.title.zh)】！"
                : "\(kind.title.en) arrived and kicked away \(pName)'s \(old.kind.title.en)!"
        } else if let old = oldSpirit, old.kind.isGood && !kind.isGood {
            headline = language == .zh
                ? "糟了！【\(kind.title.zh)】挤走了 \(pName) 的【\(old.kind.title.zh)】！"
                : "Oh no! \(kind.title.en) bumped away \(pName)'s \(old.kind.title.en)!"
        } else {
            headline = language == .zh
                ? "【\(kind.title.zh)】附身 \(pName)（持续 \(dur) 天）！"
                : "\(kind.title.en) possessed \(pName) (\(dur) turns)!"
        }

        let msg = "\(kind.emoji) \(headline) — \(kind.detail.text(language))"
        appendSystemLog(msg)
        showToast("\(kind.emoji) \(kind.title.text(language)) · \(dur)\(language == .zh ? "天" : "d")!", emoji: kind.emoji, accentHex: kind.accentHex, tileId: players[playerId].position)
        showSpiritNotice(
            spirit: kind,
            playerName: pName,
            headline: headline,
            subline: kind.detail.text(language),
            turnsLeft: dur
        )
        playEffect(kind.isGood ? .shieldDing : .jailBoing)
        speakVoice(
            kind.isGood
                ? (language == .zh ? "太棒啦，\(kind.title.zh)附身保佑我！" : "Yay! \(kind.title.en) is blessing me!")
                : (language == .zh ? "哇呀！\(kind.title.zh)附身啦，快送走或传给别人！" : "Oh no! \(kind.title.en) attached — banish or pass it on!"),
            persona: players[playerId].persona
        )
    }

    /// Authentic Richman 4 Fun mechanic: passing by another player while carrying Misfortune/Broke transfers the bad god to them!
    @discardableResult
    private func tryTransferBadSpiritOnPass(moverId: Int, at tileId: Int) -> Bool {
        guard config.isRichmanFunHD,
              players.indices.contains(moverId),
              let sp = players[moverId].attachedSpirit,
              !sp.kind.isGood else { return false }

        guard let victim = activePlayers.first(where: {
            $0.id != moverId && $0.position == tileId && !$0.isInJail && $0.clinicTurns == 0 && $0.hotelStayTurns == 0
        }) else { return false }

        let moverName = players[moverId].name
        players[moverId].attachedSpirit = nil
        attachSpirit(sp.kind, to: victim.id, duration: max(2, sp.remainingTurns), transferredFrom: moverName)
        return true
    }

    // MARK: - Live Town Stock Market & Bank (Richman 4 Fun HD)

    @discardableResult
    public func buyStock(ticker: String, shares: Int, by playerId: Int, useBank: Bool = false) -> Bool {
        guard config.isRichmanFunHD, shares > 0, players.indices.contains(playerId) else { return false }
        guard let idx = stocks.firstIndex(where: { $0.id == ticker }) else { return false }
        let cost = stocks[idx].price * shares

        if useBank {
            guard players[playerId].bankDeposit >= cost else {
                playEffect(.softError)
                return false
            }
            players[playerId].bankDeposit -= cost
        } else if players[playerId].cash >= cost {
            players[playerId].cash -= cost
        } else if players[playerId].cash + players[playerId].bankDeposit >= cost {
            let fromBank = cost - players[playerId].cash
            players[playerId].cash = 0
            players[playerId].bankDeposit -= fromBank
        } else {
            playEffect(.softError)
            return false
        }

        stocks[idx].holdings[playerId, default: 0] += shares
        playEffect(.coinChime)
        let msg = language == .zh
            ? "📈 \(players[playerId].name) 买入 \(stocks[idx].name.zh) \(shares) 股（$\(cost)）"
            : "📈 \(players[playerId].name) bought \(shares) shares of \(stocks[idx].name.en) ($\(cost))"
        appendSystemLog(msg)
        return true
    }

    @discardableResult
    public func sellStock(ticker: String, shares: Int, by playerId: Int) -> Bool {
        guard config.isRichmanFunHD, shares > 0, players.indices.contains(playerId) else { return false }
        guard let idx = stocks.firstIndex(where: { $0.id == ticker }) else { return false }
        let owned = stocks[idx].shares(for: playerId)
        guard owned >= shares else {
            playEffect(.softError)
            return false
        }
        let proceeds = stocks[idx].price * shares
        stocks[idx].holdings[playerId] = owned - shares
        players[playerId].cash += proceeds
        playEffect(.coinChime)
        let msg = language == .zh
            ? "💰 \(players[playerId].name) 卖出 \(stocks[idx].name.zh) \(shares) 股，套现 +$\(proceeds)"
            : "💰 \(players[playerId].name) sold \(shares) shares of \(stocks[idx].name.en) for +$\(proceeds)"
        appendSystemLog(msg)
        return true
    }

    public func tickStockMarket() {
        guard config.isRichmanFunHD else { return }
        var headlineCandidate: (StockItem, Double)? = nil

        for idx in stocks.indices {
            let old = stocks[idx].price
            stocks[idx].previousPrice = old
            let pct: Double
            if stocks[idx].redCardTurns > 0 {
                stocks[idx].redCardTurns -= 1
                pct = 0.10
            } else if stocks[idx].blackCardTurns > 0 {
                stocks[idx].blackCardTurns -= 1
                pct = -0.10
            } else {
                pct = Double.random(in: -0.09...0.10)
            }
            let nextPrice = max(8, min(350, Int((Double(old) * (1.0 + pct)).rounded())))
            stocks[idx].price = nextPrice
            stocks[idx].history.append(nextPrice)
            if stocks[idx].history.count > 18 {
                stocks[idx].history.removeFirst()
            }
            if abs(pct) > abs(headlineCandidate?.1 ?? 0) {
                headlineCandidate = (stocks[idx], pct)
            }
        }

        if let (item, pct) = headlineCandidate {
            let pctText = String(format: "%+.0f%%", pct * 100)
            lastMarketHeadline = language == .zh
                ? "\(item.emoji) 快讯：\(item.name.zh) 现价 $\(item.price)（\(pctText)）"
                : "\(item.emoji) Market Buzz: \(item.name.en) now $\(item.price) (\(pctText))"
        }

        // Every 5 rounds: Bank pays 10% deposit interest + Stock 5% dividend!
        if roundNumber > 1 && roundNumber % 5 == 0 {
            for idx in players.indices where !players[idx].isBankrupt {
                let bankBonus = Int(Double(players[idx].bankDeposit) * 0.10)
                if bankBonus > 0 {
                    players[idx].bankDeposit += bankBonus
                }
                let div = Int(Double(portfolioValue(for: idx)) * 0.05)
                if div > 0 {
                    players[idx].cash += div
                }
            }
            let msg = language == .zh
                ? "🏦 第 \(roundNumber) 轮结算：银行存款派发 10% 利息，持股发放 5% 现金股息！"
                : "🏦 Round \(roundNumber) Settlement: +10% Bank Interest & +5% Stock Dividends paid!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🏦", accentHex: "#10B981")
        }

        // Every 2 rounds: Owned Research Labs craft +1 free Strategy Card!
        if roundNumber % 2 == 0 {
            for (_, prop) in ownership where prop.landmark == .researchLab && !prop.isMortgaged {
                if players.indices.contains(prop.ownerId) && !players[prop.ownerId].isBankrupt {
                    drawStrategyCard(for: prop.ownerId)
                }
            }
        }
    }

    @discardableResult
    public func depositToBank(amount: Int, by playerId: Int) -> Bool {
        guard config.isRichmanFunHD, amount > 0, players.indices.contains(playerId), players[playerId].cash >= amount else {
            playEffect(.softError)
            return false
        }
        players[playerId].cash -= amount
        players[playerId].bankDeposit += amount
        playEffect(.coinChime)
        return true
    }

    @discardableResult
    public func withdrawFromBank(amount: Int, by playerId: Int) -> Bool {
        guard config.isRichmanFunHD, amount > 0, players.indices.contains(playerId), players[playerId].bankDeposit >= amount else {
            playEffect(.softError)
            return false
        }
        players[playerId].bankDeposit -= amount
        players[playerId].cash += amount
        playEffect(.coinChime)
        return true
    }

    public func closeBankCounter() {
        if phase == .bankCounter {
            finishLandingStep()
        }
    }

    // MARK: - Point Tickets Card Shop & Mini-Game Rewards

    @discardableResult
    public func buyCardFromShop(kind: StrategyCardKind, by playerId: Int) -> Bool {
        guard config.isRichmanFunHD, players.indices.contains(playerId) else { return false }
        guard players[playerId].pointTickets >= kind.ticketCost,
              players[playerId].strategyCards.count < maxHandSize else {
            playEffect(.softError)
            return false
        }
        players[playerId].pointTickets -= kind.ticketCost
        players[playerId].strategyCards.append(StrategyCardInstance(kind: kind))
        playEffect(.buyStamp)
        let msg = language == .zh
            ? "🏪 \(players[playerId].name) 花费 \(kind.ticketCost) 点券购入【\(kind.title.zh)】\(kind.emoji)"
            : "🏪 \(players[playerId].name) bought [\(kind.title.en)] for \(kind.ticketCost) pts"
        appendSystemLog(msg)
        return true
    }

    public func closeCardShop() {
        if phase == .cardShop {
            finishLandingStep()
        }
    }

    public func completeMiniGame(ticketsEarned: Int, wasSkipped: Bool = false) {
        guard case .miniGame(let game) = phase else { return }
        let pid = currentPlayerIndex
        let reward = max(5, ticketsEarned)
        players[pid].pointTickets += reward
        playEffect(wasSkipped ? .coinChime : .victoryFanfare)
        let msg: String
        if wasSkipped {
            msg = language == .zh
                ? "⏭️ \(players[pid].name) 跳过【\(game.title.zh)】，幸运随机获得 +\(reward) 点券！"
                : "⏭️ \(players[pid].name) skipped \(game.title.en) and rolled +\(reward) random Point Tickets!"
            showToast(language == .zh ? "跳过随机 +\(reward) 🎫" : "Skip +\(reward) 🎫", emoji: "⏭️", accentHex: game.accentHex)
            speakVoice(language == .zh ? "跳过小游戏，手气不错拿到\(reward)点券！" : "Skipped and rolled \(reward) point tickets!", persona: players[pid].persona)
        } else {
            msg = language == .zh
                ? "🕹️ \(players[pid].name) 在【\(game.title.zh)】赢取 +\(reward) 点券！"
                : "🕹️ \(players[pid].name) won +\(reward) Point Tickets in \(game.title.en)!"
            showToast("+\(reward) 🎫", emoji: game.emoji, accentHex: game.accentHex)
            speakVoice(language == .zh ? "太好玩啦，赢到\(reward)点券！" : "Woohoo! Won \(reward) point tickets!", persona: players[pid].persona)
        }
        appendSystemLog(msg)
        finishLandingStep()
    }

    // MARK: - Audio / Voice / Toast Helpers

    public func playEffect(_ effect: DiceTownSoundEffect) {
        SoundEngine.shared.play(effect, enabled: soundEnabled)
        if hapticsEnabled {
            HapticsManager.shared.trigger(for: effect)
        }
    }

    public func speakVoice(_ text: String, persona: AIPersona) {
        VoiceManager.shared.speak(text, persona: persona, language: language, enabled: voiceEnabled)
    }

    public func showToast(_ text: String, emoji: String, accentHex: String = "#F59E0B", tileId: Int? = nil) {
        toastTask?.cancel()
        activeToast = FloatingToast(text: text, emoji: emoji, accentHex: accentHex, tileId: tileId)
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            guard !Task.isCancelled else { return }
            self?.activeToast = nil
        }
    }

    public func appendSystemLog(_ text: String) {
        let entry = DiplomacyMessage(
            playerId: nil,
            speakerName: language == .zh ? "小镇播报" : "Town Herald",
            avatarAsset: nil,
            accentHex: "#F59E0B",
            text: text
        )
        feed.insert(entry, at: 0)
        if feed.count > 80 { feed.removeLast(feed.count - 80) }
    }

    public func appendPlayerDialogue(playerId: Int, text: String, reasoning: String? = nil, usedLLM: Bool = false) {
        guard players.indices.contains(playerId) else { return }
        let p = players[playerId]
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let entry = DiplomacyMessage(
            playerId: playerId,
            speakerName: p.name,
            avatarAsset: p.persona.avatarAsset,
            accentHex: p.persona.accentHex,
            text: trimmed,
            reasoning: reasoning,
            usedLLM: usedLLM
        )
        feed.insert(entry, at: 0)
        if feed.count > 80 { feed.removeLast(feed.count - 80) }
    }

    // MARK: - Pass & Play Device Handoff

    public func confirmPassDevice() {
        if case .passDevice = phase {
            playEffect(.popTap)
            phase = .preRoll
        }
    }

    // MARK: - Jail Pre-Roll Actions

    public func payJailFine() {
        let pid = currentPlayerIndex
        guard phase == .preRoll, players[pid].isInJail, players[pid].cash >= 50 else {
            playEffect(.softError)
            return
        }
        players[pid].cash -= 50
        if config.freeParkingJackpot { freeParkingPot += 50 }
        players[pid].isInJail = false
        players[pid].jailTurns = 0
        playEffect(.coinChime)
        let text = language == .zh
            ? "\(players[pid].name) 支付 $50 离开了泡泡小憩所！"
            : "\(players[pid].name) paid $50 to leave Bubble Jail!"
        appendSystemLog(text)
        showToast(text, emoji: "🫧", accentHex: "#38BDF8", tileId: 10)
    }

    public func useJailFreeCard() {
        let pid = currentPlayerIndex
        guard phase == .preRoll, players[pid].isInJail, players[pid].jailFreeCards > 0 else {
            playEffect(.softError)
            return
        }
        players[pid].jailFreeCards -= 1
        players[pid].isInJail = false
        players[pid].jailTurns = 0
        playEffect(.cardWhoosh)
        let text = language == .zh
            ? "\(players[pid].name) 出示泡泡屋通行证，免费出屋！"
            : "\(players[pid].name) used a Jail Free Pass!"
        appendSystemLog(text)
        showToast(text, emoji: "🎟️", accentHex: "#2BB88E", tileId: 10)
    }

    // MARK: - Strategy Card Execution (All 14 Classic + Richman 4 Fun Cards)

    @discardableResult
    public func playStrategyCard(
        cardId: UUID,
        by playerId: Int,
        remoteTotal: Int? = nil,
        roadblockTileId: Int? = nil,
        targetPlayerId: Int? = nil,
        targetTileId: Int? = nil,
        targetStockId: String? = nil
    ) -> Bool {
        guard config.strategyCardsEnabled, players.indices.contains(playerId) else { return false }
        guard let idx = players[playerId].strategyCards.firstIndex(where: { $0.id == cardId }) else { return false }
        let card = players[playerId].strategyCards[idx]

        // Reactive Rent Shield during debtResolution
        if card.kind == .rentShield, case .debtResolution(let debt) = phase, debt.isRent, debt.debtorId == playerId {
            players[playerId].strategyCards.remove(at: idx)
            players[playerId].cardsPlayed += 1
            playEffect(.shieldDing)
            let msg = language == .zh
                ? "🛡️ \(players[playerId].name) 紧急亮出【免租护盾】，本次租金 $0！"
                : "🛡️ \(players[playerId].name) popped a Rent Shield! Rent canceled!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🛡️", accentHex: "#14B8A6", tileId: debt.tileId)
            phase = canRollAgain ? .preRoll : .postRoll
            return true
        }

        let allowedPhase: Bool
        if config.isRichmanFunHD {
            // Authentic Richman 4 Fun HD: play cards freely BEFORE or AFTER rolling during your own turn (no 1-card lock)!
            allowedPhase = (phase == .preRoll || phase == .postRoll)
        } else {
            allowedPhase = (phase == .preRoll && !usedStrategyCardThisTurn)
        }
        guard playerId == currentPlayerIndex, allowedPhase else {
            playEffect(.softError)
            return false
        }

        switch card.kind {
        case .motorcycleCard:
            equipVehicle(.motorcycle, for: playerId)

        case .carCard:
            equipVehicle(.car, for: playerId)

        case .remoteDice:
            let maxStep = maxRemoteDiceSteps(for: playerId)
            let steps = max(1, min(maxStep, remoteTotal ?? 6))
            players[playerId].pendingRemoteRoll = steps
            let msg = language == .zh
                ? "🎯 \(players[playerId].name) 使用【遥控骰子】，锁定步数为 \(steps)！"
                : "🎯 \(players[playerId].name) set Remote Dice to exact \(steps)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🎯", accentHex: card.kind.accentHex)

        case .turtleCard:
            let tid = targetPlayerId ?? activePlayers.first(where: { $0.id != playerId })?.id ?? playerId
            guard players.indices.contains(tid), !players[tid].isBankrupt else { return false }
            players[tid].turtleTurns += 3
            let msg = language == .zh
                ? "🐢 \(players[playerId].name) 对 \(players[tid].name) 使用【乌龟慢步卡】，连续 3 回合每次走 1 步！"
                : "🐢 \(players[playerId].name) used Turtle Card on \(players[tid].name) (1 step/turn for 3 turns)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🐢", accentHex: card.kind.accentHex, tileId: players[tid].position)

        case .roadblock:
            let targetTile = (roadblockTileId != nil && (0..<40).contains(roadblockTileId!))
                ? roadblockTileId!
                : (players[playerId].position + 4) % BoardDefinition.tileCount
            roadblocks.insert(targetTile)
            let tileName = BoardDefinition.displayFullName(for: BoardDefinition.tile(targetTile), mode: config.gameMode, lang: language)
            let msg = language == .zh
                ? "🚧 \(players[playerId].name) 在【\(tileName)】放下了路障！"
                : "🚧 \(players[playerId].name) placed a Roadblock on \(tileName)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🚧", accentHex: card.kind.accentHex, tileId: targetTile)

        case .timeBomb:
            let targetTile = (roadblockTileId != nil && (0..<40).contains(roadblockTileId!))
                ? roadblockTileId!
                : (players[playerId].position + 5) % BoardDefinition.tileCount
            timeBombs.insert(targetTile)
            let tileName = BoardDefinition.displayFullName(for: BoardDefinition.tile(targetTile), mode: config.gameMode, lang: language)
            let msg = language == .zh
                ? "💣 \(players[playerId].name) 在【\(tileName)】埋下了一枚卡通定时炸弹！"
                : "💣 \(players[playerId].name) planted a cartoon Time Bomb on \(tileName)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "💣", accentHex: card.kind.accentHex, tileId: targetTile)

        case .rentShield:
            players[playerId].hasRentShield = true
            let msg = language == .zh
                ? "🛡️ \(players[playerId].name) 开启了【免租护盾】，下次踩租全免！"
                : "🛡️ \(players[playerId].name) activated a Rent Shield!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🛡️", accentHex: card.kind.accentHex)

        case .equalizeWealth:
            let activeIds = activePlayers.map(\.id)
            guard !activeIds.isEmpty else { return false }
            let totalCash = activeIds.reduce(0) { $0 + players[$1].cash }
            let split = totalCash / activeIds.count
            for aid in activeIds { players[aid].cash = split }
            let msg = language == .zh
                ? "⚖️ \(players[playerId].name) 发动【均富卡】！全员现金重分配为 $\(split)！"
                : "⚖️ \(players[playerId].name) played Equalize Cash! Everyone now has $\(split)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "⚖️", accentHex: card.kind.accentHex)

        case .stayCard:
            let rivalId = targetPlayerId ?? activePlayers.first(where: { $0.id != playerId })?.id
            guard let tid = rivalId, players.indices.contains(tid), !players[tid].isBankrupt else { return false }
            players[tid].frozenStayTurns += 1
            let msg = language == .zh
                ? "🐌 \(players[playerId].name) 对 \(players[tid].name) 使用【原地停留卡】，下回合原地再停一次！"
                : "🐌 \(players[playerId].name) played Stay Put Card on \(players[tid].name)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🐌", accentHex: card.kind.accentHex, tileId: players[tid].position)

        case .buyoutCard:
            players[playerId].hasBuyoutBuff = true
            let msg = language == .zh
                ? "🏷️ \(players[playerId].name) 启用【购地特权卡】：空地 5 折，或 1.25 倍强购对手空地！"
                : "🏷️ \(players[playerId].name) armed a Buyout Ticket (50% off unowned or 1.25× rival buyout)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🏷️", accentHex: card.kind.accentHex)

        case .monsterCard:
            let candidate = targetTileId ?? ownership.first(where: { $0.value.ownerId != playerId && $0.value.houses > 0 })?.key
            guard let tid = candidate, var prop = ownership[tid], prop.ownerId != playerId, prop.houses > 0 else {
                playEffect(.softError)
                return false
            }
            prop.houses = max(0, prop.houses - 2)
            if prop.houses == 0 || (prop.houses < 5 && !(config.isRichmanFunHD && BoardDefinition.bigLot(for: tid) != nil)) {
                prop.landmark = nil
            }
            setOwnershipSynced(for: tid, value: prop)
            let tName = tileDisplayTitle(for: tid)
            let msg = language == .zh
                ? "🦖 吼呜！\(players[playerId].name) 召唤小恐龙踩扁了【\(tName)】2 级建筑！"
                : "🦖 Roar! \(players[playerId].name)'s Mini-Dino stomped \(tName) down 2 levels!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🦖", accentHex: card.kind.accentHex, tileId: tid)
            playEffect(.jailBoing)

        case .upgradeCard:
            let candidate = targetTileId ?? ownedTileIds(for: playerId).first(where: {
                BoardDefinition.tile($0).kind == .property && (ownership[$0]?.houses ?? 5) < 5 && ownership[$0]?.isMortgaged == false
            })
            guard let tid = candidate, var prop = ownership[tid], prop.ownerId == playerId,
                  BoardDefinition.tile(tid).kind == .property, !prop.isMortgaged, prop.houses < 5 else {
                playEffect(.softError)
                return false
            }
            prop.houses += 1
            if (prop.houses >= 5 || BoardDefinition.bigLot(for: tid) != nil) && config.isRichmanFunHD && prop.landmark == nil {
                prop.landmark = .shoppingMall
            }
            setOwnershipSynced(for: tid, value: prop)
            let tName = tileDisplayTitle(for: tid)
            let msg = language == .zh
                ? "🏗️ \(players[playerId].name) 使用【免费建屋卡】，【\(tName)】立刻升级至 Lv.\(prop.houses)！"
                : "🏗️ \(players[playerId].name) upgraded \(tName) FREE to Lv.\(prop.houses)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🏗️", accentHex: card.kind.accentHex, tileId: tid)
            playEffect(.houseBuild)

        case .redStockCard:
            let sIdx = stocks.firstIndex(where: { $0.id == targetStockId }) ?? 0
            guard stocks.indices.contains(sIdx) else { return false }
            stocks[sIdx].redCardTurns += 2
            stocks[sIdx].blackCardTurns = 0
            let sName = stocks[sIdx].name.text(language)
            let msg = language == .zh
                ? "📈 \(players[playerId].name) 打出【股市红卡】！\(sName) 连续 2 轮强力涨停！"
                : "📈 \(players[playerId].name) played Red Bull Card! \(sName) locked +10% Limit-Up for 2 rounds!"
            appendSystemLog(msg)
            showToast(msg, emoji: "📈", accentHex: card.kind.accentHex)

        case .blackStockCard:
            let sIdx = stocks.firstIndex(where: { $0.id == targetStockId }) ?? 0
            guard stocks.indices.contains(sIdx) else { return false }
            stocks[sIdx].blackCardTurns += 2
            stocks[sIdx].redCardTurns = 0
            let sName = stocks[sIdx].name.text(language)
            let msg = language == .zh
                ? "📉 \(players[playerId].name) 打出【股市黑卡】！\(sName) 连续 2 轮跌停砸盘！"
                : "📉 \(players[playerId].name) played Black Bear Card! \(sName) locked -10% Limit-Down for 2 rounds!"
            appendSystemLog(msg)
            showToast(msg, emoji: "📉", accentHex: card.kind.accentHex)

        case .banishSpirit:
            if let tid = targetPlayerId, players.indices.contains(tid), let targetSp = players[tid].attachedSpirit {
                players[tid].attachedSpirit = nil
                let msg = tid == playerId
                    ? (language == .zh ? "🔔 叮铃铃！\(players[playerId].name) 成功送走了【\(targetSp.kind.title.zh)】！" : "🔔 Ding! \(players[playerId].name) banished \(targetSp.kind.title.en)!")
                    : (language == .zh ? "🔔 \(players[playerId].name) 摇铃送走了 \(players[tid].name) 的【\(targetSp.kind.title.zh)】！" : "🔔 \(players[playerId].name) banished \(players[tid].name)'s \(targetSp.kind.title.en)!")
                appendSystemLog(msg)
                showToast(msg, emoji: "🔔", accentHex: card.kind.accentHex, tileId: players[tid].position)
            } else if let mySp = players[playerId].attachedSpirit, !mySp.kind.isGood {
                players[playerId].attachedSpirit = nil
                let msg = language == .zh
                    ? "🔔 叮铃铃！\(players[playerId].name) 成功送走了【\(mySp.kind.title.zh)】！"
                    : "🔔 Ding! \(players[playerId].name) banished \(mySp.kind.title.en)!"
                appendSystemLog(msg)
                showToast(msg, emoji: "🔔", accentHex: card.kind.accentHex, tileId: players[playerId].position)
            } else if let tid = activePlayers.first(where: { $0.id != playerId && $0.attachedSpirit?.kind.isGood == true })?.id,
                      players.indices.contains(tid),
                      let rivalSp = players[tid].attachedSpirit {
                players[tid].attachedSpirit = nil
                let msg = language == .zh
                    ? "🔔 \(players[playerId].name) 摇铃送走了 \(players[tid].name) 的【\(rivalSp.kind.title.zh)】！"
                    : "🔔 \(players[playerId].name) banished \(players[tid].name)'s \(rivalSp.kind.title.en)!"
                appendSystemLog(msg)
                showToast(msg, emoji: "🔔", accentHex: card.kind.accentHex, tileId: players[tid].position)
            } else {
                players[playerId].attachedSpirit = nil
                let msg = language == .zh ? "🔔 清风铃铛响起，消除一切神明状态！" : "🔔 Wind bell cleared spirits!"
                appendSystemLog(msg)
            }

        case .fortuneSprite:
            players[playerId].fortuneSpriteTurns += 2
            if config.isRichmanFunHD {
                attachSpirit(.wealth, to: playerId, duration: 5)
            } else {
                let msg = language == .zh
                    ? "🧧 财神降临 \(players[playerId].name)！未来 2 回合收租 +50% 且免税！"
                    : "🧧 Fortune Sprite blessed \(players[playerId].name) for 2 turns (+50% rent & tax immunity)!"
                appendSystemLog(msg)
                showToast(msg, emoji: "🧧", accentHex: card.kind.accentHex)
            }
        }

        players[playerId].strategyCards.remove(at: idx)
        players[playerId].cardsPlayed += 1
        usedStrategyCardThisTurn = true
        playEffect(.cardWhoosh)
        return true
    }

    // MARK: - Rolling Dice & Animated Movement

    public func startAnimatedRoll() {
        guard phase == .preRoll else { return }
        let pid = currentPlayerIndex

        // Clinic rest check (from Time Bomb!)
        if players[pid].clinicTurns > 0 {
            players[pid].clinicTurns -= 1
            let msg = language == .zh
                ? "🏥 \(players[pid].name) 在小镇诊所安心休养中（还剩 \(players[pid].clinicTurns) 回合）"
                : "🏥 \(players[pid].name) rests at Town Clinic (\(players[pid].clinicTurns) turns left)"
            appendSystemLog(msg)
            showToast(msg, emoji: "🏥", accentHex: "#38BDF8", tileId: 10)
            phase = .postRoll
            return
        }

        // Broke Spirit start-of-turn cash leak & Blessing Spirit start-of-turn bonus tickets
        if players[pid].attachedSpirit?.kind == .broke {
            let leak = min(players[pid].cash, 100)
            players[pid].cash -= leak
            if config.freeParkingJackpot { freeParkingPot += leak }
            let msg = language == .zh
                ? "💨 小穷神作怪！\(players[pid].name) 口袋掉了 $\(leak)！"
                : "💨 Broke Imp leaked $\(leak) from \(players[pid].name)'s pocket!"
            appendSystemLog(msg)
            showToast("-$\(leak) 💨", emoji: "💨", accentHex: "#64748B", tileId: players[pid].position)
        } else if config.isRichmanFunHD && players[pid].attachedSpirit?.kind == .blessing {
            players[pid].pointTickets += 15
            let msg = language == .zh
                ? "🍀 小福神显灵！送给 \(players[pid].name) +15 点券！"
                : "🍀 Blessing God gifted \(players[pid].name) +15 Point Tickets!"
            appendSystemLog(msg)
            showToast("🍀 +15🎫", emoji: "🍀", accentHex: "#10B981", tileId: players[pid].position)
        }

        // 2-Tile Resort Hotel stay countdown (rests at hotel for 1–6 turns without re-paying rent)
        if players[pid].hotelStayTurns > 0 {
            players[pid].hotelStayTurns -= 1
            let left = players[pid].hotelStayTurns
            let stayTile = players[pid].hotelStayTileId ?? players[pid].position
            if left == 0 { players[pid].hotelStayTileId = nil }
            let hName = tileDisplayTitle(for: stayTile)
            let msg = language == .zh
                ? "🏨 \(players[pid].name) 正在【\(hName)】住店休息（还剩 \(left) 天）"
                : "🏨 \(players[pid].name) is staying at \(hName) (\(left) days left)"
            appendSystemLog(msg)
            showToast(language == .zh ? "🏨 住店中（剩\(left)天）" : "🏨 Stay (\(left)d left)", emoji: "🏨", accentHex: "#E11D48", tileId: stayTile)
            phase = .postRoll
            return
        }

        // Stay-Put Card freeze check
        if players[pid].frozenStayTurns > 0 {
            players[pid].frozenStayTurns -= 1
            let tileName = BoardDefinition.displayFullName(for: BoardDefinition.tile(players[pid].position), mode: config.gameMode, lang: language)
            let msg = language == .zh
                ? "🐌 \(players[pid].name) 原地停留在【\(tileName)】！"
                : "🐌 \(players[pid].name) stays put on \(tileName)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🐌", accentHex: "#EC4899", tileId: players[pid].position)
            resolveLanding(playerId: pid, diceTotal: 0)
            return
        }

        phase = .rollingDice
        isDiceRolling = true
        playEffect(.diceClatter)

        let speed = max(0.5, aiSpeedMultiplier)
        let remoteTarget = players[pid].pendingRemoteRoll
        players[pid].pendingRemoteRoll = nil

        let isTurtle = players[pid].turtleTurns > 0
        if isTurtle { players[pid].turtleTurns -= 1 }

        let activeDiceCount = effectiveDiceCount(for: pid)
        let finalDiceValues: [Int]
        let isForcedSteps: Bool
        let forcedSteps: Int

        if let target = remoteTarget {
            isForcedSteps = true
            forcedSteps = target
            finalDiceValues = Self.splitStepsIntoDice(target, preferredCount: activeDiceCount)
        } else if isTurtle {
            isForcedSteps = true
            forcedSteps = 1
            finalDiceValues = [1]
        } else {
            isForcedSteps = false
            finalDiceValues = (0..<activeDiceCount).map { _ in Int.random(in: 1...6) }
            forcedSteps = finalDiceValues.reduce(0, +)
        }

        animationTask?.cancel()
        animationTask = Task { [weak self] in
            guard let self else { return }
            let tumbleFrames = isForcedSteps ? 4 : 8
            let frameNs = UInt64(58_000_000 / speed)
            for _ in 0..<tumbleFrames {
                self.syncDiceDisplay((0..<finalDiceValues.count).map { _ in Int.random(in: 1...6) })
                try? await Task.sleep(nanoseconds: frameNs)
                if Task.isCancelled { return }
            }
            self.syncDiceDisplay(finalDiceValues)
            self.isDiceRolling = false

            let totalSteps = forcedSteps
            let rolledDoubles = !isForcedSteps && finalDiceValues.count == 2 && (finalDiceValues[0] == finalDiceValues[1])
            let jailEscapedByRoll = rolledDoubles || (self.config.isRichmanFunHD && finalDiceValues.count == 1 && finalDiceValues[0] == 6) || (self.config.isRichmanFunHD && finalDiceValues.count == 3 && Set(finalDiceValues).count == 1)

            if self.handleJailAfterRoll(playerId: pid, rolledValues: finalDiceValues, escapedByRoll: jailEscapedByRoll) {
                return
            }

            if !self.config.isRichmanFunHD && rolledDoubles {
                self.consecutiveDoubles += 1
                if self.consecutiveDoubles >= 3 {
                    self.sendToJail(playerId: pid, reason: LocalizedText("连续掷出 3 次豹子，去泡泡小憩所冷静一下！", "Rolled 3 doubles in a row — off to Bubble Jail!"))
                    return
                }
                self.canRollAgain = true
            } else {
                self.consecutiveDoubles = 0
                self.canRollAgain = false
            }

            self.phase = .movingPawn
            let hopNs = UInt64(130_000_000 / speed)
            var stoppedEarly = false

            for step in 1...max(1, totalSteps) {
                let nextPos = (self.players[pid].position + 1) % BoardDefinition.tileCount
                self.players[pid].position = nextPos
                self.playEffect(.pawnHop)

                if nextPos == 0 && step < totalSteps {
                    self.awardPassGo(playerId: pid, landedDirectly: false)
                }

                // Passing by a rival while carrying Misfortune/Broke transfers the bad god to them!
                if self.config.isRichmanFunHD {
                    _ = self.tryTransferBadSpiritOnPass(moverId: pid, at: nextPos)
                }

                // Roadblock check! (Roadblocks intercept passersby mid-move and force a stop on this tile)
                if self.roadblocks.contains(nextPos) {
                    self.roadblocks.remove(nextPos)
                    stoppedEarly = true
                    let tileName = BoardDefinition.displayFullName(for: BoardDefinition.tile(nextPos), mode: self.config.gameMode, lang: self.language)
                    let msg = self.language == .zh
                        ? "🚧 砰！\(self.players[pid].name) 在【\(tileName)】撞上了路障，被迫停步！"
                        : "🚧 Bonk! \(self.players[pid].name) hit a Roadblock at \(tileName)!"
                    self.appendSystemLog(msg)
                    self.showToast(msg, emoji: "🚧", accentHex: "#F97316", tileId: nextPos)
                    self.playEffect(.jailBoing)
                    break
                }

                try? await Task.sleep(nanoseconds: hopNs)
                if Task.isCancelled { return }
            }

            let stoppedPos = self.players[pid].position
            if !stoppedEarly && stoppedPos == 0 {
                self.awardPassGo(playerId: pid, landedDirectly: true)
            }

            // Time Bomb & Roaming Spirit trigger ONLY when stopping on that exact tile!
            if self.timeBombs.contains(stoppedPos) {
                self.timeBombs.remove(stoppedPos)
                self.sendToClinic(playerId: pid)
                return
            }
            if self.config.isRichmanFunHD, let spirit = self.boardSpirits.removeValue(forKey: stoppedPos) {
                self.attachSpirit(spirit, to: pid)
            }

            self.resolveLanding(playerId: pid, diceTotal: totalSteps)
        }
    }

    private static func splitStepsIntoDice(_ total: Int, preferredCount: Int) -> [Int] {
        let needed = max(1, min(3, Int(ceil(Double(max(1, total)) / 6.0))))
        let count = max(needed, min(3, preferredCount))
        var rem = max(count, min(count * 6, total))
        var result: [Int] = []
        for idx in 0..<count {
            let left = count - idx - 1
            let val = max(1, min(6, rem - left))
            result.append(val)
            rem -= val
        }
        return result
    }

    /// Synchronous deterministic roll & move (for XCTests and fast simulation).
    public func rollAndMoveInstant(forcedDice: (Int, Int)? = nil, forcedDiceList: [Int]? = nil) {
        guard phase == .preRoll else { return }
        let pid = currentPlayerIndex

        if players[pid].clinicTurns > 0 {
            players[pid].clinicTurns -= 1
            phase = .postRoll
            return
        }

        if players[pid].attachedSpirit?.kind == .broke {
            let leak = min(players[pid].cash, 100)
            players[pid].cash -= leak
            if config.freeParkingJackpot { freeParkingPot += leak }
        } else if config.isRichmanFunHD && players[pid].attachedSpirit?.kind == .blessing {
            players[pid].pointTickets += 15
        }

        if players[pid].hotelStayTurns > 0 {
            players[pid].hotelStayTurns -= 1
            if players[pid].hotelStayTurns == 0 { players[pid].hotelStayTileId = nil }
            phase = .postRoll
            return
        }

        if players[pid].frozenStayTurns > 0 {
            players[pid].frozenStayTurns -= 1
            resolveLanding(playerId: pid, diceTotal: 0)
            return
        }

        let remoteTarget = players[pid].pendingRemoteRoll
        players[pid].pendingRemoteRoll = nil

        let isTurtle = players[pid].turtleTurns > 0
        if isTurtle { players[pid].turtleTurns -= 1 }

        let activeDiceCount = effectiveDiceCount(for: pid)
        let finalDiceValues: [Int]
        let isForcedSteps: Bool
        let totalSteps: Int

        if let target = remoteTarget {
            isForcedSteps = true
            totalSteps = target
            finalDiceValues = Self.splitStepsIntoDice(target, preferredCount: activeDiceCount)
        } else if isTurtle {
            isForcedSteps = true
            totalSteps = 1
            finalDiceValues = [1]
        } else if let list = forcedDiceList, !list.isEmpty {
            isForcedSteps = false
            finalDiceValues = list.map { max(1, min(6, $0)) }
            totalSteps = finalDiceValues.reduce(0, +)
        } else if let forced = forcedDice {
            isForcedSteps = false
            finalDiceValues = [forced.0, forced.1]
            totalSteps = forced.0 + forced.1
        } else {
            isForcedSteps = false
            finalDiceValues = (0..<activeDiceCount).map { _ in Int.random(in: 1...6) }
            totalSteps = finalDiceValues.reduce(0, +)
        }

        syncDiceDisplay(finalDiceValues)
        let rolledDoubles = !isForcedSteps && finalDiceValues.count == 2 && (finalDiceValues[0] == finalDiceValues[1])
        let jailEscapedByRoll = rolledDoubles || (config.isRichmanFunHD && finalDiceValues.count == 1 && finalDiceValues[0] == 6) || (config.isRichmanFunHD && finalDiceValues.count == 3 && Set(finalDiceValues).count == 1)

        if handleJailAfterRoll(playerId: pid, rolledValues: finalDiceValues, escapedByRoll: jailEscapedByRoll) {
            return
        }

        if !config.isRichmanFunHD && rolledDoubles {
            consecutiveDoubles += 1
            if consecutiveDoubles >= 3 {
                sendToJail(playerId: pid, reason: LocalizedText("连续掷出 3 次豹子，去泡泡小憩所冷静一下！", "Rolled 3 doubles in a row — off to Bubble Jail!"))
                return
            }
            canRollAgain = true
        } else {
            consecutiveDoubles = 0
            canRollAgain = false
        }

        var stoppedEarly = false
        for step in 1...max(1, totalSteps) {
            let nextPos = (players[pid].position + 1) % BoardDefinition.tileCount
            players[pid].position = nextPos
            if nextPos == 0 && step < totalSteps {
                awardPassGo(playerId: pid, landedDirectly: false)
            }
            if config.isRichmanFunHD {
                _ = tryTransferBadSpiritOnPass(moverId: pid, at: nextPos)
            }
            if roadblocks.contains(nextPos) {
                roadblocks.remove(nextPos)
                stoppedEarly = true
                break
            }
        }
        let stoppedPos = players[pid].position
        if !stoppedEarly && stoppedPos == 0 {
            awardPassGo(playerId: pid, landedDirectly: true)
        }

        // Time Bomb & Roaming Spirit trigger ONLY when stopping on that exact tile!
        if timeBombs.contains(stoppedPos) {
            timeBombs.remove(stoppedPos)
            sendToClinic(playerId: pid)
            return
        }
        if config.isRichmanFunHD, let spirit = boardSpirits.removeValue(forKey: stoppedPos) {
            attachSpirit(spirit, to: pid)
        }

        resolveLanding(playerId: pid, diceTotal: totalSteps)
    }

    private func sendToClinic(playerId: Int) {
        players[playerId].position = 10
        players[playerId].clinicTurns = 2
        consecutiveDoubles = 0
        canRollAgain = false
        playEffect(.jailBoing)
        let msg = language == .zh
            ? "💥 砰！\(players[playerId].name) 踩中定时炸弹，被送往小镇诊所休养 2 回合！"
            : "💥 BOOM! \(players[playerId].name) hit a Time Bomb and rests 2 turns at Town Clinic!"
        appendSystemLog(msg)
        showToast("💥 → 🏥", emoji: "💣", accentHex: "#DC2626", tileId: 10)
        speakVoice(language == .zh ? "哎呀呀，炸弹好晕，去诊所休息一下！" : "Whoa! Bomb boom — off to the clinic!", persona: players[playerId].persona)
        phase = .postRoll
    }

    private func handleJailAfterRoll(playerId: Int, rolledValues: [Int], escapedByRoll: Bool) -> Bool {
        guard players[playerId].isInJail else { return false }
        let rollSummary = rolledValues.map(String.init).joined(separator: "+")
        let total = rolledValues.reduce(0, +)
        if escapedByRoll {
            players[playerId].isInJail = false
            players[playerId].jailTurns = 0
            canRollAgain = false
            consecutiveDoubles = 0
            let msg = language == .zh
                ? "🎉 \(players[playerId].name) 掷出好运点数 (\(rollSummary))，欢快逃出泡泡小憩所！"
                : "🎉 \(players[playerId].name) rolled lucky (\(rollSummary)) and escaped Bubble Jail!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🫧", accentHex: "#2BB88E", tileId: 10)
            return false
        } else {
            players[playerId].jailTurns += 1
            if players[playerId].jailTurns >= 3 {
                players[playerId].isInJail = false
                players[playerId].jailTurns = 0
                let fine = 50
                if players[playerId].cash >= fine {
                    players[playerId].cash -= fine
                    if config.freeParkingJackpot { freeParkingPot += fine }
                    let msg = language == .zh
                        ? "🫧 \(players[playerId].name) 第 3 回合缴 $50 离开泡泡屋并前进 \(total) 格。"
                        : "🫧 \(players[playerId].name) paid $50 on turn 3 in Bubble Jail and moves \(total)."
                    appendSystemLog(msg)
                    return false
                } else {
                    let debt = DebtObligation(
                        debtorId: playerId,
                        creditorId: nil,
                        amount: fine,
                        reason: LocalizedText("泡泡小憩所第 3 回合保释金", "Bubble Jail 3rd-turn bail"),
                        isRent: false,
                        tileId: 10
                    )
                    phase = .debtResolution(debt)
                    return true
                }
            } else {
                let msg = language == .zh
                    ? "🫧 \(players[playerId].name) 掷出 \(rollSummary)，仍在泡泡小憩所休息（第 \(players[playerId].jailTurns)/3 回合）。"
                    : "🫧 \(players[playerId].name) rolled \(rollSummary) and rests in Bubble Jail (\(players[playerId].jailTurns)/3)."
                appendSystemLog(msg)
                phase = .postRoll
                return true
            }
        }
    }

    private func awardPassGo(playerId: Int, landedDirectly: Bool) {
        let bonus = (landedDirectly && config.exactGoBonus) ? config.passGoSalary + 100 : config.passGoSalary
        players[playerId].cash += bonus
        playEffect(.coinChime)

        if config.isRichmanFunHD {
            let ticketGain = players[playerId].attachedSpirit?.kind == .blessing ? 40 : 20
            players[playerId].pointTickets += ticketGain
            let msg = language == .zh
                ? "🚩 \(players[playerId].name) 经过起点 +$\(bonus) 并领 +\(ticketGain) 点券！"
                : "🚩 \(players[playerId].name) passed START +$\(bonus) & +\(ticketGain) Tickets!"
            appendSystemLog(msg)
            showToast("+$\(bonus) · +\(ticketGain)🎫", emoji: "💰", accentHex: "#10B981", tileId: 0)
        } else {
            let msg = language == .zh
                ? "🚩 \(players[playerId].name) \(landedDirectly ? "精准落脚起点" : "经过起点")，领取 +$\(bonus)！"
                : "🚩 \(players[playerId].name) \(landedDirectly ? "landed on START" : "passed START") and earned +$\(bonus)!"
            appendSystemLog(msg)
            showToast("+$\(bonus)", emoji: "💰", accentHex: "#10B981", tileId: 0)
        }

        if config.strategyCardsEnabled {
            drawStrategyCard(for: playerId)
        }
    }

    public func sendToJail(playerId: Int, reason: LocalizedText) {
        players[playerId].position = 10
        players[playerId].isInJail = true
        players[playerId].jailTurns = 0
        consecutiveDoubles = 0
        canRollAgain = false
        playEffect(.jailBoing)
        let msg = "🫧 \(players[playerId].name): \(reason.text(language))"
        appendSystemLog(msg)
        showToast(reason.text(language), emoji: "🫧", accentHex: "#38BDF8", tileId: 10)
        phase = .postRoll
    }

    // MARK: - Tile Landing Resolution

    private func resolveLanding(playerId: Int, diceTotal: Int) {
        let pos = players[playerId].position
        let tile = BoardDefinition.tile(pos)

        let doubleTransit = pendingChanceDoubleTransitRent
        let utility10x = pendingChanceUtility10x
        pendingChanceDoubleTransitRent = false
        pendingChanceUtility10x = false

        // Richman 4 Fun HD Special Tile Overlays (Card Shop, Arcade Mini-Games, Town Bank)
        if config.isRichmanFunHD, let overlay = BoardDefinition.richmanOverlay(for: pos) {
            switch overlay {
            case .cardShop:
                playEffect(.cardWhoosh)
                let msg = language == .zh
                    ? "🏪 \(players[playerId].name) 走进了奇妙卡片屋！"
                    : "🏪 \(players[playerId].name) stepped into the Wonder Card Shop!"
                appendSystemLog(msg)
                phase = .cardShop
                return

            case .arcadeMiniGame:
                let game = MiniGameKind.allCases.randomElement() ?? .coinCatch
                playEffect(.buyStamp)
                let msg = language == .zh
                    ? "🕹️ \(players[playerId].name) 触发欢乐游乐场：【\(game.title.zh)】！"
                    : "🕹️ \(players[playerId].name) entered Arcade Mini-Game: \(game.title.en)!"
                appendSystemLog(msg)
                phase = .miniGame(game)
                return

            case .townBank:
                let bonus = Int(Double(players[playerId].bankDeposit) * 0.05)
                if bonus > 0 {
                    players[playerId].bankDeposit += bonus
                }
                playEffect(.coinChime)
                let msg = language == .zh
                    ? "🏦 \(players[playerId].name) 来到糖果小镇银行（存款额外红利 +$\(bonus)）！"
                    : "🏦 \(players[playerId].name) visited Candy Town Bank (bonus interest +$\(bonus))!"
                appendSystemLog(msg)
                phase = .bankCounter
                return
            }
        }

        switch tile.kind {
        case .go, .jail:
            finishLandingStep()

        case .freeParking:
            if config.freeParkingJackpot && freeParkingPot > 0 {
                let reward = freeParkingPot
                players[playerId].cash += reward
                freeParkingPot = 100
                playEffect(.coinChime)
                let msg = language == .zh
                    ? "⛲️ \(players[playerId].name) 来到阳光喷泉，抱走奖池 +$\(reward)！"
                    : "⛲️ \(players[playerId].name) won the Sunny Fountain pot of +$\(reward)!"
                appendSystemLog(msg)
                showToast("+$\(reward)", emoji: "⛲️", accentHex: "#10B981", tileId: 20)
            }
            if config.isRichmanFunHD {
                players[playerId].pointTickets += 25
            }
            if config.strategyCardsEnabled {
                drawStrategyCard(for: playerId)
            }
            finishLandingStep()

        case .goToJail:
            sendToJail(playerId: playerId, reason: LocalizedText("踩到迷路巡逻站，前往泡泡小憩所！", "Sent to Bubble Jail by Town Patrol!"))

        case .tax:
            if players[playerId].hasWealthProtection {
                playEffect(.shieldDing)
                let msg = language == .zh
                    ? "🧧 财神护体！\(players[playerId].name) 免缴【\(tile.name.zh)】！"
                    : "🧧 Wealth Spirit protected \(players[playerId].name) from \(tile.name.en)!"
                appendSystemLog(msg)
                showToast(msg, emoji: "🧧", accentHex: "#EF4444", tileId: pos)
                finishLandingStep()
            } else {
                let mult = players[playerId].attachedSpirit?.kind == .misfortune ? 2 : 1
                chargePlayer(
                    debtorId: playerId,
                    creditorId: nil,
                    amount: tile.taxAmount * mult,
                    reason: tile.name,
                    isRent: false,
                    tileId: pos
                )
            }

        case .chance:
            let card = popEventCard(deck: .chance)
            playEffect(.cardWhoosh)
            phase = .eventCardReveal(card)

        case .treasure:
            let card = popEventCard(deck: .treasure)
            playEffect(.cardWhoosh)
            phase = .eventCardReveal(card)

        case .property, .transit, .utility:
            if let existing = ownership[pos] {
                if existing.ownerId == playerId {
                    // Richman 4 Fun: Blessing Spirit gives FREE +1 upgrade when landing on own property!
                    if config.isRichmanFunHD, players[playerId].attachedSpirit?.kind == .blessing,
                       tile.kind == .property, !existing.isMortgaged, existing.houses < 5 {
                        var upgraded = existing
                        upgraded.houses += 1
                        if (upgraded.houses >= 5 || BoardDefinition.bigLot(for: pos) != nil) && upgraded.landmark == nil {
                            upgraded.landmark = .shoppingMall
                        }
                        setOwnershipSynced(for: pos, value: upgraded)
                        playEffect(.houseBuild)
                        let msg = language == .zh
                            ? "🍀 小福神显灵！免费帮 \(players[playerId].name) 升级了【\(tileDisplayTitle(for: pos))】！"
                            : "🍀 Blessing Spirit upgraded \(tileDisplayTitle(for: pos)) for FREE!"
                        appendSystemLog(msg)
                        showToast("🍀 +1🏠", emoji: "🍀", accentHex: "#10B981", tileId: pos)
                        finishLandingStep()
                    } else if config.isRichmanFunHD, !players[playerId].isAI, canBuildHouse(on: pos, by: playerId) {
                        // Authentic Richman 4 Fun HD UX: auto-pop upgrade / commercial building choice bubble!
                        phase = .landingOwnUpgrade(tileId: pos)
                    } else {
                        finishLandingStep()
                    }
                } else if existing.isMortgaged {
                    let msg = language == .zh
                        ? "\(tile.name.zh) 已抵押，\(players[playerId].name) 免费路过！"
                        : "\(tile.name.en) is mortgaged — free stroll for \(players[playerId].name)!"
                    appendSystemLog(msg)
                    finishLandingStep()
                } else {
                    // Land Spirit FREE takeover of rival unbuilt property!
                    if config.isRichmanFunHD, players[playerId].attachedSpirit?.kind == .land, existing.houses == 0 {
                        let prevOwnerName = players[existing.ownerId].name
                        setOwnershipSynced(for: pos, value: PropertyOwnership(ownerId: playerId, houses: 0, isMortgaged: false))
                        players[playerId].propertiesBought += 1
                        lastPurchasedTileId = pos
                        playEffect(.buyStamp)
                        let msg = language == .zh
                            ? "⛰️ 土地公显灵！帮 \(players[playerId].name) 免费收编了 \(prevOwnerName) 的【\(tileDisplayTitle(for: pos))】！"
                            : "⛰️ Land Spirit claimed \(prevOwnerName)'s \(tileDisplayTitle(for: pos)) for \(players[playerId].name) FREE!"
                        appendSystemLog(msg)
                        showToast("⛰️ FREE LAND!", emoji: "⛰️", accentHex: "#D97706", tileId: pos)
                        finishLandingStep()
                        return
                    }

                    // Buyout Ticket buff on unimproved rival property
                    let basePrice = effectivePurchasePrice(for: pos, buyerId: -1)
                    let buyoutPrice = Int(ceil(Double(basePrice) * 1.25))
                    if players[playerId].hasBuyoutBuff && existing.houses == 0 && players[playerId].cash >= buyoutPrice {
                        players[playerId].hasBuyoutBuff = false
                        players[playerId].cash -= buyoutPrice
                        players[existing.ownerId].cash += buyoutPrice
                        setOwnershipSynced(for: pos, value: PropertyOwnership(ownerId: playerId, houses: 0, isMortgaged: false))
                        players[playerId].propertiesBought += 1
                        lastPurchasedTileId = pos
                        playEffect(.buyStamp)
                        let msg = language == .zh
                            ? "🏷️ \(players[playerId].name) 使用购地特权卡，以 $\(buyoutPrice) 强购了 \(players[existing.ownerId].name) 的【\(tileDisplayTitle(for: pos))】！"
                            : "🏷️ \(players[playerId].name) used Buyout Ticket to acquire \(tileDisplayTitle(for: pos)) from \(players[existing.ownerId].name) for $\(buyoutPrice)!"
                        appendSystemLog(msg)
                        showToast(msg, emoji: "🏷️", accentHex: "#EAB308", tileId: pos)
                        finishLandingStep()
                        return
                    }

                    // Authentic Richman 4 Fun HD rule: an owner currently staying in a Hotel or resting in Clinic cannot collect rent!
                    if config.isRichmanFunHD && players.indices.contains(existing.ownerId) && (players[existing.ownerId].hotelStayTurns > 0 || players[existing.ownerId].clinicTurns > 0) {
                        let ownerName = players[existing.ownerId].name
                        let msg = language == .zh
                            ? "🏨 地主 \(ownerName) 正在住店/诊所休养，无法收取【\(tileDisplayTitle(for: pos))】的过路费！"
                            : "🏨 Owner \(ownerName) is away at a Hotel/Clinic — $0 rent at \(tileDisplayTitle(for: pos))!"
                        appendSystemLog(msg)
                        showToast(language == .zh ? "🏨 地主不在，免租！" : "🏨 Owner away · $0!", emoji: "🏨", accentHex: "#38BDF8", tileId: pos)
                        finishLandingStep()
                        return
                    }

                    // Authentic Richman 4 Fun HD 2-Tile Big Commercial Lot special rules!
                    let isBigLot = config.isRichmanFunHD && BoardDefinition.bigLot(for: pos) != nil
                    if isBigLot && existing.houses > 0 {
                        if existing.landmark == .researchLab {
                            let msg = language == .zh
                                ? "🔬 \(players[playerId].name) 路过【\(tileDisplayTitle(for: pos))】研究所，参观免费！"
                                : "🔬 \(players[playerId].name) visited \(tileDisplayTitle(for: pos)) Research Lab — free!"
                            appendSystemLog(msg)
                            showToast(language == .zh ? "🔬 研究所免收过路费" : "🔬 Lab · Free Visit", emoji: "🔬", accentHex: "#06B6D4", tileId: pos)
                            finishLandingStep()
                            return
                        }
                        if existing.landmark == .resortHotel || existing.landmark == .shoppingMall {
                            let lm = existing.landmark!
                            // Wealth Spirit or Rent Shield blocks the wheel fee!
                            if players[playerId].attachedSpirit?.kind == .wealth {
                                playEffect(.shieldDing)
                                let msg = language == .zh
                                    ? "🧧 小财神护体！\(players[playerId].name) 躲过了【\(tileDisplayTitle(for: pos))】的 1–6 转盘收费！"
                                    : "🧧 Wealth Spirit protected \(players[playerId].name) from \(tileDisplayTitle(for: pos))!"
                                appendSystemLog(msg)
                                showToast("🧧 $0!", emoji: "🧧", accentHex: "#EF4444", tileId: pos)
                                finishLandingStep()
                                return
                            }
                            if players[playerId].hasRentShield {
                                players[playerId].hasRentShield = false
                                playEffect(.shieldDing)
                                let msg = language == .zh
                                    ? "🛡️ \(players[playerId].name) 的免租护盾弹开了【\(tileDisplayTitle(for: pos))】的 1–6 转盘收费！"
                                    : "🛡️ \(players[playerId].name)'s Rent Shield blocked \(tileDisplayTitle(for: pos))!"
                                appendSystemLog(msg)
                                showToast("🛡️ $0!", emoji: "🛡️", accentHex: "#14B8A6", tileId: pos)
                                finishLandingStep()
                                return
                            }
                            let unit = commercialWheelUnitRate(
                                for: pos,
                                landmark: lm,
                                level: existing.houses,
                                ownerId: existing.ownerId,
                                visitorId: playerId
                            )
                            let wheel = CommercialWheelState(
                                tileId: pos,
                                visitorId: playerId,
                                ownerId: existing.ownerId,
                                landmark: lm,
                                level: existing.houses,
                                unitAmount: unit,
                                diceTotal: diceTotal
                            )
                            phase = .commercialWheel(wheel)
                            playEffect(.gavelTap)
                            return
                        }
                    }

                    let chain = connectedStreetChain(for: pos)
                    var rent = calculateRent(
                        for: pos,
                        diceTotal: diceTotal,
                        forceDoubleTransit: doubleTransit,
                        forceUtility10x: utility10x
                    )

                    // Wealth Spirit blocks 100% of rent paid!
                    if players[playerId].attachedSpirit?.kind == .wealth {
                        playEffect(.shieldDing)
                        let msg = language == .zh
                            ? "🧧 大财神附身显灵！\(players[playerId].name) 免缴【\(tileDisplayTitle(for: pos))】$\(rent) 过路费！"
                            : "🧧 Wealth God waived $\(rent) rent for \(players[playerId].name)!"
                        appendSystemLog(msg)
                        showToast("🧧 财神免租!", emoji: "🧧", accentHex: "#EF4444", tileId: pos)
                        showSpiritNotice(
                            spirit: .wealth,
                            playerName: players[playerId].name,
                            headline: language == .zh ? "大财神显灵！免缴 $\(rent) 过路费！" : "Wealth God waived $\(rent) rent!",
                            subline: tileDisplayTitle(for: pos),
                            turnsLeft: players[playerId].attachedSpirit?.remainingTurns ?? 1
                        )
                        finishLandingStep()
                        return
                    }

                    // Misfortune God doubles rent paid; Broke Imp adds +25%!
                    if players[playerId].attachedSpirit?.kind == .misfortune {
                        rent *= 2
                        showSpiritNotice(
                            spirit: .misfortune,
                            playerName: players[playerId].name,
                            headline: language == .zh ? "大衰神作祟！过路费翻倍至 $\(rent)！" : "Misfortune God DOUBLED rent to $\(rent)!",
                            subline: language == .zh ? "快用送神卡，或路过对手把衰神甩给TA！" : "Use Banish Card or pass a rival to dump it!",
                            turnsLeft: players[playerId].attachedSpirit?.remainingTurns ?? 1
                        )
                    } else if players[playerId].attachedSpirit?.kind == .broke {
                        rent = Int(ceil(Double(rent) * 1.25))
                    }

                    if players[playerId].hasRentShield {
                        players[playerId].hasRentShield = false
                        playEffect(.shieldDing)
                        let msg = language == .zh
                            ? "🛡️ \(players[playerId].name) 的免租护盾弹开了【\(tileDisplayTitle(for: pos))】的 $\(rent) 租金！"
                            : "🛡️ \(players[playerId].name)'s Rent Shield blocked $\(rent) rent at \(tileDisplayTitle(for: pos))!"
                        appendSystemLog(msg)
                        showToast(msg, emoji: "🛡️", accentHex: "#14B8A6", tileId: pos)
                        finishLandingStep()
                    } else {
                        let reason: LocalizedText
                        if config.isRichmanFunHD && chain.count > 1 {
                            let chainNamesZh = chain.map { BoardDefinition.tile($0).shortName.zh }.joined(separator: "+")
                            let chainNamesEn = chain.map { BoardDefinition.tile($0).shortName.en }.joined(separator: "+")
                            reason = LocalizedText("🔗 同街区连片×\(chain.count)（\(chainNamesZh)）合并租金", "🔗 Street Chain ×\(chain.count) (\(chainNamesEn))")
                            showToast(language == .zh ? "🔗 连片×\(chain.count) 合并收租 $\(rent)!" : "🔗 Chain ×\(chain.count) $\(rent)!", emoji: "🔗", accentHex: "#F59E0B", tileId: pos)
                        } else {
                            reason = LocalizedText("\(tileDisplayTitle(for: pos)) 租金", "Rent at \(tileDisplayTitle(for: pos))")
                        }
                        chargePlayer(
                            debtorId: playerId,
                            creditorId: existing.ownerId,
                            amount: rent,
                            reason: reason,
                            isRent: true,
                            tileId: pos
                        )
                    }
                }
            } else {
                // Land Spirit FREE claim on unowned property!
                if config.isRichmanFunHD, players[playerId].attachedSpirit?.kind == .land {
                    setOwnershipSynced(for: pos, value: PropertyOwnership(ownerId: playerId))
                    players[playerId].propertiesBought += 1
                    lastPurchasedTileId = pos
                    playEffect(.buyStamp)
                    let msg = language == .zh
                        ? "⛰️ 土地公显灵！免费把【\(tileDisplayTitle(for: pos))】送给了 \(players[playerId].name)！"
                        : "⛰️ Land Spirit gifted \(tileDisplayTitle(for: pos)) to \(players[playerId].name) FREE!"
                    appendSystemLog(msg)
                    showToast("⛰️ FREE!", emoji: "⛰️", accentHex: "#D97706", tileId: pos)
                    finishLandingStep()
                    return
                }
                phase = .landingBuyOrAuction(tileId: pos)
            }
        }
    }

    // MARK: - 2-Tile Commercial 1–6 Spin Wheel (Resort Hotel Stay & Shopping Mall Spree)

    public func startAnimatedCommercialWheelSpin() {
        guard case .commercialWheel(var wheel) = phase, !wheel.isSpinning, wheel.spunValue == nil else { return }
        wheel.isSpinning = true
        phase = .commercialWheel(wheel)
        playEffect(.diceClatter)

        let finalRoll = Int.random(in: 1...6)
        let speed = max(0.5, aiSpeedMultiplier)

        animationTask?.cancel()
        animationTask = Task { [weak self] in
            guard let self else { return }
            let ticks = 12
            let tickNs = UInt64(68_000_000 / speed)
            for i in 0..<ticks {
                if Task.isCancelled { return }
                var w = wheel
                w.isSpinning = true
                w.spunValue = ((i % 6) + 1)
                self.phase = .commercialWheel(w)
                try? await Task.sleep(nanoseconds: tickNs)
            }
            if Task.isCancelled { return }
            var landed = wheel
            landed.isSpinning = false
            landed.spunValue = finalRoll
            self.phase = .commercialWheel(landed)
            self.playEffect(.hotelFanfare)

            try? await Task.sleep(nanoseconds: UInt64(820_000_000 / speed))
            if Task.isCancelled { return }
            self.confirmCommercialWheelResult()
        }
    }

    /// Synchronous deterministic 1–6 wheel spin (used by XCTests & fast headless simulations).
    @discardableResult
    public func spinCommercialWheel(forcedRoll: Int? = nil) -> Int {
        guard case .commercialWheel(var wheel) = phase else { return 0 }
        let roll = max(1, min(6, forcedRoll ?? Int.random(in: 1...6)))
        wheel.isSpinning = false
        wheel.spunValue = roll
        phase = .commercialWheel(wheel)
        confirmCommercialWheelResult()
        return roll
    }

    public func confirmCommercialWheelResult() {
        guard case .commercialWheel(let wheel) = phase else { return }
        let rolled = max(1, min(6, wheel.spunValue ?? Int.random(in: 1...6)))
        let total = wheel.unitAmount * rolled
        let title = tileDisplayTitle(for: wheel.tileId)
        let visitorName = players[wheel.visitorId].name

        if wheel.landmark == .resortHotel {
            players[wheel.visitorId].hotelStayTurns = rolled
            players[wheel.visitorId].hotelStayTileId = wheel.tileId
            canRollAgain = false
            let msg = language == .zh
                ? "🏨 旅馆 1–6 转盘转出【\(rolled) 天】！\(visitorName) 强制入住【\(title)】\(rolled) 回合，支付房费 $\(wheel.unitAmount)×\(rolled) = $\(total)！"
                : "🏨 Hotel 1–6 Wheel rolled \(rolled) days! \(visitorName) stays \(rolled) turns at \(title) and pays $\(wheel.unitAmount)×\(rolled) = $\(total)!"
            appendSystemLog(msg)
            showToast(language == .zh ? "🏨 住店 \(rolled) 天 · -$\(total)" : "🏨 Stay \(rolled)d · -$\(total)", emoji: "🏨", accentHex: "#E11D48", tileId: wheel.tileId)
            chargePlayer(
                debtorId: wheel.visitorId,
                creditorId: wheel.ownerId,
                amount: total,
                reason: LocalizedText("\(title) 住店 \(rolled) 天房费", "\(title) \(rolled)-day hotel stay"),
                isRent: true,
                tileId: wheel.tileId
            )
        } else {
            let msg = language == .zh
                ? "🏬 购物中心 1–6 转盘转出【\(rolled) 倍】！\(visitorName) 在【\(title)】狂买消费 $\(wheel.unitAmount)×\(rolled) = $\(total)！"
                : "🏬 Mall 1–6 Wheel rolled \(rolled)×! \(visitorName) spent $\(wheel.unitAmount)×\(rolled) = $\(total) at \(title)!"
            appendSystemLog(msg)
            showToast(language == .zh ? "🏬 狂买 \(rolled)× · -$\(total)" : "🏬 Spree \(rolled)× · -$\(total)", emoji: "🏬", accentHex: "#F59E0B", tileId: wheel.tileId)
            chargePlayer(
                debtorId: wheel.visitorId,
                creditorId: wheel.ownerId,
                amount: total,
                reason: LocalizedText("\(title) 购物 \(rolled) 倍消费", "\(title) \(rolled)× shopping spree"),
                isRent: true,
                tileId: wheel.tileId
            )
        }
    }

    private func finishLandingStep() {
        if checkVictoryIfNeeded() { return }
        if canRollAgain && !players[currentPlayerIndex].isInJail && players[currentPlayerIndex].clinicTurns == 0 && players[currentPlayerIndex].hotelStayTurns == 0 && !players[currentPlayerIndex].isBankrupt {
            phase = .preRoll
        } else {
            phase = .postRoll
        }
    }

    // MARK: - 2-Tile Big Commercial Lot Helpers & Buying Properties

    public func tileDisplayTitle(for tileId: Int) -> String {
        if config.isRichmanFunHD, let big = BoardDefinition.bigLot(for: tileId) {
            return big.name.text(language)
        }
        return BoardDefinition.displayFullName(for: BoardDefinition.tile(tileId), mode: config.gameMode, lang: language)
    }

    public func setOwnershipSynced(for tileId: Int, value: PropertyOwnership?) {
        let linked = BoardDefinition.linkedTileIds(for: tileId, mode: config.gameMode)
        for tid in linked {
            if let value {
                ownership[tid] = value
            } else {
                ownership.removeValue(forKey: tid)
            }
        }
    }

    public func effectivePurchasePrice(for tileId: Int, buyerId: Int) -> Int {
        let base: Int
        if config.isRichmanFunHD, let big = BoardDefinition.bigLot(for: tileId) {
            base = big.price
        } else {
            base = BoardDefinition.tile(tileId).price
        }
        if config.isRichmanFunHD, players.indices.contains(buyerId) {
            if players[buyerId].attachedSpirit?.kind == .wealth {
                return 0 // 大财神附身买单免费购地!
            }
            if players[buyerId].hasBuyoutBuff {
                return max(10, base / 2)
            }
            if players[buyerId].attachedSpirit?.kind == .misfortune {
                return Int((Double(base) * 1.5 / 10.0).rounded()) * 10 // 大衰神捣乱多花 50%!
            }
            return base
        }
        if players.indices.contains(buyerId), players[buyerId].hasBuyoutBuff {
            return max(10, base / 2)
        }
        return base
    }

    /// Progressive upgrade cost in Richman 4 Fun HD (scales cleanly by current building level Lv.0→Lv.5,
    /// with Wealth God making upgrades FREE and Misfortune God adding +50%!).
    public func effectiveBuildCost(for tileId: Int, fromLevel: Int? = nil, builderId: Int? = nil) -> Int {
        let base: Int
        if config.isRichmanFunHD, let big = BoardDefinition.bigLot(for: tileId) {
            base = big.buildCost
        } else {
            base = BoardDefinition.tile(tileId).houseCost
        }
        guard config.isRichmanFunHD else { return base }
        let lv = max(0, min(4, fromLevel ?? (ownership[tileId]?.houses ?? 0)))
        let multipliers: [Double] = [1.0, 1.5, 2.0, 2.6, 3.2]
        let scaled = Double(base) * multipliers[lv]
        let normal = max(10, Int((scaled / 10.0).rounded()) * 10)
        if let bid = builderId, players.indices.contains(bid) {
            if players[bid].attachedSpirit?.kind == .wealth {
                return 0 // 大财神买单免费升级建房!
            }
            if players[bid].attachedSpirit?.kind == .misfortune {
                return Int((Double(normal) * 1.5 / 10.0).rounded()) * 10
            }
        }
        return normal
    }

    public func buyCurrentProperty() {
        guard case .landingBuyOrAuction(let tileId) = phase else { return }
        let pid = currentPlayerIndex
        let tile = BoardDefinition.tile(tileId)
        let cost = effectivePurchasePrice(for: tileId, buyerId: pid)
        guard ownership[tileId] == nil, players[pid].cash >= cost else {
            playEffect(.softError)
            return
        }

        let paidByWealthGod = config.isRichmanFunHD && players[pid].attachedSpirit?.kind == .wealth && cost == 0
        let usedDiscount = !paidByWealthGod && players[pid].hasBuyoutBuff
        if !paidByWealthGod {
            players[pid].hasBuyoutBuff = false
        }
        players[pid].cash -= cost
        players[pid].propertiesBought += 1
        setOwnershipSynced(for: tileId, value: PropertyOwnership(ownerId: pid))
        lastPurchasedTileId = tileId

        playEffect(.buyStamp)
        let title = tileDisplayTitle(for: tileId)
        let discountTag = paidByWealthGod
            ? (language == .zh ? "（🧧 大财神买单免费！）" : " (🧧 FREE via Wealth God!)")
            : (usedDiscount ? (language == .zh ? "（5折特权！）" : " (50% off!)") : "")
        let isBig = config.isRichmanFunHD && BoardDefinition.bigLot(for: tileId) != nil
        let msg = language == .zh
            ? "\(isBig ? "🏗️" : "🏡") \(players[pid].name) 以 $\(cost) 买下【\(title)】\(discountTag)！"
            : "\(isBig ? "🏗️" : "🏡") \(players[pid].name) bought \(title) for $\(cost)\(discountTag)!"
        appendSystemLog(msg)
        showToast(paidByWealthGod ? (language == .zh ? "🧧 财神免费买下【\(title)】!" : "🧧 Wealth God FREE \(title)!") : (language == .zh ? "✅ 已买下【\(title)】!" : "✅ Bought \(title)!"), emoji: paidByWealthGod ? "🧧" : (isBig ? "🏗️" : tile.emoji), accentHex: players[pid].persona.accentHex, tileId: tileId)
        speakVoice(paidByWealthGod ? (language == .zh ? "谢谢大财神请客，免费买下\(title)！" : "Thanks Wealth God! Got \(title) for free!") : (language == .zh ? "买下\(title)啦！" : "Bought \(title)!"), persona: players[pid].persona)
        finishLandingStep()
    }

    /// Richman 4 Fun HD fast decline without forcing a slow 4-player auction.
    public func skipBuyingCurrentProperty() {
        guard case .landingBuyOrAuction = phase else { return }
        playEffect(.popTap)
        finishLandingStep()
    }

    /// Richman 4 Fun HD quick upgrade directly from the auto-popup landing bubble.
    public func upgradeCurrentProperty(preferredLandmark: CommercialLandmark? = nil) {
        let tid: Int
        switch phase {
        case .landingOwnUpgrade(let t), .landmarkChoice(let t):
            tid = t
        default:
            return
        }
        _ = buildHouse(on: tid, by: currentPlayerIndex, preferredLandmark: preferredLandmark)
        finishLandingStep()
    }

    public func skipOwnUpgrade() {
        if case .landingOwnUpgrade = phase {
            playEffect(.popTap)
            finishLandingStep()
        } else if case .landmarkChoice = phase {
            playEffect(.popTap)
            finishLandingStep()
        }
    }

    public func startAuctionForCurrentProperty() {
        guard case .landingBuyOrAuction(let tileId) = phase else { return }
        let activeIds = activePlayers.map(\.id)
        guard !activeIds.isEmpty else {
            finishLandingStep()
            return
        }
        var ordered = activeIds
        if let startIdx = ordered.firstIndex(of: currentPlayerIndex) {
            ordered = Array(ordered[startIdx...]) + Array(ordered[..<startIdx])
        }
        auction = AuctionState(
            tileId: tileId,
            currentBid: 0,
            highestBidderId: nil,
            activeBidderIds: ordered,
            currentTurnIndex: 0
        )
        phase = .auction
        playEffect(.gavelTap)
        let tileName = tileDisplayTitle(for: tileId)
        appendSystemLog(language == .zh ? "🔨 【\(tileName)】开启全镇公开拍卖！" : "🔨 Public Auction started for \(tileName)!")
    }

    @discardableResult
    public func placeAuctionBid(amount: Int, by playerId: Int) -> Bool {
        guard phase == .auction, var auc = auction, auc.currentBidderId == playerId else { return false }
        let minNext = max(10, auc.currentBid + 10)
        guard amount >= minNext, players[playerId].cash >= amount else {
            playEffect(.softError)
            return false
        }

        auc.currentBid = amount
        auc.highestBidderId = playerId
        auc.currentTurnIndex = (auc.currentTurnIndex + 1) % auc.activeBidderIds.count
        auction = auc
        playEffect(.gavelTap)

        if auc.activeBidderIds.count == 1 {
            finalizeAuction()
        }
        return true
    }

    public func passAuction(by playerId: Int) {
        guard phase == .auction, var auc = auction, auc.currentBidderId == playerId else { return }
        auc.activeBidderIds.removeAll { $0 == playerId }

        if auc.activeBidderIds.isEmpty {
            auction = auc
            finalizeAuction()
            return
        }

        auc.currentTurnIndex = auc.currentTurnIndex % auc.activeBidderIds.count
        auction = auc
        playEffect(.popTap)

        if auc.activeBidderIds.count == 1, let sole = auc.activeBidderIds.first, auc.highestBidderId == sole {
            finalizeAuction()
        }
    }

    private func finalizeAuction() {
        guard let auc = auction else {
            finishLandingStep()
            return
        }
        let title = tileDisplayTitle(for: auc.tileId)
        if let winnerId = auc.highestBidderId, auc.currentBid > 0, players[winnerId].cash >= auc.currentBid {
            players[winnerId].cash -= auc.currentBid
            players[winnerId].propertiesBought += 1
            setOwnershipSynced(for: auc.tileId, value: PropertyOwnership(ownerId: winnerId))
            lastPurchasedTileId = auc.tileId
            playEffect(.buyStamp)
            let msg = language == .zh
                ? "🔨 成交！\(players[winnerId].name) 以 $\(auc.currentBid) 拍下【\(title)】！"
                : "🔨 Sold! \(players[winnerId].name) won \(title) for $\(auc.currentBid)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🔨", accentHex: players[winnerId].persona.accentHex, tileId: auc.tileId)
        } else {
            let msg = language == .zh
                ? "🔨 【\(title)】流拍，继续归小镇银行所有。"
                : "🔨 No bids — \(title) stays with the Bank."
            appendSystemLog(msg)
        }
        auction = nil
        finishLandingStep()
    }

    // MARK: - Event Cards (Chance / Treasure)

    private func popEventCard(deck: EventDeckKind) -> EventCard {
        switch deck {
        case .chance:
            if chanceQueue.isEmpty { chanceQueue = BoardDefinition.chanceDeck.shuffled() }
            return chanceQueue.removeFirst()
        case .treasure:
            if treasureQueue.isEmpty { treasureQueue = BoardDefinition.treasureDeck.shuffled() }
            return treasureQueue.removeFirst()
        }
    }

    public func confirmEventCard() {
        guard case .eventCardReveal(let card) = phase else { return }
        let pid = currentPlayerIndex
        let pName = players[pid].name
        appendSystemLog("\(card.emoji) \(pName): \(card.title.text(language))")

        switch card.effect {
        case .gainCash(let amount):
            players[pid].cash += amount
            playEffect(.coinChime)
            showToast("+$\(amount)", emoji: card.emoji, accentHex: "#10B981", tileId: players[pid].position)
            finishLandingStep()

        case .payCash(let amount):
            chargePlayer(debtorId: pid, creditorId: nil, amount: amount, reason: card.title, isRent: false, tileId: players[pid].position)

        case .advanceToTile(let targetTile, let collectGo):
            let oldPos = players[pid].position
            if collectGo && (targetTile <= oldPos) {
                awardPassGo(playerId: pid, landedDirectly: targetTile == 0)
            }
            players[pid].position = targetTile
            playEffect(.pawnHop)
            resolveLanding(playerId: pid, diceTotal: dice.0 + dice.1)

        case .moveRelative(let delta):
            let newPos = ((players[pid].position + delta) % BoardDefinition.tileCount + BoardDefinition.tileCount) % BoardDefinition.tileCount
            players[pid].position = newPos
            playEffect(.pawnHop)
            resolveLanding(playerId: pid, diceTotal: dice.0 + dice.1)

        case .advanceNearestTransit(let doubleRent):
            let cur = players[pid].position
            let transits = BoardDefinition.transitTileIds
            let nextT = transits.first(where: { $0 > cur }) ?? transits.first ?? 5
            if nextT < cur { awardPassGo(playerId: pid, landedDirectly: false) }
            players[pid].position = nextT
            pendingChanceDoubleTransitRent = doubleRent
            playEffect(.pawnHop)
            resolveLanding(playerId: pid, diceTotal: dice.0 + dice.1)

        case .advanceNearestUtility:
            let cur = players[pid].position
            let utils = BoardDefinition.utilityTileIds
            let nextU = utils.first(where: { $0 > cur }) ?? utils.first ?? 12
            if nextU < cur { awardPassGo(playerId: pid, landedDirectly: false) }
            players[pid].position = nextU
            pendingChanceUtility10x = true
            playEffect(.pawnHop)
            resolveLanding(playerId: pid, diceTotal: dice.0 + dice.1)

        case .collectFromEachPlayer(let amount):
            var totalGain = 0
            for other in activePlayers where other.id != pid {
                let paid = min(players[other.id].cash, amount)
                players[other.id].cash -= paid
                totalGain += paid
            }
            players[pid].cash += totalGain
            playEffect(.coinChime)
            showToast("+$\(totalGain)", emoji: card.emoji, accentHex: "#10B981")
            finishLandingStep()

        case .payEachPlayer(let amount):
            let others = activePlayers.filter { $0.id != pid }
            let total = amount * others.count
            if players[pid].cash >= total {
                players[pid].cash -= total
                for other in others { players[other.id].cash += amount }
                playEffect(.coinChime)
                finishLandingStep()
            } else {
                chargePlayer(debtorId: pid, creditorId: nil, amount: total, reason: card.title, isRent: false, tileId: players[pid].position)
            }

        case .repairBuildings(let perHouse, let perHotel):
            var total = 0
            for prop in ownership.values where prop.ownerId == pid {
                if prop.hasHotel { total += perHotel }
                else { total += prop.houses * perHouse }
            }
            if total == 0 {
                finishLandingStep()
            } else {
                chargePlayer(debtorId: pid, creditorId: nil, amount: total, reason: card.title, isRent: false, tileId: players[pid].position)
            }

        case .goToJail:
            sendToJail(playerId: pid, reason: card.title)

        case .getOutOfJailFree:
            players[pid].jailFreeCards += 1
            playEffect(.cardWhoosh)
            showToast(card.title.text(language), emoji: "🎟️", accentHex: "#2BB88E")
            finishLandingStep()

        case .drawStrategyCard:
            if config.strategyCardsEnabled {
                drawStrategyCard(for: pid)
            } else {
                players[pid].cash += 100
                playEffect(.coinChime)
            }
            finishLandingStep()
        }
    }

    // MARK: - Payment, Auto-Bank Cover, Debt Resolution, and Bankruptcy

    private func chargePlayer(debtorId: Int, creditorId: Int?, amount: Int, reason: LocalizedText, isRent: Bool, tileId: Int?) {
        guard amount > 0 else {
            finishLandingStep()
            return
        }

        // In Richman Fun HD mode, bank deposit auto-covers cash shortfalls before entering debt liquidation
        if config.isRichmanFunHD && players[debtorId].cash < amount && players[debtorId].bankDeposit > 0 {
            let needed = amount - players[debtorId].cash
            let pulled = min(needed, players[debtorId].bankDeposit)
            players[debtorId].bankDeposit -= pulled
            players[debtorId].cash += pulled
        }

        if players[debtorId].cash >= amount {
            players[debtorId].cash -= amount
            if let cid = creditorId {
                players[cid].cash += amount
                if isRent {
                    players[cid].rentCollectedTotal += amount
                    players[debtorId].rentPaidTotal += amount
                }
                let msg = language == .zh
                    ? "💸 \(players[debtorId].name) 向 \(players[cid].name) 支付 $\(amount)（\(reason.zh)）"
                    : "💸 \(players[debtorId].name) paid $\(amount) to \(players[cid].name) (\(reason.en))"
                appendSystemLog(msg)
                showToast("-$\(amount)", emoji: "💸", accentHex: "#F95A5A", tileId: tileId)
            } else {
                if config.freeParkingJackpot { freeParkingPot += amount }
                let msg = language == .zh
                    ? "🧾 \(players[debtorId].name) 缴纳 $\(amount)（\(reason.zh)）"
                    : "🧾 \(players[debtorId].name) paid $\(amount) (\(reason.en))"
                appendSystemLog(msg)
                showToast("-$\(amount)", emoji: "🧾", accentHex: "#F97316", tileId: tileId)
            }
            playEffect(.coinChime)
            finishLandingStep()
        } else {
            let debt = DebtObligation(debtorId: debtorId, creditorId: creditorId, amount: amount, reason: reason, isRent: isRent, tileId: tileId)
            phase = .debtResolution(debt)
            playEffect(.softError)
            let msg = language == .zh
                ? "⚠️ \(players[debtorId].name) 现金不足！需筹集 $\(amount)（当前 $\(players[debtorId].cash)）"
                : "⚠️ \(players[debtorId].name) needs $\(amount) (has $\(players[debtorId].cash))!"
            appendSystemLog(msg)
        }
    }

    public func settlePendingDebtIfPossible() {
        guard case .debtResolution(let debt) = phase else { return }
        guard players[debt.debtorId].cash >= debt.amount else {
            playEffect(.softError)
            return
        }
        chargePlayer(
            debtorId: debt.debtorId,
            creditorId: debt.creditorId,
            amount: debt.amount,
            reason: debt.reason,
            isRent: debt.isRent,
            tileId: debt.tileId
        )
    }

    /// Fair forced-liquidation / auction reserve value for a property (handles 2-tile Big Commercial Lots atomically).
    public func propertyLiquidationValue(for tileId: Int) -> Int {
        guard let prop = ownership[tileId] else { return 0 }
        let baseLand: Int
        if config.isRichmanFunHD, let big = BoardDefinition.bigLot(for: tileId) {
            baseLand = big.price
        } else {
            baseLand = BoardDefinition.tile(tileId).price
        }
        var investedBuildings = 0
        if prop.houses > 0 {
            for lv in 0..<prop.houses {
                investedBuildings += effectiveBuildCost(for: tileId, fromLevel: lv)
            }
        }
        let raw = Int((Double(baseLand) * 0.75 + Double(investedBuildings) * 0.60).rounded())
        return max(40, (raw / 10) * 10)
    }

    /// Unique owned property anchors (de-duplicating 2-tile Big Commercial Lots to their primaryTileId).
    public func uniqueOwnedPropertyIds(for playerId: Int) -> [Int] {
        var seen = Set<Int>()
        var result: [Int] = []
        for tid in ownedTileIds(for: playerId) {
            let anchor = (config.isRichmanFunHD ? BoardDefinition.bigLot(for: tid)?.primaryTileId : nil) ?? tid
            if seen.insert(anchor).inserted {
                result.append(anchor)
            }
        }
        return result
    }

    /// Authentic Richman 4 Fun HD forced land auction/liquidation when a player lacks cash:
    /// Solvent rivals can win the property at auction price; otherwise the Bank reclaims it as gray unowned land at 75% valuation.
    @discardableResult
    public func liquidateOrAuctionPropertyForDebt(tileId: Int, by playerId: Int) -> Int {
        guard let prop = ownership[tileId], prop.ownerId == playerId else {
            playEffect(.softError)
            return 0
        }
        let anchor = (config.isRichmanFunHD ? BoardDefinition.bigLot(for: tileId)?.primaryTileId : nil) ?? tileId
        let reserve = propertyLiquidationValue(for: anchor)
        let title = tileDisplayTitle(for: anchor)

        // Check if any solvent rival (other than debtor) wants to buy this property at auction!
        let auctionBidPrice = max(reserve, Int((Double(reserve) * 1.05 / 10.0).rounded()) * 10)
        let buyerCandidate = activePlayers
            .filter { $0.id != playerId && $0.cash >= auctionBidPrice + 150 }
            .max(by: { $0.cash < $1.cash })

        if let winner = buyerCandidate {
            players[winner.id].cash -= auctionBidPrice
            players[playerId].cash += auctionBidPrice
            var transferred = prop
            transferred.ownerId = winner.id
            transferred.isMortgaged = false
            setOwnershipSynced(for: anchor, value: transferred)
            lastPurchasedTileId = anchor
            playEffect(.gavelTap)
            let msg = language == .zh
                ? "🔨 法拍成交！\(winner.name) 以 $\(auctionBidPrice) 拍下 \(players[playerId].name) 的【\(title)】抵债！"
                : "🔨 Forced Auction! \(winner.name) bought \(players[playerId].name)'s \(title) for $\(auctionBidPrice)!"
            appendSystemLog(msg)
            showToast(language == .zh ? "🔨 法拍 +$\(auctionBidPrice)!" : "🔨 Auction +$\(auctionBidPrice)!", emoji: "🔨", accentHex: "#F59E0B", tileId: anchor)
            if case .debtResolution(let debt) = phase, debt.debtorId == playerId, players[playerId].cash >= debt.amount {
                settlePendingDebtIfPossible()
            }
            return auctionBidPrice
        } else {
            // Bank reclaims property to neutral gray unowned land and pays reserve cash to debtor
            setOwnershipSynced(for: anchor, value: nil)
            players[playerId].cash += reserve
            playEffect(.coinChime)
            let msg = language == .zh
                ? "🏚️ \(players[playerId].name) 强制变卖【\(title)】回笼 +$\(reserve)（地块变回灰色空地）"
                : "🏚️ \(players[playerId].name) liquidated \(title) for +$\(reserve) (returned to unowned gray land)"
            appendSystemLog(msg)
            showToast(language == .zh ? "🏚️ 变卖 +$\(reserve)" : "🏚️ Sold +$\(reserve)", emoji: "🏚️", accentHex: "#F97316", tileId: anchor)
            if case .debtResolution(let debt) = phase, debt.debtorId == playerId, players[playerId].cash >= debt.amount {
                settlePendingDebtIfPossible()
            }
            return reserve
        }
    }

    public func declareBankruptcy() {
        guard case .debtResolution(let debt) = phase else { return }
        let debtorId = debt.debtorId
        let debtorName = players[debtorId].name

        // Liquidate stocks and remaining deposits
        for idx in stocks.indices {
            let sh = stocks[idx].shares(for: debtorId)
            if sh > 0 {
                players[debtorId].cash += sh * stocks[idx].price
                stocks[idx].holdings[debtorId] = 0
            }
        }
        players[debtorId].cash += players[debtorId].bankDeposit
        players[debtorId].bankDeposit = 0

        if config.isRichmanFunHD {
            // In Richman 4 Fun HD, remaining properties are liquidated/returned to gray unowned land before bankruptcy settlement
            for anchor in uniqueOwnedPropertyIds(for: debtorId) {
                let val = propertyLiquidationValue(for: anchor)
                players[debtorId].cash += val
                setOwnershipSynced(for: anchor, value: nil)
            }
        } else {
            for (tileId, prop) in ownership where prop.ownerId == debtorId && prop.houses > 0 {
                let refund = prop.houses * (BoardDefinition.tile(tileId).houseCost / 2)
                players[debtorId].cash += refund
                ownership[tileId]?.houses = 0
                ownership[tileId]?.landmark = nil
            }
        }

        let remainingCash = max(0, players[debtorId].cash)
        players[debtorId].cash = 0
        players[debtorId].isBankrupt = true
        players[debtorId].isInJail = false
        players[debtorId].clinicTurns = 0
        players[debtorId].hotelStayTurns = 0
        players[debtorId].hotelStayTileId = nil
        players[debtorId].attachedSpirit = nil
        canRollAgain = false

        if let creditorId = debt.creditorId, players.indices.contains(creditorId), !players[creditorId].isBankrupt {
            players[creditorId].cash += remainingCash
            players[creditorId].jailFreeCards += players[debtorId].jailFreeCards
            for card in players[debtorId].strategyCards where players[creditorId].strategyCards.count < maxHandSize {
                players[creditorId].strategyCards.append(card)
            }
            if !config.isRichmanFunHD {
                for tileId in ownedTileIds(for: debtorId) {
                    ownership[tileId]?.ownerId = creditorId
                    ownership[tileId]?.houses = 0
                    ownership[tileId]?.landmark = nil
                }
            }
            let msg = language == .zh
                ? "💔 \(debtorName) 资产耗尽正式破产淘汰！余款 $\(remainingCash) 赔付给 \(players[creditorId].name)！"
                : "💔 \(debtorName) went bankrupt and is eliminated! Remaining $\(remainingCash) paid to \(players[creditorId].name)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "💔", accentHex: "#EF4444")
        } else {
            for tileId in ownedTileIds(for: debtorId) {
                ownership.removeValue(forKey: tileId)
            }
            let msg = language == .zh
                ? "💔 \(debtorName) 宣布破产淘汰，名下地产已全部归还变回空地！"
                : "💔 \(debtorName) went bankrupt! Properties returned to the Bank!"
            appendSystemLog(msg)
            showToast(msg, emoji: "💔", accentHex: "#EF4444")
        }

        players[debtorId].jailFreeCards = 0
        players[debtorId].strategyCards = []
        playEffect(.jailBoing)

        if !checkVictoryIfNeeded() {
            advanceToNextTurn()
        }
    }

    // MARK: - Building, Commercial Landmarks, Selling & Mortgaging

    public func canBuildHouse(on tileId: Int, by playerId: Int) -> Bool {
        let tile = BoardDefinition.tile(tileId)
        guard tile.kind == .property, let group = tile.colorGroup else { return false }
        guard let prop = ownership[tileId], prop.ownerId == playerId, !prop.isMortgaged else { return false }
        guard prop.houses < 5 else { return false }

        if config.isRichmanFunHD {
            // Authentic Richman 4 Fun HD rule: can ONLY upgrade ONCE when visiting/standing on your own property!
            guard !upgradedThisTurn else { return false }
            guard players.indices.contains(playerId) else { return false }
            let standingLinked = BoardDefinition.linkedTileIds(for: players[playerId].position, mode: .richmanFunHD)
            guard standingLinked.contains(tileId) else { return false }
        } else {
            guard ownsFullColorSet(group, playerId: playerId) else { return false }
            let groupIds = BoardDefinition.tileIds(in: group)
            guard groupIds.allSatisfy({ ownership[$0]?.isMortgaged == false }) else { return false }
            let minHouses = groupIds.compactMap { ownership[$0]?.houses }.min() ?? 0
            guard prop.houses == minHouses else { return false }
        }

        if prop.houses == 4 {
            guard remainingBankHotels > 0 else { return false }
        } else {
            guard remainingBankHouses > 0 else { return false }
        }

        return players[playerId].cash >= effectiveBuildCost(for: tileId, builderId: playerId)
    }

    @discardableResult
    public func buildHouse(on tileId: Int, by playerId: Int, preferredLandmark: CommercialLandmark? = nil) -> Bool {
        guard canBuildHouse(on: tileId, by: playerId) else {
            playEffect(.softError)
            return false
        }
        let tile = BoardDefinition.tile(tileId)
        let cost = effectiveBuildCost(for: tileId, builderId: playerId)
        let paidByWealthGod = config.isRichmanFunHD && players[playerId].attachedSpirit?.kind == .wealth && cost == 0
        players[playerId].cash -= cost
        if config.isRichmanFunHD {
            upgradedThisTurn = true
        }
        let isBigLot = config.isRichmanFunHD && BoardDefinition.bigLot(for: tileId) != nil
        var updated = ownership[tileId] ?? PropertyOwnership(ownerId: playerId)
        updated.houses += 1
        let newCount = updated.houses

        if isBigLot {
            let lm = preferredLandmark ?? updated.landmark ?? .shoppingMall
            updated.landmark = lm
            setOwnershipSynced(for: tileId, value: updated)
            if lm == .researchLab {
                players[playerId].pointTickets += 20
            }
            playEffect(newCount >= 5 ? .hotelFanfare : .houseBuild)
            let title = tileDisplayTitle(for: tileId)
            let msg = language == .zh
                ? "\(lm.emoji) \(players[playerId].name) 花 $\(cost) 在大型用地【\(title)】建成 Lv.\(newCount) \(lm.title.zh)！"
                : "\(lm.emoji) \(players[playerId].name) spent $\(cost) to build Lv.\(newCount) \(lm.title.en) on \(title)!"
            appendSystemLog(msg)
            showToast("\(lm.emoji) Lv.\(newCount) \(lm.title.text(language))!", emoji: lm.emoji, accentHex: players[playerId].persona.accentHex, tileId: tileId)
        } else if newCount >= 5 {
            if config.isRichmanFunHD {
                let lm = preferredLandmark ?? .shoppingMall
                updated.landmark = lm
                setOwnershipSynced(for: tileId, value: updated)
                if lm == .researchLab {
                    players[playerId].pointTickets += 20
                }
                playEffect(.hotelFanfare)
                let msg = language == .zh
                    ? "\(lm.emoji) \(players[playerId].name) 花 $\(cost) 在【\(tile.name.zh)】落成了【\(lm.title.zh)】！"
                    : "\(lm.emoji) \(players[playerId].name) spent $\(cost) to open \(lm.title.en) on \(tile.name.en)!"
                appendSystemLog(msg)
                showToast(msg, emoji: lm.emoji, accentHex: "#F95A5A", tileId: tileId)
            } else {
                setOwnershipSynced(for: tileId, value: updated)
                playEffect(.hotelFanfare)
                let msg = language == .zh
                    ? "🏨 \(players[playerId].name) 在【\(tile.name.zh)】落成了豪华大酒店！"
                    : "🏨 \(players[playerId].name) built a Grand Hotel on \(tile.name.en)!"
                appendSystemLog(msg)
                showToast(msg, emoji: "🏨", accentHex: "#F95A5A", tileId: tileId)
            }
        } else {
            setOwnershipSynced(for: tileId, value: updated)
            playEffect(.houseBuild)
            let freeTag = paidByWealthGod ? (language == .zh ? "（🧧 大财神免单！）" : " (🧧 FREE via Wealth God!)") : ""
            let msg = language == .zh
                ? "🏠 \(players[playerId].name) 花 $\(cost) 将【\(tile.name.zh)】升级到了 Lv.\(newCount) 建筑\(freeTag)！"
                : "🏠 \(players[playerId].name) spent $\(cost) to upgrade \(tile.name.en) to Lv.\(newCount)\(freeTag)!"
            appendSystemLog(msg)
            if paidByWealthGod {
                showToast(language == .zh ? "🧧 财神免费升级 Lv.\(newCount)!" : "🧧 Wealth God FREE Lv.\(newCount)!", emoji: "🧧", accentHex: "#EF4444", tileId: tileId)
            }
        }
        return true
    }

    public func canSellHouse(on tileId: Int, by playerId: Int) -> Bool {
        let tile = BoardDefinition.tile(tileId)
        guard tile.kind == .property, let group = tile.colorGroup else { return false }
        guard let prop = ownership[tileId], prop.ownerId == playerId, prop.houses > 0 else { return false }
        if !config.isRichmanFunHD {
            let groupIds = BoardDefinition.tileIds(in: group)
            let maxHouses = groupIds.compactMap { ownership[$0]?.houses }.max() ?? 0
            return prop.houses == maxHouses
        }
        return true
    }

    @discardableResult
    public func sellHouse(on tileId: Int, by playerId: Int) -> Bool {
        guard canSellHouse(on: tileId, by: playerId) else {
            playEffect(.softError)
            return false
        }
        let curHouses = ownership[tileId]?.houses ?? 1
        let refund = effectiveBuildCost(for: tileId, fromLevel: max(0, curHouses - 1)) / 2
        if var updated = ownership[tileId] {
            updated.houses -= 1
            let isBigLot = config.isRichmanFunHD && BoardDefinition.bigLot(for: tileId) != nil
            if updated.houses == 0 || (!isBigLot && updated.houses < 5) {
                updated.landmark = nil
            }
            setOwnershipSynced(for: tileId, value: updated)
        }
        players[playerId].cash += refund
        playEffect(.coinChime)
        let title = tileDisplayTitle(for: tileId)
        let msg = language == .zh
            ? "🔨 \(players[playerId].name) 拆售【\(title)】建筑，回笼 +$\(refund)"
            : "🔨 \(players[playerId].name) sold a building on \(title) for +$\(refund)"
        appendSystemLog(msg)
        return true
    }

    public func canMortgage(tileId: Int, by playerId: Int) -> Bool {
        guard let prop = ownership[tileId], prop.ownerId == playerId, !prop.isMortgaged else { return false }
        if prop.houses > 0 { return false }
        if !config.isRichmanFunHD, let group = BoardDefinition.tile(tileId).colorGroup {
            let groupIds = BoardDefinition.tileIds(in: group)
            if groupIds.contains(where: { (ownership[$0]?.houses ?? 0) > 0 }) { return false }
        }
        return true
    }

    @discardableResult
    public func mortgageProperty(tileId: Int, by playerId: Int) -> Bool {
        guard canMortgage(tileId: tileId, by: playerId) else {
            playEffect(.softError)
            return false
        }
        let tile = BoardDefinition.tile(tileId)
        if var updated = ownership[tileId] {
            updated.isMortgaged = true
            setOwnershipSynced(for: tileId, value: updated)
        }
        players[playerId].cash += tile.mortgageValue
        playEffect(.coinChime)
        let title = tileDisplayTitle(for: tileId)
        let msg = language == .zh
            ? "🏦 \(players[playerId].name) 抵押了【\(title)】，获得 +$\(tile.mortgageValue)"
            : "🏦 \(players[playerId].name) mortgaged \(title) for +$\(tile.mortgageValue)"
        appendSystemLog(msg)
        return true
    }

    public func canUnmortgage(tileId: Int, by playerId: Int) -> Bool {
        guard let prop = ownership[tileId], prop.ownerId == playerId, prop.isMortgaged else { return false }
        let tile = BoardDefinition.tile(tileId)
        return players[playerId].cash >= tile.unmortgageCost
    }

    @discardableResult
    public func unmortgageProperty(tileId: Int, by playerId: Int) -> Bool {
        guard canUnmortgage(tileId: tileId, by: playerId) else {
            playEffect(.softError)
            return false
        }
        let tile = BoardDefinition.tile(tileId)
        players[playerId].cash -= tile.unmortgageCost
        if var updated = ownership[tileId] {
            updated.isMortgaged = false
            setOwnershipSynced(for: tileId, value: updated)
        }
        playEffect(.buyStamp)
        let title = tileDisplayTitle(for: tileId)
        let msg = language == .zh
            ? "✨ \(players[playerId].name) 以 $\(tile.unmortgageCost) 赎回了【\(title)】！"
            : "✨ \(players[playerId].name) unmortgaged \(title) for $\(tile.unmortgageCost)!"
        appendSystemLog(msg)
        return true
    }

    // MARK: - Free-Form Trading

    public func isTileTradeable(_ tileId: Int, ownerId: Int) -> Bool {
        guard let prop = ownership[tileId], prop.ownerId == ownerId else { return false }
        if prop.houses > 0 { return false }
        if !config.isRichmanFunHD, let group = BoardDefinition.tile(tileId).colorGroup {
            let groupIds = BoardDefinition.tileIds(in: group)
            if groupIds.contains(where: { (ownership[$0]?.houses ?? 0) > 0 }) { return false }
        }
        return true
    }

    public func validateTrade(_ proposal: TradeProposal) -> Bool {
        guard !proposal.isEmpty,
              proposal.fromPlayerId != proposal.toPlayerId,
              players.indices.contains(proposal.fromPlayerId),
              players.indices.contains(proposal.toPlayerId) else { return false }

        let fromP = players[proposal.fromPlayerId]
        let toP = players[proposal.toPlayerId]
        guard !fromP.isBankrupt && !toP.isBankrupt else { return false }
        guard proposal.offeredCash >= 0 && proposal.requestedCash >= 0 else { return false }
        guard fromP.cash >= proposal.offeredCash && toP.cash >= proposal.requestedCash else { return false }
        guard fromP.jailFreeCards >= proposal.offeredJailCards && toP.jailFreeCards >= proposal.requestedJailCards else { return false }

        for tid in proposal.offeredTileIds {
            if !isTileTradeable(tid, ownerId: proposal.fromPlayerId) { return false }
        }
        for tid in proposal.requestedTileIds {
            if !isTileTradeable(tid, ownerId: proposal.toPlayerId) { return false }
        }
        for cid in proposal.offeredCardIds {
            if !fromP.strategyCards.contains(where: { $0.id == cid }) { return false }
        }
        for cid in proposal.requestedCardIds {
            if !toP.strategyCards.contains(where: { $0.id == cid }) { return false }
        }
        return true
    }

    @discardableResult
    public func executeTrade(_ proposal: TradeProposal) -> Bool {
        guard validateTrade(proposal) else {
            playEffect(.softError)
            return false
        }

        let a = proposal.fromPlayerId
        let b = proposal.toPlayerId

        players[a].cash = players[a].cash - proposal.offeredCash + proposal.requestedCash
        players[b].cash = players[b].cash - proposal.requestedCash + proposal.offeredCash

        players[a].jailFreeCards = players[a].jailFreeCards - proposal.offeredJailCards + proposal.requestedJailCards
        players[b].jailFreeCards = players[b].jailFreeCards - proposal.requestedJailCards + proposal.offeredJailCards

        for tid in proposal.offeredTileIds {
            if var prop = ownership[tid] { prop.ownerId = b; setOwnershipSynced(for: tid, value: prop) }
        }
        for tid in proposal.requestedTileIds {
            if var prop = ownership[tid] { prop.ownerId = a; setOwnershipSynced(for: tid, value: prop) }
        }

        let movedToB = players[a].strategyCards.filter { proposal.offeredCardIds.contains($0.id) }
        let movedToA = players[b].strategyCards.filter { proposal.requestedCardIds.contains($0.id) }
        players[a].strategyCards.removeAll { proposal.offeredCardIds.contains($0.id) }
        players[b].strategyCards.removeAll { proposal.requestedCardIds.contains($0.id) }
        for c in movedToB where players[b].strategyCards.count < maxHandSize { players[b].strategyCards.append(c) }
        for c in movedToA where players[a].strategyCards.count < maxHandSize { players[a].strategyCards.append(c) }

        playEffect(.buyStamp)
        appendSystemLog(describeTradeSummary(proposal))
        showToast(language == .zh ? "🤝 交易达成！" : "🤝 Deal Sealed!", emoji: "🤝", accentHex: "#2BB88E")
        return true
    }

    public func describeTradeSummary(_ p: TradeProposal) -> String {
        let fromName = players[p.fromPlayerId].name
        let toName = players[p.toPlayerId].name
        let giveNames = p.offeredTileIds.map { BoardDefinition.tile($0).shortName.text(language) }
        let getNames = p.requestedTileIds.map { BoardDefinition.tile($0).shortName.text(language) }
        var giveParts = giveNames
        if p.offeredCash > 0 { giveParts.append("$\(p.offeredCash)") }
        if p.offeredJailCards > 0 { giveParts.append("🎟️×\(p.offeredJailCards)") }
        if !p.offeredCardIds.isEmpty { giveParts.append("🎴×\(p.offeredCardIds.count)") }

        var getParts = getNames
        if p.requestedCash > 0 { getParts.append("$\(p.requestedCash)") }
        if p.requestedJailCards > 0 { getParts.append("🎟️×\(p.requestedJailCards)") }
        if !p.requestedCardIds.isEmpty { getParts.append("🎴×\(p.requestedCardIds.count)") }

        let giveStr = giveParts.isEmpty ? "-" : giveParts.joined(separator: "+")
        let getStr = getParts.isEmpty ? "-" : getParts.joined(separator: "+")

        return language == .zh
            ? "🤝 成交！\(fromName)（\(giveStr)）⇄ \(toName)（\(getStr)）"
            : "🤝 Deal! \(fromName) (\(giveStr)) ⇄ \(toName) (\(getStr))"
    }

    // MARK: - End Turn & Victory

    public func endTurn() {
        guard phase == .postRoll else { return }
        if players[currentPlayerIndex].fortuneSpriteTurns > 0 {
            players[currentPlayerIndex].fortuneSpriteTurns -= 1
        }
        if var sp = players[currentPlayerIndex].attachedSpirit {
            sp.remainingTurns -= 1
            players[currentPlayerIndex].attachedSpirit = sp.remainingTurns > 0 ? sp : nil
        }
        advanceToNextTurn()
    }

    private func advanceToNextTurn() {
        if checkVictoryIfNeeded() { return }

        consecutiveDoubles = 0
        canRollAgain = false
        usedStrategyCardThisTurn = false
        upgradedThisTurn = false

        let count = players.count
        var nextIdx = (currentPlayerIndex + 1) % count
        var wrapped = nextIdx <= currentPlayerIndex

        for _ in 0..<count {
            if !players[nextIdx].isBankrupt { break }
            nextIdx = (nextIdx + 1) % count
            if nextIdx == 0 { wrapped = true }
        }

        if wrapped {
            roundNumber += 1
            if config.isRichmanFunHD {
                tickStockMarket()
                moveAndReplenishBoardSpirits()
            }
            if let limit = config.turnLimit, roundNumber > limit {
                if let leader = activePlayers.max(by: { netWorth(of: $0.id) < netWorth(of: $1.id) }) {
                    phase = .gameOver(winnerId: leader.id)
                    playEffect(.victoryFanfare)
                    return
                }
            }
        }

        currentPlayerIndex = nextIdx
        refreshIdleDicePreview(for: nextIdx)

        if config.fastPassAndPlayBanner && humanPlayersCount >= 2 && !players[nextIdx].isAI {
            phase = .passDevice(nextPlayerId: nextIdx)
        } else {
            phase = .preRoll
        }
    }

    @discardableResult
    public func checkVictoryIfNeeded() -> Bool {
        let alive = activePlayers
        if alive.count == 1, let winner = alive.first {
            phase = .gameOver(winnerId: winner.id)
            playEffect(.victoryFanfare)
            let msg = language == .zh
                ? "👑 \(winner.name) 称霸骰子小镇，荣登大富翁总冠军！"
                : "👑 \(winner.name) conquered DiceTown and won the Tycoon Crown!"
            appendSystemLog(msg)
            speakVoice(language == .zh ? "耶！我是骰子小镇首富！" : "Hooray! I won DiceTown!", persona: winner.persona)
            return true
        }
        return false
    }
}
