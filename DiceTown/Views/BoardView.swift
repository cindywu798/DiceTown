import SwiftUI

/// Interactive 11x11 square cartoon hand-drawn Monopoly & Richman 4 Fun HD tabletop board
/// with roaming spirits, time bombs, roadblocks, landmarks, animated pawns, pinch-to-zoom,
/// and embedded Center Town Park controls.
public struct TabletopBoardView: View {
    @EnvironmentObject var engine: GameEngine
    @EnvironmentObject var orchestrator: AgentOrchestrator

    let onOpenTrade: () -> Void
    let onOpenStocks: () -> Void
    let onOpenCardPicker: (StrategyCardInstance) -> Void

    @State private var zoomScale: CGFloat = 1.0
    @State private var lastZoomScale: CGFloat = 1.0
    @State private var panOffset: CGSize = .zero
    @State private var lastPanOffset: CGSize = .zero

    public init(
        onOpenTrade: @escaping () -> Void,
        onOpenStocks: @escaping () -> Void = {},
        onOpenCardPicker: @escaping (StrategyCardInstance) -> Void
    ) {
        self.onOpenTrade = onOpenTrade
        self.onOpenStocks = onOpenStocks
        self.onOpenCardPicker = onOpenCardPicker
    }

    public var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height) - 10
            let boardSide = max(290, side)

            ZStack {
                boardCanvas(boardSide: boardSide)
                    .frame(width: boardSide, height: boardSide)
                    .scaleEffect(zoomScale)
                    .offset(panOffset)
                    .gesture(magnificationGesture)
                    .simultaneousGesture(zoomScale > 1.02 ? dragGesture : nil)

                if let toast = engine.activeToast {
                    VStack {
                        HStack(spacing: 8) {
                            Text(toast.emoji).font(.title3)
                            Text(toast.text)
                                .font(.system(.subheadline, design: .rounded).weight(.heavy))
                                .foregroundStyle(CartoonPalette.ink)
                                .lineLimit(2)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .cartoonCard(fill: Color(hex: "#FFFDF2"), cornerRadius: 20, strokeWidth: 2.2, shadowOffset: 3)
                        .padding(.top, 10)
                        Spacer()
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .animation(.spring(response: 0.32, dampingFraction: 0.72), value: engine.activeToast)
                    .allowsHitTesting(false)
                }

                if zoomScale > 1.05 {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    zoomScale = 1.0
                                    lastZoomScale = 1.0
                                    panOffset = .zero
                                    lastPanOffset = .zero
                                }
                            } label: {
                                Label(engine.language == .zh ? "重置缩放" : "Reset Zoom", systemImage: "arrow.up.left.and.arrow.down.right")
                                    .font(.system(.caption, design: .rounded).weight(.bold))
                            }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky, cornerRadius: 12))
                            .padding(12)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var magnificationGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                let next = min(2.2, max(1.0, lastZoomScale * value))
                zoomScale = next
                if next <= 1.01 { panOffset = .zero; lastPanOffset = .zero }
            }
            .onEnded { _ in lastZoomScale = zoomScale }
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                let limit: CGFloat = 220 * (zoomScale - 1.0)
                let nx = min(limit, max(-limit, lastPanOffset.width + value.translation.width))
                let ny = min(limit, max(-limit, lastPanOffset.height + value.translation.height))
                panOffset = CGSize(width: nx, height: ny)
            }
            .onEnded { _ in lastPanOffset = panOffset }
    }

    @ViewBuilder
    private func boardCanvas(boardSide: CGFloat) -> some View {
        let inset: CGFloat = 10
        let innerSide = boardSide - inset * 2
        let centerRect = BoardDefinition.centerParkRect(boardSize: innerSide)

        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(colors: [CartoonPalette.boardTray, CartoonPalette.boardTrayDark], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(CartoonPalette.ink, lineWidth: 3.2))
                .shadow(color: CartoonPalette.ink.opacity(0.22), radius: 8, y: 6)

            ZStack(alignment: .topLeading) {
                centerParkView(rect: centerRect)
                    .frame(width: centerRect.width, height: centerRect.height)
                    .position(x: centerRect.midX, y: centerRect.midY)

                ForEach(BoardDefinition.tiles) { tile in
                    let rect = BoardDefinition.tileFrame(for: tile.id, boardSize: innerSide)
                    TileCellView(
                        tile: tile,
                        mode: engine.config.gameMode,
                        side: BoardDefinition.side(for: tile.id),
                        ownership: engine.ownership[tile.id],
                        ownerPersona: engine.ownership[tile.id].map { engine.players[$0.ownerId].persona },
                        hasRoadblock: engine.roadblocks.contains(tile.id),
                        hasBomb: engine.timeBombs.contains(tile.id),
                        roamingSpirit: engine.boardSpirits[tile.id],
                        isSelected: engine.selectedTileId == tile.id,
                        isCurrentPlayerHere: !engine.players.isEmpty && engine.currentPlayer.position == tile.id,
                        language: engine.language
                    )
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
                    .onTapGesture {
                        engine.playEffect(.popTap)
                        engine.selectedTileId = tile.id
                    }
                }

                pawnsOverlay(innerSide: innerSide)
            }
            .frame(width: innerSide, height: innerSide)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(CartoonPalette.ink, lineWidth: 2.5))
            .offset(x: inset, y: inset)
        }
    }

    @ViewBuilder
    private func pawnsOverlay(innerSide: CGFloat) -> some View {
        let active = engine.activePlayers
        let grouped = Dictionary(grouping: active, by: \.position)
        let pawnSize = max(24, min(38, innerSide * 0.056))

        ForEach(active) { player in
            let rect = BoardDefinition.tileFrame(for: player.position, boardSize: innerSide)
            let peers = grouped[player.position] ?? [player]
            let idx = peers.firstIndex(where: { $0.id == player.id }) ?? 0
            let offset = pawnClusterOffset(index: idx, count: peers.count, spread: pawnSize * 0.44)
            let isTurn = player.id == engine.currentPlayerIndex

            ZStack {
                if isTurn {
                    Circle()
                        .stroke(CartoonPalette.sunny, lineWidth: 3.5)
                        .frame(width: pawnSize + 7, height: pawnSize + 7)
                }
                CartoonAvatarView(persona: player.persona, size: pawnSize, ringColor: Color(hex: player.persona.accentHex))

                if let spirit = player.attachedSpirit {
                    Text(spirit.kind.emoji)
                        .font(.system(size: pawnSize * 0.46))
                        .padding(1.5)
                        .background(Circle().fill(Color.white.opacity(0.95)))
                        .overlay(Circle().stroke(CartoonPalette.ink, lineWidth: 1))
                        .offset(x: pawnSize * 0.42, y: -pawnSize * 0.42)
                } else if player.hasRentShield {
                    Text("🛡️").font(.system(size: pawnSize * 0.42)).offset(x: pawnSize * 0.36, y: -pawnSize * 0.36)
                } else if player.fortuneSpriteTurns > 0 {
                    Text("🧧").font(.system(size: pawnSize * 0.42)).offset(x: pawnSize * 0.36, y: -pawnSize * 0.36)
                }
            }
            .scaleEffect(isTurn ? 1.12 : 0.96)
            .position(x: rect.midX + offset.width, y: rect.midY + offset.height)
            .animation(.spring(response: 0.28, dampingFraction: 0.68), value: player.position)
            .allowsHitTesting(false)
        }
    }

    private func pawnClusterOffset(index: Int, count: Int, spread: CGFloat) -> CGSize {
        guard count > 1 else { return .zero }
        switch count {
        case 2:
            return index == 0 ? CGSize(width: -spread * 0.7, height: -spread * 0.4) : CGSize(width: spread * 0.7, height: spread * 0.4)
        case 3:
            let pts = [CGSize(width: 0, height: -spread * 0.75), CGSize(width: -spread * 0.75, height: spread * 0.55), CGSize(width: spread * 0.75, height: spread * 0.55)]
            return pts[index % 3]
        default:
            let pts = [CGSize(width: -spread * 0.65, height: -spread * 0.65), CGSize(width: spread * 0.65, height: -spread * 0.65), CGSize(width: -spread * 0.65, height: spread * 0.65), CGSize(width: spread * 0.65, height: spread * 0.65)]
            return pts[index % 4]
        }
    }

    // MARK: - Center Town Park

    @ViewBuilder
    private func centerParkView(rect: CGRect) -> some View {
        let compact = rect.width < 290

        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(RadialGradient(colors: [CartoonPalette.parkGrassInner, CartoonPalette.parkGrass], center: .center, startRadius: 10, endRadius: rect.width * 0.7))

            VStack(spacing: compact ? 5 : 9) {
                HStack(spacing: 6) {
                    HStack(spacing: 4) {
                        Text(engine.config.isRichmanFunHD ? "✨" : "🎲")
                        Text(engine.language == .zh ? (engine.config.isRichmanFunHD ? "骰子大富翁 4 Fun" : "骰子小镇") : (engine.config.isRichmanFunHD ? "DiceTown 4 Fun" : "DiceTown"))
                            .font(.system(size: compact ? 12 : 16, weight: .black, design: .rounded))
                            .foregroundStyle(CartoonPalette.ink)
                    }
                    Spacer()
                    if engine.config.freeParkingJackpot {
                        HStack(spacing: 3) {
                            Text("⛲️")
                            Text("$\(engine.freeParkingPot)")
                                .font(.system(size: compact ? 10 : 12.5, weight: .black, design: .rounded))
                                .foregroundStyle(Color(hex: "#0F766E"))
                        }
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Capsule().fill(Color(hex: "#CCFBF1")))
                        .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.4))
                    }
                    Text(engine.language == .zh ? "第\(engine.roundNumber)轮" : "R\(engine.roundNumber)")
                        .font(.system(size: compact ? 10 : 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(CartoonPalette.ink)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Capsule().fill(CartoonPalette.sunny.opacity(0.65)))
                        .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.4))
                }
                .padding(.horizontal, compact ? 8 : 14)
                .padding(.top, compact ? 6 : 10)

                if engine.config.isRichmanFunHD && !compact {
                    Button {
                        engine.playEffect(.popTap)
                        onOpenStocks()
                    } label: {
                        HStack(spacing: 6) {
                            Text(engine.lastMarketHeadline)
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .foregroundStyle(CartoonPalette.ink)
                                .lineLimit(1)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9, weight: .black))
                                .foregroundStyle(CartoonPalette.inkSoft)
                        }
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Capsule().fill(Color.white.opacity(0.88)))
                        .overlay(Capsule().stroke(CartoonPalette.ink.opacity(0.5), lineWidth: 1.3))
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 2)

                centerActionCard(compact: compact)
                    .padding(.horizontal, compact ? 8 : 16)

                Spacer(minLength: 2)

                HStack(spacing: compact ? 10 : 16) {
                    CartoonDieView(value: engine.dice.0, pipColor: CartoonPalette.coral, size: compact ? 36 : 48, isRolling: engine.isDiceRolling)
                    CartoonDieView(value: engine.dice.1, pipColor: CartoonPalette.sky, size: compact ? 36 : 48, isRolling: engine.isDiceRolling)

                    if let remote = engine.currentPlayer.pendingRemoteRoll {
                        Text("🎯 \(remote)")
                            .font(.system(size: compact ? 11 : 13, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(Capsule().fill(Color(hex: "#3B82F6")))
                            .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.8))
                    } else if engine.currentPlayer.turtleTurns > 0 {
                        Text("🐢 ×\(engine.currentPlayer.turtleTurns)")
                            .font(.system(size: compact ? 11 : 13, weight: .black, design: .rounded))
                            .foregroundStyle(CartoonPalette.ink)
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(Capsule().fill(Color(hex: "#BBF7D0")))
                            .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.6))
                    } else if engine.dice.0 == engine.dice.1 && !engine.isDiceRolling && engine.phase != .preRoll {
                        Text(engine.language == .zh ? "✨ 豹子！" : "✨ DOUBLES!")
                            .font(.system(size: compact ? 10 : 12, weight: .black, design: .rounded))
                            .foregroundStyle(CartoonPalette.ink)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Capsule().fill(CartoonPalette.sunny))
                            .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1.5))
                    }
                }
                .padding(.bottom, compact ? 6 : 12)
            }
        }
    }

    @ViewBuilder
    private func centerActionCard(compact: Bool) -> some View {
        let lang = engine.language
        let cur = engine.currentPlayer

        switch engine.phase {
        case .preRoll:
            VStack(spacing: compact ? 6 : 9) {
                HStack(spacing: 8) {
                    CartoonAvatarView(persona: cur.persona, size: compact ? 30 : 38)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 5) {
                            Text(cur.name)
                                .font(.system(size: compact ? 13 : 16, weight: .black, design: .rounded))
                                .foregroundStyle(CartoonPalette.ink)
                            if let sp = cur.attachedSpirit {
                                Text("\(sp.kind.emoji)\(sp.remainingTurns)")
                                    .font(.system(size: 10, weight: .black, design: .rounded))
                                    .padding(.horizontal, 5).padding(.vertical, 1)
                                    .background(Capsule().fill(Color(hex: sp.kind.accentHex).opacity(0.22)))
                            }
                        }
                        Text(preRollSubtitle(cur: cur, lang: lang))
                            .font(.system(size: compact ? 10 : 12, weight: .bold, design: .rounded))
                            .foregroundStyle(CartoonPalette.inkSoft)
                    }
                    Spacer()
                }

                if cur.isAI {
                    HStack(spacing: 6) {
                        ProgressView().scaleEffect(0.8)
                        Text(lang == .zh ? "正在思考策略…" : "Thinking…")
                            .font(.system(size: compact ? 11 : 13, weight: .heavy, design: .rounded))
                            .foregroundStyle(CartoonPalette.inkSoft)
                    }
                    .padding(.vertical, 4)
                } else {
                    HStack(spacing: 8) {
                        Button {
                            engine.startAnimatedRoll()
                        } label: {
                            Label(
                                cur.clinicTurns > 0
                                    ? (lang == .zh ? "诊所休养中" : "Rest at Clinic")
                                    : (cur.pendingRemoteRoll != nil
                                        ? (lang == .zh ? "遥控出发 (\(cur.pendingRemoteRoll!))" : "Go Exact \(cur.pendingRemoteRoll!)")
                                        : (cur.turtleTurns > 0
                                            ? (lang == .zh ? "乌龟走 1 步" : "Turtle 1 Step")
                                            : (lang == .zh ? "掷骰子" : "Roll Dice"))),
                                systemImage: cur.clinicTurns > 0 ? "cross.case.fill" : "dice.fill"
                            )
                            .font(.system(size: compact ? 12 : 14.5, weight: .black, design: .rounded))
                        }
                        .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral))

                        if cur.isInJail {
                            if cur.jailFreeCards > 0 {
                                Button(lang == .zh ? "用通行证" : "Free Pass") { engine.useJailFreeCard() }
                                    .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint))
                            } else if cur.cash >= 50 {
                                Button(lang == .zh ? "缴 $50" : "Pay $50") { engine.payJailFine() }
                                    .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky))
                            }
                        } else if engine.config.isRichmanFunHD {
                            Button {
                                onOpenStocks()
                            } label: {
                                Label(lang == .zh ? "股市" : "Stocks", systemImage: "chart.line.uptrend.xyaxis")
                                    .font(.system(size: compact ? 11 : 13, weight: .black, design: .rounded))
                            }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky))
                        } else {
                            Button {
                                onOpenTrade()
                            } label: {
                                Label(lang == .zh ? "交易" : "Trade", systemImage: "arrow.left.arrow.right")
                                    .font(.system(size: compact ? 11 : 13, weight: .black, design: .rounded))
                            }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint))
                        }
                    }
                }
            }
            .padding(compact ? 8 : 12)
            .cartoonCard(fill: .white, cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)

        case .rollingDice, .movingPawn:
            HStack(spacing: 10) {
                CartoonAvatarView(persona: cur.persona, size: compact ? 28 : 34)
                Text(engine.phase == .rollingDice
                     ? (lang == .zh ? "\(cur.name) 正在摇骰子…" : "\(cur.name) rolling dice…")
                     : (lang == .zh ? "\(cur.name) 蹦蹦跳跳前进中…" : "\(cur.name) hopping ahead…"))
                    .font(.system(size: compact ? 12 : 14, weight: .black, design: .rounded))
                    .foregroundStyle(CartoonPalette.ink)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .cartoonCard(fill: Color(hex: "#FFFDF2"), cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)

        case .cardShop:
            HStack(spacing: 8) {
                Text("🏪").font(.title2)
                Text(lang == .zh ? "\(cur.name) 正在奇妙卡片屋选购道具…" : "\(cur.name) browsing Wonder Card Shop…")
                    .font(.system(size: compact ? 12 : 14, weight: .black, design: .rounded))
                    .foregroundStyle(CartoonPalette.ink)
            }
            .padding(12)
            .cartoonCard(fill: Color(hex: "#FFF7DB"), cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)

        case .bankCounter:
            HStack(spacing: 8) {
                Text("🏦").font(.title2)
                Text(lang == .zh ? "\(cur.name) 正在糖果小镇银行存取款…" : "\(cur.name) at Candy Town Bank…")
                    .font(.system(size: compact ? 12 : 14, weight: .black, design: .rounded))
                    .foregroundStyle(CartoonPalette.ink)
            }
            .padding(12)
            .cartoonCard(fill: Color(hex: "#EFF6FF"), cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)

        case .miniGame(let game):
            HStack(spacing: 8) {
                Text(game.emoji).font(.title2)
                Text(lang == .zh ? "\(cur.name) 正在玩【\(game.title.zh)】赢点券！" : "\(cur.name) playing \(game.title.en)!")
                    .font(.system(size: compact ? 12 : 14, weight: .black, design: .rounded))
                    .foregroundStyle(CartoonPalette.ink)
            }
            .padding(12)
            .cartoonCard(fill: Color(hex: "#FEF3C7"), cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)

        case .landingBuyOrAuction(let tileId):
            let tile = BoardDefinition.tile(tileId)
            let cost = engine.effectivePurchasePrice(for: tileId, buyerId: cur.id)
            let canAfford = cur.cash >= cost
            VStack(spacing: compact ? 5 : 8) {
                HStack(spacing: 6) {
                    if let g = tile.colorGroup {
                        Circle().fill(Color(hex: g.hexColor)).frame(width: 12, height: 12)
                            .overlay(Circle().stroke(CartoonPalette.ink, lineWidth: 1.4))
                    }
                    Text("\(tile.emoji) \(tile.name.text(lang))")
                        .font(.system(size: compact ? 13 : 16, weight: .black, design: .rounded))
                        .foregroundStyle(CartoonPalette.ink)
                }
                Text(lang == .zh
                     ? "售价 $\(cost)\(cur.hasBuyoutBuff ? "（5折特权！）" : "") · 基础租金 $\(tile.rents.first ?? 0)"
                     : "Price $\(cost)\(cur.hasBuyoutBuff ? " (50% OFF!)" : "") · Base rent $\(tile.rents.first ?? 0)")
                    .font(.system(size: compact ? 10 : 12, weight: .bold, design: .rounded))
                    .foregroundStyle(CartoonPalette.inkSoft)

                if cur.isAI {
                    Text(lang == .zh ? "\(cur.name) 正在决定是否买地…" : "\(cur.name) deciding whether to buy…")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundStyle(CartoonPalette.inkSoft)
                } else {
                    HStack(spacing: 8) {
                        Button(lang == .zh ? "购入 $\(cost)" : "Buy $\(cost)") { engine.buyCurrentProperty() }
                            .buttonStyle(CartoonButtonStyle(fill: canAfford ? CartoonPalette.mint : .gray))
                            .disabled(!canAfford)

                        Button(lang == .zh ? "公开拍卖" : "Auction") { engine.startAuctionForCurrentProperty() }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sunny, textColor: CartoonPalette.ink))
                    }
                }
            }
            .padding(compact ? 8 : 12)
            .cartoonCard(fill: .white, cornerRadius: 16, strokeWidth: 2.2, shadowOffset: 3)

        case .auction:
            if let auc = engine.auction {
                auctionCenterCard(auc: auc, compact: compact)
            }

        case .eventCardReveal(let card):
            VStack(spacing: compact ? 5 : 8) {
                HStack(spacing: 6) {
                    Text(card.emoji).font(.title2)
                    Text(card.title.text(lang))
                        .font(.system(size: compact ? 13 : 16, weight: .black, design: .rounded))
                        .foregroundStyle(CartoonPalette.ink)
                }
                Text(card.subtitle.text(lang))
                    .font(.system(size: compact ? 10 : 12, weight: .bold, design: .rounded))
                    .foregroundStyle(CartoonPalette.inkSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if !cur.isAI {
                    Button(lang == .zh ? "太棒了，继续！" : "Got it!") { engine.confirmEventCard() }
                        .buttonStyle(CartoonButtonStyle(fill: card.deck == .chance ? CartoonPalette.coral : CartoonPalette.sky))
                }
            }
            .padding(compact ? 8 : 12)
            .cartoonCard(fill: card.deck == .chance ? Color(hex: "#FFF5F2") : Color(hex: "#F0FAFF"), cornerRadius: 16, strokeWidth: 2.2, shadowOffset: 3)

        case .debtResolution(let debt):
            debtCenterCard(debt: debt, compact: compact)

        case .incomingHumanTrade(let proposal):
            incomingTradeCenterCard(proposal: proposal, compact: compact)

        case .postRoll:
            VStack(spacing: compact ? 6 : 9) {
                HStack(spacing: 8) {
                    CartoonAvatarView(persona: cur.persona, size: compact ? 28 : 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(lang == .zh ? "\(cur.name) 的经营时间" : "\(cur.name)'s Manage Phase")
                            .font(.system(size: compact ? 12 : 14, weight: .black, design: .rounded))
                            .foregroundStyle(CartoonPalette.ink)
                        Text(lang == .zh
                             ? (engine.config.isRichmanFunHD ? "点地块随时升级地标，或操作股市/交易" : "点击棋盘地块可建房/抵押，或发起交易")
                             : (engine.config.isRichmanFunHD ? "Tap tiles to upgrade landmarks, trade, or invest" : "Tap any tile to build/mortgage, or trade"))
                            .font(.system(size: compact ? 10 : 11, weight: .bold, design: .rounded))
                            .foregroundStyle(CartoonPalette.inkSoft)
                    }
                    Spacer()
                }
                if !cur.isAI {
                    HStack(spacing: 8) {
                        if engine.config.isRichmanFunHD {
                            Button {
                                onOpenStocks()
                            } label: {
                                Label(lang == .zh ? "股市" : "Stocks", systemImage: "chart.line.uptrend.xyaxis")
                            }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky))
                        }
                        Button {
                            onOpenTrade()
                        } label: {
                            Label(lang == .zh ? "交易" : "Trade", systemImage: "arrow.left.arrow.right")
                        }
                        .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint))

                        Button {
                            engine.endTurn()
                        } label: {
                            Label(lang == .zh ? "结束回合" : "End Turn", systemImage: "checkmark.circle.fill")
                        }
                        .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral))
                    }
                }
            }
            .padding(compact ? 8 : 12)
            .cartoonCard(fill: .white, cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)

        default:
            EmptyView()
        }
    }

    private func preRollSubtitle(cur: PlayerState, lang: AppLanguage) -> String {
        if cur.clinicTurns > 0 {
            return lang == .zh ? "🏥 炸弹眩晕，小镇诊所休养中（剩 \(cur.clinicTurns) 回合）" : "🏥 Resting at Town Clinic (\(cur.clinicTurns) turns left)"
        }
        if cur.isInJail {
            return lang == .zh ? "🫧 泡泡小憩所休息 (\(cur.jailTurns)/3)" : "🫧 Bubble Jail (\(cur.jailTurns)/3)"
        }
        if engine.canRollAgain {
            return lang == .zh ? "✨ 豹子奖励！再掷一次骰子！" : "✨ Doubles bonus! Roll again!"
        }
        return lang == .zh ? "轮到你啦，准备掷骰出发！" : "Your turn! Ready to roll!"
    }

    @ViewBuilder
    private func auctionCenterCard(auc: AuctionState, compact: Bool) -> some View {
        let lang = engine.language
        let tile = BoardDefinition.tile(auc.tileId)
        let bidder = auc.currentBidderId.map { engine.players[$0] }
        let leader = auc.highestBidderId.map { engine.players[$0] }
        let minNext = max(10, auc.currentBid + 10)

        VStack(spacing: compact ? 5 : 8) {
            Text("🔨 \(lang == .zh ? "公开拍卖" : "AUCTION"): \(tile.emoji) \(tile.name.text(lang))")
                .font(.system(size: compact ? 12 : 15, weight: .black, design: .rounded))
                .foregroundStyle(CartoonPalette.ink)
            HStack(spacing: 10) {
                Text(lang == .zh ? "当前最高：$\(auc.currentBid)" : "High Bid: $\(auc.currentBid)")
                    .font(.system(size: compact ? 12 : 14, weight: .black, design: .rounded))
                    .foregroundStyle(CartoonPalette.coral)
                if let leader {
                    Text("(\(leader.name))").font(.system(size: compact ? 10 : 12, weight: .bold, design: .rounded)).foregroundStyle(CartoonPalette.inkSoft)
                }
            }
            if let bidder {
                if bidder.isAI {
                    Text(lang == .zh ? "\(bidder.name) 正在考虑出价…" : "\(bidder.name) considering a bid…")
                        .font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(CartoonPalette.inkSoft)
                } else {
                    Text(lang == .zh ? "轮到 \(bidder.name) 举牌（现金 $\(bidder.cash)）" : "\(bidder.name)'s bid (Cash $\(bidder.cash))")
                        .font(.system(size: 11, weight: .heavy, design: .rounded)).foregroundStyle(CartoonPalette.ink)
                    HStack(spacing: 6) {
                        Button("+10 ($\(minNext))") { engine.placeAuctionBid(amount: minNext, by: bidder.id) }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint, cornerRadius: 10))
                            .disabled(bidder.cash < minNext)
                        let plus50 = max(minNext, auc.currentBid + 50)
                        Button("+50 ($\(plus50))") { engine.placeAuctionBid(amount: plus50, by: bidder.id) }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky, cornerRadius: 10))
                            .disabled(bidder.cash < plus50)
                        Button(lang == .zh ? "放弃" : "Pass") { engine.passAuction(by: bidder.id) }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral, cornerRadius: 10))
                    }
                }
            }
        }
        .padding(compact ? 8 : 12)
        .cartoonCard(fill: Color(hex: "#FFF9E5"), cornerRadius: 16, strokeWidth: 2.2, shadowOffset: 3)
    }

    @ViewBuilder
    private func debtCenterCard(debt: DebtObligation, compact: Bool) -> some View {
        let lang = engine.language
        let debtor = engine.players[debt.debtorId]
        let shieldCard = debt.isRent ? debtor.strategyCards.first(where: { $0.kind == .rentShield }) : nil

        VStack(spacing: compact ? 5 : 8) {
            Text("⚠️ \(debt.reason.text(lang))")
                .font(.system(size: compact ? 12 : 15, weight: .black, design: .rounded))
                .foregroundStyle(CartoonPalette.coral)
            Text(lang == .zh
                 ? "\(debtor.name) 需支付 $\(debt.amount)（当前现金 $\(debtor.cash)），可卖股/拆房/抵押筹款"
                 : "\(debtor.name) owes $\(debt.amount) (cash $\(debtor.cash)). Sell stocks, houses, or mortgage!")
                .font(.system(size: compact ? 10 : 12, weight: .bold, design: .rounded))
                .foregroundStyle(CartoonPalette.inkSoft)
                .multilineTextAlignment(.center)
            if !debtor.isAI {
                HStack(spacing: 8) {
                    if let shield = shieldCard {
                        Button(lang == .zh ? "🛡️ 免租护盾" : "🛡️ Use Shield") { engine.playStrategyCard(cardId: shield.id, by: debtor.id) }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint))
                    }
                    if debtor.cash >= debt.amount {
                        Button(lang == .zh ? "支付 $\(debt.amount)" : "Pay $\(debt.amount)") { engine.settlePendingDebtIfPossible() }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky))
                    } else {
                        Button(lang == .zh ? "宣布破产" : "Bankrupt") { engine.declareBankruptcy() }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral))
                    }
                }
            }
        }
        .padding(compact ? 8 : 12)
        .cartoonCard(fill: Color(hex: "#FFF2F2"), cornerRadius: 16, strokeWidth: 2.2, shadowOffset: 3)
    }

    @ViewBuilder
    private func incomingTradeCenterCard(proposal: TradeProposal, compact: Bool) -> some View {
        let lang = engine.language
        let fromP = engine.players[proposal.fromPlayerId]
        let toP = engine.players[proposal.toPlayerId]
        VStack(spacing: 6) {
            Text("🤝 \(fromP.name) → \(toP.name)")
                .font(.system(size: compact ? 12 : 14, weight: .black, design: .rounded)).foregroundStyle(CartoonPalette.ink)
            if !proposal.message.isEmpty {
                Text("“\(proposal.message)”").font(.system(size: compact ? 10 : 12, weight: .bold, design: .rounded)).foregroundStyle(CartoonPalette.inkSoft).multilineTextAlignment(.center)
            }
            Text(engine.describeTradeSummary(proposal)).font(.system(size: 11, weight: .heavy, design: .rounded)).foregroundStyle(CartoonPalette.ink).multilineTextAlignment(.center)
            HStack(spacing: 8) {
                Button(lang == .zh ? "同意成交" : "Accept") {
                    engine.executeTrade(proposal)
                    engine.phase = .postRoll
                }.buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint))
                Button(lang == .zh ? "拒绝" : "Decline") {
                    engine.appendPlayerDialogue(playerId: toP.id, text: lang == .zh ? "这次先不换啦！" : "Pass on this deal!")
                    engine.phase = .postRoll
                }.buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral))
            }
        }
        .padding(compact ? 8 : 12)
        .cartoonCard(fill: Color(hex: "#F2FFF9"), cornerRadius: 16, strokeWidth: 2.2, shadowOffset: 3)
    }
}

