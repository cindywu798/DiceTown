import XCTest
@testable import DiceTown

@MainActor
final class DiceTownEngineTests: XCTestCase {

    private func makeClassicEngine(strategyCards: Bool = true) -> GameEngine {
        let engine = GameEngine()
        engine.soundEnabled = false
        engine.voiceEnabled = false
        engine.hapticsEnabled = false
        var cfg = GameConfig()
        cfg.gameMode = .classicMonopoly
        cfg.strategyCardsEnabled = strategyCards
        cfg.fastPassAndPlayBanner = false
        let seats = GameEngine.defaultSeats(for: .soloVs3AI, language: .en)
        engine.startMatch(seats: seats, config: cfg)
        return engine
    }

    private func makeRichmanEngine() -> GameEngine {
        let engine = GameEngine()
        engine.soundEnabled = false
        engine.voiceEnabled = false
        engine.hapticsEnabled = false
        var cfg = GameConfig()
        cfg.gameMode = .richmanFunHD
        cfg.fastPassAndPlayBanner = false
        let seats = GameEngine.defaultSeats(for: .soloVs3AI, language: .en)
        engine.startMatch(seats: seats, config: cfg)
        engine.boardSpirits = [:] // clear random spawns for deterministic unit tests
        return engine
    }

    // MARK: - Classic Monopoly Tests

    func testBoardIntegrityAndGeometry() {
        XCTAssertEqual(BoardDefinition.tiles.count, 40)
        for i in 0..<40 {
            XCTAssertEqual(BoardDefinition.tiles[i].id, i)
            let frame = BoardDefinition.tileFrame(for: i, boardSize: 600)
            XCTAssertGreaterThan(frame.width, 0)
            XCTAssertGreaterThan(frame.height, 0)
        }
        for group in ColorGroup.allCases {
            XCTAssertEqual(BoardDefinition.tileIds(in: group).count, group.expectedCount)
        }
        XCTAssertEqual(BoardDefinition.transitTileIds.count, 4)
        XCTAssertEqual(BoardDefinition.utilityTileIds.count, 2)
        XCTAssertEqual(BoardDefinition.initialStocks().count, 6)
        XCTAssertEqual(RichmanMapLayout.nodes.count, 40)
        var uniquePlots = Set<String>()
        var uniqueRoads = Set<String>()
        for i in 0..<40 {
            let n = RichmanMapLayout.node(i)
            XCTAssertGreaterThan(n.road.x, 0)
            XCTAssertGreaterThan(n.plot.y, 0)
            uniqueRoads.insert("\(n.roadGX),\(n.roadGY)")
            uniquePlots.insert("\(n.plotGX),\(n.plotGY)")
        }
        XCTAssertEqual(uniqueRoads.count, 40)
        XCTAssertEqual(uniquePlots.count, 40)
    }

    func testMonopolyRentDoublingAndEvenBuilding() {
        let engine = makeClassicEngine(strategyCards: false)
        engine.ownership[1] = PropertyOwnership(ownerId: 0)
        XCTAssertEqual(engine.calculateRent(for: 1, diceTotal: 6), 2)
        XCTAssertFalse(engine.canBuildHouse(on: 1, by: 0))

        engine.ownership[3] = PropertyOwnership(ownerId: 0)
        XCTAssertTrue(engine.ownsFullColorSet(.brown, playerId: 0))
        XCTAssertEqual(engine.calculateRent(for: 1, diceTotal: 6), 4)
        XCTAssertTrue(engine.canBuildHouse(on: 1, by: 0))

        XCTAssertTrue(engine.buildHouse(on: 1, by: 0))
        XCTAssertFalse(engine.canBuildHouse(on: 1, by: 0))
        XCTAssertTrue(engine.canBuildHouse(on: 3, by: 0))
        XCTAssertTrue(engine.buildHouse(on: 3, by: 0))
        XCTAssertTrue(engine.canBuildHouse(on: 1, by: 0))
        XCTAssertEqual(engine.calculateRent(for: 1, diceTotal: 6), 10)

        XCTAssertFalse(engine.canMortgage(tileId: 1, by: 0))
        XCTAssertTrue(engine.sellHouse(on: 1, by: 0))
        XCTAssertTrue(engine.sellHouse(on: 3, by: 0))
        XCTAssertTrue(engine.canMortgage(tileId: 1, by: 0))
        XCTAssertTrue(engine.mortgageProperty(tileId: 1, by: 0))
        XCTAssertEqual(engine.calculateRent(for: 1, diceTotal: 6), 0)
    }

