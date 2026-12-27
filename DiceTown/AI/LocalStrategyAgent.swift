import Foundation

/// Action descriptor used by both LocalStrategyAgent and LLMAgentClient.
public struct PlannedCardPlay: Sendable {
    public let cardId: UUID
    public let kind: StrategyCardKind
    public let remoteTotal: Int?
    public let roadblockTileId: Int?
    public let targetPlayerId: Int?
    public let targetTileId: Int?
    public let targetStockId: String?
    public let tableTalk: String
    public let reasoning: String

    public init(
        cardId: UUID,
        kind: StrategyCardKind,
        remoteTotal: Int? = nil,
        roadblockTileId: Int? = nil,
        targetPlayerId: Int? = nil,
        targetTileId: Int? = nil,
        targetStockId: String? = nil,
        tableTalk: String,
        reasoning: String
    ) {
        self.cardId = cardId
        self.kind = kind
        self.remoteTotal = remoteTotal
        self.roadblockTileId = roadblockTileId
        self.targetPlayerId = targetPlayerId
        self.targetTileId = targetTileId
        self.targetStockId = targetStockId
        self.tableTalk = tableTalk
        self.reasoning = reasoning
    }
}

/// Offline heuristic strategy brain for all 6 cartoon AI personas across Classic & Richman Fun HD modes.
@MainActor
public enum LocalStrategyAgent {

    // MARK: - Valuation Engine

    public static func evaluateTileValue(tileId: Int, for playerId: Int, in engine: GameEngine) -> Int {
        let tile = BoardDefinition.tile(tileId)
        guard tile.isOwnable else { return 0 }
        let persona = engine.players[playerId].persona
        var score = Double(tile.price)

        if let group = tile.colorGroup {
            let ids = BoardDefinition.tileIds(in: group)
            let myCount = ids.filter { engine.ownership[$0]?.ownerId == playerId }.count
            let rivalCounts = Dictionary(grouping: ids.compactMap { tid -> Int? in
                guard let owner = engine.ownership[tid]?.ownerId, owner != playerId else { return nil }
                return owner
            }, by: { $0 }).mapValues(\.count)
            let maxRival = rivalCounts.values.max() ?? 0

            if myCount == ids.count - 1 { score *= 2.15 }
            else if myCount > 0 { score *= 1.30 }
            if maxRival == ids.count - 1 { score *= 1.65 }
            if persona.preferredGroups.contains(group) { score *= 1.16 }
            if group == .orange || group == .red { score *= 1.12 }
        } else if tile.kind == .transit {
            let owned = engine.ownedTransitCount(for: playerId)
            score *= (1.0 + Double(owned) * 0.25)
            if persona == .shiba { score *= 1.18 }
        } else if tile.kind == .utility {
            let owned = engine.ownedUtilityCount(for: playerId)
            score *= (owned >= 1 ? 1.35 : 0.92)
        }

        if engine.ownership[tileId]?.isMortgaged == true { score *= 0.65 }
        return Int(score.rounded())
    }

    // MARK: - Jail Decision

    public static func shouldExitJailEarly(playerId: Int, in engine: GameEngine) -> (useCard: Bool, payFine: Bool, remark: String) {
        let p = engine.players[playerId]
        let unownedCount = BoardDefinition.tiles.filter { $0.isOwnable && engine.ownership[$0.id] == nil }.count
        let dangerHigh = engine.ownership.values.contains { $0.ownerId != playerId && $0.houses >= 3 }

        if unownedCount >= 7 || (!dangerHigh && p.cash > 450) {
            if p.jailFreeCards > 0 {
                let remark = engine.language == .zh ? "用通行证溜出来继续买买买！" : "Using my Free Pass — back to shopping!"
                return (true, false, remark)
            }
            if p.cash >= p.persona.cashReserveTarget + 100 {
                let remark = engine.language == .zh ? "区区 $50，赶紧出门抢地皮！" : "Worth $50 to get back out on the board!"
                return (false, true, remark)
            }
        }
        return (false, false, "")
    }

    // MARK: - Pre-Roll Strategy Card Planner (All 14 Classic + Richman 4 Fun Cards)

