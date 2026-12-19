import SwiftUI

struct ContentView: View {
    @Environment(Journal.self) private var journal
    var body: some View {
        @Bindable var journal = journal
        TabView(selection: $journal.destination) {
            Tab(L("Garden"), systemImage: "leaf.fill", value: Journal.Destination.garden) {
                NavigationStack { GardenView() }
            }
            Tab(
                L("Journey"), systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill",
                value: Journal.Destination.journey
            ) {
                NavigationStack { Journey() }
            }
            Tab(L("Tools"), systemImage: "wind", value: Journal.Destination.tools) { NavigationStack { Tools() } }
            Tab(L("My Plan"), systemImage: "heart.text.square.fill", value: Journal.Destination.plan) {
                NavigationStack { MyPlan() }
            }
        }.onChange(of: journal.data.goals) {
            if !journal.preview { Task { _ = await Reminders.refresh(journal.data.goals) } }
        }
    }
}

struct Settings: View {
    @Environment(Journal.self) private var journal
    var body: some View {
        @Bindable var journal = journal
        Form {
            Reminders()
            Privacy()
            Toggle(L("Sound"), isOn: $journal.data.soundEnabled)
            Toggle(L("Haptics"), isOn: $journal.data.hapticsEnabled)
            Toggle(L("Reduce stimulation"), isOn: $journal.data.quiet)
            Toggle(L("Hide details in the garden"), isOn: $journal.data.discreet)
        }.navigationTitle(L("Settings"))
    }
}

struct Relax: View {
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @State private var playing = false
    var body: some View {
        ZStack(alignment: .top) {
            CottageScene(land: Landscape(journal, now: Date()), quiet: journal.data.quiet).ignoresSafeArea()
            HStack {
                Button {
                    dismiss()
                } label: {
                    Label(L("Close"), systemImage: "xmark")
                }
                Spacer()
                Button {
                    playing.toggle()
                    SoundManager.shared.updatePad(for: .exhale, enabled: playing)
                } label: {
                    Label(L("Ambient sound"), systemImage: playing ? "speaker.wave.2.fill" : "speaker.slash.fill")
                }
            }.labelStyle(.iconOnly).buttonStyle(.bordered).controlSize(.large).padding()
        }.onDisappear { SoundManager.shared.silencePad() }
    }
}
