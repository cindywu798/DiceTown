import SwiftUI

// MARK: - Live Town Stock Market Sheet (小镇股市)

public struct StockMarketSheet: View {
    @EnvironmentObject var engine: GameEngine
    @Environment(\.dismiss) private var dismiss

    public init() {}

    public var body: some View {
        let lang = engine.language
        let cur = engine.currentPlayer
        let canTrade = !cur.isAI && (engine.phase == .preRoll || engine.phase == .postRoll || engine.phase == .bankCounter)

        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    // Market Headline & Player Funds Banner
                    VStack(alignment: .leading, spacing: 8) {
                        Text(engine.lastMarketHeadline)
                            .font(.system(.subheadline, design: .rounded).weight(.black))
                            .foregroundStyle(CartoonPalette.ink)
                        HStack(spacing: 12) {
                            fundPill("💵", lang == .zh ? "现金" : "Cash", "$\(cur.cash)", "#0D9488")
                            fundPill("🏦", lang == .zh ? "银行" : "Bank", "$\(cur.bankDeposit)", "#2563EB")
                            fundPill("📈", lang == .zh ? "持仓" : "Stocks", "$\(engine.portfolioValue(for: cur.id))", "#D97706")
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cartoonCard(fill: Color(hex: "#FFFDF2"), cornerRadius: 18, strokeWidth: 2.2, shadowOffset: 3)

                    ForEach(engine.stocks) { stock in
                        stockCard(stock: stock, player: cur, canTrade: canTrade, lang: lang)
                    }
                }
                .padding(16)
            }
            .background(CartoonPalette.creamBg.ignoresSafeArea())
            .navigationTitle("📈 \(lang == .zh ? "糖果小镇证券交易所" : "DiceTown Stock Exchange")")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang == .zh ? "完成" : "Done") { dismiss() }
                        .fontWeight(.bold)
                }
            }
        }
    }

    private func fundPill(_ emoji: String, _ title: String, _ val: String, _ hex: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("\(emoji) \(title)")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(CartoonPalette.inkSoft)
            Text(val)
                .font(.system(size: 14, weight: .black, design: .rounded))
                .foregroundStyle(Color(hex: hex))
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(.white))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(CartoonPalette.ink.opacity(0.25), lineWidth: 1.2))
    }

    private func stockCard(stock: StockItem, player: PlayerState, canTrade: Bool, lang: AppLanguage) -> some View {
        let owned = stock.shares(for: player.id)
        let isUp = stock.delta >= 0
        let totalFunds = player.cash + player.bankDeposit

        return VStack(spacing: 8) {
            HStack(spacing: 10) {
                Text(stock.emoji)
                    .font(.title2)
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: stock.accentHex).opacity(0.2)))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(CartoonPalette.ink, lineWidth: 1.8))

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(stock.name.text(lang))
                            .font(.system(.subheadline, design: .rounded).weight(.black))
                            .foregroundStyle(CartoonPalette.ink)
                        Text(stock.id)
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .foregroundStyle(CartoonPalette.inkSoft)
                        if stock.redCardTurns > 0 {
                            Text(lang == .zh ? "🔥涨停红卡" : "🔥BULL")
                                .font(.system(size: 9, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5).padding(.vertical, 1.5)
                                .background(Capsule().fill(Color(hex: "#F43F5E")))
                        } else if stock.blackCardTurns > 0 {
                            Text(lang == .zh ? "❄️跌停黑卡" : "❄️BEAR")
                                .font(.system(size: 9, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5).padding(.vertical, 1.5)
                                .background(Capsule().fill(Color(hex: "#475569")))
                        }
                    }
                    Text(lang == .zh ? "持仓：\(owned) 股（市值 $\(owned * stock.price)）" : "Held: \(owned) sh ($\(owned * stock.price))")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(CartoonPalette.inkSoft)
                }

                Spacer()

                StockSparklineView(history: stock.history, strokeColor: isUp ? Color(hex: "#EF4444") : Color(hex: "#10B981"))
                    .frame(width: 68, height: 32)

                VStack(alignment: .trailing, spacing: 1) {
                    Text("$\(stock.price)")
                        .font(.system(size: 17, weight: .black, design: .rounded))
                        .foregroundStyle(CartoonPalette.ink)
                    Text(String(format: "%@%.1f%%", isUp ? "▲+" : "▼", stock.deltaPercent))
                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                        .foregroundStyle(isUp ? Color(hex: "#EF4444") : Color(hex: "#10B981"))
                }
            }

            if canTrade {
                HStack(spacing: 6) {
                    Button(lang == .zh ? "买 1" : "Buy 1") {
                        engine.buyStock(ticker: stock.id, shares: 1, by: player.id)
                    }
                    .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral, cornerRadius: 10))
                    .disabled(totalFunds < stock.price)

                    Button(lang == .zh ? "买 5" : "Buy 5") {
                        engine.buyStock(ticker: stock.id, shares: 5, by: player.id)
                    }
                    .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral, cornerRadius: 10))
                    .disabled(totalFunds < stock.price * 5)

                    Button(lang == .zh ? "买 10" : "Buy 10") {
                        engine.buyStock(ticker: stock.id, shares: 10, by: player.id)
                    }
                    .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral, cornerRadius: 10))
                    .disabled(totalFunds < stock.price * 10)

                    Spacer()

                    Button(lang == .zh ? "卖 5" : "Sell 5") {
                        engine.sellStock(ticker: stock.id, shares: min(5, owned), by: player.id)
                    }
                    .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint, cornerRadius: 10))
                    .disabled(owned <= 0)

                    Button(lang == .zh ? "全卖" : "Sell All") {
                        engine.sellStock(ticker: stock.id, shares: owned, by: player.id)
                    }
                    .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky, cornerRadius: 10))
                    .disabled(owned <= 0)
                }
            }
        }
        .padding(11)
        .cartoonCard(fill: .white, cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)
    }
}

