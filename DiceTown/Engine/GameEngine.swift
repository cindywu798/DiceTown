import Foundation
import SwiftUI

/// Core authoritative state machine for DiceTown (Classic 40-tile Monopoly + optional Richman Strategy Cards).
@MainActor
public final class GameEngine: ObservableObject {

    // MARK: - Published State

    @Published public var language: AppLanguage = .zh
    @Published public var soundEnabled: Bool = true
    @Published public var hapticsEnabled: Bool = true
    @Published public var config: GameConfig = GameConfig()

    @Published public var phase: TurnPhase = .lobby
    @Published public var players: [PlayerState] = []
    @Published public var currentPlayerIndex: Int = 0
    @Published public var roundNumber: Int = 1

    @Published public var ownership: [Int: PropertyOwnership] = [:]
    @Published public var roadblocks: Set<Int> = []
    @Published public var freeParkingPot: Int = 100

    @Published public var dice: (Int, Int) = (3, 4)
    @Published public var isDiceRolling: Bool = false
    @Published public var consecutiveDoubles: Int = 0
    @Published public var canRollAgain: Bool = false
    @Published public var usedStrategyCardThisTurn: Bool = false

    @Published public var auction: AuctionState? = nil
    @Published public var pendingChanceDoubleTransitRent: Bool = false
    @Published public var pendingChanceUtility10x: Bool = false

    @Published public var feed: [DiplomacyMessage] = []
    @Published public var activeToast: FloatingToast? = nil
    @Published public var selectedTileId: Int? = nil

    // Spectator / AI pacing
    @Published public var isAIPaused: Bool = false
    @Published public var aiSpeedMultiplier: Double = 1.0

    // Internal shuffled decks
    private var chanceQueue: [EventCard] = []
    private var treasureQueue: [EventCard] = []
    private var toastTask: Task<Void, Never>? = nil
    private var animationTask: Task<Void, Never>? = nil

    // MARK: - Lobby Seat Setup Helpers

