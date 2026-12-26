import Foundation

/// Action descriptor used by both LocalStrategyAgent and LLMAgentClient.
public struct PlannedCardPlay: Sendable {
    public let cardId: UUID
    public let kind: StrategyCardKind
    public let remoteTotal: Int?
    public let roadblockTileId: Int?
    public let targetPlayerId: Int?
    public let tableTalk: String
    public let reasoning: String
}

/// Offline heuristic strategy brain for all 6 cartoon AI personas + Casual/Tactician/Master scaling.
@MainActor
public enum LocalStrategyAgent {

    // MARK: - Valuation Engine

    /// Estimates strategic value of owning `tileId` from `playerId`'s perspective.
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

            // Completes MY monopoly! Huge multiplier!
            if myCount == ids.count - 1 {
                score *= 2.15
            } else if myCount > 0 {
                score *= 1.30
            }

            // Blocks a rival's imminent monopoly!
            if maxRival == ids.count - 1 {
                score *= 1.65
            }

            // Preferred district personality bonus
            if persona.preferredGroups.contains(group) {
                score *= 1.16
            }

            // High-landing probability districts (Orange & Red are classic Monopoly ROI kings)
            if group == .orange || group == .red {
                score *= 1.12
            }
        } else if tile.kind == .transit {
            let owned = engine.ownedTransitCount(for: playerId)
            score *= (1.0 + Double(owned) * 0.25)
            if persona == .shiba { score *= 1.18 }
        } else if tile.kind == .utility {
            let owned = engine.ownedUtilityCount(for: playerId)
            score *= (owned >= 1 ? 1.35 : 0.92)
        }

        if engine.ownership[tileId]?.isMortgaged == true {
            score *= 0.65
        }

        return Int(score.rounded())
    }

    // MARK: - Jail Decision

    public static func shouldExitJailEarly(playerId: Int, in engine: GameEngine) -> (useCard: Bool, payFine: Bool, remark: String) {
        let p = engine.players[playerId]
        let unownedCount = BoardDefinition.tiles.filter { $0.isOwnable && engine.ownership[$0.id] == nil }.count
        let dangerHigh = engine.ownership.values.contains { $0.ownerId != playerId && $0.houses >= 3 }

        // Early game: leave jail ASAP to buy land. Late game with rival hotels: staying in jail is smart!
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

    // MARK: - Pre-Roll Strategy Card Planner

    public static func planPreRollCard(playerId: Int, in engine: GameEngine) -> PlannedCardPlay? {
        guard engine.config.strategyCardsEnabled, !engine.usedStrategyCardThisTurn else { return nil }
        let p = engine.players[playerId]
        guard !p.strategyCards.isEmpty else { return nil }

        let lang = engine.language

        // 1. Equalize Wealth when significantly trailing cash average
        if let card = p.strategyCards.first(where: { $0.kind == .equalizeWealth }) {
            let active = engine.activePlayers
            let avg = active.reduce(0) { $0 + $1.cash } / max(1, active.count)
            if avg - p.cash >= 220 {
                let talk = lang == .zh ? "嘿嘿，发动【均富卡】！大家有福同享！" : "Time for Equalize Cash! Sharing is caring!"
                let reason = lang == .zh ? "当前现金低于全场均值 $\(avg - p.cash)，触发均富收益最大。" : "Cash trails average by $\(avg - p.cash); Equalize Cash yields strong gain."
                return PlannedCardPlay(cardId: card.id, kind: .equalizeWealth, remoteTotal: nil, roadblockTileId: nil, targetPlayerId: nil, tableTalk: talk, reasoning: reason)
            }
        }

        // 2. Remote Dice: scan 1...12 steps ahead for highest-value landing
        if !p.isInJail, let card = p.strategyCards.first(where: { $0.kind == .remoteDice }) {
            var bestStep: Int? = nil
            var bestScore = 80 // Only spend Remote Dice if landing is clearly great
            for step in 1...12 {
                let target = (p.position + step) % BoardDefinition.tileCount
                let tile = BoardDefinition.tile(target)
                var s = 0
                if target == 0 { s += 260 }
                else if target == 20 && engine.freeParkingPot >= 150 { s += engine.freeParkingPot }
                else if tile.isOwnable, engine.ownership[target] == nil, p.cash >= tile.price {
                    s += evaluateTileValue(tileId: target, for: playerId, in: engine) - tile.price + 95
                } else if let prop = engine.ownership[target], prop.ownerId != playerId, !prop.isMortgaged {
                    s -= engine.calculateRent(for: target, diceTotal: step) * 2
                }
                if s > bestScore {
                    bestScore = s
                    bestStep = step
                }
            }
            if let step = bestStep {
                let targetName = BoardDefinition.tile((p.position + step) % BoardDefinition.tileCount).name.text(lang)
                let talk = lang == .zh ? "遥控骰子锁定 \(step) 步，精准空降【\(targetName)】！" : "Remote Dice locked on \(step) — landing straight on \(targetName)!"
                let reason = lang == .zh ? "跳过危险区域并直达高价值格 \(targetName)。" : "Bypasses rival rent zones and hits high-value tile \(targetName)."
                return PlannedCardPlay(cardId: card.id, kind: .remoteDice, remoteTotal: step, roadblockTileId: nil, targetPlayerId: nil, tableTalk: talk, reasoning: reason)
            }
        }

        // 3. Rent Shield if high-rent rival tiles lie 2...11 steps ahead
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
                let reason = lang == .zh ? "前方存在高达 $\(maxThreat) 租金威胁。" : "High rent threat ($\(maxThreat)) detected ahead."
                return PlannedCardPlay(cardId: card.id, kind: .rentShield, remoteTotal: nil, roadblockTileId: nil, targetPlayerId: nil, tableTalk: talk, reasoning: reason)
            }
        }

        // 4. Fortune Sprite when owning several properties or approaching tax
        if p.fortuneSpriteTurns == 0, let card = p.strategyCards.first(where: { $0.kind == .fortuneSprite }) {
            let ownedCount = engine.ownedTileIds(for: playerId).count
            let nearTax = (1...9).contains { BoardDefinition.tile((p.position + $0) % BoardDefinition.tileCount).kind == .tax }
            if ownedCount >= 3 || nearTax {
                let talk = lang == .zh ? "请出小财神！未来两回合收租翻喜又免税！" : "Calling the Fortune Sprite! Bonus rent & zero taxes!"
                let reason = lang == .zh ? "已拥有 \(ownedCount) 处资产或临近税格，财神收益高。" : "Strong property portfolio or nearby tax tile makes Fortune Sprite profitable."
                return PlannedCardPlay(cardId: card.id, kind: .fortuneSprite, remoteTotal: nil, roadblockTileId: nil, targetPlayerId: nil, tableTalk: talk, reasoning: reason)
            }
        }

        // 5. Roadblock on my highest-rent property right ahead of a rival
        if let card = p.strategyCards.first(where: { $0.kind == .roadblock }) {
            var bestTrap: (tileId: Int, rent: Int)? = nil
            for rival in engine.activePlayers where rival.id != playerId && !rival.isInJail {
                for step in 2...9 {
                    let tid = (rival.position + step) % BoardDefinition.tileCount
                    if !engine.roadblocks.contains(tid),
                       let prop = engine.ownership[tid],
                       prop.ownerId == playerId,
                       !prop.isMortgaged {
                        let rent = engine.calculateRent(for: tid, diceTotal: 7)
                        if rent >= 60 && rent > (bestTrap?.rent ?? 0) {
                            bestTrap = (tid, rent)
                        }
                    }
                }
            }
            if let trap = bestTrap {
                let tName = BoardDefinition.tile(trap.tileId).name.text(lang)
                let talk = lang == .zh ? "嘿嘿，在【\(tName)】放个可爱路障请大家做客~" : "Leaving a cute roadblock on \(tName) — come visit!"
                let reason = lang == .zh ? "在对手必经的高租金自有地块 \(tName) 设卡。" : "Traps rival onto high-rent owned tile \(tName)."
                return PlannedCardPlay(cardId: card.id, kind: .roadblock, remoteTotal: nil, roadblockTileId: trap.tileId, targetPlayerId: nil, tableTalk: talk, reasoning: reason)
            }
        }

        // 6. Stay Put Card on a rival currently standing on my high-rent property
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
                let reason = lang == .zh ? "对手正站在高租金地块上，停留可再收 $\(victim.1)。" : "Forces rival to pay $\(victim.1) rent again."
                return PlannedCardPlay(cardId: card.id, kind: .stayCard, remoteTotal: nil, roadblockTileId: nil, targetPlayerId: victim.0, tableTalk: talk, reasoning: reason)
            }
        }

        // 7. Buyout Ticket when cash is healthy and unowned/rival land is ahead
        if !p.hasBuyoutBuff, p.cash >= 320, let card = p.strategyCards.first(where: { $0.kind == .buyoutCard }) {
            let juicyAhead = (2...10).contains { step in
                let tid = (p.position + step) % BoardDefinition.tileCount
                let t = BoardDefinition.tile(tid)
                return t.isOwnable && t.price >= 180
            }
            if juicyAhead {
                let talk = lang == .zh ? "闪购特权卡启动，准备半价扫货！" : "Buyout Ticket ready — bargain hunting time!"
                let reason = lang == .zh ? "前方存在高价地块，闪购折扣收益显著。" : "High-value land lies ahead for 50% discount or rival buyout."
                return PlannedCardPlay(cardId: card.id, kind: .buyoutCard, remoteTotal: nil, roadblockTileId: nil, targetPlayerId: nil, tableTalk: talk, reasoning: reason)
            }
        }

        return nil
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
        let reason = lang == .zh
            ? "保留现金缓冲 $\(reserve)，送拍或许能低价捡漏。"
            : "Preserving cash reserve ($\(reserve)) and testing auction price."
        return (false, talk, reason)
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

    // MARK: - Post-Roll Building & Unmortgaging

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

        // 2. Build houses/hotels on completed monopolies (respecting even-building!)
        var builtCount = 0
        while builtCount < 4 {
            let buildable = engine.ownedTileIds(for: playerId).filter { engine.canBuildHouse(on: $0, by: playerId) }
            guard !buildable.isEmpty else { break }

            // Sort by best ROI: prefer groups up to 3 houses, preferred groups, and orange/red/lightBlue
            let best = buildable.max { a, b in
                let scoreA = buildPriority(tileId: a, playerId: playerId, engine: engine)
                let scoreB = buildPriority(tileId: b, playerId: playerId, engine: engine)
                return scoreA < scoreB
            }
            guard let target = best else { break }
            let cost = BoardDefinition.tile(target).houseCost
            let minKeep = p.difficulty == .master ? max(90, reserve - 60) : reserve
            guard engine.players[playerId].cash - cost >= minKeep else { break }
            if !engine.buildHouse(on: target, by: playerId) { break }
            builtCount += 1
        }
    }

    private static func buildPriority(tileId: Int, playerId: Int, engine: GameEngine) -> Int {
        let tile = BoardDefinition.tile(tileId)
        let houses = engine.ownership[tileId]?.houses ?? 0
        var score = tile.price
        if houses < 3 { score += 300 } // Race to 3-house ROI sweet spot
        if let g = tile.colorGroup, engine.players[playerId].persona.preferredGroups.contains(g) {
            score += 120
        }
        if tile.colorGroup == .orange || tile.colorGroup == .red { score += 100 }
        return score
    }

    // MARK: - Debt Liquidation

    public static func resolveDebtStep(debt: DebtObligation, in engine: GameEngine) {
        let pid = debt.debtorId

        // 1. If rent debt and player holds a Rent Shield in hand, use it immediately!
        if debt.isRent, let shield = engine.players[pid].strategyCards.first(where: { $0.kind == .rentShield }) {
            engine.playStrategyCard(cardId: shield.id, by: pid)
            return
        }

        // 2. Sell houses evenly until cash >= debt.amount
        while engine.players[pid].cash < debt.amount {
            let sellable = engine.ownedTileIds(for: pid).filter { engine.canSellHouse(on: $0, by: pid) }
            guard let pick = sellable.min(by: { BoardDefinition.tile($0).price < BoardDefinition.tile($1).price }) else {
                break
            }
            if !engine.sellHouse(on: pick, by: pid) { break }
        }

        // 3. Mortgage lowest-priority properties until cash >= debt.amount
        while engine.players[pid].cash < debt.amount {
            let mortgageable = engine.ownedTileIds(for: pid).filter { engine.canMortgage(tileId: $0, by: pid) }
            guard let pick = mortgageable.min(by: {
                evaluateTileValue(tileId: $0, for: pid, in: engine) < evaluateTileValue(tileId: $1, for: pid, in: engine)
            }) else {
                break
            }
            if !engine.mortgageProperty(tileId: pick, by: pid) { break }
        }

        // 4. Pay or declare bankruptcy
        if engine.players[pid].cash >= debt.amount {
            engine.settlePendingDebtIfPossible()
        } else {
            engine.declareBankruptcy()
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

        // Value received by responder vs value given by responder
        var incomingValue = Double(proposal.offeredCash + proposal.offeredJailCards * 55)
        for tid in proposal.offeredTileIds {
            incomingValue += Double(evaluateTileValue(tileId: tid, for: responderId, in: engine))
        }
        for cid in proposal.offeredCardIds {
            if let card = engine.players[proposerId].strategyCards.first(where: { $0.id == cid }) {
                incomingValue += Double(card.kind.estimatedValue)
            }
        }

        var outgoingValue = Double(proposal.requestedCash + proposal.requestedJailCards * 55)
        for tid in proposal.requestedTileIds {
            var tileVal = Double(evaluateTileValue(tileId: tid, for: responderId, in: engine))
            // Extra reluctance if giving this tile completes proposer's monopoly!
            if let group = BoardDefinition.tile(tid).colorGroup {
                let ids = BoardDefinition.tileIds(in: group)
                let proposerOwned = ids.filter { engine.ownership[$0]?.ownerId == proposerId }.count
                if proposerOwned == ids.count - 1 {
                    tileVal *= 1.35
                }
            }
            outgoingValue += tileVal
        }
        for cid in proposal.requestedCardIds {
            if let card = responder.strategyCards.first(where: { $0.id == cid }) {
                outgoingValue += Double(card.kind.estimatedValue)
            }
        }

        let generosity = responder.persona.tradeGenerosity
        let adjustedIncoming = incomingValue * generosity
        let ratio = outgoingValue > 0 ? (adjustedIncoming / outgoingValue) : 2.0

        if ratio >= 0.96 && responder.cash - proposal.requestedCash >= 60 {
            let talk = lang == .zh
                ? "成交！\(responder.name) 很喜欢这份互利方案，合作愉快！"
                : "Deal! \(responder.name) loves this trade — pleasure doing business!"
            let reason = lang == .zh
                ? "评估收到价值 $\(Int(incomingValue)) vs 付出 $\(Int(outgoingValue))，划算成交。"
                : "Received value ($\(Int(incomingValue))) matches or beats given ($\(Int(outgoingValue)))."
            return TradeResponse(verdict: .accept, tableTalk: talk, reasoning: reason, counterProposal: nil, usedLLM: false)
        }

        // If reasonably close (0.68...0.96), propose a counter-offer asking for extra cash!
        if ratio >= 0.65 && outgoingValue > incomingValue {
            let gap = Int(ceil((outgoingValue - incomingValue) / 10.0)) * 10
            let proposerCash = engine.players[proposerId].cash
            let newCashOffer = proposal.offeredCash + max(20, min(gap, max(0, proposerCash - proposal.offeredCash - 40)))
            if newCashOffer > proposal.offeredCash && newCashOffer <= proposerCash {
                var counter = proposal
                counter.offeredCash = newCashOffer
                let talk = lang == .zh
                    ? "差一点点哦！如果你愿意把现金加到 $\(newCashOffer)，我就立刻签字！"
                    : "So close! Bump the cash offer to $\(newCashOffer) and we have a deal!"
                let reason = lang == .zh
                    ? "原方案估值缺口约 $\(gap)，提出加价还价。"
                    : "Original offer short by ~$\(gap); countered with adjusted cash."
                return TradeResponse(verdict: .counter, tableTalk: talk, reasoning: reason, counterProposal: counter, usedLLM: false)
            }
        }

        let talk = lang == .zh
            ? "唔…这笔交易我有点吃亏呢，不如加点筹码再聊？"
            : "Hmm, that's a bit too steep for me! Sweeten the offer and let's talk."
        let reason = lang == .zh
            ? "收到价值 $\(Int(incomingValue)) 明显低于付出价值 $\(Int(outgoingValue))。"
            : "Incoming value ($\(Int(incomingValue))) is too low vs outgoing ($\(Int(outgoingValue)))."
        return TradeResponse(verdict: .decline, tableTalk: talk, reasoning: reason, counterProposal: nil, usedLLM: false)
    }

    // MARK: - Proactive AI Trade Idea (Optional Monopoly Swap)

    public static func craftProactiveTradeProposal(from playerId: Int, in engine: GameEngine) -> TradeProposal? {
        let p = engine.players[playerId]
        guard p.cash >= 280 else { return nil }

        // Look for any color group where AI is missing exactly 1 tile owned by a rival (unimproved)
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
            let proposal = TradeProposal(
                fromPlayerId: playerId,
                toPlayerId: rivalOwner,
                offeredCash: cashBid,
                requestedTileIds: [missingId],
                message: msg
            )
            if engine.validateTrade(proposal) {
                return proposal
            }
        }
        return nil
    }
}