    public static func planPreRollCard(playerId: Int, in engine: GameEngine) -> PlannedCardPlay? {
        guard engine.config.strategyCardsEnabled, !engine.usedStrategyCardThisTurn else { return nil }
        let p = engine.players[playerId]
        guard !p.strategyCards.isEmpty, p.clinicTurns == 0 else { return nil }
        let lang = engine.language

        // 0a. Equip Sports Car (3 dice) or Motorcycle (2 dice) immediately when held!
        if engine.config.isRichmanFunHD {
            if p.vehicle != .car, let card = p.strategyCards.first(where: { $0.kind == .carCard }) {
                let talk = lang == .zh ? "嘀嘀！换上小汽车，三颗骰子冲呀！" : "Beep beep! Upgrading to Sports Car for 3 dice!"
                return PlannedCardPlay(cardId: card.id, kind: .carCard, tableTalk: talk, reasoning: "Equips Sports Car (1–3 dice).")
            }
            if p.vehicle == .foot, let card = p.strategyCards.first(where: { $0.kind == .motorcycleCard }) {
                let talk = lang == .zh ? "骑上小摩托，两颗骰子飞驰小镇！" : "Hopping on my Motorcycle for 2 dice!"
                return PlannedCardPlay(cardId: card.id, kind: .motorcycleCard, tableTalk: talk, reasoning: "Equips Motorcycle (1–2 dice).")
            }
        }

        // 0b. Banish attached Misfortune / Broke Spirit immediately!
        if let card = p.strategyCards.first(where: { $0.kind == .banishSpirit }) {
            if let mySp = p.attachedSpirit, !mySp.kind.isGood {
                let talk = lang == .zh ? "叮铃铃！快把【\(mySp.kind.title.zh)】送走！" : "Ding! Banishing \(mySp.kind.title.en) right away!"
                return PlannedCardPlay(cardId: card.id, kind: .banishSpirit, tableTalk: talk, reasoning: "Removed harmful spirit before rolling.")
            }
            if let luckyRival = engine.activePlayers.first(where: { $0.id != playerId && $0.attachedSpirit?.kind == .wealth }) {
                let talk = lang == .zh ? "嘿嘿，把 \(luckyRival.name) 的小财神请走吧~" : "Shooing away \(luckyRival.name)'s Wealth Spirit!"
                return PlannedCardPlay(cardId: card.id, kind: .banishSpirit, targetPlayerId: luckyRival.id, tableTalk: talk, reasoning: "Stripped rival's Wealth Spirit.")
            }
        }

        // 1. Equalize Wealth when significantly trailing cash average
        if let card = p.strategyCards.first(where: { $0.kind == .equalizeWealth }) {
            let active = engine.activePlayers
            let avg = active.reduce(0) { $0 + $1.cash } / max(1, active.count)
            if avg - p.cash >= 220 {
                let talk = lang == .zh ? "嘿嘿，发动【均富卡】！大家有福同享！" : "Time for Equalize Cash! Sharing is caring!"
                return PlannedCardPlay(cardId: card.id, kind: .equalizeWealth, tableTalk: talk, reasoning: "Cash trails average by $\(avg - p.cash).")
            }
        }

        // 2. Free Upgrade Card on best owned unmaxed property
        if let card = p.strategyCards.first(where: { $0.kind == .upgradeCard }) {
            let candidates = engine.ownedTileIds(for: playerId).filter {
                BoardDefinition.tile($0).kind == .property && engine.ownership[$0]?.isMortgaged == false && (engine.ownership[$0]?.houses ?? 5) < 5
            }
            if let best = candidates.max(by: { BoardDefinition.tile($0).price < BoardDefinition.tile($1).price }) {
                let tName = BoardDefinition.tile(best).name.text(lang)
                let talk = lang == .zh ? "免费建屋卡！帮【\(tName)】立刻加盖一层！" : "Free Upgrade Card on \(tName)!"
                return PlannedCardPlay(cardId: card.id, kind: .upgradeCard, targetTileId: best, tableTalk: talk, reasoning: "Free upgrade on high-value owned tile.")
            }
        }

        // 3. Dino Stomp (Monster Card) on rival's highest-level building
        if let card = p.strategyCards.first(where: { $0.kind == .monsterCard }) {
            let target = engine.ownership
                .filter { $0.value.ownerId != playerId && $0.value.houses >= 2 }
                .max(by: { $0.value.houses < $1.value.houses })?.key
            if let tid = target {
                let tName = BoardDefinition.tile(tid).name.text(lang)
                let talk = lang == .zh ? "小恐龙出动！把【\(tName)】踩扁两级！" : "Mini-Dino stomp on \(tName)!"
                return PlannedCardPlay(cardId: card.id, kind: .monsterCard, targetTileId: tid, tableTalk: talk, reasoning: "Demolishes rival's top rent threat.")
            }
        }

        // 4. Stock Red / Black manipulation cards
        if engine.config.isRichmanFunHD {
            if let card = p.strategyCards.first(where: { $0.kind == .redStockCard }) {
                let myStock = engine.stocks.max(by: { $0.shares(for: playerId) * $0.price < $1.shares(for: playerId) * $1.price })
                if let s = myStock, s.shares(for: playerId) >= 5 {
                    let talk = lang == .zh ? "红卡涨停！\(s.name.zh) 给我冲！" : "Red Bull Card on \(s.name.en)!"
                    return PlannedCardPlay(cardId: card.id, kind: .redStockCard, targetStockId: s.id, tableTalk: talk, reasoning: "Boosts held stock +10% for 2 rounds.")
                }
            }
            if let card = p.strategyCards.first(where: { $0.kind == .blackStockCard }) {
                let rivalStock = engine.stocks.first(where: { s in
                    engine.activePlayers.contains { $0.id != playerId && s.shares(for: $0.id) >= 5 }
                })
                if let s = rivalStock {
                    let talk = lang == .zh ? "黑卡砸盘！\(s.name.zh) 跌停警告！" : "Black Bear Card on \(s.name.en)!"
                    return PlannedCardPlay(cardId: card.id, kind: .blackStockCard, targetStockId: s.id, tableTalk: talk, reasoning: "Cuts rival stock value.")
                }
            }
        }

        // 5. Remote Dice: scan 1...maxSteps ahead for highest-value landing
        if !p.isInJail, let card = p.strategyCards.first(where: { $0.kind == .remoteDice }) {
            let maxStep = engine.maxRemoteDiceSteps(for: playerId)
            var bestStep: Int? = nil
            var bestScore = 80
            for step in 1...maxStep {
                let target = (p.position + step) % BoardDefinition.tileCount
                if engine.timeBombs.contains(target) { continue }
                let tile = BoardDefinition.tile(target)
                var s = 0
                if engine.boardSpirits[target]?.isGood == true { s += 200 }
                if engine.boardSpirits[target]?.isGood == false { s -= 180 }
                if target == 0 { s += 260 }
                else if target == 20 && engine.freeParkingPot >= 150 { s += engine.freeParkingPot }
                else if tile.isOwnable, engine.ownership[target] == nil, p.cash >= tile.price {
                    s += evaluateTileValue(tileId: target, for: playerId, in: engine) - tile.price + 95
                } else if let prop = engine.ownership[target], prop.ownerId != playerId, !prop.isMortgaged {
                    s -= engine.calculateRent(for: target, diceTotal: step) * 2
                }
                if s > bestScore { bestScore = s; bestStep = step }
            }
            if let step = bestStep {
                let targetName = BoardDefinition.tile((p.position + step) % BoardDefinition.tileCount).name.text(lang)
                let talk = lang == .zh ? "遥控骰子锁定 \(step) 步，精准空降【\(targetName)】！" : "Remote Dice locked on \(step) — landing on \(targetName)!"
                return PlannedCardPlay(cardId: card.id, kind: .remoteDice, remoteTotal: step, tableTalk: talk, reasoning: "Hits high-value tile \(targetName).")
            }
        }

        // 6. Rent Shield if high-rent rival tiles lie ahead
        if !p.hasRentShield, !p.isInJail, let card = p.strategyCards.first(where: { $0.kind == .rentShield }) {
            var maxThreat = 0
            for step in 2...11 {
                let tid = (p.position + step) % BoardDefinition.tileCount
                if let prop = engine.ownership[tid], prop.ownerId != playerId, !prop.isMortgaged {
                    maxThreat = max(maxThreat, engine.calculateRent(for: tid, diceTotal: 7))
                }
            }
            if maxThreat >= 140 {
                let talk = lang == .zh ? "前方租金好贵，先撑起【免租护盾】！" : "Expensive street ahead — popping my Rent Shield!"
                return PlannedCardPlay(cardId: card.id, kind: .rentShield, tableTalk: talk, reasoning: "High rent threat ($\(maxThreat)) detected ahead.")
            }
        }

        // 7. Fortune Sprite
        if !p.hasWealthProtection, let card = p.strategyCards.first(where: { $0.kind == .fortuneSprite }) {
            let ownedCount = engine.ownedTileIds(for: playerId).count
            let nearTax = (1...9).contains { BoardDefinition.tile((p.position + $0) % BoardDefinition.tileCount).kind == .tax }
            if ownedCount >= 3 || nearTax {
                let talk = lang == .zh ? "请出小财神！收租翻喜又免税！" : "Calling the Wealth Spirit! Bonus rent & zero taxes!"
                return PlannedCardPlay(cardId: card.id, kind: .fortuneSprite, tableTalk: talk, reasoning: "Strong portfolio makes Wealth Spirit profitable.")
            }
        }

        // 8. Time Bomb ahead of leading rival
        if let card = p.strategyCards.first(where: { $0.kind == .timeBomb }) {
            if let leader = engine.activePlayers.filter({ $0.id != playerId && !$0.isInJail && $0.clinicTurns == 0 }).max(by: { engine.netWorth(of: $0.id) < engine.netWorth(of: $1.id) }) {
                let trapTile = (leader.position + 5) % BoardDefinition.tileCount
                if !engine.timeBombs.contains(trapTile) {
                    let tName = BoardDefinition.tile(trapTile).name.text(lang)
                    let talk = lang == .zh ? "在【\(tName)】悄悄埋一颗定时炸弹，小心脚下哦~" : "Planting a cheeky Time Bomb on \(tName)!"
                    return PlannedCardPlay(cardId: card.id, kind: .timeBomb, roadblockTileId: trapTile, tableTalk: talk, reasoning: "Slows down leading rival.")
                }
            }
        }

        // 9. Roadblock on owned high-rent tile ahead of rival
        if let card = p.strategyCards.first(where: { $0.kind == .roadblock }) {
            var bestTrap: (tileId: Int, rent: Int)? = nil
            for rival in engine.activePlayers where rival.id != playerId && !rival.isInJail {
                for step in 2...9 {
                    let tid = (rival.position + step) % BoardDefinition.tileCount
                    if !engine.roadblocks.contains(tid), let prop = engine.ownership[tid], prop.ownerId == playerId, !prop.isMortgaged {
                        let rent = engine.calculateRent(for: tid, diceTotal: 7)
                        if rent >= 60 && rent > (bestTrap?.rent ?? 0) { bestTrap = (tid, rent) }
                    }
                }
            }
            if let trap = bestTrap {
                let tName = BoardDefinition.tile(trap.tileId).name.text(lang)
                let talk = lang == .zh ? "在【\(tName)】放个可爱路障请大家做客~" : "Leaving a cute roadblock on \(tName)!"
                return PlannedCardPlay(cardId: card.id, kind: .roadblock, roadblockTileId: trap.tileId, tableTalk: talk, reasoning: "Traps rival onto high-rent tile \(tName).")
            }
        }

        // 10. Turtle Card or Stay Card
        if let card = p.strategyCards.first(where: { $0.kind == .turtleCard }) {
            if let victim = engine.activePlayers.first(where: { $0.id != playerId && $0.turtleTurns == 0 && !$0.isInJail }) {
                let talk = lang == .zh ? "送 \(victim.name) 一张乌龟慢步卡，慢慢欣赏风景吧~" : "Turtle Card for \(victim.name) — take it slow!"
                return PlannedCardPlay(cardId: card.id, kind: .turtleCard, targetPlayerId: victim.id, tableTalk: talk, reasoning: "Slows down rival for 3 turns.")
            }
        }

        if let card = p.strategyCards.first(where: { $0.kind == .stayCard }) {
            let bestVictim = engine.activePlayers
                .filter { $0.id != playerId && !$0.isInJail && $0.frozenStayTurns == 0 }
                .compactMap { rival -> (Int, Int)? in
                    guard let prop = engine.ownership[rival.position], prop.ownerId == playerId, !prop.isMortgaged else { return nil }
                    let rent = engine.calculateRent(for: rival.position, diceTotal: 7)
                    return rent >= 70 ? (rival.id, rent) : nil
                }
                .max(by: { $0.1 < $1.1 })
            if let victim = bestVictim {
                let vName = engine.players[victim.0].name
                let talk = lang == .zh ? "别走呀 \(vName)！再多住一晚吧~" : "Stay one more night, \(vName)!"
                return PlannedCardPlay(cardId: card.id, kind: .stayCard, targetPlayerId: victim.0, tableTalk: talk, reasoning: "Forces rival to pay $\(victim.1) rent again.")
            }
        }

        // 11. Buyout Ticket
        if !p.hasBuyoutBuff, p.cash >= 320, let card = p.strategyCards.first(where: { $0.kind == .buyoutCard }) {
            let juicyAhead = (2...10).contains { step in
                let t = BoardDefinition.tile((p.position + step) % BoardDefinition.tileCount)
                return t.isOwnable && t.price >= 180
            }
            if juicyAhead {
                let talk = lang == .zh ? "购地特权卡启动，准备半价扫货！" : "Buyout Ticket ready — bargain hunting time!"
                return PlannedCardPlay(cardId: card.id, kind: .buyoutCard, tableTalk: talk, reasoning: "High-value land lies ahead.")
            }
        }

        return nil
    }

