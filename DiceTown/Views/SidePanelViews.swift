import SwiftUI

// MARK: - Right Side Tabletop Panel (iPad) & Stacked Modules

public struct SidePanelView: View {
    @EnvironmentObject var engine: GameEngine
    @EnvironmentObject var orchestrator: AgentOrchestrator

    let onOpenTrade: () -> Void
    let onOpenStocks: () -> Void
    let onOpenBank: () -> Void
    let onOpenRules: () -> Void
    let onOpenCardPicker: (StrategyCardInstance) -> Void

    @State private var expandedFeedIds: Set<UUID> = []

    public init(
        onOpenTrade: @escaping () -> Void,
        onOpenStocks: @escaping () -> Void = {},
        onOpenBank: @escaping () -> Void = {},
        onOpenRules: @escaping () -> Void,
        onOpenCardPicker: @escaping (StrategyCardInstance) -> Void
    ) {
        self.onOpenTrade = onOpenTrade
        self.onOpenStocks = onOpenStocks
        self.onOpenBank = onOpenBank
        self.onOpenRules = onOpenRules
        self.onOpenCardPicker = onOpenCardPicker
    }

    public var body: some View {
        VStack(spacing: 10) {
            topToolbar
            playersScoreboard
            if engine.config.strategyCardsEnabled {
                strategyCardHandTray
            }
            townFeedSection
        }
    }

    private var topToolbar: some View {
        let lang = engine.language
        return HStack(spacing: 5) {
            Button {
                engine.playEffect(.popTap)
                orchestrator.stop()
                engine.returnToLobby()
            } label: {
                Image(systemName: "house.fill")
            }
            .buttonStyle(CartoonButtonStyle(fill: .white, textColor: CartoonPalette.ink, cornerRadius: 11))

            if engine.config.isRichmanFunHD {
                Button {
                    engine.playEffect(.popTap)
                    onOpenStocks()
                } label: {
                    Label(lang == .zh ? "股市" : "Stocks", systemImage: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 11.5, weight: .black, design: .rounded))
                }
                .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky, cornerRadius: 11))

