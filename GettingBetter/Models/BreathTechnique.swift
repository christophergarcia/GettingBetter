import SwiftUI

enum BreathPhaseKind: String, Equatable {
    case inhale
    case topUpInhale
    case holdFull
    case exhale
    case holdEmpty

    var title: String {
        switch self {
        case .inhale: return "Breathe In"
        case .topUpInhale: return "Sip More In"
        case .holdFull: return "Hold Gently"
        case .exhale: return "Breathe Out"
        case .holdEmpty: return "Rest & Pause"
        }
    }

    var shortLabel: String {
        switch self {
        case .inhale: return "IN"
        case .topUpInhale: return "SIP"
        case .holdFull: return "HOLD"
        case .exhale: return "OUT"
        case .holdEmpty: return "REST"
        }
    }

    var coachingHint: String {
        switch self {
        case .inhale: return "Fill your belly softly through your nose"
        case .topUpInhale: return "One tiny extra sip to open your lungs"
        case .holdFull: return "Unclench your jaw, drop your shoulders"
        case .exhale: return "Let it out slow like blowing bubbles"
        case .holdEmpty: return "Float quietly for a soft moment"
        }
    }

    var accentColor: Color {
        switch self {
        case .inhale: return Color(hex: 0x22B8CF)
        case .topUpInhale: return Color(hex: 0x38D9A9)
        case .holdFull: return Color(hex: 0xFAB005)
        case .exhale: return Color(hex: 0xFF6B8A)
        case .holdEmpty: return Color(hex: 0x9775FA)
        }
    }

    var secondaryColor: Color {
        switch self {
        case .inhale: return Color(hex: 0x74C0FC)
        case .topUpInhale: return Color(hex: 0x8CE99A)
        case .holdFull: return Color(hex: 0xFFE066)
        case .exhale: return Color(hex: 0xFFA8A8)
        case .holdEmpty: return Color(hex: 0xD0BFFF)
        }
    }
}

struct BreathPhase: Identifiable, Equatable {
    let id = UUID()
    let kind: BreathPhaseKind
    let duration: TimeInterval
}

enum PaceOption: String, CaseIterable, Identifiable {
    case gentle = "Gentle"
    case classic = "Classic"
    case deep = "Deep"

    var id: String { rawValue }
}

enum TechniqueKind: String, CaseIterable, Identifiable, Codable {
    case box
    case physiologicalSigh
    case fourSevenEight
    case coherent
    case grounding
    case urgeSurf

    var id: String { rawValue }

    var isInteractiveGame: Bool {
        self == .grounding || self == .urgeSurf
    }

    var title: String {
        switch self {
        case .box: return "Box Breathing"
        case .physiologicalSigh: return "Cloud Sigh"
        case .fourSevenEight: return "4-7-8 Lantern"
        case .coherent: return "Bloom Wave"
        case .grounding: return "5-4-3-2-1 Hunt"
        case .urgeSurf: return "Urge Surf"
        }
    }

    var badgeText: String {
        switch self {
        case .box: return "4 · 4 · 4 · 4"
        case .physiologicalSigh: return "2+1 · 6"
        case .fourSevenEight: return "4 · 7 · 8"
        case .coherent: return "5.5 · 5.5"
        case .grounding: return "SENSORY"
        case .urgeSurf: return "MBRP WAVE"
        }
    }

    var tagline: String {
        switch self {
        case .box: return "Steady Reset"
        case .physiologicalSigh: return "Fastest Relief"
        case .fourSevenEight: return "Calm & Unwind"
        case .coherent: return "Heart Harmony"
        case .grounding: return "Here & Now"
        case .urgeSurf: return "Ride the Urge"
        }
    }

    var description: String {
        switch self {
        case .box:
            return "Trace a glowing rainbow square with even inhales, holds, and exhales to steady racing thoughts."
        case .physiologicalSigh:
            return "A quick double sip of air followed by a long cloud exhale—science-backed for instant panic relief."
        case .fourSevenEight:
            return "Gentle upward floats, twinkling firefly holds, and slow feather exhales to melt away tension."
        case .coherent:
            return "Smooth petal blooms with no breath holds—ideal when pauses feel tight or overwhelming."
        case .grounding:
            return "Pop playful sensory gems as you spot things you see, touch, hear, smell, and taste around you."
        case .urgeSurf:
            return "Urges rise, crest, and pass like waves. Rate yours before and after riding the wave together."
        }
    }

    var iconName: String {
        switch self {
        case .box: return "square.dashed"
        case .physiologicalSigh: return "cloud.fill"
        case .fourSevenEight: return "sparkles"
        case .coherent: return "camera.macro"
        case .grounding: return "hand.tap.fill"
        case .urgeSurf: return "water.waves"
        }
    }

    var primaryColor: Color {
        switch self {
        case .box: return Color(hex: 0x22B8CF)
        case .physiologicalSigh: return Color(hex: 0xFF6B8A)
        case .fourSevenEight: return Color(hex: 0x9775FA)
        case .coherent: return Color(hex: 0x38D9A9)
        case .grounding: return Color(hex: 0xFFA94D)
        case .urgeSurf: return Color(hex: 0x339AF0)
        }
    }

    var secondaryColor: Color {
        switch self {
        case .box: return Color(hex: 0x74C0FC)
        case .physiologicalSigh: return Color(hex: 0xFFC078)
        case .fourSevenEight: return Color(hex: 0xC0EB75)
        case .coherent: return Color(hex: 0x63E6BE)
        case .grounding: return Color(hex: 0xFFD43B)
        case .urgeSurf: return Color(hex: 0x63E6BE)
        }
    }

