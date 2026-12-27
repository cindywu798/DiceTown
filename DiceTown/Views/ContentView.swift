import SwiftUI

/// Master responsive iPad-landscape / iPhone-portrait root view for DiceTown
/// supporting both Classic Monopoly and Richman 4 Fun HD Mode.
public struct ContentView: View {
    @EnvironmentObject var engine: GameEngine
    @EnvironmentObject var orchestrator: AgentOrchestrator

    @State private var showingTradeSheet: Bool = false
    @State private var showingStocksSheet: Bool = false
    @State private var showingBankSheet: Bool = false
    @State private var showingCardShopSheet: Bool = false
    @State private var showingRulesSheet: Bool = false
    @State private var activeCardToPlay: StrategyCardInstance? = nil
    @State private var activeMiniGame: MiniGameKind? = nil

    public init() {}

    public var body: some View {
        ZStack {
            if engine.phase == .lobby {
                LobbyView()
                    .transition(.opacity)
            } else {
                tabletopStage
                    .transition(.opacity)
            }

            if case .passDevice(let nextId) = engine.phase, engine.players.indices.contains(nextId) {
                passDeviceOverlay(player: engine.players[nextId])
            }

            if case .gameOver(let winnerId) = engine.phase, engine.players.indices.contains(winnerId) {
                victoryOverlay(winner: engine.players[winnerId])
            }
        }
        .animation(.easeInOut(duration: 0.22), value: engine.phase == .lobby)
        .sheet(isPresented: $showingTradeSheet) {
            TradeSheetView()
                .environmentObject(engine)
                .environmentObject(orchestrator)
        }
        .sheet(isPresented: $showingStocksSheet) {
            StockMarketSheet()
                .environmentObject(engine)
        }
        .sheet(isPresented: $showingBankSheet, onDismiss: {
            if engine.phase == .bankCounter { engine.closeBankCounter() }
        }) {
            BankCounterSheet()
                .environmentObject(engine)
        }
        .sheet(isPresented: $showingCardShopSheet, onDismiss: {
            if engine.phase == .cardShop { engine.closeCardShop() }
        }) {
            CardShopSheet()
                .environmentObject(engine)
        }
        .sheet(isPresented: $showingRulesSheet) {
            RulesGuideSheet()
                .environmentObject(engine)
        }
        .sheet(item: selectedTileBinding) { wrapper in
            TileDeedSheet(tileId: wrapper.id)
                .environmentObject(engine)
        }
        .sheet(item: $activeCardToPlay) { card in
            StrategyCardUseSheet(card: card)
                .environmentObject(engine)
        }
        .sheet(item: $activeMiniGame, onDismiss: {
            if case .miniGame = engine.phase {
                engine.completeMiniGame(ticketsEarned: Int.random(in: 20...65), wasSkipped: true)
            }
        }) { game in
            MiniGameModalView(game: game, isPracticeMode: false) { earned, skipped in
                activeMiniGame = nil
                engine.completeMiniGame(ticketsEarned: earned, wasSkipped: skipped)
            }
            .environmentObject(engine)
        }
        .onChange(of: engine.phase) { newPhase in
            handleHumanModalPhases(newPhase)
            orchestrator.scheduleIfNeeded(engine: engine)
        }
        .onChange(of: engine.currentPlayerIndex) { _ in
            orchestrator.scheduleIfNeeded(engine: engine)
        }
        .onChange(of: engine.auction) { _ in
            orchestrator.scheduleIfNeeded(engine: engine)
        }
    }

    private func handleHumanModalPhases(_ newPhase: TurnPhase) {
        guard !engine.players.isEmpty, !engine.currentPlayer.isAI else { return }
        switch newPhase {
        case .cardShop:
            showingCardShopSheet = true
        case .bankCounter:
            showingBankSheet = true
        case .miniGame(let game):
            activeMiniGame = game
        default:
            break
        }
    }

    private struct TileIDWrapper: Identifiable {
        let id: Int
    }

    private var selectedTileBinding: Binding<TileIDWrapper?> {
        Binding(
            get: { engine.selectedTileId.map { TileIDWrapper(id: $0) } },
            set: { engine.selectedTileId = $0?.id }
        )
    }

    private var tabletopStage: some View {
        Group {
            if engine.config.isRichmanFunHD {
                Richman4FunSceneView(
                    onOpenTrade: { showingTradeSheet = true },
                    onOpenStocks: { showingStocksSheet = true },
                    onOpenBank: { showingBankSheet = true },
                    onOpenRules: { showingRulesSheet = true },
                    onOpenCardPicker: { activeCardToPlay = $0 }
                )
            } else {
                classicMonopolyStage
            }
        }
    }