                Button {
                    engine.playEffect(.popTap)
                    onOpenBank()
                } label: {
                    Image(systemName: "building.columns.fill")
                }
                .buttonStyle(CartoonButtonStyle(fill: Color(hex: "#60A5FA"), cornerRadius: 11))
            }

            Button {
                engine.playEffect(.popTap)
                onOpenTrade()
            } label: {
                Image(systemName: "arrow.left.arrow.right")
            }
            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint, cornerRadius: 11))
            .disabled(engine.currentPlayer.isAI && !engine.isSpectatorMode)

            Button {
                engine.playEffect(.popTap)
                onOpenRules()
            } label: {
                Image(systemName: "book.fill")
            }
            .buttonStyle(CartoonButtonStyle(fill: .white, textColor: CartoonPalette.ink, cornerRadius: 11))

            Spacer(minLength: 2)

            if engine.players.contains(where: \.isAI) {
                Button {
                    engine.isAIPaused.toggle()
                    if !engine.isAIPaused { orchestrator.scheduleIfNeeded(engine: engine) }
                } label: {
                    Image(systemName: engine.isAIPaused ? "play.fill" : "pause.fill")
                }
                .buttonStyle(CartoonButtonStyle(fill: engine.isAIPaused ? CartoonPalette.coral : CartoonPalette.sunny, textColor: engine.isAIPaused ? .white : CartoonPalette.ink, cornerRadius: 11))

                Button {
                    let speeds: [Double] = [1.0, 1.8, 3.0]
                    if let idx = speeds.firstIndex(where: { abs($0 - engine.aiSpeedMultiplier) < 0.1 }) {
                        engine.aiSpeedMultiplier = speeds[(idx + 1) % speeds.count]
                    } else { engine.aiSpeedMultiplier = 1.0 }
                } label: {
                    Text(String(format: "%.0fx", engine.aiSpeedMultiplier))
                        .font(.system(size: 11, weight: .black, design: .rounded))
                }
                .buttonStyle(CartoonButtonStyle(fill: .white, textColor: CartoonPalette.ink, cornerRadius: 11))
            }

            Button {
                engine.voiceEnabled.toggle()
                if !engine.voiceEnabled { VoiceManager.shared.stop() }
            } label: {
                Image(systemName: engine.voiceEnabled ? "mouth.fill" : "speaker.slash.fill")
            }
            .buttonStyle(CartoonButtonStyle(fill: engine.voiceEnabled ? Color(hex: "#FEF3C7") : .white, textColor: CartoonPalette.ink, cornerRadius: 11))

            Button {
                engine.language = engine.language == .zh ? .en : .zh
            } label: {
                Text(engine.language == .zh ? "EN" : "中")
                    .font(.system(size: 11, weight: .black, design: .rounded))
            }
            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sunny, textColor: CartoonPalette.ink, cornerRadius: 11))
        }
    }

    private var playersScoreboard: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(engine.players) { player in
                playerMiniCard(player)
            }
        }
    }

    private func playerMiniCard(_ player: PlayerState) -> some View {
        let isTurn = player.id == engine.currentPlayerIndex
        let ownedIds = engine.ownedTileIds(for: player.id)
        let worth = engine.netWorth(of: player.id)

        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                CartoonAvatarView(persona: player.persona, size: 34, ringColor: Color(hex: player.persona.accentHex))
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 3) {
                        Text(player.name)
                            .font(.system(size: 11.5, weight: .black, design: .rounded))
                            .foregroundStyle(player.isBankrupt ? .gray : CartoonPalette.ink)
                            .lineLimit(1)
                        if player.control == .llmAgent {
                            Text("AI✨")
                                .font(.system(size: 8, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 4).padding(.vertical, 1)
                                .background(Capsule().fill(CartoonPalette.grape))
                        }
                    }
                    HStack(spacing: 5) {
                        Text("$\(player.cash)")
                            .font(.system(size: 13, weight: .black, design: .rounded))
                            .foregroundStyle(player.isBankrupt ? .gray : Color(hex: "#0D9488"))
                        Text("∑$\(worth)")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .foregroundStyle(CartoonPalette.inkSoft)
                    }
                }
                Spacer(minLength: 0)
            }

            if engine.config.isRichmanFunHD && !player.isBankrupt {
                HStack(spacing: 6) {
                    Text("🏦$\(player.bankDeposit)")
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color(hex: "#2563EB"))
                    Text("🎫\(player.pointTickets)")
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(CartoonPalette.coral)
                    Spacer(minLength: 0)
                    if let sp = player.attachedSpirit {
                        Text("\(sp.kind.emoji)\(sp.remainingTurns)")
                            .font(.system(size: 9.5, weight: .black, design: .rounded))
                            .padding(.horizontal, 4).padding(.vertical, 1)
                            .background(Capsule().fill(Color(hex: sp.kind.accentHex).opacity(0.22)))
                    }
                }
            }

            HStack(spacing: 4) {
                if player.isBankrupt {
                    Text(engine.language == .zh ? "已破产" : "Bankrupt")
                        .font(.system(size: 9.5, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6).padding(.vertical, 1.5)
                        .background(Capsule().fill(.gray))
                } else {
                    HStack(spacing: 2.5) {
                        ForEach(ownedIds.prefix(9), id: \.self) { tid in
                            let t = BoardDefinition.tile(tid)
                            Circle()
                                .fill(t.colorGroup.map { Color(hex: $0.hexColor) } ?? CartoonPalette.inkSoft)
                                .frame(width: 7, height: 7)
                                .overlay(Circle().stroke(CartoonPalette.ink, lineWidth: 0.7))
                        }
                        if ownedIds.count > 9 {
                            Text("+\(ownedIds.count - 9)").font(.system(size: 8.5, weight: .bold, design: .rounded)).foregroundStyle(CartoonPalette.inkSoft)
                        }
                    }
                    Spacer(minLength: 0)
                    if player.vehicle != .foot { Text(player.vehicle.emoji).font(.caption2) }
                    if player.hotelStayTurns > 0 { Text("🏨\(player.hotelStayTurns)").font(.system(size: 9, weight: .bold)) }
                    if player.clinicTurns > 0 { Text("🏥\(player.clinicTurns)").font(.system(size: 9, weight: .bold)) }
                    if player.isInJail { Text("🫧").font(.caption2) }
                    if player.turtleTurns > 0 { Text("🐢\(player.turtleTurns)").font(.system(size: 9, weight: .bold)) }
                    if player.hasRentShield { Text("🛡️").font(.caption2) }
                    if player.hasBuyoutBuff { Text("🏷️").font(.caption2) }
                    if player.frozenStayTurns > 0 { Text("🐌").font(.caption2) }
                }
            }
        }
        .padding(7)
        .cartoonCard(
            fill: player.isBankrupt ? Color(hex: "#F1ECE4") : (isTurn ? Color(hex: "#FFF9DC") : .white),
            cornerRadius: 15, strokeWidth: isTurn ? 2.8 : 1.8, shadowOffset: isTurn ? 4 : 2
        )
        .opacity(player.isBankrupt ? 0.65 : 1.0)
    }

    private var strategyCardHandTray: some View {
        let lang = engine.language
        let cur = engine.currentPlayer
        let canPlayNow = !cur.isAI && (engine.config.isRichmanFunHD
            ? (engine.phase == .preRoll || engine.phase == .postRoll)
            : (engine.phase == .preRoll && !engine.usedStrategyCardThisTurn))

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("🎴 \(lang == .zh ? "\(cur.name) 的卡片 (\(cur.strategyCards.count)/\(engine.maxHandSize))" : "\(cur.name)'s Cards (\(cur.strategyCards.count)/\(engine.maxHandSize))")")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundStyle(CartoonPalette.ink)
                Spacer()
                if !engine.config.isRichmanFunHD && engine.usedStrategyCardThisTurn {
                    Text(lang == .zh ? "本回合已出卡" : "Used").font(.system(size: 10, weight: .bold, design: .rounded)).foregroundStyle(CartoonPalette.inkSoft)
                } else if canPlayNow {
                    Text(lang == .zh ? "掷骰前后均可使用" : "Play pre/post roll").font(.system(size: 10, weight: .heavy, design: .rounded)).foregroundStyle(CartoonPalette.coral)
                }
            }

            if cur.strategyCards.isEmpty {
                Text(engine.config.isRichmanFunHD
                     ? (lang == .zh ? "踩中卡片屋或游乐场赢点券兑换新卡！" : "Visit Card Shop or Arcade to collect cards!")
                     : (lang == .zh ? "经过起点或阳光喷泉可抽取新道具卡！" : "Pass START or Sunny Fountain to draw cards!"))
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(CartoonPalette.inkSoft)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 6)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(cur.strategyCards) { card in
                            let reactiveShield: Bool = {
                                if card.kind == .rentShield, case .debtResolution(let d) = engine.phase, d.isRent, d.debtorId == cur.id {
                                    return true
                                }
                                return false
                            }()
                            let enabled = canPlayNow || reactiveShield

                            Button {
                                onOpenCardPicker(card)
                            } label: {
                                VStack(spacing: 3) {
                                    Text(card.kind.emoji).font(.title3)
                                    Text(card.kind.title.text(lang))
                                        .font(.system(size: 10, weight: .black, design: .rounded))
                                        .foregroundStyle(CartoonPalette.ink)
                                        .lineLimit(1)
                                }
                                .frame(width: 82, height: 60)
                                .cartoonCard(
                                    fill: Color(hex: card.kind.accentHex).opacity(enabled ? 0.22 : 0.08),
                                    cornerRadius: 14, strokeWidth: enabled ? 2.2 : 1.4, shadowOffset: enabled ? 3 : 1
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(!enabled)
                            .opacity(enabled ? 1.0 : 0.55)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .padding(9)
        .cartoonCard(fill: Color(hex: "#FFFDF8"), cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)
    }

    private var townFeedSection: some View {
        let lang = engine.language
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("💬 \(lang == .zh ? "小镇动态与 AI 喊话" : "Town Feed & AI Talk")")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundStyle(CartoonPalette.ink)
                Spacer()
                if let tid = orchestrator.thinkingPlayerId, engine.players.indices.contains(tid) {
                    Text("\(engine.players[tid].persona.tokenEmoji) \(lang == .zh ? "思考中…" : "Thinking…")")
                        .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(CartoonPalette.coral)
                }
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(engine.feed.prefix(30)) { item in
                        feedRow(item)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(9)
        .frame(maxHeight: .infinity)
        .cartoonCard(fill: .white, cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)
    }

    private func feedRow(_ item: DiplomacyMessage) -> some View {
        let expanded = expandedFeedIds.contains(item.id)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 7) {
                if let asset = item.avatarAsset {
                    Image(asset)
                        .resizable().scaledToFill()
                        .frame(width: 24, height: 24).clipShape(Circle())
                        .overlay(Circle().stroke(CartoonPalette.ink, lineWidth: 1.4))
                } else {
                    Text("📣").font(.caption).frame(width: 24, height: 24)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(item.speakerName)
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(Color(hex: item.accentHex))
                        if item.usedLLM {
                            Text("LLM")
                                .font(.system(size: 8.5, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 4).padding(.vertical, 1)
                                .background(Capsule().fill(CartoonPalette.grape))
                        }
                        Spacer()
                        if item.reasoning != nil {
                            Button {
                                if expanded { expandedFeedIds.remove(item.id) }
                                else { expandedFeedIds.insert(item.id) }
                            } label: { Text(expanded ? "▲" : "💭").font(.system(size: 10)) }
                            .buttonStyle(.plain)
                        }
                    }
                    Text(item.text)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(CartoonPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if expanded, let reason = item.reasoning, !reason.isEmpty {
                Text("💭 \(reason)")
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(CartoonPalette.inkSoft)
                    .padding(6).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color(hex: "#F5F3FF")))
            }
        }
        .padding(7)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(item.playerId == nil ? Color(hex: "#FFFBF0") : Color(hex: "#F7FAFF")))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(CartoonPalette.ink.opacity(0.18), lineWidth: 1))
    }
}