private struct StockSparklineView: View {
    let history: [Int]
    let strokeColor: Color

    var body: some View {
        GeometryReader { geo in
            let vals = history.isEmpty ? [10, 10] : history
            let minV = CGFloat(vals.min() ?? 0)
            let maxV = CGFloat(max((vals.max() ?? 1), (vals.min() ?? 0) + 1))
            let span = max(1, maxV - minV)

            Path { path in
                for (i, v) in vals.enumerated() {
                    let x = vals.count > 1 ? geo.size.width * CGFloat(i) / CGFloat(vals.count - 1) : geo.size.width * 0.5
                    let y = geo.size.height * (1.0 - (CGFloat(v) - minV) / span)
                    if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                    else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
            }
            .stroke(strokeColor, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
        }
    }
}

// MARK: - Wonder Card Shop Sheet (点券卡片屋)

public struct CardShopSheet: View {
    @EnvironmentObject var engine: GameEngine
    @Environment(\.dismiss) private var dismiss

    public init() {}

    public var body: some View {
        let lang = engine.language
        let cur = engine.currentPlayer
        let full = cur.strategyCards.count >= engine.maxHandSize

        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("🎫 \(lang == .zh ? "我的点券：\(cur.pointTickets)" : "Point Tickets: \(cur.pointTickets)")")
                                .font(.system(.title3, design: .rounded).weight(.black))
                                .foregroundStyle(CartoonPalette.coral)
                            Text(lang == .zh ? "手牌容量：\(cur.strategyCards.count) / \(engine.maxHandSize) 张" : "Hand: \(cur.strategyCards.count) / \(engine.maxHandSize) cards")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(CartoonPalette.inkSoft)
                        }
                        Spacer()
                        Button(lang == .zh ? "逛完离开" : "Leave Shop") {
                            engine.closeCardShop()
                            dismiss()
                        }
                        .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint, cornerRadius: 14))
                    }
                    .padding(12)
                    .cartoonCard(fill: Color(hex: "#FFF9DB"), cornerRadius: 16, strokeWidth: 2.2, shadowOffset: 3)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 205), spacing: 10)], spacing: 10) {
                        ForEach(StrategyCardKind.richmanShopCatalog, id: \.self) { kind in
                            let canBuy = !cur.isAI && !full && cur.pointTickets >= kind.ticketCost
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(kind.emoji).font(.title2)
                                    Text(kind.title.text(lang))
                                        .font(.system(.subheadline, design: .rounded).weight(.black))
                                        .foregroundStyle(CartoonPalette.ink)
                                    Spacer()
                                    Text("🎫 \(kind.ticketCost)")
                                        .font(.system(size: 11.5, weight: .black, design: .rounded))
                                        .foregroundStyle(CartoonPalette.coral)
                                }
                                Text(kind.detail.text(lang))
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .foregroundStyle(CartoonPalette.inkSoft)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 2)
                                Button {
                                    engine.buyCardFromShop(kind: kind, by: cur.id)
                                } label: {
                                    Text(full ? (lang == .zh ? "手牌已满" : "Hand Full") : (lang == .zh ? "兑换 (\(kind.ticketCost) 点券)" : "Buy (\(kind.ticketCost) pts)"))
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(CartoonButtonStyle(fill: canBuy ? Color(hex: kind.accentHex) : .gray, cornerRadius: 11))
                                .disabled(!canBuy)
                            }
                            .padding(10)
                            .cartoonCard(fill: Color(hex: kind.accentHex).opacity(0.11), cornerRadius: 16, strokeWidth: 1.9, shadowOffset: 2)
                        }
                    }
                }
                .padding(16)
            }
            .background(CartoonPalette.creamBg.ignoresSafeArea())
            .navigationTitle("🏪 \(lang == .zh ? "奇妙卡片屋" : "Wonder Card Shop")")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - Town Bank Deposit & Withdraw Sheet (糖果小镇银行)