    // MARK: - Richman 4 Fun HD AI Vehicle Dice Choice & Shop Visits

    public static func chooseBestDiceCount(for playerId: Int, in engine: GameEngine) -> Int {
        guard engine.config.isRichmanFunHD, engine.players.indices.contains(playerId) else { return 2 }
        let p = engine.players[playerId]
        let maxD = p.vehicle.maxDice
        guard maxD > 1 else { return 1 }

        // If carrying a bad spirit and a rival is close ahead (1...6), slow down to 1 die to bump & dump it onto them!
        if let sp = p.attachedSpirit, !sp.kind.isGood {
            let rivalClose = (1...6).contains { step in
                let tid = (p.position + step) % BoardDefinition.tileCount
                return engine.activePlayers.contains { $0.id != playerId && $0.position == tid }
            }
            if rivalClose { return 1 }
        }

        // Evaluate average expected landing score across 1...maxD dice
        var bestCount = maxD
        var bestAvg = -Double.infinity
        for dCount in 1...maxD {
            let low = dCount
            let high = dCount * 6
            var sum = 0.0
            for step in low...high {
                let tid = (p.position + step) % BoardDefinition.tileCount
                let tile = BoardDefinition.tile(tid)
                var s = 0.0
                if engine.timeBombs.contains(tid) { s -= 260 }
                if let spirit = engine.boardSpirits[tid] { s += spirit.isGood ? 210 : -190 }
                if tile.isOwnable, engine.ownership[tid] == nil, p.cash >= engine.effectivePurchasePrice(for: tid, buyerId: playerId) {
                    s += 90
                } else if let prop = engine.ownership[tid], prop.ownerId != playerId, !prop.isMortgaged {
                    s -= Double(engine.calculateRent(for: tid, diceTotal: step)) * 1.4
                }
                sum += s
            }
            // Slight speed bonus for rolling more dice to loop START faster
            let avg = (sum / Double(high - low + 1)) + Double(dCount) * 8.0
            if avg > bestAvg {
                bestAvg = avg
                bestCount = dCount
            }
        }
        return bestCount
    }

