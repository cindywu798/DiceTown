import UIKit

@MainActor
public final class HapticsManager {
    public static let shared = HapticsManager()

    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let notification = UINotificationFeedbackGenerator()

    private init() {}

    public func trigger(for effect: DiceTownSoundEffect) {
        switch effect {
        case .popTap, .pawnHop, .cardWhoosh:
            lightImpact.impactOccurred()
        case .diceClatter, .coinChime, .buyStamp, .houseBuild, .gavelTap, .shieldDing:
            mediumImpact.impactOccurred()
        case .hotelFanfare, .jailBoing:
            heavyImpact.impactOccurred()
        case .victoryFanfare:
            notification.notificationOccurred(.success)
        case .softError:
            notification.notificationOccurred(.warning)
        }
    }
}