    func testLiveAuctionAwardsHighestBidder() {
        let engine = makeClassicEngine(strategyCards: false)
        engine.players[0].position = 1
        engine.phase = .landingBuyOrAuction(tileId: 1)

        engine.startAuctionForCurrentProperty()
        XCTAssertEqual(engine.phase, .auction)
        XCTAssertTrue(engine.placeAuctionBid(amount: 40, by: 0))
        XCTAssertTrue(engine.placeAuctionBid(amount: 60, by: 1))
        engine.passAuction(by: 2)
        engine.passAuction(by: 3)
        engine.passAuction(by: 0)

        XCTAssertEqual(engine.ownership[1]?.ownerId, 1)
        XCTAssertEqual(engine.players[1].cash, 1500 - 60)
    }

    func testThreeConsecutiveDoublesSendsToJail() {
        let engine = makeClassicEngine(strategyCards: false)
        engine.rollAndMoveInstant(forcedDice: (1, 1))
        if case .eventCardReveal = engine.phase { engine.confirmEventCard() }
        XCTAssertTrue(engine.canRollAgain)
        engine.phase = .preRoll

        engine.rollAndMoveInstant(forcedDice: (2, 2))
        if case .landingBuyOrAuction = engine.phase { engine.buyCurrentProperty() }
        engine.phase = .preRoll

        engine.rollAndMoveInstant(forcedDice: (3, 3))
        XCTAssertTrue(engine.players[0].isInJail)
        XCTAssertEqual(engine.players[0].position, 10)
    }

    func testStrategyCardsRemoteDiceRoadblockAndRentShield() {
        let engine = makeClassicEngine(strategyCards: true)
        let remote = StrategyCardInstance(kind: .remoteDice)
        engine.players[0].strategyCards = [remote]
        XCTAssertTrue(engine.playStrategyCard(cardId: remote.id, by: 0, remoteTotal: 6))
        engine.rollAndMoveInstant()
        XCTAssertEqual(engine.players[0].position, 6)

        engine.usedStrategyCardThisTurn = false
        engine.phase = .preRoll
        let rb = StrategyCardInstance(kind: .roadblock)
        engine.players[0].strategyCards = [rb]
        XCTAssertTrue(engine.playStrategyCard(cardId: rb.id, by: 0, roadblockTileId: 9))
        XCTAssertTrue(engine.roadblocks.contains(9))
        engine.rollAndMoveInstant(forcedDice: (4, 3))
        XCTAssertEqual(engine.players[0].position, 9)
        XCTAssertFalse(engine.roadblocks.contains(9))

        engine.ownership[14] = PropertyOwnership(ownerId: 1, houses: 5, isMortgaged: false)
        engine.usedStrategyCardThisTurn = false
        engine.phase = .preRoll
        let shield = StrategyCardInstance(kind: .rentShield)
        engine.players[0].strategyCards = [shield]
        let cashBefore = engine.players[0].cash
        XCTAssertTrue(engine.playStrategyCard(cardId: shield.id, by: 0))
        engine.rollAndMoveInstant(forcedDice: (2, 3))
        XCTAssertEqual(engine.players[0].position, 14)
        XCTAssertEqual(engine.players[0].cash, cashBefore)
        XCTAssertFalse(engine.players[0].hasRentShield)
    }