public struct BankCounterSheet: View {
    @EnvironmentObject var engine: GameEngine
    @Environment(\.dismiss) private var dismiss

    public init() {}

    public var body: some View {
        let lang = engine.language
        let cur = engine.currentPlayer

        NavigationStack {
            VStack(spacing: 16) {
                VStack(spacing: 8) {
                    Text("🏦💰✨").font(.system(size: 46))
                    Text(lang == .zh ? "糖果小镇银行 · 每 5 轮派息 10%！" : "Candy Town Bank · +10% Interest Every 5 Rounds!")
                        .font(.system(.headline, design: .rounded).weight(.black))
                        .foregroundStyle(CartoonPalette.ink)
                        .multilineTextAlignment(.center)
                    Text(lang == .zh ? "银行存款受保护不受均富卡影响，急付租金时自动垫付！" : "Bank deposits are protected from Equalize Cash and auto-cover urgent rent!")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(CartoonPalette.inkSoft)
                        .multilineTextAlignment(.center)
                }
                .padding(16)
                .frame(maxWidth: .infinity)
                .cartoonCard(fill: Color(hex: "#EFF6FF"), cornerRadius: 20, strokeWidth: 2.2, shadowOffset: 3)

                HStack(spacing: 12) {
                    VStack(spacing: 4) {
                        Text(lang == .zh ? "随身现金" : "Cash on Hand").font(.caption.weight(.bold)).foregroundStyle(CartoonPalette.inkSoft)
                        Text("$\(cur.cash)").font(.system(size: 26, weight: .black, design: .rounded)).foregroundStyle(CartoonPalette.mint)
                    }
                    .frame(maxWidth: .infinity).padding(14)
                    .cartoonCard(fill: .white, cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)

                    VStack(spacing: 4) {
                        Text(lang == .zh ? "银行存款" : "Bank Deposit").font(.caption.weight(.bold)).foregroundStyle(CartoonPalette.inkSoft)
                        Text("$\(cur.bankDeposit)").font(.system(size: 26, weight: .black, design: .rounded)).foregroundStyle(Color(hex: "#2563EB"))
                    }
                    .frame(maxWidth: .infinity).padding(14)
                    .cartoonCard(fill: .white, cornerRadius: 16, strokeWidth: 2, shadowOffset: 3)
                }

                VStack(spacing: 10) {
                    Text(lang == .zh ? "存入银行" : "Deposit into Bank").font(.subheadline.weight(.black)).foregroundStyle(CartoonPalette.ink)
                    HStack(spacing: 8) {
                        Button("+$100") { engine.depositToBank(amount: 100, by: cur.id) }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky)).disabled(cur.cash < 100)
                        Button("+$300") { engine.depositToBank(amount: 300, by: cur.id) }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sky)).disabled(cur.cash < 300)
                        Button(lang == .zh ? "存一半" : "Deposit 50%") {
                            engine.depositToBank(amount: max(10, cur.cash / 2), by: cur.id)
                        }
                        .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.mint)).disabled(cur.cash < 20)
                    }

                    Text(lang == .zh ? "取出为现金" : "Withdraw to Cash").font(.subheadline.weight(.black)).foregroundStyle(CartoonPalette.ink).padding(.top, 6)
                    HStack(spacing: 8) {
                        Button("-$100") { engine.withdrawFromBank(amount: 100, by: cur.id) }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sunny, textColor: CartoonPalette.ink)).disabled(cur.bankDeposit < 100)
                        Button("-$300") { engine.withdrawFromBank(amount: 300, by: cur.id) }
                            .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.sunny, textColor: CartoonPalette.ink)).disabled(cur.bankDeposit < 300)
                        Button(lang == .zh ? "全部取出" : "Withdraw All") {
                            engine.withdrawFromBank(amount: cur.bankDeposit, by: cur.id)
                        }
                        .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral)).disabled(cur.bankDeposit <= 0)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity)
                .cartoonCard(fill: .white, cornerRadius: 18, strokeWidth: 2, shadowOffset: 3)

                Spacer()

                Button(lang == .zh ? "办理完毕" : "Done") {
                    engine.closeBankCounter()
                    dismiss()
                }
                .buttonStyle(CartoonButtonStyle(fill: CartoonPalette.coral, cornerRadius: 16))
            }
            .padding(20)
            .background(CartoonPalette.creamBg.ignoresSafeArea())
            .navigationTitle("🏦 \(lang == .zh ? "小镇银行柜台" : "Town Bank Counter")")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