    public static func handleCardShopVisit(playerId: Int, in engine: GameEngine) {
        let p = engine.players[playerId]
        var wishlist: [StrategyCardKind] = []
        if p.vehicle != .car { wishlist.append(.carCard) }
        if p.vehicle == .foot { wishlist.append(.motorcycleCard) }
        wishlist += (p.persona == .panda
            ? [.timeBomb, .equalizeWealth, .monsterCard, .remoteDice, .roadblock]
            : [.remoteDice, .upgradeCard, .rentShield, .redStockCard, .banishSpirit, .fortuneSprite])
        var bought = 0
        for kind in wishlist where bought < 2 {
            if engine.players[playerId].pointTickets >= kind.ticketCost && engine.players[playerId].strategyCards.count < engine.maxHandSize {
                if engine.buyCardFromShop(kind: kind, by: playerId) {
                    bought += 1
                }
            }
        }
        engine.closeCardShop()
    }

    public static func handleBankVisit(playerId: Int, in engine: GameEngine) {
        let p = engine.players[playerId]
        let excess = p.cash - max(450, p.persona.cashReserveTarget + 200)
        if excess >= 200 {
            let dep = (excess / 100) * 100
            engine.depositToBank(amount: dep, by: playerId)
        }
        engine.closeBankCounter()
    }