    func testEqualizeWealthAndTrade() {
        let engine = makeClassicEngine(strategyCards: true)
        engine.players[0].cash = 200
        engine.players[1].cash = 1000
        engine.players[2].cash = 1400
        engine.players[3].cash = 1400
        let eq = StrategyCardInstance(kind: .equalizeWealth)
        engine.players[0].strategyCards = [eq]
        XCTAssertTrue(engine.playStrategyCard(cardId: eq.id, by: 0))
        for p in engine.players { XCTAssertEqual(p.cash, 1000) }

        engine.ownership[1] = PropertyOwnership(ownerId: 0)
        engine.ownership[6] = PropertyOwnership(ownerId: 1)
        let proposal = TradeProposal(fromPlayerId: 0, toPlayerId: 1, offeredCash: 50, requestedCash: 0, offeredTileIds: [1], requestedTileIds: [6])
        XCTAssertTrue(engine.executeTrade(proposal))
        XCTAssertEqual(engine.ownership[1]?.ownerId, 1)
        XCTAssertEqual(engine.ownership[6]?.ownerId, 0)
        XCTAssertEqual(engine.players[0].cash, 950)
        XCTAssertEqual(engine.players[1].cash, 1050)
    }

    // MARK: - Richman 4 Fun HD Mode Tests

    func testRichmanRoamingSpiritsAndBanishCard() {
        let engine = makeRichmanEngine()

        // 1. Wealth Spirit blocks rent completely!
        engine.ownership[6] = PropertyOwnership(ownerId: 1, houses: 4)
        engine.attachSpirit(.wealth, to: 0)
        let startCash = engine.players[0].cash
        engine.rollAndMoveInstant(forcedDice: (3, 3))
        XCTAssertEqual(engine.players[0].position, 6)
        XCTAssertEqual(engine.players[0].cash, startCash)

        // 2. Land Spirit claims rival unbuilt property FREE!
        engine.phase = .preRoll
        engine.ownership[9] = PropertyOwnership(ownerId: 1, houses: 0)
        engine.attachSpirit(.land, to: 0)
        engine.rollAndMoveInstant(forcedDice: (1, 2))
        XCTAssertEqual(engine.players[0].position, 9)
        XCTAssertEqual(engine.ownership[9]?.ownerId, 0)

        // 3. Banish Spirit Card removes Misfortune Imp!
        engine.phase = .preRoll
        engine.usedStrategyCardThisTurn = false
        engine.attachSpirit(.misfortune, to: 0)
        let banish = StrategyCardInstance(kind: .banishSpirit)
        engine.players[0].strategyCards = [banish]
        XCTAssertTrue(engine.playStrategyCard(cardId: banish.id, by: 0))
        XCTAssertNil(engine.players[0].attachedSpirit)
    }

    func testRichmanStockMarketRedBlackCardsAndBank() {
        let engine = makeRichmanEngine()
        let initialPrice = engine.stocks[0].price // SWEET = 40
        XCTAssertTrue(engine.buyStock(ticker: "SWEET", shares: 10, by: 0))
        XCTAssertEqual(engine.stocks[0].shares(for: 0), 10)
        XCTAssertEqual(engine.players[0].cash, 1500 - initialPrice * 10)

        // Play Red Bull Card -> guaranteed +10% limit up
        let redCard = StrategyCardInstance(kind: .redStockCard)
        engine.players[0].strategyCards = [redCard]
        XCTAssertTrue(engine.playStrategyCard(cardId: redCard.id, by: 0, targetStockId: "SWEET"))
        engine.tickStockMarket()
        XCTAssertEqual(engine.stocks[0].price, Int((Double(initialPrice) * 1.10).rounded()))

        // Bank deposit & withdraw
        let cashBeforeDep = engine.players[0].cash
        let bankBeforeDep = engine.players[0].bankDeposit
        XCTAssertTrue(engine.depositToBank(amount: 200, by: 0))
        XCTAssertEqual(engine.players[0].cash, cashBeforeDep - 200)
        XCTAssertEqual(engine.players[0].bankDeposit, bankBeforeDep + 200)
        XCTAssertTrue(engine.withdrawFromBank(amount: 100, by: 0))
        XCTAssertEqual(engine.players[0].bankDeposit, bankBeforeDep + 100)
    }

