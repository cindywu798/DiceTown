import SwiftUI

/// Free-form Property / Cash / Card Trade & Live AI/LLM Bargaining Sheet.
public struct TradeSheetView: View {
    @EnvironmentObject var engine: GameEngine
    @EnvironmentObject var orchestrator: AgentOrchestrator
    @Environment(\.dismiss) private var dismiss

    @State private var targetPlayerId: Int = 1
    @State private var offeredCash: Int = 0
    @State private var requestedCash: Int = 0
    @State private var offeredTiles: Set<Int> = []
    @State private var requestedTiles: Set<Int> = []
    @State private var offeredJailCards: Int = 0
    @State private var requestedJailCards: Int = 0
    @State private var noteText: String = ""

    @State private var lastResponse: TradeResponse? = nil

    public init() {}

    public var body: some View {
        let lang = engine.language
        let meId = engine.currentPlayerIndex
        let me = engine.players[meId]
        let partners = engine.activePlayers.filter { $0.id != meId }
        let partner = partners.first(where: { $0.id == targetPlayerId }) ?? partners.first

        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // Partner selector pills
                    HStack(spacing: 8) {
                        ForEach(partners) { p in
                            let selected = partner?.id == p.id
                            Button {
                                targetPlayerId = p.id
                                requestedTiles = []
                                requestedCash = 0
                                requestedJailCards = 0
                                lastResponse = nil
                            } label: {
                                HStack(spacing: 6) {
                                    CartoonAvatarView(persona: p.persona, size: 30)
                                    VStack(alignment: .leading, spacing: 0) {
                                        Text(p.name)
                                            .font(.system(size: 12, weight: .black, design: .rounded))
                                            .foregroundStyle(CartoonPalette.ink)
                                        Text("$\(p.cash)")
                                            .font(.system(size: 10, weight: .bold, design: .rounded))
                                            .foregroundStyle(CartoonPalette.mint)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .cartoonCard(
                                    fill: selected ? Color(hex: "#FFF7D6") : .white,
                                    cornerRadius: 14,
                                    strokeWidth: selected ? 2.6 : 1.6,
                                    shadowOffset: selected ? 3 : 1
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if let partner {
                        HStack(alignment: .top, spacing: 12) {
                            tradeColumn(
                                title: lang == .zh ? "我方提供 (\(me.name))" : "You Offer (\(me.name))",
                                ownerId: me.id,
                                maxCash: me.cash,
                                maxJail: me.jailFreeCards,
                                cashBinding: $offeredCash,
                                jailBinding: $offeredJailCards,
                                selectedTiles: $offeredTiles,
                                tint: Color(hex: "#F0FDF4")
                            )

                            tradeColumn(
                                title: lang == .zh ? "对方提供 (\(partner.name))" : "You Request (\(partner.name))",
                                ownerId: partner.id,
                                maxCash: partner.cash,
                                maxJail: partner.jailFreeCards,
                                cashBinding: $requestedCash,
                                jailBinding: $requestedJailCards,
                                selectedTiles: $requestedTiles,
                                tint: Color(hex: "#FFF5F5")
                            )
                        }

                        // Optional Natural-Language Negotiation Pitch
                        VStack(alignment: .leading, spacing: 6) {
                            Text(lang == .zh ? "💬 喊话谈判（可选，支持 AI 读懂意图）" : "💬 Pitch Message (Optional — AI responds in character)")
                                .font(.system(.caption, design: .rounded).weight(.black))
                                .foregroundStyle(CartoonPalette.ink)
                            TextField(
                                lang == .zh ? "例：这块地帮我凑齐色组，多给你 $50 怎么样？" : "e.g. Help me finish my color set — adding $50 bonus!",
                                text: $noteText
                            )
                            .textFieldStyle(.roundedBorder)
                        }
                        .padding(12)
                        .cartoonCard(fill: .white, cornerRadius: 14, strokeWidth: 1.8, shadowOffset: 2)

                        // Response / Counter-Offer Bubble
                        if let resp = lastResponse {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) {
                                    CartoonAvatarView(persona: partner.persona, size: 34)
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack {
                                            Text(partner.name)
                                                .font(.system(.subheadline, design: .rounded).weight(.black))
                                                .foregroundStyle(CartoonPalette.ink)
                                            if resp.usedLLM {
                                                Text("LLM ✨")
                                                    .font(.system(size: 9, weight: .black, design: .rounded))
                                                    .foregroundStyle(.white)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(Capsule().fill(CartoonPalette.grape))
                                            }
                                        }
                                        Text(resp.tableTalk)
                                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                                            .foregroundStyle(CartoonPalette.ink)
                                    }
                                }
                                if !resp.reasoning.isEmpty {
                                    Text("💭 \(resp.reasoning)")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(CartoonPalette.inkSoft)
                                }
                                if resp.verdict == .counter, let counter = resp.counterProposal {
                                    Button {
                                        if engine.executeTrade(counter) {
                                            dismiss()
                                        }
                                    } label: {
                                        Text(lang == .zh ? "🤝 接受还价（我方现金调整为 $\(counter.offeredCash)）" : "🤝 Accept Counter-Offer ($\(counter.offeredCash) cash)")
                                            .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint))
                                }
                            }
                            .padding(12)
                            .cartoonCard(fill: Color(hex: "#FFF9E6"), cornerRadius: 16, strokeWidth: 2.2, shadowOffset: 3)
                        }

                        // Submit Proposal Button
                        let currentProposal = TradeProposal(
                            fromPlayerId: me.id,
                            toPlayerId: partner.id,
                            offeredCash: offeredCash,
                            requestedCash: requestedCash,
                            offeredTileIds: Array(offeredTiles).sorted(),
                            requestedTileIds: Array(requestedTiles).sorted(),
                            offeredJailCards: offeredJailCards,
                            requestedJailCards: requestedJailCards,
                            message: noteText
                        )

                        Button {
                            Task {
                                let resp = await orchestrator.pitchTrade(currentProposal, in: engine)
                                lastResponse = resp
                                if resp.verdict == .accept || !partner.isAI {
                                    dismiss()
                                }
                            }
                        } label: {
                            HStack {
                                if orchestrator.isNegotiating {
                                    ProgressView().tint(.white)
                                }
                                Text(partner.isAI
                                     ? (lang == .zh ? "提交交易并听取报价" : "Pitch Trade Offer")
                                     : (lang == .zh ? "发送给 \(partner.name) 确认" : "Send Offer to \(partner.name)"))
                                    .font(.system(.headline, design: .rounded).weight(.black))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(CartoonButtonStyle(fill: engine.validateTrade(currentProposal) ? CartoonPalette.coral : .gray, cornerRadius: 16))
                        .disabled(!engine.validateTrade(currentProposal) || orchestrator.isNegotiating)
                    }
                }
                .padding(16)
            }
            .background(CartoonPalette.creamBg.ignoresSafeArea())
            .navigationTitle(lang == .zh ? "自由交易谈判桌" : "Trade & Negotiation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang == .zh ? "关闭" : "Close") { dismiss() }
                }
            }
            .onAppear {
                if let first = partners.first {
                    targetPlayerId = first.id
                }
            }
        }
    }

