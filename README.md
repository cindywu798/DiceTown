# 🎲 DiceTown (骰子大富翁) — Cute Cartoon Tabletop Monopoly & Strategy Cards for iPad & iPhone

**DiceTown** is a native SwiftUI cartoon-illustrated 40-tile Monopoly tabletop game crafted for **iPad (landscape-first)** and **iPhone**, blending authentic classic real-estate rules with a toggleable **Richman-style Strategy Cards (策略道具卡)** mode, **6 adorable multi-persona offline AI tycoons**, **Pass & Play** tabletop sharing, **All-AI Spectator Arena**, and optional **Bring-Your-Own LLM Agents** (Google Gemini, OpenAI, Anthropic Claude, or local Ollama).

## ✨ Key Features

- **Authentic 40-Tile Storybook Board Engine**:
  - 8 original pastel color districts (*Caramel Alley, Mint Harbor, Peach Walk, Citrus Town, Berry Quarter, Lemon Heights, Emerald Park, Starlight Crest*), 4 Transit Stations, 2 Utilities, Taxes, Lucky Chance, Town Treasure, Bubble Jail, and Sunny Fountain Jackpot.
  - Complete ruleset: doubles & 3-doubles jail, buy vs live multi-player Public Auction, strict even-building up to Grand Hotels (32 bank houses / 12 bank hotels), mortgages & 10% unmortgaging, debt liquidation, and bankruptcy transfer.
- **Toggleable Richman Strategy Cards (策略道具卡模式)**:
  - **🎯 Remote Dice (遥控骰子)** — Choose exact steps `1–12`!
  - **🚧 Roadblock (路障卡)** — Place a striped cone ahead to stop the next passerby!
  - **🛡️ Rent Shield (免租护盾)** — Cancel 100% of your next rent payment (or pop reactively)!
  - **⚖️ Equalize Cash (均富卡)** — Pool & divide everyone's cash evenly for dramatic comebacks!
  - **🐌 Stay Put Card (原地停留卡)** — Freeze a rival on their current tile next turn!
  - **🏷️ Buyout Ticket (闪购特权卡)** — 50% off unowned land or buy out an unbuilt rival tile at 1.25×!
  - **🧧 Fortune Sprite (财神附身)** — +50% rent collected & $0 tax for 2 turns!
- **6 Original Cartoon Tycoon Personas & Live Negotiation**:
  - *Captain Shiba (柴犬船长)*, *Mochi Cat (糯米猫)*, *Lady Bunny (蜜糖兔)*, *Prof. Fox (狐狸教授)*, *Chef Panda (熊猫大厨)*, and *Boss Duck (鸭鸭老板)*.
  - Free-form property/cash/jail-pass trading with natural-language messages, Accept / Decline / Counter-Offer responses, expandable AI tactical reasoning, and optional per-seat BYO LLM upgrade (keys stored exclusively in iOS Keychain).
- **Hand-Drawn Cartoon Tabletop Polish**:
  - Pinch-to-zoom 11×11 square board, animated 3D pip dice, bouncing illustrated avatar pawns, procedural cartoon sound effects (`AVAudioEngine`), tactile haptics, and instant **中文 / English** switching.

## 🏗️ Architecture

- `DiceTown/Models/` — `GameModels.swift`, `BoardDefinition.swift`
- `DiceTown/Engine/` — `GameEngine.swift`, `KeychainStore.swift`
- `DiceTown/AI/` — `LocalStrategyAgent.swift`, `LLMAgentClient.swift`, `AgentOrchestrator.swift`
- `DiceTown/Audio/` — `SoundEngine.swift`, `HapticsManager.swift`
- `DiceTown/Views/` — `CartoonTheme.swift`, `BoardView.swift`, `LobbyView.swift`, `SidePanelViews.swift`, `TradeSheetView.swift`, `AgentSetupAndRulesSheets.swift`, `ContentView.swift`
- `DiceTownTests/` — `DiceTownEngineTests.swift`
- `WebPreview/index.html` — Playable cartoon tabletop HTML5 preview

## 🚀 Automated CI/CD & TestFlight

GitHub Actions (`.github/workflows/testflight.yml`) runs on `xcode-27`:
1. Executes `DiceTownTests` on iPad Simulator.
2. Registers `com.cindy.DiceTown` via App Store Connect API (`scripts/asc_helper.py`).
3. Builds Release archive, Cloud-Signs via Apple Cloud Signing (`ExportOptions.plist`), and uploads directly to TestFlight once the App record exists in App Store Connect.