    func testRichmanCardShopMiniGameAndTimeBombClinic() {
        let engine = makeRichmanEngine()

        // Landing on tile 2 opens Card Shop
        engine.rollAndMoveInstant(forcedDice: (1, 1))
        XCTAssertEqual(engine.phase, .cardShop)
        let ticketsBefore = engine.players[0].pointTickets
        engine.players[0].strategyCards = []
        XCTAssertTrue(engine.buyCardFromShop(kind: .timeBomb, by: 0))
        XCTAssertEqual(engine.players[0].pointTickets, ticketsBefore - StrategyCardKind.timeBomb.ticketCost)
        engine.closeCardShop()

        // Landing on tile 7 triggers Arcade Mini-Game -> awards tickets
        engine.phase = .preRoll
        engine.rollAndMoveInstant(forcedDice: (2, 3)) // 2 + 5 = 7
        if case .miniGame = engine.phase {
            let tBefore = engine.players[0].pointTickets
            engine.completeMiniGame(ticketsEarned: 45)
            XCTAssertEqual(engine.players[0].pointTickets, tBefore + 45)
        } else {
            XCTFail("Expected tile 7 to trigger miniGame in Richman Fun HD mode")
        }

        // Plant Time Bomb at 9: passing over it (7 -> 11) does NOT trigger; landing directly on 9 DOES send to Clinic!
        engine.phase = .preRoll
        engine.usedStrategyCardThisTurn = false
        let bomb = StrategyCardInstance(kind: .timeBomb)
        engine.players[0].strategyCards = [bomb]
        XCTAssertTrue(engine.playStrategyCard(cardId: bomb.id, by: 0, roadblockTileId: 9))
        engine.rollAndMoveInstant(forcedDice: (2, 2)) // 7 -> 11, passes over bomb at 9 safely!
        XCTAssertEqual(engine.players[0].position, 11)
        XCTAssertEqual(engine.players[0].clinicTurns, 0)
        XCTAssertTrue(engine.timeBombs.contains(9))

        // Now land directly on 9 -> triggers Time Bomb -> Town Clinic for 2 turns!
        engine.players[0].position = 7
        engine.phase = .preRoll
        engine.rollAndMoveInstant(forcedDice: (1, 1)) // 7 -> 9 exact landing!
        XCTAssertEqual(engine.players[0].position, 10)
        XCTAssertEqual(engine.players[0].clinicTurns, 2)
        XCTAssertFalse(engine.timeBombs.contains(9))
    }

    func testRichmanFreeUpgradeMonsterAndCommercialLandmark() {
        let engine = makeRichmanEngine()
        // Richman mode allows upgrading without owning full color set — when standing on the tile!
        engine.ownership[1] = PropertyOwnership(ownerId: 0, houses: 4)
        engine.players[0].position = 1
        XCTAssertTrue(engine.canBuildHouse(on: 1, by: 0))
        XCTAssertTrue(engine.buildHouse(on: 1, by: 0, preferredLandmark: .shoppingMall))
        XCTAssertEqual(engine.ownership[1]?.landmark, .shoppingMall)
        // Shopping Mall boosts hotel rent ($250) by +25% -> $313
        XCTAssertEqual(engine.calculateRent(for: 1, diceTotal: 6), 313)

        // Dino Stomp (Monster Card) stomps rival's Lv.5 landmark down to Lv.3!
        engine.ownership[3] = PropertyOwnership(ownerId: 1, houses: 5, landmark: .resortHotel)
        let dino = StrategyCardInstance(kind: .monsterCard)
        engine.players[0].strategyCards = [dino]
        XCTAssertTrue(engine.playStrategyCard(cardId: dino.id, by: 0, targetTileId: 3))
        XCTAssertEqual(engine.ownership[3]?.houses, 3)
        XCTAssertNil(engine.ownership[3]?.landmark)
    }