// MARK: - Property Deed Inspector & Commercial Landmark Builder Sheet

public struct TileDeedSheet: View {
    @EnvironmentObject var engine: GameEngine
    let tileId: Int
    @Environment(\.dismiss) private var dismiss
    @State private var chosenLandmark: CommercialLandmark = .shoppingMall

    public init(tileId: Int) {
        self.tileId = tileId
    }

    public var body: some View {
        let tile = BoardDefinition.tile(tileId)
        let prop = engine.ownership[tileId]
        let lang = engine.language
        let curId = engine.currentPlayerIndex
        let isOwnerActive = prop?.ownerId == curId && !engine.players[curId].isAI
        let dispEmoji = prop?.landmark?.emoji ?? BoardDefinition.displayEmoji(for: tile, mode: engine.config.gameMode)
        let dispName = BoardDefinition.displayFullName(for: tile, mode: engine.config.gameMode, lang: lang)

        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 6) {
                        Text(dispEmoji).font(.system(size: 46))
                        Text(dispName)
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .foregroundStyle(tile.colorGroup != nil ? .white : CartoonPalette.ink)
                        if let g = tile.colorGroup {
                            Text(g.localizedName.text(lang))
                                .font(.system(.caption, design: .rounded).weight(.heavy))
                                .foregroundStyle(.white.opacity(0.92))
                        }
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 18)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(tile.colorGroup.map { Color(hex: $0.hexColor) } ?? CartoonPalette.sunny.opacity(0.5)))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(CartoonPalette.ink, lineWidth: 2.5))

                    HStack {
                        if let prop {
                            let owner = engine.players[prop.ownerId]
                            CartoonAvatarView(persona: owner.persona, size: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(lang == .zh ? "地主：\(owner.name)" : "Owner: \(owner.name)")
                                    .font(.system(.subheadline, design: .rounded).weight(.black))
                                    .foregroundStyle(CartoonPalette.ink)
                                if let lm = prop.landmark {
                                    Text("\(lm.emoji) \(lm.title.text(lang)) — \(lm.detail.text(lang))")
                                        .font(.caption.weight(.bold)).foregroundStyle(CartoonPalette.coral)
                                } else if prop.isMortgaged {
                                    Text(lang == .zh ? "状态：已抵押（免收租金）" : "Status: Mortgaged ($0 rent)")
                                        .font(.caption.weight(.bold)).foregroundStyle(CartoonPalette.coral)
                                } else if prop.houses > 0 {
                                    BuildingStripView(houses: prop.houses, compact: false)
                                } else {
                                    Text(lang == .zh ? "状态：未建房" : "Status: Unimproved")
                                        .font(.caption.weight(.bold)).foregroundStyle(CartoonPalette.inkSoft)
                                }
                            }
                        } else if tile.isOwnable {
                            Text("🏷️ \(lang == .zh ? "待售空地 · 售价 $\(tile.price)" : "Available Land · Price $\(tile.price)")")
                                .font(.system(.subheadline, design: .rounded).weight(.black)).foregroundStyle(CartoonPalette.mint)
                        } else {
                            Text(specialTileDescription(tile, lang: lang))
                                .font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(CartoonPalette.ink)
                        }
                        Spacer()
                    }
                    .padding(12).cartoonCard(fill: .white, cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)

                    if tile.kind == .property && tile.rents.count >= 6 {
                        VStack(spacing: 7) {
                            deedRow(lang == .zh ? "基础租金（集齐色组翻倍）" : "Base Rent (2× Full Set)", "$\(tile.rents[0]) / $\(tile.rents[0] * 2)")
                            deedRow("🏠 × 1", "$\(tile.rents[1])")
                            deedRow("🏠 × 2", "$\(tile.rents[2])")
                            deedRow("🏠 × 3", "$\(tile.rents[3])")
                            deedRow("🏠 × 4", "$\(tile.rents[4])")
                            deedRow(engine.config.isRichmanFunHD ? (lang == .zh ? "🏬 商业地标 / 大酒店" : "🏬 Landmark / Hotel") : (lang == .zh ? "🏨 豪华大酒店" : "🏨 Grand Hotel"), "$\(tile.rents[5])", highlight: true)
                            if engine.config.isRichmanFunHD, let p = prop, !p.isMortgaged {
                                let chain = engine.connectedStreetChain(for: tileId)
                                if chain.count > 1 {
                                    let combined = engine.calculateRent(for: tileId, diceTotal: 6)
                                    deedRow(lang == .zh ? "🔗 同街区连片 ×\(chain.count) 合并收租" : "🔗 Street Chain ×\(chain.count) Rent", "$\(combined)", highlight: true)
                                }
                            }
                            Divider()
                            let nextCost = engine.effectiveBuildCost(for: tileId, builderId: isOwnerActive ? curId : nil)
                            deedRow(lang == .zh ? "下级升级费（逐级递增）" : "Next Upgrade Cost (Escalating)", nextCost == 0 ? (lang == .zh ? "🧧 $0（财神免单）" : "🧧 $0 (Wealth God)") : "$\(nextCost)")
                            deedRow(lang == .zh ? "抵押借款 / 赎回费" : "Mortgage / Unmortgage", "$\(tile.mortgageValue) / $\(tile.unmortgageCost)")
                        }
                        .padding(14).cartoonCard(fill: Color(hex: "#FFFDF6"), cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)
                    } else if tile.kind == .transit {
                        VStack(spacing: 7) {
                            deedRow(lang == .zh ? "拥有 1–4 座交通站" : "1–4 Stations", "$25 / $50 / $100 / $200", highlight: true)
                            deedRow(lang == .zh ? "抵押借款 / 赎回费" : "Mortgage / Unmortgage", "$\(tile.mortgageValue) / $\(tile.unmortgageCost)")
                        }
                        .padding(14).cartoonCard(fill: Color(hex: "#FFFDF6"), cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)
                    } else if tile.kind == .utility {
                        VStack(spacing: 7) {
                            deedRow(lang == .zh ? "1 处 / 2 处设施租金" : "1 / 2 Utilities", lang == .zh ? "骰子×4 / 骰子×10" : "4× / 10× Dice", highlight: true)
                            deedRow(lang == .zh ? "抵押借款 / 赎回费" : "Mortgage / Unmortgage", "$\(tile.mortgageValue) / $\(tile.unmortgageCost)")
                        }
                        .padding(14).cartoonCard(fill: Color(hex: "#FFFDF6"), cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)
                    }

                    // Richman 4 Fun Landmark picker when upgrading Lv.4 -> Lv.5 or Big Lot Lv.0 -> Lv.1
                    let isBigLot = engine.config.isRichmanFunHD && BoardDefinition.bigLot(for: tileId) != nil
                    if isOwnerActive && engine.config.isRichmanFunHD && ((isBigLot && prop?.landmark == nil) || (!isBigLot && (prop?.houses ?? 0) == 4)) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(lang == .zh ? "✨ 选择升级的商业地标类型：" : "✨ Choose Commercial Landmark Type:")
                                .font(.system(.subheadline, design: .rounded).weight(.black))
                                .foregroundStyle(CartoonPalette.ink)
                            ForEach(CommercialLandmark.allCases, id: \.self) { lm in
                                Button {
                                    chosenLandmark = lm
                                } label: {
                                    HStack(spacing: 8) {
                                        Text(lm.emoji).font(.title2)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(lm.title.text(lang)).font(.subheadline.weight(.black)).foregroundStyle(CartoonPalette.ink)
                                            Text(lm.detail.text(lang)).font(.caption.weight(.semibold)).foregroundStyle(CartoonPalette.inkSoft)
                                        }
                                        Spacer()
                                        if chosenLandmark == lm {
                                            Image(systemName: "checkmark.circle.fill").foregroundStyle(CartoonPalette.mint)
                                        }
                                    }
                                    .padding(10)
                                    .cartoonCard(fill: chosenLandmark == lm ? Color(hex: "#FFF6CC") : .white, cornerRadius: 14, strokeWidth: 2, shadowOffset: 2)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if isOwnerActive {
                        let upCost = engine.effectiveBuildCost(for: tileId, builderId: curId)
                        let sellRefund = engine.effectiveBuildCost(for: tileId, fromLevel: max(0, (prop?.houses ?? 1) - 1)) / 2
                        VStack(spacing: 10) {
                            if engine.config.isRichmanFunHD && !engine.canBuildHouse(on: tileId, by: curId) && (prop?.houses ?? 0) < 5 && tile.kind == .property {
                                Text(engine.upgradedThisTurn
                                     ? (lang == .zh ? "✅ 本回合已升级过 1 次（每次经过自己地产限升 1 级）" : "✅ Already upgraded once this visit")
                                     : (lang == .zh ? "📍 只有经过/踩到自己地块时才能升级 1 级哦" : "📍 Land on this property to upgrade it once per visit"))
                                    .font(.caption.weight(.black))
                                    .foregroundStyle(Color(hex: "#D97706"))
                            }
                            HStack(spacing: 10) {
                                Button {
                                    engine.buildHouse(on: tileId, by: curId, preferredLandmark: chosenLandmark)
                                } label: {
                                    Label(
                                        (prop?.houses ?? 0) == 4
                                            ? (engine.config.isRichmanFunHD
                                                ? (lang == .zh ? "建地标 ($\(upCost))" : "Build Landmark ($\(upCost))")
                                                : (lang == .zh ? "升级酒店 ($\(upCost))" : "Build Hotel ($\(upCost))"))
                                            : (lang == .zh ? "升级建筑 ($\(upCost))" : "Upgrade ($\(upCost))"),
                                        systemImage: "house.fill"
                                    )
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(CartoonButtonStyle(fill: engine.canBuildHouse(on: tileId, by: curId) ? CartoonPalette.mint : .gray))
                                .disabled(!engine.canBuildHouse(on: tileId, by: curId))

                                Button {
                                    engine.sellHouse(on: tileId, by: curId)
                                } label: {
                                    Label(lang == .zh ? "拆售 (+$\(sellRefund))" : "Sell (+$\(sellRefund))", systemImage: "hammer.fill")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(CartoonButtonStyle(fill: engine.canSellHouse(on: tileId, by: curId) ? CartoonPalette.sunny : .gray, textColor: CartoonPalette.ink))
                                .disabled(!engine.canSellHouse(on: tileId, by: curId))
                            }

                            if prop?.isMortgaged == true {
                                Button {
                                    engine.unmortgageProperty(tileId: tileId, by: curId)
                                } label: {
                                    Label(lang == .zh ? "赎回地契 ($\(tile.unmortgageCost))" : "Unmortgage ($\(tile.unmortgageCost))", systemImage: "lock.open.fill")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(CartoonButtonStyle(fill: engine.canUnmortgage(tileId: tileId, by: curId) ? CartoonPalette.sky : .gray))
                                .disabled(!engine.canUnmortgage(tileId: tileId, by: curId))
                            } else {
                                Button {
                                    engine.mortgageProperty(tileId: tileId, by: curId)
                                } label: {
                                    Label(lang == .zh ? "抵押借款 (+$\(tile.mortgageValue))" : "Mortgage (+$\(tile.mortgageValue))", systemImage: "banknote.fill")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(CartoonButtonStyle(fill: engine.canMortgage(tileId: tileId, by: curId) ? CartoonPalette.coral : .gray))
                                .disabled(!engine.canMortgage(tileId: tileId, by: curId))
                            }
                        }
                    }
                }
                .padding(18)
            }
            .background(CartoonPalette.creamBg.ignoresSafeArea())
            .navigationTitle(lang == .zh ? "地块详情" : "Tile Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang == .zh ? "完成" : "Done") { dismiss() }.fontWeight(.bold)
                }
            }
        }
    }

    private func deedRow(_ left: String, _ right: String, highlight: Bool = false) -> some View {
        HStack {
            Text(left).font(.system(.subheadline, design: .rounded).weight(highlight ? .black : .bold)).foregroundStyle(highlight ? CartoonPalette.coral : CartoonPalette.ink)
            Spacer()
            Text(right).font(.system(.subheadline, design: .rounded).weight(.black)).foregroundStyle(highlight ? CartoonPalette.coral : CartoonPalette.ink)
        }
    }

    private func specialTileDescription(_ tile: BoardTile, lang: AppLanguage) -> String {
        if engine.config.isRichmanFunHD, let ov = BoardDefinition.richmanOverlay(for: tile.id) {
            switch ov {
            case .cardShop:       return lang == .zh ? "奇妙卡片屋！花费点券自由挑选 14 种大富翁策略卡片！" : "Wonder Card Shop! Spend Point Tickets on 14 Richman Strategy Cards!"
            case .arcadeMiniGame: return lang == .zh ? "欢乐游乐场！游玩天降金币雨、射神明或猜兔子赢取大量点券！" : "Fun Arcade! Play Coin Catching, Spirit Pop, or Hiding Rabbit for Point Tickets!"
            case .townBank:       return lang == .zh ? "糖果小镇银行！自由存取存款，享每 5 轮 10% 高额利息！" : "Candy Town Bank! Deposit cash safely for +10% interest every 5 rounds!"
            }
        }
        switch tile.kind {
        case .go:          return lang == .zh ? "经过领 $200 工资（4 Fun 模式另赠点券），精准落脚再奖 $100！" : "Collect $200 passing START (+$100 exact landing bonus & tickets)!"
        case .jail:        return lang == .zh ? "泡泡小憩所 / 小镇诊所：被炸弹炸晕或三豹入屋会在此休养。" : "Bubble Jail / Town Clinic: Rest here after Time Bombs or Patrol!"
        case .freeParking: return lang == .zh ? "免费休息区！领走累计奖池并抽 1 张策略卡。" : "Free rest spot! Collects accumulated Jackpot + 1 Strategy Card."
        case .goToJail:    return lang == .zh ? "巡逻警官请你直接前往泡泡小憩所休息！" : "Town Patrol sends you straight to Bubble Jail!"
        case .tax:         return lang == .zh ? "缴纳 $\(tile.taxAmount) 小镇税费（小财神附身免缴）。" : "Pay $\(tile.taxAmount) town tax (waived under Wealth Spirit)."
        case .chance:      return lang == .zh ? "抽取幸运奇遇卡！" : "Draw a Lucky Chance card!"
        case .treasure:    return lang == .zh ? "开启小镇宝藏箱！" : "Open a Town Treasure card!"
        default:           return ""
        }
    }
}

