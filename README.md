# 🎲 DiceTown (骰子大富翁) — Cute Cartoon Monopoly & Richman 4 Fun HD for iPad & iPhone

**DiceTown** is a native SwiftUI cartoon-illustrated tabletop board game crafted for **iPad (landscape-first)** and **iPhone**, featuring **two complete playable modes**:

1. **✨ Richman 4 Fun HD Mode (欢乐大富翁 4 Fun 模式)**:
   - **Roaming Town Spirits (神明附身系统)**: 5 adorable original spirits wander the 40-tile town — **🧧 Wealth Spirit (小财神)** (+50% rent collected & $0 paid), **🍀 Blessing Spirit (小福神)** (free upgrades & bonus tickets), **⛰️ Land Spirit (土地公)** (free land claims), **😈 Misfortune Imp (小衰神)** (2× rent paid), and **💨 Broke Imp (小穷神)** (-$80/turn) — plus **🔔 Banish Spirit Card (送神铃铛卡)**.
   - **Live Town Stock Market (实时小镇股市)**: 6 original cartoon stocks (*SweetCo, CloudRail, BerryPop, SunWind, StarLand, ToyBox*) with live sparkline charts, buy/sell anytime, periodic 5% dividends, and **📈 Red Bull (+10% Limit-Up) / 📉 Black Bear (-10% Limit-Down)** manipulation cards!
   - **Point Tickets & Wonder Card Shop (点券 + 14 张卡片屋)**: Earn Point Tickets (`点券`) passing START or playing mini-games and shop all 14 cards including **Remote Dice, Turtle Card, Roadblock, Time Bomb (Clinic rest!), Dino Stomp, Free Upgrade, Buyout Ticket, Rent Shield, Equalize Cash, Stay Put, Red/Black Stock Cards, Banish Spirit, and Wealth Spirit**.
   - **3 Built-in Cartoon Mini-Games + Lobby Playground (内置游乐场)**: Play **🪙 Coin Catching (天降金币雨)**, **🎯 Spirit Pop (欢乐射神明)**, and **🐰 Hiding Rabbit (猜猜萌兔兔)** both on Arcade tiles and anytime from the Lobby Playground!
   - **Town Bank & Commercial Landmarks**: Separate safe **Bank Deposits** (+10% interest every 5 rounds), free property upgrades without color-set lock, and 3 Lv.5 Commercial Landmarks (**🏬 Mega Shopping Mall**, **🔬 Candy Research Lab**, **🏨 Grand Resort Hotel**).
   - **Unique Character Cartoon Voices**: Offline `AVSpeechSynthesizer` bilingual voice reactions with custom pitch & cadence for all 6 mascots.
2. **🎲 Classic Monopoly Mode (经典地产大富翁模式)**:
   - Authentic 40-tile color-set monopolies, strict even-building up to Grand Hotels, live multi-player Public Auctions, mortgages, free-form trading, and toggleable Strategy Cards.
3. **Multi-Persona Offline AI + Pass & Play + Optional BYO LLM Agents**:
   - 6 original hand-drawn cartoon mascots (*Captain Shiba, Mochi Cat, Lady Bunny, Prof. Fox, Chef Panda, Boss Duck*), Pass & Play iPad tabletop sharing, All-AI Spectator Arena, and optional Gemini / OpenAI / Claude / local Ollama bargaining agents (API keys stored exclusively in iOS Keychain).

## 🚀 Automated CI/CD & TestFlight

GitHub Actions (`.github/workflows/testflight.yml`) runs on `xcode-27`:
1. Executes all 11 `DiceTownEngineTests` on iPad Simulator.
2. Archives Release build, Cloud-Signs via Apple Cloud Signing (`ExportOptions.plist`), and uploads directly to TestFlight (`com.cindy.DiceTown`).