    func testRichmanTwoTileBigCommercialLotSyncAndSpecialBuildings() {
        let engine = makeRichmanEngine()
        // Tiles 8 & 9 form a fused 2-Tile Big Commercial Lot (Mint Mega Plaza, price $220)
        XCTAssertEqual(BoardDefinition.bigCommercialLots.count, 4)
        XCTAssertEqual(BoardDefinition.linkedTileIds(for: 8, mode: .richmanFunHD), [8, 9])

        engine.players[0].position = 8
        engine.phase = .landingBuyOrAuction(tileId: 8)
        let cashBefore = engine.players[0].cash
        engine.buyCurrentProperty()

        XCTAssertEqual(engine.players[0].cash, cashBefore - 220)
        XCTAssertEqual(engine.ownership[8]?.ownerId, 0)
        XCTAssertEqual(engine.ownership[9]?.ownerId, 0)

        // Building Research Lab on tile 9 (linked to standing tile 8) syncs BOTH 8 & 9 and awards +20 Point Tickets!
        let ticketsBefore = engine.players[0].pointTickets
        XCTAssertTrue(engine.buildHouse(on: 9, by: 0, preferredLandmark: .researchLab))
        XCTAssertEqual(engine.ownership[8]?.houses, 1)
        XCTAssertEqual(engine.ownership[9]?.houses, 1)
        XCTAssertEqual(engine.ownership[8]?.landmark, .researchLab)
        XCTAssertEqual(engine.ownership[9]?.landmark, .researchLab)
        XCTAssertEqual(engine.players[0].pointTickets, ticketsBefore + 20)
    }

    func testRichmanV15FiveAuthenticRules() {
        let engine = makeRichmanEngine()

        // Rule 5: Card hand cap is 20, and cards are playable BOTH pre-roll AND post-roll (multiple per turn)!
        XCTAssertEqual(engine.maxHandSize, 20)
        let c1 = StrategyCardInstance(kind: .rentShield)
        let c2 = StrategyCardInstance(kind: .buyoutCard)
        let c3 = StrategyCardInstance(kind: .remoteDice)
        engine.players[0].strategyCards = [c1, c2, c3]
        engine.phase = .preRoll
        XCTAssertTrue(engine.playStrategyCard(cardId: c1.id, by: 0))
        XCTAssertTrue(engine.playStrategyCard(cardId: c2.id, by: 0)) // 2nd card in same turn works!
        engine.phase = .postRoll
        XCTAssertTrue(engine.playStrategyCard(cardId: c3.id, by: 0, remoteTotal: 4)) // Post-roll card works!
        XCTAssertEqual(engine.players[0].pendingRemoteRoll, 4)

        // Rule 2: Visit-only 1× upgrade + strictly escalating build costs!
        engine.ownership[1] = PropertyOwnership(ownerId: 0, houses: 0)
        engine.players[0].position = 0 // NOT standing on tile 1!
        XCTAssertFalse(engine.canBuildHouse(on: 1, by: 0))
        engine.players[0].position = 1 // Standing on tile 1!
        let costLv0 = engine.effectiveBuildCost(for: 1, fromLevel: 0)
        let costLv1 = engine.effectiveBuildCost(for: 1, fromLevel: 1)
        let costLv2 = engine.effectiveBuildCost(for: 1, fromLevel: 2)
        XCTAssertLessThan(costLv0, costLv1)
        XCTAssertLessThan(costLv1, costLv2)
        XCTAssertTrue(engine.buildHouse(on: 1, by: 0))
        XCTAssertFalse(engine.canBuildHouse(on: 1, by: 0)) // Max 1 upgrade per visit!

        // Rule 3: Same-street contiguous properties combine rent!
        engine.ownership[1] = PropertyOwnership(ownerId: 0, houses: 2) // rent 30
        engine.ownership[3] = PropertyOwnership(ownerId: 0, houses: 2) // rent 60
        engine.ownership[6] = PropertyOwnership(ownerId: 0, houses: 2) // rent 90
        XCTAssertEqual(engine.connectedStreetChain(for: 1), [1, 3, 6])
        XCTAssertEqual(engine.calculateRent(for: 1, diceTotal: 5), 30 + 60 + 90)
        // Breaking tile 3 splits the chain so 1 and 6 no longer combine
        engine.ownership.removeValue(forKey: 3)
        XCTAssertEqual(engine.connectedStreetChain(for: 1), [1])
        XCTAssertEqual(engine.calculateRent(for: 1, diceTotal: 5), 30)

        // Rule 1: 2-tile Hotel & Shopping Mall trigger 1–6 random wheel + Hotel stay days!
        engine.ownership[8] = PropertyOwnership(ownerId: 0, houses: 2, landmark: .resortHotel)
        engine.ownership[9] = PropertyOwnership(ownerId: 0, houses: 2, landmark: .resortHotel)
        engine.currentPlayerIndex = 1
        engine.players[1].position = 5
        engine.players[1].cash = 1000
        engine.phase = .preRoll
        engine.rollAndMoveInstant(forcedDice: (1, 2)) // lands on 8 (2-tile Hotel!)
        if case .commercialWheel(let wheel) = engine.phase {
            XCTAssertEqual(wheel.landmark, .resortHotel)
            let expectedBill = wheel.unitAmount * 4
            engine.spinCommercialWheel(forcedRoll: 4)
            XCTAssertEqual(engine.players[1].hotelStayTurns, 4)
            XCTAssertEqual(engine.players[1].cash, 1000 - expectedBill)
        } else {
            XCTFail("Expected .commercialWheel when landing on rival 2-tile Resort Hotel, got \(engine.phase)")
        }

        // Next turn while staying at hotel: decrements stay turns without re-charging rent!
        let cashWhileStaying = engine.players[1].cash
        engine.phase = .preRoll
        engine.rollAndMoveInstant(forcedDice: (3, 3))
        XCTAssertEqual(engine.players[1].hotelStayTurns, 3)
        XCTAssertEqual(engine.players[1].cash, cashWhileStaying)

        // Rule 4: Zero-cash debtor with land triggers forced land auction/liquidation (no -$0 zombie!)
        engine.ownership[31] = PropertyOwnership(ownerId: 0, houses: 3, landmark: .shoppingMall)
        engine.ownership[32] = PropertyOwnership(ownerId: 0, houses: 3, landmark: .shoppingMall)
        engine.ownership[39] = PropertyOwnership(ownerId: 2, houses: 1)
        engine.currentPlayerIndex = 2
        engine.players[2].position = 29
        engine.players[2].cash = 0
        engine.players[2].bankDeposit = 0
        engine.phase = .preRoll
        engine.rollAndMoveInstant(forcedDice: (1, 1)) // lands on 31 (2-tile Shopping Mall!)
        if case .commercialWheel = engine.phase {
            engine.spinCommercialWheel(forcedRoll: 6)
        }
        if case .debtResolution(let debt) = engine.phase {
            LocalStrategyAgent.resolveDebtStep(debt: debt, in: engine)
            // Player 2 must have liquidated tile 39 and either paid or gone bankrupt!
            XCTAssertTrue(engine.ownership[39]?.ownerId != 2 || engine.players[2].isBankrupt)
        } else {
            XCTFail("Expected .debtResolution for $0 cash player landing on 2-tile Mall, got \(engine.phase)")
        }
    }

