import Foundation
import Combine

/// Coordinates asynchronous AI turns, live auction AI bids, and human/AI trade negotiations.
@MainActor
public final class AgentOrchestrator: ObservableObject {

    @Published public var thinkingPlayerId: Int? = nil
    @Published public var isNegotiating: Bool = false

    private var turnTask: Task<Void, Never>? = nil

    public init() {}

    public func stop() {
        turnTask?.cancel()
        turnTask = nil
        thinkingPlayerId = nil
    }

    /// Call whenever `engine.phase`, `engine.currentPlayerIndex`, `engine.auction`, or `engine.isAIPaused` changes.
    public func scheduleIfNeeded(engine: GameEngine) {
        if engine.isAIPaused {
            turnTask?.cancel()
            thinkingPlayerId = nil
            return
        }

        switch engine.phase {
        case .lobby, .gameOver, .rollingDice, .movingPawn, .passDevice, .incomingHumanTrade:
            thinkingPlayerId = nil
            return

        case .auction:
            guard let bidderId = engine.auction?.currentBidderId,
                  engine.players.indices.contains(bidderId),
                  engine.players[bidderId].isAI else {
                thinkingPlayerId = nil
                return
            }
            launchAITask(playerId: bidderId, engine: engine) { [weak engine] in
                guard let engine, engine.phase == .auction, engine.auction?.currentBidderId == bidderId else { return }
                let (bid, talk) = LocalStrategyAgent.decideAuctionBid(for: bidderId, in: engine)
                if !talk.isEmpty {
                    engine.appendPlayerDialogue(playerId: bidderId, text: talk)
                }
                if let amount = bid {
                    engine.placeAuctionBid(amount: amount, by: bidderId)
                } else {
                    engine.passAuction(by: bidderId)
                }
            }

        case .debtResolution(let debt):
            guard engine.players.indices.contains(debt.debtorId), engine.players[debt.debtorId].isAI else {
                thinkingPlayerId = nil
                return
            }
            launchAITask(playerId: debt.debtorId, engine: engine) { [weak engine] in
                guard let engine, case .debtResolution(let currentDebt) = engine.phase else { return }
                LocalStrategyAgent.resolveDebtStep(debt: currentDebt, in: engine)
            }

        case .preRoll:
            let pid = engine.currentPlayerIndex
            guard engine.players.indices.contains(pid), engine.players[pid].isAI else {
                thinkingPlayerId = nil
                return
            }
            launchAITask(playerId: pid, engine: engine) { [weak engine] in
                guard let engine, engine.phase == .preRoll, engine.currentPlayerIndex == pid else { return }

                // 1. Optional Jail exit
                if engine.players[pid].isInJail {
                    let jailPlan = LocalStrategyAgent.shouldExitJailEarly(playerId: pid, in: engine)
                    if jailPlan.useCard {
                        engine.appendPlayerDialogue(playerId: pid, text: jailPlan.remark)
                        engine.useJailFreeCard()
                    } else if jailPlan.payFine {
                        engine.appendPlayerDialogue(playerId: pid, text: jailPlan.remark)
                        engine.payJailFine()
                    }
                }

                // 2. Optional Strategy Card play
                if let cardPlan = LocalStrategyAgent.planPreRollCard(playerId: pid, in: engine) {
                    if engine.playStrategyCard(
                        cardId: cardPlan.cardId,
                        by: pid,
                        remoteTotal: cardPlan.remoteTotal,
                        roadblockTileId: cardPlan.roadblockTileId,
                        targetPlayerId: cardPlan.targetPlayerId,
                        targetTileId: cardPlan.targetTileId,
                        targetStockId: cardPlan.targetStockId
                    ) {
                        engine.appendPlayerDialogue(playerId: pid, text: cardPlan.tableTalk, reasoning: cardPlan.reasoning)
                        let pauseNs = UInt64(450_000_000 / max(0.5, engine.aiSpeedMultiplier))
                        try? await Task.sleep(nanoseconds: pauseNs)
                    }
                }

                // 3. Pick optimal dice count for Motorcycle (1–2) or Sports Car (1–3), then roll!
                if engine.phase == .preRoll && engine.currentPlayerIndex == pid {
                    if engine.config.isRichmanFunHD && engine.players[pid].vehicle.maxDice > 1 {
                        let diceCount = LocalStrategyAgent.chooseBestDiceCount(for: pid, in: engine)
                        engine.setSelectedDiceCount(diceCount, for: pid)
                    }
                    engine.startAnimatedRoll()
                }
            }

        case .cardShop:
            let pid = engine.currentPlayerIndex
            guard engine.players.indices.contains(pid), engine.players[pid].isAI else {
                thinkingPlayerId = nil
                return
            }
            launchAITask(playerId: pid, engine: engine) { [weak engine] in
                guard let engine, engine.phase == .cardShop, engine.currentPlayerIndex == pid else { return }
                LocalStrategyAgent.handleCardShopVisit(playerId: pid, in: engine)
            }

        case .bankCounter:
            let pid = engine.currentPlayerIndex
            guard engine.players.indices.contains(pid), engine.players[pid].isAI else {
                thinkingPlayerId = nil
                return
            }
            launchAITask(playerId: pid, engine: engine) { [weak engine] in
                guard let engine, engine.phase == .bankCounter, engine.currentPlayerIndex == pid else { return }
                LocalStrategyAgent.handleBankVisit(playerId: pid, in: engine)
            }

        case .miniGame:
            let pid = engine.currentPlayerIndex
            guard engine.players.indices.contains(pid), engine.players[pid].isAI else {
                thinkingPlayerId = nil
                return
            }
            launchAITask(playerId: pid, engine: engine, extraDelayMs: 350) { [weak engine] in
                guard let engine, case .miniGame = engine.phase, engine.currentPlayerIndex == pid else { return }
                let earned = Int.random(in: 20...55)
                engine.completeMiniGame(ticketsEarned: earned)
            }

        case .commercialWheel(let wheel):
            let pid = wheel.visitorId
            guard engine.players.indices.contains(pid), engine.players[pid].isAI, !wheel.isSpinning, wheel.spunValue == nil else {
                thinkingPlayerId = nil
                return
            }
            launchAITask(playerId: pid, engine: engine, extraDelayMs: 280) { [weak engine] in
                guard let engine, case .commercialWheel(let curWheel) = engine.phase, !curWheel.isSpinning, curWheel.spunValue == nil else { return }
                engine.startAnimatedCommercialWheelSpin()
            }

        case .landmarkChoice(let tileId), .landingOwnUpgrade(let tileId):
            let pid = engine.currentPlayerIndex
            guard engine.players.indices.contains(pid), engine.players[pid].isAI else {
                thinkingPlayerId = nil
                return
            }
            launchAITask(playerId: pid, engine: engine) { [weak engine] in
                guard let engine, engine.currentPlayerIndex == pid else { return }
                let pref: CommercialLandmark = engine.players[pid].persona == .panda ? .researchLab : (engine.players[pid].persona == .duck ? .resortHotel : .shoppingMall)
                if engine.canBuildHouse(on: tileId, by: pid) && engine.players[pid].cash >= engine.effectiveBuildCost(for: tileId, builderId: pid) + 160 {
                    engine.buildHouse(on: tileId, by: pid, preferredLandmark: pref)
                }
                engine.skipOwnUpgrade()
            }

        case .landingBuyOrAuction(let tileId):
            let pid = engine.currentPlayerIndex
            guard engine.players.indices.contains(pid), engine.players[pid].isAI else {
                thinkingPlayerId = nil
                return
            }
            launchAITask(playerId: pid, engine: engine) { [weak engine] in
                guard let engine, case .landingBuyOrAuction(let tid) = engine.phase, tid == tileId, engine.currentPlayerIndex == pid else { return }

                var decision = LocalStrategyAgent.shouldBuyLandedTile(tileId: tileId, playerId: pid, in: engine)
                var usedLLM = false

                if engine.players[pid].control == .llmAgent {
                    if let llmResult = try? await LLMAgentClient.decideBuyOrAuction(tileId: tileId, playerId: pid, in: engine) {
                        decision = llmResult
                        usedLLM = true
                    }
                }

                if !decision.talk.isEmpty {
                    engine.appendPlayerDialogue(playerId: pid, text: decision.talk, reasoning: decision.reasoning, usedLLM: usedLLM)
                }

                if decision.buy {
                    engine.buyCurrentProperty()
                } else {
                    engine.startAuctionForCurrentProperty()
                }
            }

        case .eventCardReveal:
            let pid = engine.currentPlayerIndex
            guard engine.players.indices.contains(pid), engine.players[pid].isAI else {
                thinkingPlayerId = nil
                return
            }
            launchAITask(playerId: pid, engine: engine, extraDelayMs: 650) { [weak engine] in
                guard let engine, case .eventCardReveal = engine.phase, engine.currentPlayerIndex == pid else { return }
                engine.confirmEventCard()
            }

        case .postRoll:
            let pid = engine.currentPlayerIndex
            guard engine.players.indices.contains(pid), engine.players[pid].isAI else {
                thinkingPlayerId = nil
                return
            }
            launchAITask(playerId: pid, engine: engine) { [weak engine] in
                guard let engine, engine.phase == .postRoll, engine.currentPlayerIndex == pid else { return }

                // 1. Build houses/hotels & unmortgage
                LocalStrategyAgent.performPostRollManagement(playerId: pid, in: engine)

                // 2. Occasional smart monopoly-seeking trade with another AI (never interrupts human mid-flow unless subtle)
                if engine.roundNumber >= 3, Int.random(in: 0..<5) == 0,
                   let proposal = LocalStrategyAgent.craftProactiveTradeProposal(from: pid, in: engine) {
                    if engine.players[proposal.toPlayerId].isAI {
                        let resp = LocalStrategyAgent.evaluateTradeOffer(proposal, in: engine)
                        if resp.verdict == .accept {
                            engine.appendPlayerDialogue(playerId: pid, text: proposal.message)
                            engine.appendPlayerDialogue(playerId: proposal.toPlayerId, text: resp.tableTalk, reasoning: resp.reasoning)
                            engine.executeTrade(proposal)
                        }
                    } else if !engine.isSpectatorMode {
                        // Pitch to human!
                        engine.appendPlayerDialogue(playerId: pid, text: proposal.message)
                        engine.phase = .incomingHumanTrade(proposal)
                        return
                    }
                }

                if engine.phase == .postRoll && engine.currentPlayerIndex == pid {
                    engine.endTurn()
                }
            }
        }
    }