// MARK: - Single Cartoon Board Tile Cell

private struct TileCellView: View {
    let tile: BoardTile
    let mode: GameMode
    let side: BoardDefinition.BoardSide
    let ownership: PropertyOwnership?
    let ownerPersona: AIPersona?
    let hasRoadblock: Bool
    let hasBomb: Bool
    let roamingSpirit: TownSpiritKind?
    let isSelected: Bool
    let isCurrentPlayerHere: Bool
    let language: AppLanguage

    var body: some View {
        ZStack {
            Rectangle().fill(tileBackgroundColor)

            if side == .corner {
                cornerContent
            } else {
                edgeContent
            }

            // Roaming Town Spirit badge
            if let spirit = roamingSpirit {
                Text(spirit.emoji)
                    .font(.system(size: 15))
                    .padding(2)
                    .background(Circle().fill(Color(hex: spirit.accentHex).opacity(0.28)))
                    .background(Circle().fill(Color.white.opacity(0.92)))
                    .overlay(Circle().stroke(Color(hex: spirit.accentHex), lineWidth: 1.8))
                    .shadow(radius: 2)
            }

            // Time Bomb badge
            if hasBomb {
                Text("💣")
                    .font(.system(size: 15))
                    .padding(2)
                    .background(Circle().fill(Color(hex: "#FEE2E2")))
                    .overlay(Circle().stroke(CartoonPalette.coral, lineWidth: 1.8))
                    .shadow(radius: 1.5)
            }

            // Roadblock cartoon cone overlay
            if hasRoadblock {
                Text("🚧")
                    .font(.system(size: 15))
                    .padding(2)
                    .background(Circle().fill(Color.white.opacity(0.92)))
                    .overlay(Circle().stroke(CartoonPalette.ink, lineWidth: 1.5))
                    .shadow(radius: 1.5)
            }

            if ownership?.isMortgaged == true {
                Text(language == .zh ? "抵" : "M")
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 4).padding(.vertical, 1)
                    .background(Capsule().fill(Color.gray.opacity(0.88)))
                    .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 1))
            }
        }
        .overlay(
            Rectangle().stroke(
                isSelected ? CartoonPalette.coral : (isCurrentPlayerHere ? CartoonPalette.sunny : CartoonPalette.ink),
                lineWidth: isSelected ? 3.2 : (isCurrentPlayerHere ? 2.5 : 1.3)
            )
        )
    }

    private var tileBackgroundColor: Color {
        if ownership?.isMortgaged == true { return Color(hex: "#EDE8DF") }
        if mode == .richmanFunHD, let ov = BoardDefinition.richmanOverlay(for: tile.id) {
            switch ov {
            case .cardShop:       return Color(hex: "#FFF3D6")
            case .arcadeMiniGame: return Color(hex: "#FCE7F3")
            case .townBank:       return Color(hex: "#DBEAFE")
            }
        }
        switch tile.kind {
        case .go:          return Color(hex: "#FFF3C4")
        case .jail:        return Color(hex: "#E0F2FE")
        case .freeParking: return Color(hex: "#DCFCE7")
        case .goToJail:    return Color(hex: "#FFE4E6")
        case .chance:      return Color(hex: "#FFF1EB")
        case .treasure:    return Color(hex: "#ECF8FF")
        case .tax:         return Color(hex: "#FEF3C7")
        default:           return CartoonPalette.tilePaper
        }
    }

    private var cornerContent: some View {
        VStack(spacing: 1) {
            Text(BoardDefinition.displayEmoji(for: tile, mode: mode))
                .font(.system(size: 20))
            Text(BoardDefinition.displayShortName(for: tile, mode: mode, lang: language))
                .font(.system(size: 9.5, weight: .black, design: .rounded))
                .foregroundStyle(CartoonPalette.ink)
                .lineLimit(1).minimumScaleFactor(0.65)
            if tile.kind == .go {
                Text("+$200")
                    .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(CartoonPalette.mint)
            }
        }
        .padding(3)
    }

    @ViewBuilder
    private var edgeContent: some View {
        let isHorizontalEdge = (side == .top || side == .bottom)
        let dispEmoji = ownership?.landmark?.emoji ?? BoardDefinition.displayEmoji(for: tile, mode: mode)
        let dispName = BoardDefinition.displayShortName(for: tile, mode: mode, lang: language)

        if isHorizontalEdge {
            VStack(spacing: 0) {
                if side == .bottom { colorBand(horizontal: true) }
                Spacer(minLength: 1)
                Text(dispEmoji).font(.system(size: 13))
                Text(dispName)
                    .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(CartoonPalette.ink)
                    .lineLimit(1).minimumScaleFactor(0.55).padding(.horizontal, 1.5)
                if tile.price > 0 {
                    Text("$\(tile.price)").font(.system(size: 8, weight: .bold, design: .rounded)).foregroundStyle(CartoonPalette.inkSoft)
                } else if tile.taxAmount > 0 {
                    Text("-$\(tile.taxAmount)").font(.system(size: 8, weight: .bold, design: .rounded)).foregroundStyle(CartoonPalette.coral)
                }
                if let ownerPersona { ownerStrip(persona: ownerPersona, horizontal: true) }
                Spacer(minLength: 1)
                if side == .top { colorBand(horizontal: true) }
            }
        } else {
            HStack(spacing: 0) {
                if side == .right { colorBand(horizontal: false) }
                VStack(spacing: 0.5) {
                    Text(dispEmoji).font(.system(size: 12))
                    Text(dispName)
                        .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(CartoonPalette.ink)
                        .lineLimit(1).minimumScaleFactor(0.55)
                    if tile.price > 0 {
                        Text("$\(tile.price)").font(.system(size: 8, weight: .bold, design: .rounded)).foregroundStyle(CartoonPalette.inkSoft)
                    } else if tile.taxAmount > 0 {
                        Text("-$\(tile.taxAmount)").font(.system(size: 8, weight: .bold, design: .rounded)).foregroundStyle(CartoonPalette.coral)
                    }
                    if let ownerPersona { ownerStrip(persona: ownerPersona, horizontal: true) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity).padding(.horizontal, 1.5)
                if side == .left { colorBand(horizontal: false) }
            }
        }
    }

    @ViewBuilder
    private func colorBand(horizontal: Bool) -> some View {
        if let group = tile.colorGroup {
            ZStack {
                Rectangle().fill(Color(hex: group.hexColor))
                if let houses = ownership?.houses, houses > 0 {
                    BuildingStripView(houses: houses, compact: true)
                        .rotationEffect(.degrees(horizontal ? 0 : -90))
                }
            }
            .frame(width: horizontal ? nil : 13, height: horizontal ? 13 : nil)
            .overlay(Rectangle().stroke(CartoonPalette.ink.opacity(0.65), lineWidth: 0.8))
        }
    }

    private func ownerStrip(persona: AIPersona, horizontal: Bool) -> some View {
        Capsule()
            .fill(Color(hex: persona.accentHex))
            .overlay(Capsule().stroke(CartoonPalette.ink, lineWidth: 0.8))
            .frame(width: horizontal ? 24 : 5, height: horizontal ? 5 : 22)
            .padding(.top, 1)
    }
}