    public static func handleStockTrading(playerId: Int, in engine: GameEngine) {
        guard engine.config.isRichmanFunHD else { return }
        let p = engine.players[playerId]

        // 1. Sell stocks facing Black Card or profitable peaks when cash is low
        for stock in engine.stocks {
            let sh = stock.shares(for: playerId)
            guard sh > 0 else { continue }
            if stock.blackCardTurns > 0 || (p.cash < 250 && stock.delta > 0) {
                engine.sellStock(ticker: stock.id, shares: sh, by: playerId)
            }
        }

        // 2. Buy stocks with excess cash (especially Red Card or strong momentum!)
        let spareCash = engine.players[playerId].cash - (p.persona.cashReserveTarget + 260)
        if spareCash >= 120 {
            let pick = engine.stocks.max { a, b in
                let scoreA = (a.redCardTurns > 0 ? 50 : 0) - (a.blackCardTurns > 0 ? 60 : 0) + a.delta * 3
                let scoreB = (b.redCardTurns > 0 ? 50 : 0) - (b.blackCardTurns > 0 ? 60 : 0) + b.delta * 3
                return scoreA < scoreB
            }
            if let s = pick, s.price > 0, s.blackCardTurns == 0 {
                let qty = min(8, spareCash / s.price)
                if qty >= 2 {
                    engine.buyStock(ticker: s.id, shares: qty, by: playerId)
                }
            }
        }
    }