    func testFullFourAIRichmanFunHDSimulationCompletesCleanly() {
        let engine = GameEngine()
        engine.soundEnabled = false
        engine.voiceEnabled = false
        engine.hapticsEnabled = false
        var cfg = GameConfig()
        cfg.gameMode = .richmanFunHD
        cfg.turnLimit = 30
        let seats = GameEngine.defaultSeats(for: .allAIArena, language: .en)
        engine.startMatch(seats: seats, config: cfg)

        var safetySteps = 0
        while safetySteps < 1500 {
            safetySteps += 1
            if case .gameOver = engine.phase { break }

            switch engine.phase {
            case .preRoll:
                let pid = engine.currentPlayerIndex
                if let plan = LocalStrategyAgent.planPreRollCard(playerId: pid, in: engine) {
                    engine.playStrategyCard(
                        cardId: plan.cardId,
                        by: pid,
                        remoteTotal: plan.remoteTotal,
                        roadblockTileId: plan.roadblockTileId,
                        targetPlayerId: plan.targetPlayerId,
                        targetTileId: plan.targetTileId,
                        targetStockId: plan.targetStockId
                    )
                }
                engine.rollAndMoveInstant()

            case .cardShop:
                LocalStrategyAgent.handleCardShopVisit(playerId: engine.currentPlayerIndex, in: engine)

            case .bankCounter:
                LocalStrategyAgent.handleBankVisit(playerId: engine.currentPlayerIndex, in: engine)

            case .miniGame:
                engine.completeMiniGame(ticketsEarned: 35)

            case .commercialWheel:
                engine.spinCommercialWheel()

            case .landingOwnUpgrade(let tid), .landmarkChoice(let tid):
                let pid = engine.currentPlayerIndex
                if engine.canBuildHouse(on: tid, by: pid) && engine.players[pid].cash >= engine.effectiveBuildCost(for: tid) + 150 {
                    engine.upgradeCurrentProperty(preferredLandmark: .shoppingMall)
                } else {
                    engine.skipOwnUpgrade()
                }

            case .landingBuyOrAuction(let tid):
                let pid = engine.currentPlayerIndex
                let decision = LocalStrategyAgent.shouldBuyLandedTile(tileId: tid, playerId: pid, in: engine)
                if decision.buy { engine.buyCurrentProperty() }
                else { engine.startAuctionForCurrentProperty() }

            case .auction:
                if let bidder = engine.auction?.currentBidderId {
                    let (bid, _) = LocalStrategyAgent.decideAuctionBid(for: bidder, in: engine)
                    if let amt = bid { engine.placeAuctionBid(amount: amt, by: bidder) }
                    else { engine.passAuction(by: bidder) }
                }

            case .eventCardReveal:
                engine.confirmEventCard()

            case .debtResolution(let debt):
                LocalStrategyAgent.resolveDebtStep(debt: debt, in: engine)

            case .postRoll:
                LocalStrategyAgent.performPostRollManagement(playerId: engine.currentPlayerIndex, in: engine)
                engine.endTurn()

            default:
                break
            }
        }

        if case .gameOver(let winnerId) = engine.phase {
            XCTAssertTrue(engine.players.indices.contains(winnerId))
            XCTAssertFalse(engine.players[winnerId].isBankrupt)
        } else {
            XCTFail("Expected Richman Fun HD 4-AI simulation to finish cleanly, ended in \(engine.phase)")
        }
    }

