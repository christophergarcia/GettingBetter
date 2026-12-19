import SwiftUI

struct ContentView: View {
    @State private var store = ProgressStore()
    @State private var activeTechnique: TechniqueKind?
    @State private var showSOS = false
    @State private var showGarden = false
    @State private var selectedPace: PaceOption = .classic
    @State private var selectedLength: SessionLength = .twoMin

    var body: some View {
        HomeView(
            store: store,
            selectedPace: $selectedPace,
            selectedLength: $selectedLength,
            onStartTechnique: { tech in
                activeTechnique = tech
            },
            onOpenSOS: {
                showSOS = true
            },
            onOpenGarden: {
                showGarden = true
            }
        )
        .fullScreenCover(item: $activeTechnique) { technique in
            if technique.isInteractiveGame {
                GroundingGameView(
                    store: store,
                    onClose: {
                        activeTechnique = nil
                    }
                )
            } else {
                BreathSessionView(
                    technique: technique,
                    initialPace: selectedPace,
                    initialLength: selectedLength,
                    store: store,
                    onClose: {
                        activeTechnique = nil
                    }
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
        .sheet(isPresented: $showGarden) {
            GardenView(store: store)
                .presentationDetents([.large])
                .presentationCornerRadius(32)
        }
    }
}