    // MARK: - Buy vs Auction Decision

    public static func shouldBuyLandedTile(tileId: Int, playerId: Int, in engine: GameEngine) -> (buy: Bool, talk: String, reasoning: String) {
        let p = engine.players[playerId]
        let cost = engine.effectivePurchasePrice(for: tileId, buyerId: playerId)
        let tile = BoardDefinition.tile(tileId)
        let lang = engine.language

        guard p.cash >= cost else {
            let talk = lang == .zh ? "哎呀现金不够，只能送去拍卖啦！" : "Short on coins — off to auction!"
            return (false, talk, "Insufficient cash ($\(p.cash) < $\(cost)).")
        }

        let strategicVal = evaluateTileValue(tileId: tileId, for: playerId, in: engine)
        let reserve = p.difficulty == .casual ? p.persona.cashReserveTarget + 80 : max(60, p.persona.cashReserveTarget - 40)
        let remainingAfter = p.cash - cost

        let mustBuy = strategicVal >= Int(Double(cost) * 1.45) || remainingAfter >= reserve
        if mustBuy || (p.difficulty == .master && remainingAfter >= 40) {
            let talk = lang == .zh
                ? "拿下【\(tile.name.zh)】！这里以后肯定超热闹！"
                : "Buying \(tile.name.en)! This corner is going to boom!"
            let reason = lang == .zh
                ? "估值 $\(strategicVal) ≥ 买价 $\(cost)，剩余现金 $\(remainingAfter)。"
                : "Valuation $\(strategicVal) beats price $\(cost) with $\(remainingAfter) left."
            return (true, talk, reason)
        }

        let talk = lang == .zh
            ? "先留点现金防身，【\(tile.name.zh)】交给大家竞拍吧！"
            : "Keeping cash cozy — let's auction \(tile.name.en)!"
        return (false, talk, "Preserving cash reserve ($\(reserve)).")
    }

    // MARK: - Live Auction Bidding

    public static func decideAuctionBid(for playerId: Int, in engine: GameEngine) -> (bid: Int?, talk: String) {
        guard let auc = engine.auction else { return (nil, "") }
        let p = engine.players[playerId]
        let tile = BoardDefinition.tile(auc.tileId)
        let lang = engine.language

        let valuation = evaluateTileValue(tileId: auc.tileId, for: playerId, in: engine)
        let maxAffordable = max(0, p.cash - max(40, p.persona.cashReserveTarget / 2))
        let capMultiplier: Double = p.difficulty == .master ? 1.05 : (p.difficulty == .tactician ? 0.95 : 0.80)
        let maxWilling = min(maxAffordable, Int(Double(valuation) * capMultiplier))

        let minNext = max(10, auc.currentBid + 10)
        if minNext <= maxWilling {
            let jump = (maxWilling - minNext >= 80 && p.persona == .duck) ? 30 : (maxWilling - minNext >= 50 ? 20 : 10)
            let bid = min(maxWilling, auc.currentBid == 0 ? max(10, min(tile.price / 2, maxWilling)) : auc.currentBid + jump)
            let roundedBid = max(minNext, (bid / 10) * 10)
            let talk = lang == .zh ? "我出 $\(roundedBid)！" : "I bid $\(roundedBid)!"
            return (roundedBid, talk)
        } else {
            let talk = lang == .zh ? "太贵啦，我放弃竞拍~" : "Too rich for me — pass!"
            return (nil, talk)
        }
    }

    // MARK: - Post-Roll Building, Stocks & Unmortgaging