// MARK: - Interactive Strategy Card Target Picker Sheet (Supports All 14 Cards)

public struct StrategyCardUseSheet: View {
    @EnvironmentObject var engine: GameEngine
    let card: StrategyCardInstance
    @Environment(\.dismiss) private var dismiss

    @State private var selectedRemoteSteps: Int = 6
    @State private var selectedOffset: Int = 4
    @State private var selectedTargetPlayerId: Int = 0
    @State private var selectedTargetTileId: Int? = nil
    @State private var selectedStockId: String = "SWEET"

    public init(card: StrategyCardInstance) {
        self.card = card
    }

    public var body: some View {
        let lang = engine.language
        let pid = engine.currentPlayerIndex
        let rivals = engine.activePlayers.filter { $0.id != pid }
        let allActive = engine.activePlayers

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 8) {
                        Text(card.kind.emoji).font(.system(size: 54))
                        Text(card.kind.title.text(lang))
                            .font(.system(size: 24, weight: .black, design: .rounded)).foregroundStyle(CartoonPalette.ink)
                        Text(card.kind.detail.text(lang))
                            .font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(CartoonPalette.inkSoft).multilineTextAlignment(.center)
                    }
                    .padding(16).frame(maxWidth: .infinity)
                    .cartoonCard(fill: Color(hex: card.kind.accentHex).opacity(0.18), cornerRadius: 20, strokeWidth: 2.4, shadowOffset: 4)