    var cardTint: Color {
        switch self {
        case .box: return Color(hex: 0xE6F8FC)
        case .physiologicalSigh: return Color(hex: 0xFFF0F3)
        case .fourSevenEight: return Color(hex: 0xF3EEFF)
        case .coherent: return Color(hex: 0xE9FCF4)
        case .grounding: return Color(hex: 0xFFF5E6)
        case .urgeSurf: return Color(hex: 0xE7F5FF)
        }
    }

    var deepTint: Color {
        switch self {
        case .box: return Color(hex: 0x0E7490)
        case .physiologicalSigh: return Color(hex: 0xC2255C)
        case .fourSevenEight: return Color(hex: 0x5F3DC4)
        case .coherent: return Color(hex: 0x099268)
        case .grounding: return Color(hex: 0xD9480F)
        case .urgeSurf: return Color(hex: 0x1864AB)
        }
    }

    var bestForChips: [String] {
        switch self {
        case .box: return ["Focus", "Anxiety", "Stress"]
        case .physiologicalSigh: return ["Panic", "Fast Reset", "SOS"]
        case .fourSevenEight: return ["Sleep", "Tension", "Evening"]
        case .coherent: return ["No Holds", "HRV", "Gentle"]
        case .grounding: return ["Overwhelm", "Racing Mind", "Tactile"]
        case .urgeSurf: return ["Cravings", "Urges", "MBRP"]
        }
    }

    var bloomRewardName: String {
        switch self {
        case .box: return "Aqua Cube Fern"
        case .physiologicalSigh: return "Peach Cloud Puff"
        case .fourSevenEight: return "Lavender Starbell"
        case .coherent: return "Mint Lotus"
        case .grounding: return "Sunny Marigold"
        case .urgeSurf: return "Wave Lily"
        }
    }

    func paceLabel(for pace: PaceOption) -> String {
        switch self {
        case .box:
            switch pace {
            case .gentle: return "3·3·3·3"
            case .classic: return "4·4·4·4"
            case .deep: return "5·5·5·5"
            }
        case .physiologicalSigh:
            switch pace {
            case .gentle: return "1.5+1·5"
            case .classic: return "2+1·6"
            case .deep: return "2.5+1·8"
            }
        case .fourSevenEight:
            switch pace {
            case .gentle: return "4·4·6"
            case .classic: return "4·7·8"
            case .deep: return "4·8·9"
            }
        case .coherent:
            switch pace {
            case .gentle: return "4.5·4.5"
            case .classic: return "5.5·5.5"
            case .deep: return "6.5·6.5"
            }
        case .grounding:
            return "At your pace"
        case .urgeSurf:
            return "2–5 min"
        }
    }

    func phases(for pace: PaceOption) -> [BreathPhase] {
        switch self {
        case .box:
            let d: TimeInterval = pace == .gentle ? 3 : (pace == .classic ? 4 : 5)
            return [
                BreathPhase(kind: .inhale, duration: d),
                BreathPhase(kind: .holdFull, duration: d),
                BreathPhase(kind: .exhale, duration: d),
                BreathPhase(kind: .holdEmpty, duration: d)
            ]
        case .physiologicalSigh:
            switch pace {
            case .gentle:
                return [
                    BreathPhase(kind: .inhale, duration: 1.8),
                    BreathPhase(kind: .topUpInhale, duration: 1.0),
                    BreathPhase(kind: .exhale, duration: 5.0)
                ]
            case .classic:
                return [
                    BreathPhase(kind: .inhale, duration: 2.2),
                    BreathPhase(kind: .topUpInhale, duration: 1.0),
                    BreathPhase(kind: .exhale, duration: 6.0)
                ]
            case .deep:
                return [
                    BreathPhase(kind: .inhale, duration: 2.6),
                    BreathPhase(kind: .topUpInhale, duration: 1.2),
                    BreathPhase(kind: .exhale, duration: 8.0)
                ]
            }
        case .fourSevenEight:
            switch pace {
            case .gentle:
                return [
                    BreathPhase(kind: .inhale, duration: 4.0),
                    BreathPhase(kind: .holdFull, duration: 4.0),
                    BreathPhase(kind: .exhale, duration: 6.0)
                ]
            case .classic:
                return [
                    BreathPhase(kind: .inhale, duration: 4.0),
                    BreathPhase(kind: .holdFull, duration: 7.0),
                    BreathPhase(kind: .exhale, duration: 8.0)
                ]
            case .deep:
                return [
                    BreathPhase(kind: .inhale, duration: 4.0),
                    BreathPhase(kind: .holdFull, duration: 8.0),
                    BreathPhase(kind: .exhale, duration: 9.0)
                ]
            }
        case .coherent:
            let d: TimeInterval = pace == .gentle ? 4.5 : (pace == .classic ? 5.5 : 6.5)
            return [
                BreathPhase(kind: .inhale, duration: d),
                BreathPhase(kind: .exhale, duration: d)
            ]
        case .grounding, .urgeSurf:
            return []
        }
    }

    func cycleDuration(for pace: PaceOption) -> TimeInterval {
        phases(for: pace).reduce(0) { $0 + $1.duration }
    }
}

enum SessionLength: Int, CaseIterable, Identifiable {
    case oneMin = 60
    case twoMin = 120
    case threeMin = 180
    case fiveMin = 300
    case open = 0

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .oneMin: return "1m"
        case .twoMin: return "2m"
        case .threeMin: return "3m"
        case .fiveMin: return "5m"
        case .open: return "∞"
        }
    }

    var description: String {
        switch self {
        case .oneMin: return "1 min"
        case .twoMin: return "2 min"
        case .threeMin: return "3 min"
        case .fiveMin: return "5 min"
        case .open: return "Open flow"
        }
    }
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