    public static func defaultSeats(for preset: MatchPreset, language: AppLanguage) -> [SeatSetup] {
        switch preset {
        case .soloVs3AI:
            return [
                SeatSetup(id: 0, name: language == .zh ? "你（柴犬船长）" : "You (Shiba)", control: .human, persona: .shiba, difficulty: .tactician),
                SeatSetup(id: 1, name: AIPersona.mochi.defaultName.text(language), control: .localAI, persona: .mochi, difficulty: .tactician),
                SeatSetup(id: 2, name: AIPersona.bunny.defaultName.text(language), control: .localAI, persona: .bunny, difficulty: .tactician),
                SeatSetup(id: 3, name: AIPersona.fox.defaultName.text(language), control: .localAI, persona: .fox, difficulty: .master)
            ]
        case .quickDuel:
            return [
                SeatSetup(id: 0, name: language == .zh ? "你（柴犬船长）" : "You (Shiba)", control: .human, persona: .shiba, difficulty: .tactician),
                SeatSetup(id: 1, name: AIPersona.panda.defaultName.text(language), control: .localAI, persona: .panda, difficulty: .tactician),
                SeatSetup(id: 2, name: AIPersona.duck.defaultName.text(language), control: .localAI, persona: .duck, difficulty: .tactician)
            ]
        case .passAndPlay:
            return [
                SeatSetup(id: 0, name: language == .zh ? "玩家 1 · 柴犬" : "Player 1 · Shiba", control: .human, persona: .shiba),
                SeatSetup(id: 1, name: language == .zh ? "玩家 2 · 糯米猫" : "Player 2 · Mochi", control: .human, persona: .mochi),
                SeatSetup(id: 2, name: language == .zh ? "玩家 3 · 蜜糖兔" : "Player 3 · Bunny", control: .human, persona: .bunny),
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

    public func netWorth(of playerId: Int) -> Int {
        guard players.indices.contains(playerId) else { return 0 }
        let player = players[playerId]
        if player.isBankrupt { return 0 }
        var total = player.cash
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
        var total = players[playerId].cash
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

    public func calculateRent(for tileId: Int, diceTotal: Int, forceDoubleTransit: Bool = false, forceUtility10x: Bool = false) -> Int {
        guard let prop = ownership[tileId], !prop.isMortgaged else { return 0 }
        let tile = BoardDefinition.tile(tileId)
        let ownerId = prop.ownerId
        var baseRent = 0

        switch tile.kind {
        case .property:
            if prop.houses == 0 {
                baseRent = tile.rents.first ?? 0
                if let group = tile.colorGroup, ownsFullColorSet(group, playerId: ownerId) {
                    baseRent *= 2
                }
            } else {
                let idx = min(prop.houses, tile.rents.count - 1)
                baseRent = tile.rents[idx]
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

        if players.indices.contains(ownerId), players[ownerId].fortuneSpriteTurns > 0, baseRent > 0 {
            baseRent = Int(ceil(Double(baseRent) * 1.5))
        }
        return baseRent
    }

    // MARK: - Match Lifecycle

    public func startMatch(seats: [SeatSetup], config: GameConfig? = nil) {
        animationTask?.cancel()
        toastTask?.cancel()

        if let cfg = config {
            self.config = cfg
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
            if self.config.strategyCardsEnabled {
                p.strategyCards = [
                    StrategyCardInstance(kind: randomStarterCard(index: idx * 2)),
                    StrategyCardInstance(kind: randomStarterCard(index: idx * 2 + 1))
                ]
            }
            return p
        }

        self.currentPlayerIndex = 0
        self.roundNumber = 1
        self.ownership = [:]
        self.roadblocks = []
        self.freeParkingPot = self.config.freeParkingJackpot ? 100 : 0
        self.dice = (3, 4)
        self.isDiceRolling = false
        self.consecutiveDoubles = 0
        self.canRollAgain = false
        self.usedStrategyCardThisTurn = false
        self.auction = nil
        self.pendingChanceDoubleTransitRent = false
        self.pendingChanceUtility10x = false
        self.selectedTileId = nil
        self.isAIPaused = false
        self.feed = []

        self.chanceQueue = BoardDefinition.chanceDeck.shuffled()
        self.treasureQueue = BoardDefinition.treasureDeck.shuffled()

        let modeDesc = self.config.strategyCardsEnabled
            ? LocalizedText("经典地产 + 策略道具卡模式开局！祝各位小镇大亨好运！", "Classic Monopoly + Strategy Cards match started! Good luck, tycoons!")
            : LocalizedText("经典 40 格地产大富翁模式开局！祝各位小镇大亨好运！", "Pure Classic 40-tile Monopoly match started! Good luck, tycoons!")
        appendSystemLog(modeDesc.text(language))

        self.phase = .preRoll
        playEffect(.buyStamp)
    }

    public func returnToLobby() {
        animationTask?.cancel()
        toastTask?.cancel()
        phase = .lobby
        auction = nil
        selectedTileId = nil
        isDiceRolling = false
    }

    private func randomStarterCard(index: Int) -> StrategyCardKind {
        let starterPool: [StrategyCardKind] = [.remoteDice, .rentShield, .roadblock, .buyoutCard, .fortuneSprite, .stayCard, .equalizeWealth]
        return starterPool.randomElement() ?? starterPool[index % starterPool.count]
    }

    public func drawStrategyCard(for playerId: Int, forcedKind: StrategyCardKind? = nil) {
        guard config.strategyCardsEnabled, players.indices.contains(playerId) else { return }
        guard players[playerId].strategyCards.count < 5 else { return }
        let kind = forcedKind ?? StrategyCardKind.allCases.randomElement() ?? .remoteDice
        players[playerId].strategyCards.append(StrategyCardInstance(kind: kind))
        playEffect(.cardWhoosh)
        let msg = language == .zh
            ? "\(players[playerId].name) 获得道具卡【\(kind.title.zh)】\(kind.emoji)"
            : "\(players[playerId].name) drew [\(kind.title.en)] \(kind.emoji)"
        appendSystemLog(msg)
    }

    // MARK: - Audio / Toast Helpers

    public func playEffect(_ effect: DiceTownSoundEffect) {
        SoundEngine.shared.play(effect, enabled: soundEnabled)
        if hapticsEnabled {
            HapticsManager.shared.trigger(for: effect)
        }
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

    // MARK: - Strategy Card Execution (Richman Mode)

    @discardableResult
    public func playStrategyCard(
        cardId: UUID,
        by playerId: Int,
        remoteTotal: Int? = nil,
        roadblockTileId: Int? = nil,
        targetPlayerId: Int? = nil
    ) -> Bool {
        guard config.strategyCardsEnabled, players.indices.contains(playerId) else { return false }
        guard let idx = players[playerId].strategyCards.firstIndex(where: { $0.id == cardId }) else { return false }
        let card = players[playerId].strategyCards[idx]

        // Reactive Rent Shield is also allowed during debtResolution when it's a rent debt!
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

        guard playerId == currentPlayerIndex, phase == .preRoll, !usedStrategyCardThisTurn else {
            playEffect(.softError)
            return false
        }

        switch card.kind {
        case .remoteDice:
            let steps = max(1, min(12, remoteTotal ?? 6))
            players[playerId].pendingRemoteRoll = steps
            let msg = language == .zh
                ? "🎯 \(players[playerId].name) 使用【遥控骰子】，锁定步数为 \(steps)！"
                : "🎯 \(players[playerId].name) set Remote Dice to exact \(steps)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🎯", accentHex: card.kind.accentHex)

        case .roadblock:
            let targetTile: Int
            if let explicit = roadblockTileId, explicit >= 0, explicit < BoardDefinition.tileCount {
                targetTile = explicit
            } else {
                targetTile = (players[playerId].position + 4) % BoardDefinition.tileCount
            }
            roadblocks.insert(targetTile)
            let tileName = BoardDefinition.tile(targetTile).name.text(language)
            let msg = language == .zh
                ? "🚧 \(players[playerId].name) 在【\(tileName)】放下了路障！"
                : "🚧 \(players[playerId].name) placed a Roadblock on \(tileName)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🚧", accentHex: card.kind.accentHex, tileId: targetTile)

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
            for aid in activeIds {
                players[aid].cash = split
            }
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
                ? "🏷️ \(players[playerId].name) 启用【闪购特权卡】：空地 5 折，或 1.25 倍收购对手空地！"
                : "🏷️ \(players[playerId].name) armed a Buyout Ticket (50% off unowned or 1.25× rival buyout)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🏷️", accentHex: card.kind.accentHex)

        case .fortuneSprite:
            players[playerId].fortuneSpriteTurns += 2
            let msg = language == .zh
                ? "🧧 财神降临 \(players[playerId].name)！未来 2 回合收租 +50% 且免税！"
                : "🧧 Fortune Sprite blessed \(players[playerId].name) for 2 turns (+50% rent & tax immunity)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🧧", accentHex: card.kind.accentHex)
        }

        players[playerId].strategyCards.remove(at: idx)
        players[playerId].cardsPlayed += 1
        usedStrategyCardThisTurn = true
        playEffect(.cardWhoosh)
        return true
    }

    // MARK: - Rolling Dice & Animated Movement

    /// Smoothly tumbles the 3D dice and hops the player's pawn tile-by-tile on iPad/iPhone.
    public func startAnimatedRoll() {
        guard phase == .preRoll else { return }
        let pid = currentPlayerIndex

        // Stay-Put Card check!
        if players[pid].frozenStayTurns > 0 {
            players[pid].frozenStayTurns -= 1
            let tileName = BoardDefinition.tile(players[pid].position).name.text(language)
            let msg = language == .zh
                ? "🐌 \(players[pid].name) 受原地停留卡影响，停留在【\(tileName)】！"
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

        let finalDice: (Int, Int)
        let isRemote: Bool
        if let target = remoteTarget {
            isRemote = true
            let d1 = max(1, min(6, target / 2))
            let d2 = max(1, min(6, target - d1))
            finalDice = (d1, d2)
        } else {
            isRemote = false
            finalDice = (Int.random(in: 1...6), Int.random(in: 1...6))
        }

        animationTask?.cancel()
        animationTask = Task { [weak self] in
            guard let self else { return }
            let tumbleFrames = isRemote ? 4 : 8
            let frameNs = UInt64(58_000_000 / speed)
            for _ in 0..<tumbleFrames {
                self.dice = (Int.random(in: 1...6), Int.random(in: 1...6))
                try? await Task.sleep(nanoseconds: frameNs)
                if Task.isCancelled { return }
            }
            self.dice = finalDice
            self.isDiceRolling = false

            let totalSteps = isRemote ? (remoteTarget ?? (finalDice.0 + finalDice.1)) : (finalDice.0 + finalDice.1)
            let rolledDoubles = !isRemote && (finalDice.0 == finalDice.1)

            if self.handleJailAfterRoll(playerId: pid, d1: finalDice.0, d2: finalDice.1, rolledDoubles: rolledDoubles) {
                return
            }

            if rolledDoubles {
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
            let hopNs = UInt64(135_000_000 / speed)
            var stoppedByRoadblock = false

            for step in 1...max(1, totalSteps) {
                let nextPos = (self.players[pid].position + 1) % BoardDefinition.tileCount
                self.players[pid].position = nextPos
                self.playEffect(.pawnHop)

                if nextPos == 0 && step < totalSteps {
                    self.awardPassGo(playerId: pid, landedDirectly: false)
                }

                if self.roadblocks.contains(nextPos) {
                    self.roadblocks.remove(nextPos)
                    stoppedByRoadblock = true
                    let tileName = BoardDefinition.tile(nextPos).name.text(language)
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

            if !stoppedByRoadblock && self.players[pid].position == 0 {
                self.awardPassGo(playerId: pid, landedDirectly: true)
            }

            self.resolveLanding(playerId: pid, diceTotal: totalSteps)
        }
    }

    /// Synchronous deterministic roll & move (ideal for XCTest and fast simulation).
    public func rollAndMoveInstant(forcedDice: (Int, Int)? = nil) {
        guard phase == .preRoll else { return }
        let pid = currentPlayerIndex

        if players[pid].frozenStayTurns > 0 {
            players[pid].frozenStayTurns -= 1
            resolveLanding(playerId: pid, diceTotal: 0)
            return
        }

        let remoteTarget = players[pid].pendingRemoteRoll
        players[pid].pendingRemoteRoll = nil

        let finalDice: (Int, Int)
        let isRemote: Bool
        if let target = remoteTarget {
            isRemote = true
            let d1 = max(1, min(6, target / 2))
            let d2 = max(1, min(6, target - d1))
            finalDice = (d1, d2)
        } else if let forced = forcedDice {
            isRemote = false
            finalDice = forced
        } else {
            isRemote = false
            finalDice = (Int.random(in: 1...6), Int.random(in: 1...6))
        }

        dice = finalDice
        let totalSteps = isRemote ? (remoteTarget ?? (finalDice.0 + finalDice.1)) : (finalDice.0 + finalDice.1)
        let rolledDoubles = !isRemote && (finalDice.0 == finalDice.1)

        if handleJailAfterRoll(playerId: pid, d1: finalDice.0, d2: finalDice.1, rolledDoubles: rolledDoubles) {
            return
        }

        if rolledDoubles {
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

        var stoppedByRoadblock = false
        for step in 1...max(1, totalSteps) {
            let nextPos = (players[pid].position + 1) % BoardDefinition.tileCount
            players[pid].position = nextPos
            if nextPos == 0 && step < totalSteps {
                awardPassGo(playerId: pid, landedDirectly: false)
            }
            if roadblocks.contains(nextPos) {
                roadblocks.remove(nextPos)
                stoppedByRoadblock = true
                break
            }
        }
        if !stoppedByRoadblock && players[pid].position == 0 {
            awardPassGo(playerId: pid, landedDirectly: true)
        }

        resolveLanding(playerId: pid, diceTotal: totalSteps)
    }

    /// Returns `true` if turn ended immediately inside Jail (did not roll doubles on turns 1–2).
    private func handleJailAfterRoll(playerId: Int, d1: Int, d2: Int, rolledDoubles: Bool) -> Bool {
        guard players[playerId].isInJail else { return false }
        if rolledDoubles {
            players[playerId].isInJail = false
            players[playerId].jailTurns = 0
            canRollAgain = false // Escaping via doubles does NOT grant an extra turn
            consecutiveDoubles = 0
            let msg = language == .zh
                ? "🎉 \(players[playerId].name) 掷出豹子 (\(d1)+\(d2))，欢快逃出泡泡小憩所！"
                : "🎉 \(players[playerId].name) rolled doubles (\(d1)+\(d2)) and escaped Bubble Jail!"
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
                        ? "🫧 \(players[playerId].name) 第 3 回合缴 $50 离开泡泡屋并前进 \(d1 + d2) 格。"
                        : "🫧 \(players[playerId].name) paid $50 on turn 3 in Bubble Jail and moves \(d1 + d2)."
                    appendSystemLog(msg)
                    return false
                } else {
                    // Must raise $50 or go bankrupt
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
                    ? "🫧 \(players[playerId].name) 掷出 \(d1)+\(d2)，仍在泡泡小憩所休息（第 \(players[playerId].jailTurns)/3 回合）。"
                    : "🫧 \(players[playerId].name) rolled \(d1)+\(d2) and rests in Bubble Jail (\(players[playerId].jailTurns)/3)."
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
        let msg = language == .zh
            ? "🚩 \(players[playerId].name) \(landedDirectly ? "精准落脚起点" : "经过起点")，领取 +$\(bonus)！"
            : "🚩 \(players[playerId].name) \(landedDirectly ? "landed on START" : "passed START") and earned +$\(bonus)!"
        appendSystemLog(msg)
        showToast("+$\(bonus)", emoji: "💰", accentHex: "#10B981", tileId: 0)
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
            if config.strategyCardsEnabled {
                drawStrategyCard(for: playerId)
            }
            finishLandingStep()

        case .goToJail:
            sendToJail(playerId: playerId, reason: LocalizedText("踩到迷路巡逻站，前往泡泡小憩所！", "Sent to Bubble Jail by Town Patrol!"))

        case .tax:
            if players[playerId].fortuneSpriteTurns > 0 {
                playEffect(.shieldDing)
                let msg = language == .zh
                    ? "🧧 财神护体！\(players[playerId].name) 免缴【\(tile.name.zh)】！"
                    : "🧧 Fortune Sprite protected \(players[playerId].name) from \(tile.name.en)!"
                appendSystemLog(msg)
                showToast(msg, emoji: "🧧", accentHex: "#EF4444", tileId: pos)
                finishLandingStep()
            } else {
                chargePlayer(
                    debtorId: playerId,
                    creditorId: nil,
                    amount: tile.taxAmount,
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
                    finishLandingStep()
                } else if existing.isMortgaged {
                    let msg = language == .zh
                        ? "\(tile.name.zh) 已抵押，\(players[playerId].name) 免费路过！"
                        : "\(tile.name.en) is mortgaged — free stroll for \(players[playerId].name)!"
                    appendSystemLog(msg)
                    finishLandingStep()
                } else {
                    // Check Buyout Ticket buff on unimproved rival property!
                    let buyoutPrice = Int(ceil(Double(tile.price) * 1.25))
                    if players[playerId].hasBuyoutBuff && existing.houses == 0 && players[playerId].cash >= buyoutPrice {
                        players[playerId].hasBuyoutBuff = false
                        players[playerId].cash -= buyoutPrice
                        players[existing.ownerId].cash += buyoutPrice
                        ownership[pos] = PropertyOwnership(ownerId: playerId, houses: 0, isMortgaged: false)
                        players[playerId].propertiesBought += 1
                        playEffect(.buyStamp)
                        let msg = language == .zh
                            ? "🏷️ \(players[playerId].name) 使用闪购特权卡，以 $\(buyoutPrice) 强购了 \(players[existing.ownerId].name) 的【\(tile.name.zh)】！"
                            : "🏷️ \(players[playerId].name) used Buyout Ticket to acquire \(tile.name.en) from \(players[existing.ownerId].name) for $\(buyoutPrice)!"
                        appendSystemLog(msg)
                        showToast(msg, emoji: "🏷️", accentHex: "#EAB308", tileId: pos)
                        finishLandingStep()
                        return
                    }

                    let rent = calculateRent(
                        for: pos,
                        diceTotal: diceTotal,
                        forceDoubleTransit: doubleTransit,
                        forceUtility10x: utility10x
                    )
                    if players[playerId].hasRentShield {
                        players[playerId].hasRentShield = false
                        playEffect(.shieldDing)
                        let msg = language == .zh
                            ? "🛡️ \(players[playerId].name) 的免租护盾弹开了【\(tile.name.zh)】的 $\(rent) 租金！"
                            : "🛡️ \(players[playerId].name)'s Rent Shield blocked $\(rent) rent at \(tile.name.en)!"
                        appendSystemLog(msg)
                        showToast(msg, emoji: "🛡️", accentHex: "#14B8A6", tileId: pos)
                        finishLandingStep()
                    } else {
                        chargePlayer(
                            debtorId: playerId,
                            creditorId: existing.ownerId,
                            amount: rent,
                            reason: LocalizedText("\(tile.name.zh) 租金", "Rent at \(tile.name.en)"),
                            isRent: true,
                            tileId: pos
                        )
                    }
                }
            } else {
                // Unowned tile! Let player Buy or Auction
                phase = .landingBuyOrAuction(tileId: pos)
            }
        }
    }

    private func finishLandingStep() {
        if checkVictoryIfNeeded() { return }
        if canRollAgain && !players[currentPlayerIndex].isInJail && !players[currentPlayerIndex].isBankrupt {
            phase = .preRoll
        } else {
            phase = .postRoll
        }
    }

    // MARK: - Buying Properties & Live Auctions

    public func effectivePurchasePrice(for tileId: Int, buyerId: Int) -> Int {
        let base = BoardDefinition.tile(tileId).price
        if players.indices.contains(buyerId), players[buyerId].hasBuyoutBuff {
            return max(10, base / 2)
        }
        return base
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

        let usedDiscount = players[pid].hasBuyoutBuff
        players[pid].hasBuyoutBuff = false
        players[pid].cash -= cost
        players[pid].propertiesBought += 1
        ownership[tileId] = PropertyOwnership(ownerId: pid)

        playEffect(.buyStamp)
        let discountTag = usedDiscount ? (language == .zh ? "（5折特权！）" : " (50% off!)") : ""
        let msg = language == .zh
            ? "🏡 \(players[pid].name) 以 $\(cost) 购入【\(tile.name.zh)】\(discountTag)"
            : "🏡 \(players[pid].name) bought \(tile.name.en) for $\(cost)\(discountTag)"
        appendSystemLog(msg)
        showToast(msg, emoji: tile.emoji, accentHex: players[pid].persona.accentHex, tileId: tileId)
        finishLandingStep()
    }

    public func startAuctionForCurrentProperty() {
        guard case .landingBuyOrAuction(let tileId) = phase else { return }
        let activeIds = activePlayers.map(\.id)
        guard !activeIds.isEmpty else {
            finishLandingStep()
            return
        }
        // Start order with current player (or next active player)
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
        let tileName = BoardDefinition.tile(tileId).name.text(language)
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

        // If only 1 bidder remains in auction, award immediately!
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
        let tile = BoardDefinition.tile(auc.tileId)
        if let winnerId = auc.highestBidderId, auc.currentBid > 0, players[winnerId].cash >= auc.currentBid {
            players[winnerId].cash -= auc.currentBid
            players[winnerId].propertiesBought += 1
            ownership[auc.tileId] = PropertyOwnership(ownerId: winnerId)
            playEffect(.buyStamp)
            let msg = language == .zh
                ? "🔨 成交！\(players[winnerId].name) 以 $\(auc.currentBid) 拍下【\(tile.name.zh)】！"
                : "🔨 Sold! \(players[winnerId].name) won \(tile.name.en) for $\(auc.currentBid)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🔨", accentHex: players[winnerId].persona.accentHex, tileId: auc.tileId)
        } else {
            let msg = language == .zh
                ? "🔨 【\(tile.name.zh)】流拍，继续归小镇银行所有。"
                : "🔨 No bids — \(tile.name.en) stays with the Bank."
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
            if nextT < cur {
                awardPassGo(playerId: pid, landedDirectly: false)
            }
            players[pid].position = nextT
            pendingChanceDoubleTransitRent = doubleRent
            playEffect(.pawnHop)
            resolveLanding(playerId: pid, diceTotal: dice.0 + dice.1)

        case .advanceNearestUtility:
            let cur = players[pid].position
            let utils = BoardDefinition.utilityTileIds
            let nextU = utils.first(where: { $0 > cur }) ?? utils.first ?? 12
            if nextU < cur {
                awardPassGo(playerId: pid, landedDirectly: false)
            }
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

    // MARK: - Payment, Debt Resolution, and Bankruptcy

    private func chargePlayer(debtorId: Int, creditorId: Int?, amount: Int, reason: LocalizedText, isRent: Bool, tileId: Int?) {
        guard amount > 0 else {
            finishLandingStep()
            return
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

    public func declareBankruptcy() {
        guard case .debtResolution(let debt) = phase else { return }
        let debtorId = debt.debtorId
        let debtorName = players[debtorId].name

        // Convert any remaining buildings to cash first
        for (tileId, prop) in ownership where prop.ownerId == debtorId && prop.houses > 0 {
            let refund = prop.houses * (BoardDefinition.tile(tileId).houseCost / 2)
            players[debtorId].cash += refund
            ownership[tileId]?.houses = 0
        }

        let remainingCash = max(0, players[debtorId].cash)
        players[debtorId].cash = 0
        players[debtorId].isBankrupt = true
        players[debtorId].isInJail = false
        canRollAgain = false

        if let creditorId = debt.creditorId, players.indices.contains(creditorId), !players[creditorId].isBankrupt {
            players[creditorId].cash += remainingCash
            players[creditorId].jailFreeCards += players[debtorId].jailFreeCards
            for card in players[debtorId].strategyCards where players[creditorId].strategyCards.count < 5 {
                players[creditorId].strategyCards.append(card)
            }
            for tileId in ownedTileIds(for: debtorId) {
                ownership[tileId]?.ownerId = creditorId
                ownership[tileId]?.houses = 0
            }
            let msg = language == .zh
                ? "💔 \(debtorName) 宣布破产！全部资产移交给 \(players[creditorId].name)！"
                : "💔 \(debtorName) went bankrupt! All assets transferred to \(players[creditorId].name)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "💔", accentHex: "#EF4444")
        } else {
            // Bank debt: release all properties unmortgaged back to market
            for tileId in ownedTileIds(for: debtorId) {
                ownership.removeValue(forKey: tileId)
            }
            let msg = language == .zh
                ? "💔 \(debtorName) 宣布破产，名下地产已全部归还银行！"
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

    // MARK: - Building, Selling & Mortgaging Properties

    public func canBuildHouse(on tileId: Int, by playerId: Int) -> Bool {
        let tile = BoardDefinition.tile(tileId)
        guard tile.kind == .property, let group = tile.colorGroup else { return false }
        guard let prop = ownership[tileId], prop.ownerId == playerId, !prop.isMortgaged else { return false }
        guard prop.houses < 5 else { return false }
        guard ownsFullColorSet(group, playerId: playerId) else { return false }

        let groupIds = BoardDefinition.tileIds(in: group)
        guard groupIds.allSatisfy({ ownership[$0]?.isMortgaged == false }) else { return false }

        // Even-building rule: must build on the lowest-level property in the color group
        let minHouses = groupIds.compactMap { ownership[$0]?.houses }.min() ?? 0
        guard prop.houses == minHouses else { return false }

        // Bank supply check
        if prop.houses == 4 {
            guard remainingBankHotels > 0 else { return false }
        } else {
            guard remainingBankHouses > 0 else { return false }
        }

        return players[playerId].cash >= tile.houseCost
    }

    @discardableResult
    public func buildHouse(on tileId: Int, by playerId: Int) -> Bool {
        guard canBuildHouse(on: tileId, by: playerId) else {
            playEffect(.softError)
            return false
        }
        let tile = BoardDefinition.tile(tileId)
        players[playerId].cash -= tile.houseCost
        let newCount = (ownership[tileId]?.houses ?? 0) + 1
        ownership[tileId]?.houses = newCount

        if newCount >= 5 {
            playEffect(.hotelFanfare)
            let msg = language == .zh
                ? "🏨 \(players[playerId].name) 在【\(tile.name.zh)】落成了豪华大酒店！"
                : "🏨 \(players[playerId].name) built a Grand Hotel on \(tile.name.en)!"
            appendSystemLog(msg)
            showToast(msg, emoji: "🏨", accentHex: "#F95A5A", tileId: tileId)
        } else {
            playEffect(.houseBuild)
            let msg = language == .zh
                ? "🏠 \(players[playerId].name) 在【\(tile.name.zh)】建了第 \(newCount) 栋小屋！"
                : "🏠 \(players[playerId].name) built House #\(newCount) on \(tile.name.en)!"
            appendSystemLog(msg)
        }
        return true
    }

    public func canSellHouse(on tileId: Int, by playerId: Int) -> Bool {
        let tile = BoardDefinition.tile(tileId)
        guard tile.kind == .property, let group = tile.colorGroup else { return false }
        guard let prop = ownership[tileId], prop.ownerId == playerId, prop.houses > 0 else { return false }
        let groupIds = BoardDefinition.tileIds(in: group)
        let maxHouses = groupIds.compactMap { ownership[$0]?.houses }.max() ?? 0
        return prop.houses == maxHouses
    }

    @discardableResult
    public func sellHouse(on tileId: Int, by playerId: Int) -> Bool {
        guard canSellHouse(on: tileId, by: playerId) else {
            playEffect(.softError)
            return false
        }
        let tile = BoardDefinition.tile(tileId)
        let refund = tile.houseCost / 2
        ownership[tileId]?.houses -= 1
        players[playerId].cash += refund
        playEffect(.coinChime)
        let msg = language == .zh
            ? "🔨 \(players[playerId].name) 拆售【\(tile.name.zh)】建筑，回笼 +$\(refund)"
            : "🔨 \(players[playerId].name) sold a building on \(tile.name.en) for +$\(refund)"
        appendSystemLog(msg)
        return true
    }

    public func canMortgage(tileId: Int, by playerId: Int) -> Bool {
        guard let prop = ownership[tileId], prop.ownerId == playerId, !prop.isMortgaged else { return false }
        let tile = BoardDefinition.tile(tileId)
        if let group = tile.colorGroup {
            let groupIds = BoardDefinition.tileIds(in: group)
            if groupIds.contains(where: { (ownership[$0]?.houses ?? 0) > 0 }) {
                return false
            }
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
        ownership[tileId]?.isMortgaged = true
        players[playerId].cash += tile.mortgageValue
        playEffect(.coinChime)
        let msg = language == .zh
            ? "🏦 \(players[playerId].name) 抵押了【\(tile.name.zh)】，获得 +$\(tile.mortgageValue)"
            : "🏦 \(players[playerId].name) mortgaged \(tile.name.en) for +$\(tile.mortgageValue)"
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
        ownership[tileId]?.isMortgaged = false
        playEffect(.buyStamp)
        let msg = language == .zh
            ? "✨ \(players[playerId].name) 以 $\(tile.unmortgageCost) 赎回了【\(tile.name.zh)】！"
            : "✨ \(players[playerId].name) unmortgaged \(tile.name.en) for $\(tile.unmortgageCost)!"
        appendSystemLog(msg)
        return true
    }

    // MARK: - Free-Form Trading

    public func isTileTradeable(_ tileId: Int, ownerId: Int) -> Bool {
        guard let prop = ownership[tileId], prop.ownerId == ownerId else { return false }
        let tile = BoardDefinition.tile(tileId)
        if let group = tile.colorGroup {
            let groupIds = BoardDefinition.tileIds(in: group)
            if groupIds.contains(where: { (ownership[$0]?.houses ?? 0) > 0 }) {
                return false
            }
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
            ownership[tid]?.ownerId = b
        }
        for tid in proposal.requestedTileIds {
            ownership[tid]?.ownerId = a
        }

        let movedToB = players[a].strategyCards.filter { proposal.offeredCardIds.contains($0.id) }
        let movedToA = players[b].strategyCards.filter { proposal.requestedCardIds.contains($0.id) }
        players[a].strategyCards.removeAll { proposal.offeredCardIds.contains($0.id) }
        players[b].strategyCards.removeAll { proposal.requestedCardIds.contains($0.id) }
        for c in movedToB where players[b].strategyCards.count < 5 { players[b].strategyCards.append(c) }
        for c in movedToA where players[a].strategyCards.count < 5 { players[a].strategyCards.append(c) }

        playEffect(.buyStamp)
        let summary = describeTradeSummary(proposal)
        appendSystemLog(summary)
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
        advanceToNextTurn()
    }

    private func advanceToNextTurn() {
        if checkVictoryIfNeeded() { return }

        consecutiveDoubles = 0
        canRollAgain = false
        usedStrategyCardThisTurn = false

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
            if let limit = config.turnLimit, roundNumber > limit {
                if let leader = activePlayers.max(by: { netWorth(of: $0.id) < netWorth(of: $1.id) }) {
                    phase = .gameOver(winnerId: leader.id)
                    playEffect(.victoryFanfare)
                    return
                }
            }
        }

        currentPlayerIndex = nextIdx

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
            return true
        }
        return false
    }
}
