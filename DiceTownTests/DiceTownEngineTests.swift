import XCTest
@testable import DiceTown

@MainActor
final class DiceTownEngineTests: XCTestCase {

    private func makeTestEngine(strategyCards: Bool = true) -> GameEngine {
        let engine = GameEngine()
        engine.soundEnabled = false
        engine.hapticsEnabled = false
        var cfg = GameConfig()
        cfg.strategyCardsEnabled = strategyCards
        cfg.fastPassAndPlayBanner = false
        let seats = GameEngine.defaultSeats(for: .soloVs3AI, language: .en)
        engine.startMatch(seats: seats, config: cfg)
        return engine
    }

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
    }

    func testMonopolyRentDoublingAndEvenBuilding() {
        let engine = makeTestEngine(strategyCards: false)
        // Assign Caramel Alley (tiles 1 and 3) to player 0
        engine.ownership[1] = PropertyOwnership(ownerId: 0)
        XCTAssertEqual(engine.calculateRent(for: 1, diceTotal: 6), 2)
        XCTAssertFalse(engine.canBuildHouse(on: 1, by: 0))

        engine.ownership[3] = PropertyOwnership(ownerId: 0)
        XCTAssertTrue(engine.ownsFullColorSet(.brown, playerId: 0))
        // Unimproved monopoly doubles base rent
        XCTAssertEqual(engine.calculateRent(for: 1, diceTotal: 6), 4)
        XCTAssertTrue(engine.canBuildHouse(on: 1, by: 0))

        // Even-building rule: build 1 on tile 1 -> cannot build 2nd on tile 1 until tile 3 has 1
        XCTAssertTrue(engine.buildHouse(on: 1, by: 0))
        XCTAssertFalse(engine.canBuildHouse(on: 1, by: 0))
        XCTAssertTrue(engine.canBuildHouse(on: 3, by: 0))
        XCTAssertTrue(engine.buildHouse(on: 3, by: 0))
        XCTAssertTrue(engine.canBuildHouse(on: 1, by: 0))
        XCTAssertEqual(engine.calculateRent(for: 1, diceTotal: 6), 10)

        // Even-selling rule: cannot mortgage while houses exist
        XCTAssertFalse(engine.canMortgage(tileId: 1, by: 0))
        XCTAssertTrue(engine.sellHouse(on: 1, by: 0))
        XCTAssertTrue(engine.sellHouse(on: 3, by: 0))
        XCTAssertTrue(engine.canMortgage(tileId: 1, by: 0))
        XCTAssertTrue(engine.mortgageProperty(tileId: 1, by: 0))
        XCTAssertEqual(engine.calculateRent(for: 1, diceTotal: 6), 0)
    }

    func testLiveAuctionAwardsHighestBidder() {
        let engine = makeTestEngine(strategyCards: false)
        // Move player 0 onto Cookie Lane (tile 1)
        engine.rollAndMoveInstant(forcedDice: (1, 0))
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
        let engine = makeTestEngine(strategyCards: false)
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
        let engine = makeTestEngine(strategyCards: true)

        // 1. Remote Dice lands on exact tile 6
        let remote = StrategyCardInstance(kind: .remoteDice)
        engine.players[0].strategyCards = [remote]
        XCTAssertTrue(engine.playStrategyCard(cardId: remote.id, by: 0, remoteTotal: 6))
        engine.rollAndMoveInstant()
        XCTAssertEqual(engine.players[0].position, 6)

        // 2. Roadblock intercepts movement early
        engine.usedStrategyCardThisTurn = false
        engine.phase = .preRoll
        let rb = StrategyCardInstance(kind: .roadblock)
        engine.players[0].strategyCards = [rb]
        XCTAssertTrue(engine.playStrategyCard(cardId: rb.id, by: 0, roadblockTileId: 9))
        XCTAssertTrue(engine.roadblocks.contains(9))
        engine.rollAndMoveInstant(forcedDice: (4, 3)) // would reach 13, stopped at 9!
        XCTAssertEqual(engine.players[0].position, 9)
        XCTAssertFalse(engine.roadblocks.contains(9))

        // 3. Rent Shield cancels rival hotel rent completely
        engine.ownership[14] = PropertyOwnership(ownerId: 1, houses: 5, isMortgaged: false)
        engine.usedStrategyCardThisTurn = false
        engine.phase = .preRoll
        let shield = StrategyCardInstance(kind: .rentShield)
        engine.players[0].strategyCards = [shield]
        let cashBefore = engine.players[0].cash
        XCTAssertTrue(engine.playStrategyCard(cardId: shield.id, by: 0))
        engine.rollAndMoveInstant(forcedDice: (2, 3)) // 9 + 5 = 14
        XCTAssertEqual(engine.players[0].position, 14)
        XCTAssertEqual(engine.players[0].cash, cashBefore)
        XCTAssertFalse(engine.players[0].hasRentShield)
    }

    func testEqualizeWealthAndFortuneSpriteAndTrade() {
        let engine = makeTestEngine(strategyCards: true)
        engine.players[0].cash = 200
        engine.players[1].cash = 1000
        engine.players[2].cash = 1400
        engine.players[3].cash = 1400
        let eq = StrategyCardInstance(kind: .equalizeWealth)
        engine.players[0].strategyCards = [eq]
        XCTAssertTrue(engine.playStrategyCard(cardId: eq.id, by: 0))
        for p in engine.players {
            XCTAssertEqual(p.cash, 1000)
        }

        // Trade property + cash atomically
        engine.ownership[1] = PropertyOwnership(ownerId: 0)
        engine.ownership[6] = PropertyOwnership(ownerId: 1)
        let proposal = TradeProposal(
            fromPlayerId: 0,
            toPlayerId: 1,
            offeredCash: 50,
            requestedCash: 0,
            offeredTileIds: [1],
            requestedTileIds: [6]
        )
        XCTAssertTrue(engine.executeTrade(proposal))
        XCTAssertEqual(engine.ownership[1]?.ownerId, 1)
        XCTAssertEqual(engine.ownership[6]?.ownerId, 0)
        XCTAssertEqual(engine.players[0].cash, 950)
        XCTAssertEqual(engine.players[1].cash, 1050)
    }

    func testFullFourAIMatchSimulationCompletesCleanly() {
        let engine = GameEngine()
        engine.soundEnabled = false
        engine.hapticsEnabled = false
        var cfg = GameConfig()
        cfg.strategyCardsEnabled = true
        cfg.turnLimit = 35
        let seats = GameEngine.defaultSeats(for: .allAIArena, language: .en)
        engine.startMatch(seats: seats, config: cfg)

        var safetySteps = 0
        while safetySteps < 900 {
            safetySteps += 1
            if case .gameOver = engine.phase { break }

            switch engine.phase {
            case .preRoll:
                let pid = engine.currentPlayerIndex
                if let plan = LocalStrategyAgent.planPreRollCard(playerId: pid, in: engine) {
                    engine.playStrategyCard(cardId: plan.cardId, by: pid, remoteTotal: plan.remoteTotal, roadblockTileId: plan.roadblockTileId, targetPlayerId: plan.targetPlayerId)
                }
                engine.rollAndMoveInstant()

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
            XCTFail("Expected 4-AI simulation to reach gameOver cleanly within 900 steps, ended in phase \(engine.phase)")
        }
    }
}