    func testRichmanV16VehiclesMultiDiceSpiritPossessionAndDirectMapTargets() {
        let engine = makeRichmanEngine()

        // 1. Default On Foot = 1 Die (1–6 steps), Motorcycle = 2 Dice (selectable 1–2), Sports Car = 3 Dice (selectable 1–3)!
        XCTAssertEqual(engine.players[0].vehicle, .foot)
        XCTAssertEqual(engine.effectiveDiceCount(for: 0), 1)
        engine.rollAndMoveInstant()
        XCTAssertEqual(engine.diceValues.count, 1)
        XCTAssertTrue((1...6).contains(engine.players[0].position))

        // Equip Motorcycle via card -> switches to 2 dice and allows toggling 1 or 2 dice!
        engine.phase = .preRoll
        engine.players[0].position = 0
        let motoCard = StrategyCardInstance(kind: .motorcycleCard)
        engine.players[0].strategyCards = [motoCard]
        XCTAssertTrue(engine.playStrategyCard(cardId: motoCard.id, by: 0))
        XCTAssertEqual(engine.players[0].vehicle, .motorcycle)
        XCTAssertEqual(engine.effectiveDiceCount(for: 0), 2)
        engine.setSelectedDiceCount(1, for: 0)
        XCTAssertEqual(engine.effectiveDiceCount(for: 0), 1)
        engine.setSelectedDiceCount(2, for: 0)
        XCTAssertEqual(engine.effectiveDiceCount(for: 0), 2)
        engine.rollAndMoveInstant(forcedDiceList: [4, 5])
        XCTAssertEqual(engine.diceValues, [4, 5])
        XCTAssertEqual(engine.players[0].position, 9)

        // Equip Sports Car via card -> switches to 3 dice (3–18 steps) and Remote Dice up to 18!
        engine.phase = .preRoll
        engine.players[0].position = 0
        let carCard = StrategyCardInstance(kind: .carCard)
        engine.players[0].strategyCards = [carCard]
        XCTAssertTrue(engine.playStrategyCard(cardId: carCard.id, by: 0))
        XCTAssertEqual(engine.players[0].vehicle, .car)
        XCTAssertEqual(engine.effectiveDiceCount(for: 0), 3)
        XCTAssertEqual(engine.maxRemoteDiceSteps(for: 0), 18)
        engine.rollAndMoveInstant(forcedDiceList: [6, 5, 4])
        XCTAssertEqual(engine.diceValues, [6, 5, 4])
        XCTAssertEqual(engine.players[0].position, 15)

        // 2. Direct On-Map Target Ranges (Roadblock/TimeBomb ±10 both ahead and behind; Remote Dice 1–18 with Car)
        engine.players[0].position = 5
        let rbTargets = engine.validMapTargetTiles(for: .roadblock, playerId: 0)
        XCTAssertTrue(rbTargets.contains(15)) // +10 ahead
        XCTAssertTrue(rbTargets.contains(35)) // -10 behind (wrapped!)
        XCTAssertFalse(rbTargets.contains(5)) // not self tile
        let remoteTargets = engine.validMapTargetTiles(for: .remoteDice, playerId: 0)
        XCTAssertEqual(remoteTargets.count, 18)
        XCTAssertTrue(remoteTargets.contains(23)) // +18 with Car!

        // 3. Wealth God (大财神) free land buy + free upgrade + kicks away Misfortune God!
        engine.attachSpirit(.misfortune, to: 0)
        XCTAssertEqual(engine.players[0].attachedSpirit?.kind, .misfortune)
        let normalPrice = BoardDefinition.tile(6).price
        XCTAssertGreaterThan(engine.effectivePurchasePrice(for: 6, buyerId: 0), normalPrice) // Misfortune +50%!

        engine.attachSpirit(.wealth, to: 0)
        XCTAssertEqual(engine.players[0].attachedSpirit?.kind, .wealth) // Kicked away Misfortune!
        XCTAssertEqual(engine.effectivePurchasePrice(for: 6, buyerId: 0), 0) // Wealth God FREE buy!
        let cashBeforeBuy = engine.players[0].cash
        engine.players[0].position = 6
        engine.phase = .landingBuyOrAuction(tileId: 6)
        engine.buyCurrentProperty()
        XCTAssertEqual(engine.ownership[6]?.ownerId, 0)
        XCTAssertEqual(engine.players[0].cash, cashBeforeBuy) // $0 spent!

        // Wealth God FREE upgrade when standing on own tile!
        engine.upgradedThisTurn = false
        XCTAssertEqual(engine.effectiveBuildCost(for: 6, builderId: 0), 0)
        XCTAssertTrue(engine.buildHouse(on: 6, by: 0))
        XCTAssertEqual(engine.ownership[6]?.houses, 1)
        XCTAssertEqual(engine.players[0].cash, cashBeforeBuy) // Still $0 spent!

        // 4. Pass-by Transfer of Misfortune God (祸水东引 — passing rival transfers Misfortune God!)
        engine.attachSpirit(.misfortune, to: 0)
        engine.players[0].position = 10
        engine.players[1].position = 12
        engine.players[1].attachedSpirit = nil
        engine.phase = .preRoll
        engine.rollAndMoveInstant(forcedDiceList: [4]) // walks 11 -> 12 (passes player 1!) -> 13 -> 14
        // 5. Roaming Spirits trigger ONLY when stopping on that tile, NOT when merely passing over!
        engine.players[0].attachedSpirit = nil
        engine.boardSpirits = [16: .wealth, 18: .misfortune]
        engine.players[0].position = 15
        engine.phase = .preRoll
        engine.rollAndMoveInstant(forcedDiceList: [2]) // 15 -> 17, passes over Wealth God at 16 without picking up!
        XCTAssertEqual(engine.players[0].position, 17)
        XCTAssertNil(engine.players[0].attachedSpirit)
        XCTAssertEqual(engine.boardSpirits[16], .wealth)
        if engine.phase == .bankCounter { engine.closeBankCounter() }
        engine.phase = .preRoll
        engine.rollAndMoveInstant(forcedDiceList: [1]) // 17 -> 18, lands directly on Misfortune God at 18!
        XCTAssertEqual(engine.players[0].position, 18)
        XCTAssertEqual(engine.players[0].attachedSpirit?.kind, .misfortune)
        XCTAssertNil(engine.boardSpirits[18])
    }
}
