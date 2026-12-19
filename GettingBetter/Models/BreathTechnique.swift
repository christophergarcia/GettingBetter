import SwiftUI

enum BreathPhaseKind: String, Equatable {
    case inhale
    case topUpInhale
    case holdFull
    case exhale
    case holdEmpty

}

enum BuddyAccessory: String, CaseIterable, Identifiable, Codable {
    case none
    case sprout
    case flower
    case gardenerHat
    case crown
    case halo

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "Bare Puff"
        case .sprout: return "Sprout"
        case .flower: return "Daisy Hat"
        case .gardenerHat: return "Sun Hat"
        case .crown: return "Star Crown"
        case .halo: return "Sun Halo"
        }
    }

    var icon: String {
        switch self {
        case .none: return "face.smiling"
        case .sprout: return "leaf.fill"
        case .flower: return "camera.macro"
        case .gardenerHat: return "sun.haze.fill"
        case .crown: return "crown.fill"
        case .halo: return "sun.max.fill"
        }
    }

    var requiredDrops: Int {
        switch self {
        case .none: return 0
        case .sprout: return 3
        case .flower: return 10
        case .gardenerHat: return 18
        case .crown: return 28
        case .halo: return 42
        }
    }
}