    public static func performPostRollManagement(playerId: Int, in engine: GameEngine) {
        let p = engine.players[playerId]
        let reserve = p.persona.cashReserveTarget

        // 1. Unmortgage profitable properties first when flush with cash
        let mortgaged = engine.ownedTileIds(for: playerId).filter { engine.ownership[$0]?.isMortgaged == true }
        for tid in mortgaged {
            let cost = BoardDefinition.tile(tid).unmortgageCost
            if engine.players[playerId].cash - cost >= reserve {
                engine.unmortgageProperty(tileId: tid, by: playerId)
            }
        }

        // 2. Build houses/landmarks (in Richman 4 Fun HD mode, canBuildHouse enforces visit-only 1× upgrade!)
        var builtCount = 0
        let maxBuilds = engine.config.isRichmanFunHD ? 1 : 3
        while builtCount < maxBuilds {
            let buildable = engine.ownedTileIds(for: playerId).filter { engine.canBuildHouse(on: $0, by: playerId) }
            guard !buildable.isEmpty else { break }
            let best = buildable.max { buildPriority(tileId: $0, playerId: playerId, engine: engine) < buildPriority(tileId: $1, playerId: playerId, engine: engine) }
            guard let target = best else { break }
            let cost = engine.effectiveBuildCost(for: target, builderId: playerId)
            let minKeep = p.difficulty == .master ? max(90, reserve - 60) : reserve
            guard engine.players[playerId].cash - cost >= minKeep else { break }
            let preferredLm: CommercialLandmark = p.persona == .panda ? .researchLab : (p.persona == .duck ? .resortHotel : .shoppingMall)
            if !engine.buildHouse(on: target, by: playerId, preferredLandmark: preferredLm) { break }
            builtCount += 1
        }

        // 3. Richman Fun HD stock market trades
        handleStockTrading(playerId: playerId, in: engine)
    }

    private static func buildPriority(tileId: Int, playerId: Int, engine: GameEngine) -> Int {
        let tile = BoardDefinition.tile(tileId)
        let houses = engine.ownership[tileId]?.houses ?? 0
        var score = tile.price
        if houses < 3 { score += 300 }
        if let g = tile.colorGroup, engine.players[playerId].persona.preferredGroups.contains(g) { score += 120 }
        if tile.colorGroup == .orange || tile.colorGroup == .red { score += 100 }
        return score
    }

    // MARK: - Debt Liquidation

    public static func resolveDebtStep(debt: DebtObligation, in engine: GameEngine) {
        let pid = debt.debtorId

        // 1. Reactive Rent Shield
        if debt.isRent, let shield = engine.players[pid].strategyCards.first(where: { $0.kind == .rentShield }) {
            engine.playStrategyCard(cardId: shield.id, by: pid)
            return
        }

        // 2. Sell Stocks first!
        if engine.players[pid].cash < debt.amount {
            for stock in engine.stocks where engine.players[pid].cash < debt.amount {
                let sh = stock.shares(for: pid)
                if sh > 0 { engine.sellStock(ticker: stock.id, shares: sh, by: pid) }
            }
        }

        if engine.config.isRichmanFunHD {
            // Authentic Richman 4 Fun HD: force-auction / liquidate lowest-value properties until debt is covered!
            while engine.players[pid].cash < debt.amount {
                let anchors = engine.uniqueOwnedPropertyIds(for: pid)
                guard let pick = anchors.min(by: { evaluateTileValue(tileId: $0, for: pid, in: engine) < evaluateTileValue(tileId: $1, for: pid, in: engine) }) else { break }
                let raised = engine.liquidateOrAuctionPropertyForDebt(tileId: pick, by: pid)
                if raised <= 0 { break }
                if case .debtResolution = engine.phase { continue } else { return }
            }
        } else {
            // Classic Monopoly: sell houses evenly, then mortgage lowest-priority properties
            while engine.players[pid].cash < debt.amount {
                let sellable = engine.ownedTileIds(for: pid).filter { engine.canSellHouse(on: $0, by: pid) }
                guard let pick = sellable.min(by: { BoardDefinition.tile($0).price < BoardDefinition.tile($1).price }) else { break }
                if !engine.sellHouse(on: pick, by: pid) { break }
            }
            while engine.players[pid].cash < debt.amount {
                let mortgageable = engine.ownedTileIds(for: pid).filter { engine.canMortgage(tileId: $0, by: pid) }
                guard let pick = mortgageable.min(by: { evaluateTileValue(tileId: $0, for: pid, in: engine) < evaluateTileValue(tileId: $1, for: pid, in: engine) }) else { break }
                if !engine.mortgageProperty(tileId: pick, by: pid) { break }
            }
        }

        if case .debtResolution = engine.phase {
            if engine.players[pid].cash >= debt.amount {
                engine.settlePendingDebtIfPossible()
            } else {
                engine.declareBankruptcy()
            }
        }
    }

    // MARK: - Trade Evaluation & Counter-Offers