    // MARK: - Human-Initiated Trade Negotiation (Local AI or BYO LLM)

    public func pitchTrade(_ proposal: TradeProposal, in engine: GameEngine) async -> TradeResponse {
        let target = engine.players[proposal.toPlayerId]

        // Human-to-Human Pass & Play trade
        if !target.isAI {
            if !proposal.message.isEmpty {
                engine.appendPlayerDialogue(playerId: proposal.fromPlayerId, text: proposal.message)
            }
            engine.phase = .incomingHumanTrade(proposal)
            return TradeResponse(
                verdict: .decline,
                tableTalk: engine.language == .zh ? "已发送给 \(target.name) 确认！" : "Sent to \(target.name) for review!",
                reasoning: "",
                counterProposal: nil,
                usedLLM: false
            )
        }

        isNegotiating = true
        defer { isNegotiating = false }

        if !proposal.message.isEmpty {
            engine.appendPlayerDialogue(playerId: proposal.fromPlayerId, text: proposal.message)
        }

        let response: TradeResponse
        if target.control == .llmAgent {
            if let llmResp = try? await LLMAgentClient.evaluateTradeOffer(proposal, in: engine) {
                response = llmResp
            } else {
                response = LocalStrategyAgent.evaluateTradeOffer(proposal, in: engine)
            }
        } else {
            try? await Task.sleep(nanoseconds: 320_000_000)
            response = LocalStrategyAgent.evaluateTradeOffer(proposal, in: engine)
        }

        engine.appendPlayerDialogue(
            playerId: proposal.toPlayerId,
            text: response.tableTalk,
            reasoning: response.reasoning,
            usedLLM: response.usedLLM
        )

        if response.verdict == .accept {
            engine.executeTrade(proposal)
        }
        return response
    }

    // MARK: - Task Scheduler Helper

    private func launchAITask(
        playerId: Int,
        engine: GameEngine,
        extraDelayMs: Int = 0,
        work: @escaping @MainActor () async -> Void
    ) {
        turnTask?.cancel()
        thinkingPlayerId = playerId
        let speed = max(0.5, engine.aiSpeedMultiplier)
        let delayMs = Double(420 + extraDelayMs) / speed
        let delayNs = UInt64(delayMs * 1_000_000)

        turnTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: delayNs)
            guard !Task.isCancelled else { return }
            await work()
            guard !Task.isCancelled else { return }
            self?.thinkingPlayerId = nil
        }
    }
}
