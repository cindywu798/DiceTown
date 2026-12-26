import SwiftUI

@main
struct DiceTownApp: App {
    @StateObject private var engine = GameEngine()
    @StateObject private var orchestrator = AgentOrchestrator()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(engine)
                .environmentObject(orchestrator)
                .preferredColorScheme(.light)
        }
    }
}