    public static func evaluateTradeOffer(_ proposal: TradeProposal, in engine: GameEngine) -> TradeResponse {
        let lang = engine.language
        let responderId = proposal.toPlayerId
        let proposerId = proposal.fromPlayerId
        let responder = engine.players[responderId]

        guard engine.validateTrade(proposal) else {
            let msg = lang == .zh ? "这个交易方案目前不合规哦，检查一下现金和地块状态吧！" : "That trade isn't legal right now — check cash or built houses!"
            return TradeResponse(verdict: .decline, tableTalk: msg, reasoning: "Trade failed validation.", counterProposal: nil, usedLLM: false)
        }

        var incomingValue = Double(proposal.offeredCash + proposal.offeredJailCards * 55)
        for tid in proposal.offeredTileIds { incomingValue += Double(evaluateTileValue(tileId: tid, for: responderId, in: engine)) }
        for cid in proposal.offeredCardIds {
            if let card = engine.players[proposerId].strategyCards.first(where: { $0.id == cid }) {
                incomingValue += Double(card.kind.estimatedValue)
            }
        }

        var outgoingValue = Double(proposal.requestedCash + proposal.requestedJailCards * 55)
        for tid in proposal.requestedTileIds {
            var tileVal = Double(evaluateTileValue(tileId: tid, for: responderId, in: engine))
            if let group = BoardDefinition.tile(tid).colorGroup {
                let ids = BoardDefinition.tileIds(in: group)
                if ids.filter({ engine.ownership[$0]?.ownerId == proposerId }).count == ids.count - 1 { tileVal *= 1.35 }
            }
            outgoingValue += tileVal
        }
        for cid in proposal.requestedCardIds {
            if let card = responder.strategyCards.first(where: { $0.id == cid }) {
                outgoingValue += Double(card.kind.estimatedValue)
            }
        }

        let ratio = outgoingValue > 0 ? ((incomingValue * responder.persona.tradeGenerosity) / outgoingValue) : 2.0
        if ratio >= 0.96 && responder.cash - proposal.requestedCash >= 60 {
            let talk = lang == .zh ? "成交！\(responder.name) 很喜欢这份互利方案，合作愉快！" : "Deal! \(responder.name) loves this trade!"
            return TradeResponse(verdict: .accept, tableTalk: talk, reasoning: "Value received ($\(Int(incomingValue))) beats given ($\(Int(outgoingValue))).", counterProposal: nil, usedLLM: false)
        }

        if ratio >= 0.65 && outgoingValue > incomingValue {
            let gap = Int(ceil((outgoingValue - incomingValue) / 10.0)) * 10
            let proposerCash = engine.players[proposerId].cash
            let newCashOffer = proposal.offeredCash + max(20, min(gap, max(0, proposerCash - proposal.offeredCash - 40)))
            if newCashOffer > proposal.offeredCash && newCashOffer <= proposerCash {
                var counter = proposal
                counter.offeredCash = newCashOffer
                let talk = lang == .zh ? "差一点点哦！现金加到 $\(newCashOffer) 我就立刻签字！" : "So close! Bump cash to $\(newCashOffer) and it's a deal!"
                return TradeResponse(verdict: .counter, tableTalk: talk, reasoning: "Countered for $\(gap) gap.", counterProposal: counter, usedLLM: false)
            }
        }

        let talk = lang == .zh ? "唔…这笔交易我有点吃亏呢，不如加点筹码再聊？" : "Hmm, a bit steep for me — sweeten the offer!"
        return TradeResponse(verdict: .decline, tableTalk: talk, reasoning: "Incoming ($\(Int(incomingValue))) < Outgoing ($\(Int(outgoingValue))).", counterProposal: nil, usedLLM: false)
    }

    public static func craftProactiveTradeProposal(from playerId: Int, in engine: GameEngine) -> TradeProposal? {
        let p = engine.players[playerId]
        guard p.cash >= 280 else { return nil }

        for group in ColorGroup.allCases {
            let ids = BoardDefinition.tileIds(in: group)
            let myIds = ids.filter { engine.ownership[$0]?.ownerId == playerId }
            guard myIds.count == ids.count - 1 else { continue }
            guard let missingId = ids.first(where: { engine.ownership[$0]?.ownerId != playerId }),
                  let rivalOwner = engine.ownership[missingId]?.ownerId,
                  rivalOwner != playerId,
                  engine.isTileTradeable(missingId, ownerId: rivalOwner) else { continue }

            let tile = BoardDefinition.tile(missingId)
            let cashBid = min(p.cash - 120, Int(Double(tile.price) * 1.45) / 10 * 10)
            guard cashBid >= tile.price else { continue }

            let msg = engine.language == .zh
                ? "我正差【\(tile.name.zh)】凑齐色组，出价 $\(cashBid) 收购怎么样？"
                : "I just need \(tile.name.en) to complete my set — how about $\(cashBid)?"
            let proposal = TradeProposal(fromPlayerId: playerId, toPlayerId: rivalOwner, offeredCash: cashBid, requestedTileIds: [missingId], message: msg)
            if engine.validateTrade(proposal) { return proposal }
        }
        return nil
    }
}