    private var classicMonopolyStage: some View {
        GeometryReader { geo in
            let isLandscapeSplit = geo.size.width >= 820 && geo.size.width > geo.size.height * 0.95

            ZStack {
                LinearGradient(
                    colors: [CartoonPalette.creamBg, CartoonPalette.mintBg],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                if isLandscapeSplit {
                    HStack(spacing: 12) {
                        TabletopBoardView(
                            onOpenTrade: { showingTradeSheet = true },
                            onOpenStocks: { showingStocksSheet = true },
                            onOpenCardPicker: { activeCardToPlay = $0 }
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        SidePanelView(
                            onOpenTrade: { showingTradeSheet = true },
                            onOpenStocks: { showingStocksSheet = true },
                            onOpenBank: { showingBankSheet = true },
                            onOpenRules: { showingRulesSheet = true },
                            onOpenCardPicker: { activeCardToPlay = $0 }
                        )
                        .frame(width: min(395, max(320, geo.size.width * 0.34)))
                        .padding(.vertical, 8)
                    }
                    .padding(.horizontal, 12)
                } else {
                    VStack(spacing: 10) {
                        TabletopBoardView(
                            onOpenTrade: { showingTradeSheet = true },
                            onOpenStocks: { showingStocksSheet = true },
                            onOpenCardPicker: { activeCardToPlay = $0 }
                        )
                        .frame(height: min(geo.size.width - 12, geo.size.height * 0.56))

                        SidePanelView(
                            onOpenTrade: { showingTradeSheet = true },
                            onOpenStocks: { showingStocksSheet = true },
                            onOpenBank: { showingBankSheet = true },
                            onOpenRules: { showingRulesSheet = true },
                            onOpenCardPicker: { activeCardToPlay = $0 }
                        )
                        .frame(maxHeight: .infinity)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                }
            }
        }
    }

    private func passDeviceOverlay(player: PlayerState) -> some View {
        let lang = engine.language
        return ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 14) {
                CartoonAvatarView(persona: player.persona, size: 84)
                Text(lang == .zh ? "请把 iPad 传给 \(player.name)！" : "Pass iPad to \(player.name)!")
                    .font(.system(size: 24, weight: .black, design: .rounded)).foregroundStyle(CartoonPalette.ink)
                Text(lang == .zh ? "当前现金 $\(player.cash) · 手牌 \(player.strategyCards.count) 张" : "Cash $\(player.cash) · \(player.strategyCards.count) Cards")
                    .font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(CartoonPalette.inkSoft)
                Button(lang == .zh ? "我准备好啦，开始回合！" : "Ready — Start My Turn!") {
                    engine.confirmPassDevice()
                }
                .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral, cornerRadius: 18))
            }
            .padding(28).frame(maxWidth: 420)
            .cartoonCard(fill: CartoonPalette.creamBg, cornerRadius: 26, strokeWidth: 3, shadowOffset: 6)
        }
    }

    private func victoryOverlay(winner: PlayerState) -> some View {
        let lang = engine.language
        let ranked = engine.players.sorted { engine.netWorth(of: $0.id) > engine.netWorth(of: $1.id) }

        return ZStack {
            Color.black.opacity(0.52).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("👑🎉🏆").font(.system(size: 46))
                CartoonAvatarView(persona: winner.persona, size: 92)
                Text(lang == .zh ? "\(winner.name) 荣获骰子小镇首富！" : "\(winner.name) Wins DiceTown!")
                    .font(.system(size: 26, weight: .black, design: .rounded)).foregroundStyle(CartoonPalette.ink).multilineTextAlignment(.center)

                VStack(spacing: 6) {
                    ForEach(Array(ranked.enumerated()), id: \.element.id) { idx, p in
                        HStack {
                            Text("#\(idx + 1)").font(.system(.subheadline, design: .rounded).weight(.black)).foregroundStyle(idx == 0 ? CartoonPalette.coral : CartoonPalette.inkSoft).frame(width: 28)
                            CartoonAvatarView(persona: p.persona, size: 28, showShadow: false)
                            Text(p.name).font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(CartoonPalette.ink)
                            Spacer()
                            Text(p.isBankrupt ? (lang == .zh ? "破产" : "Bankrupt") : "$\(engine.netWorth(of: p.id))")
                                .font(.system(.subheadline, design: .rounded).weight(.black)).foregroundStyle(p.isBankrupt ? .gray : CartoonPalette.mint)
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 10).fill(idx == 0 ? Color(hex: "#FFF6CC") : .white))
                    }
                }
                .padding(10).cartoonCard(fill: Color(hex: "#FFFDF6"), cornerRadius: 16, strokeWidth: 2, shadowOffset: 2)

                HStack(spacing: 12) {
                    Button(lang == .zh ? "返回大厅" : "Back to Lobby") {
                        orchestrator.stop()
                        engine.returnToLobby()
                    }.buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky, cornerRadius: 16))

                    Button(lang == .zh ? "再来一局！" : "Play Again!") {
                        let seats = engine.players.map {
                            SeatSetup(id: $0.id, name: $0.name, control: $0.control, persona: $0.persona, difficulty: $0.difficulty)
                        }
                        engine.startMatch(seats: seats, config: engine.config)
                    }.buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral, cornerRadius: 16))
                }
            }
            .padding(24).frame(maxWidth: 460)
            .cartoonCard(fill: CartoonPalette.creamBg, cornerRadius: 28, strokeWidth: 3, shadowOffset: 6)
        }
    }
}