    private func tradeColumn(
        title: String,
        ownerId: Int,
        maxCash: Int,
        maxJail: Int,
        cashBinding: Binding<Int>,
        jailBinding: Binding<Int>,
        selectedTiles: Binding<Set<Int>>,
        tint: Color
    ) -> some View {
        let lang = engine.language
        let tradeable = engine.ownedTileIds(for: ownerId).filter { engine.isTileTradeable($0, ownerId: ownerId) }

        return VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundStyle(CartoonPalette.ink)

            // Cash stepper
            HStack {
                Text("💰 $\(cashBinding.wrappedValue)")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(CartoonPalette.ink)
                Spacer()
                Stepper("", value: cashBinding, in: 0...max(0, maxCash), step: 20)
                    .labelsHidden()
            }

            if maxJail > 0 {
                HStack {
                    Text("🎟️ ×\(jailBinding.wrappedValue)")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                    Spacer()
                    Stepper("", value: jailBinding, in: 0...maxJail, step: 1)
                        .labelsHidden()
                }
            }

            Divider()

            if tradeable.isEmpty {
                Text(lang == .zh ? "暂无可交易空地" : "No unbuilt tiles")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CartoonPalette.inkSoft)
            } else {
                ForEach(tradeable, id: \.self) { tid in
                    let t = BoardDefinition.tile(tid)
                    let picked = selectedTiles.wrappedValue.contains(tid)
                    Button {
                        if picked { selectedTiles.wrappedValue.remove(tid) }
                        else { selectedTiles.wrappedValue.insert(tid) }
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(t.colorGroup.map { Color(hex: $0.hexColor) } ?? CartoonPalette.inkSoft)
                                .frame(width: 10, height: 10)
                            Text("\(t.emoji) \(t.shortName.text(lang))")
                                .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(CartoonPalette.ink)
                            Spacer()
                            Text("$\(t.price)")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .foregroundStyle(CartoonPalette.inkSoft)
                            Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(picked ? CartoonPalette.mint : CartoonPalette.inkSoft)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 10).fill(picked ? Color(hex: "#FFF5CC") : .white))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(CartoonPalette.ink.opacity(picked ? 0.9 : 0.25), lineWidth: picked ? 1.8 : 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .cartoonCard(fill: tint, cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)
    }
}