                    cardSpecificControls(pid: pid, rivals: rivals, allActive: allActive, lang: lang)

                    Button {
                        let rbTile = (engine.players[pid].position + selectedOffset) % BoardDefinition.tileCount
                        let ok = engine.playStrategyCard(
                            cardId: card.id,
                            by: pid,
                            remoteTotal: card.kind == .remoteDice ? selectedRemoteSteps : nil,
                            roadblockTileId: (card.kind == .roadblock || card.kind == .timeBomb) ? rbTile : nil,
                            targetPlayerId: (card.kind == .stayCard || card.kind == .turtleCard || card.kind == .banishSpirit) ? selectedTargetPlayerId : nil,
                            targetTileId: (card.kind == .monsterCard || card.kind == .upgradeCard) ? selectedTargetTileId : nil,
                            targetStockId: (card.kind == .redStockCard || card.kind == .blackStockCard) ? selectedStockId : nil
                        )
                        if ok { dismiss() }
                    } label: {
                        Text(lang == .zh ? "立刻发动卡片！" : "Play Strategy Card!")
                            .font(.system(.headline, design: .rounded).weight(.black))
                            .frame(maxWidth: .infinity).padding(.vertical, 4)
                    }
                    .buttonStyle(CartoonButtonStyle(fill: Color(hex: card.kind.accentHex), cornerRadius: 16))
                }
                .padding(20)
            }
            .background(CartoonPalette.creamBg.ignoresSafeArea())
            .navigationTitle(lang == .zh ? "发动卡片" : "Play Card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang == .zh ? "取消" : "Cancel") { dismiss() }
                }
            }
            .onAppear {
                if let firstRival = rivals.first { selectedTargetPlayerId = firstRival.id }
                if card.kind == .monsterCard {
                    selectedTargetTileId = engine.ownership.first(where: { $0.value.ownerId != pid && $0.value.houses > 0 })?.key
                } else if card.kind == .upgradeCard {
                    selectedTargetTileId = engine.ownedTileIds(for: pid).first(where: { BoardDefinition.tile($0).kind == .property && (engine.ownership[$0]?.houses ?? 5) < 5 && engine.ownership[$0]?.isMortgaged == false })
                }
                if let firstStock = engine.stocks.first { selectedStockId = firstStock.id }
            }
        }
    }

    @ViewBuilder
    private func cardSpecificControls(pid: Int, rivals: [PlayerState], allActive: [PlayerState], lang: AppLanguage) -> some View {
        switch card.kind {
        case .remoteDice:
            let maxStep = engine.maxRemoteDiceSteps(for: pid)
            VStack(alignment: .leading, spacing: 8) {
                Text(lang == .zh ? "选择精准前进格数（1–\(maxStep)）：" : "Pick exact roll total (1–\(maxStep)):").font(.subheadline.weight(.black)).foregroundStyle(CartoonPalette.ink)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                    ForEach(1...maxStep, id: \.self) { step in
                        let targetTile = BoardDefinition.tile((engine.players[pid].position + step) % BoardDefinition.tileCount)
                        Button { selectedRemoteSteps = step } label: {
                            VStack(spacing: 2) {
                                Text("\(step)").font(.headline.weight(.black))
                                Text(BoardDefinition.displayEmoji(for: targetTile, mode: engine.config.gameMode)).font(.caption)
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 8)
                            .cartoonCard(fill: selectedRemoteSteps == step ? CartoonPalette.sunny : .white, cornerRadius: 12, strokeWidth: selectedRemoteSteps == step ? 2.4 : 1.5, shadowOffset: 2)
                        }.buttonStyle(.plain)
                    }
                }
            }

        case .roadblock, .timeBomb:
            VStack(alignment: .leading, spacing: 8) {
                Text(card.kind == .timeBomb
                     ? (lang == .zh ? "选择埋放定时炸弹的地块（前方 1–10 格）：" : "Plant Time Bomb (1–10 tiles ahead):")
                     : (lang == .zh ? "选择放置路障的地块（前方 1–10 格）：" : "Place Roadblock (1–10 tiles ahead):"))
                    .font(.subheadline.weight(.black)).foregroundStyle(CartoonPalette.ink)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(1...10, id: \.self) { offset in
                        let tid = (engine.players[pid].position + offset) % BoardDefinition.tileCount
                        let t = BoardDefinition.tile(tid)
                        Button { selectedOffset = offset } label: {
                            HStack(spacing: 6) {
                                Text("+\(offset)").font(.caption.weight(.black)).foregroundStyle(CartoonPalette.coral)
                                Text(BoardDefinition.displayEmoji(for: t, mode: engine.config.gameMode))
                                Text(BoardDefinition.displayShortName(for: t, mode: engine.config.gameMode, lang: lang)).font(.caption.weight(.bold)).foregroundStyle(CartoonPalette.ink)
                                Spacer()
                            }
                            .padding(8)
                            .cartoonCard(fill: selectedOffset == offset ? Color(hex: "#FFF1D6") : .white, cornerRadius: 12, strokeWidth: selectedOffset == offset ? 2.4 : 1.4, shadowOffset: 2)
                        }.buttonStyle(.plain)
                    }
                }
            }

        case .stayCard, .turtleCard, .banishSpirit:
            let targets = (card.kind == .turtleCard || card.kind == .banishSpirit) ? allActive : rivals
            VStack(alignment: .leading, spacing: 8) {
                Text(lang == .zh ? "选择作用对象：" : "Choose Target Player:").font(.subheadline.weight(.black)).foregroundStyle(CartoonPalette.ink)
                ForEach(targets) { target in
                    Button { selectedTargetPlayerId = target.id } label: {
                        HStack(spacing: 10) {
                            CartoonAvatarView(persona: target.persona, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(target.name).font(.subheadline.weight(.black)).foregroundStyle(CartoonPalette.ink)
                                if let sp = target.attachedSpirit {
                                    Text("\(sp.kind.emoji) \(sp.kind.title.text(lang))").font(.caption.weight(.bold)).foregroundStyle(Color(hex: sp.kind.accentHex))
                                }
                            }
                            Spacer()
                            if selectedTargetPlayerId == target.id {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(CartoonPalette.mint)
                            }
                        }
                        .padding(10)
                        .cartoonCard(fill: selectedTargetPlayerId == target.id ? Color(hex: "#FFF0F6") : .white, cornerRadius: 14, strokeWidth: 2, shadowOffset: 2)
                    }.buttonStyle(.plain)
                }
            }

        case .monsterCard:
            let targets = engine.ownership.filter { $0.value.ownerId != pid && $0.value.houses > 0 }.keys.sorted()
            VStack(alignment: .leading, spacing: 8) {
                Text(lang == .zh ? "选择要踩扁的对手建筑：" : "Pick rival building to stomp:").font(.subheadline.weight(.black)).foregroundStyle(CartoonPalette.ink)
                if targets.isEmpty {
                    Text(lang == .zh ? "场上暂无已建房的对手地块。" : "No rival upgraded buildings yet.").font(.caption.weight(.bold)).foregroundStyle(CartoonPalette.inkSoft)
                }
                ForEach(targets, id: \.self) { tid in
                    let t = BoardDefinition.tile(tid)
                    let h = engine.ownership[tid]?.houses ?? 0
                    Button { selectedTargetTileId = tid } label: {
                        HStack {
                            Text("\(t.emoji) \(t.name.text(lang)) (Lv.\(h))").font(.subheadline.weight(.black)).foregroundStyle(CartoonPalette.ink)
                            Spacer()
                            if selectedTargetTileId == tid { Image(systemName: "checkmark.circle.fill").foregroundStyle(CartoonPalette.mint) }
                        }
                        .padding(10)
                        .cartoonCard(fill: selectedTargetTileId == tid ? Color(hex: "#ECFCCB") : .white, cornerRadius: 12, strokeWidth: 2, shadowOffset: 2)
                    }.buttonStyle(.plain)
                }
            }

        case .upgradeCard:
            let targets = engine.ownedTileIds(for: pid).filter { BoardDefinition.tile($0).kind == .property && (engine.ownership[$0]?.houses ?? 5) < 5 && engine.ownership[$0]?.isMortgaged == false }
            VStack(alignment: .leading, spacing: 8) {
                Text(lang == .zh ? "选择要免费升级的自有地产：" : "Pick your property to upgrade FREE:").font(.subheadline.weight(.black)).foregroundStyle(CartoonPalette.ink)
                if targets.isEmpty {
                    Text(lang == .zh ? "你还没有可升级的自有地产。" : "No upgradable properties owned yet.").font(.caption.weight(.bold)).foregroundStyle(CartoonPalette.inkSoft)
                }
                ForEach(targets, id: \.self) { tid in
                    let t = BoardDefinition.tile(tid)
                    let h = engine.ownership[tid]?.houses ?? 0
                    Button { selectedTargetTileId = tid } label: {
                        HStack {
                            Text("\(t.emoji) \(t.name.text(lang)) (Lv.\(h) → \(h + 1))").font(.subheadline.weight(.black)).foregroundStyle(CartoonPalette.ink)
                            Spacer()
                            if selectedTargetTileId == tid { Image(systemName: "checkmark.circle.fill").foregroundStyle(CartoonPalette.mint) }
                        }
                        .padding(10)
                        .cartoonCard(fill: selectedTargetTileId == tid ? Color(hex: "#E0F2FE") : .white, cornerRadius: 12, strokeWidth: 2, shadowOffset: 2)
                    }.buttonStyle(.plain)
                }
            }

        case .redStockCard, .blackStockCard:
            VStack(alignment: .leading, spacing: 8) {
                Text(lang == .zh ? "选择要操盘的小镇股票：" : "Choose stock to manipulate:").font(.subheadline.weight(.black)).foregroundStyle(CartoonPalette.ink)
                ForEach(engine.stocks) { st in
                    Button { selectedStockId = st.id } label: {
                        HStack {
                            Text("\(st.emoji) \(st.name.text(lang)) ($\(st.price))").font(.subheadline.weight(.black)).foregroundStyle(CartoonPalette.ink)
                            Spacer()
                            if selectedStockId == st.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(CartoonPalette.mint) }
                        }
                        .padding(10)
                        .cartoonCard(fill: selectedStockId == st.id ? Color(hex: "#FFF1F2") : .white, cornerRadius: 12, strokeWidth: 2, shadowOffset: 2)
                    }.buttonStyle(.plain)
                }
            }

        default:
            EmptyView()
        }
    }
}
