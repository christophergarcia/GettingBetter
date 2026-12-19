import SwiftUI

enum AppTab: Hashable {
    case home
    case track
    case calm
    case plan
    case garden
}

struct ContentView: View {
    @State private var store = ProgressStore()
    @State private var selectedTab: AppTab = .garden
    @State private var activeTechnique: TechniqueKind?
    @State private var showSOS = false
    @State private var showCheckIn = false
    @State private var selectedPace: PaceOption = .classic
    @State private var selectedLength: SessionLength = .twoMin

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(
                store: store,
                onStartTechnique: { activeTechnique = $0 },
                onOpenSOS: { showSOS = true },
                onOpenCheckIn: { showCheckIn = true },
                onSwitchTab: { selectedTab = $0 }
            )
            .tabItem {
                Label("Home", systemImage: "house.fill")
            }
            .tag(AppTab.home)

            RecoveryView(
                store: store,
                onOpenCheckIn: { showCheckIn = true },
                onStartUrgeSurf: { activeTechnique = .urgeSurf }
            )
            .tabItem {
                Label("Track", systemImage: "calendar.badge.plus")
            }
            .tag(AppTab.track)

            CalmHubView(
                store: store,
                selectedPace: $selectedPace,
                selectedLength: $selectedLength,
                onStartTechnique: { activeTechnique = $0 },
                onOpenSOS: { showSOS = true }
            )
            .tabItem {
                Label("Calm", systemImage: "wind")
            }
            .tag(AppTab.calm)

            PlanView(
                store: store,
                onStartTechnique: { activeTechnique = $0 }
            )
            .tabItem {
                Label("Plan", systemImage: "heart.text.square.fill")
            }
            .tag(AppTab.plan)

            GardenView(store: store, showsCloseButton: false)
                .tabItem {
                    Label("Garden", systemImage: "leaf.fill")
                }
                .tag(AppTab.garden)
        }
        .tint(Color(hex: 0x18A2B8))
        .fullScreenCover(item: $activeTechnique) { technique in
            if technique == .grounding {
                GroundingGameView(
                    store: store,
                    onClose: { activeTechnique = nil }
                )
            } else if technique == .urgeSurf {
                UrgeSurfView(
                    store: store,
                    onClose: { activeTechnique = nil }
                )
            } else {
                BreathSessionView(
                    technique: technique,
                    initialPace: selectedPace,
                    initialLength: selectedLength,
                    store: store,
                    onClose: { activeTechnique = nil }
                )
            }
        }
        .sheet(isPresented: $showSOS) {
            SOSCalmSheet(
                store: store,
                onLaunchTechnique: { tech in
                    showSOS = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
                        activeTechnique = tech
                    }
                }
            )
            .presentationDetents([.large])
            .presentationCornerRadius(32)
        }
        .sheet(isPresented: $showCheckIn) {
            CheckInSheet(store: store)
                .presentationDetents([.large])
                .presentationCornerRadius(32)
        }
    }
}
