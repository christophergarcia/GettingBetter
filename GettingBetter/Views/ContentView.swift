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
        }.onChange(of: journal.data.goals.map(ReminderScheduleKey.init)) {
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
            .paperList()
    }
}

struct Relax: View {
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var playing = false
    @State private var now = Date()

    var body: some View {
        let land = Landscape(journal, now: now)
        let displayed =
            journal.data.discreet
            ? Landscape(season: land.season, night: land.night, drizzle: land.drizzle)
            : land
        let ambience = GardenAmbience(
            season: displayed.season, night: displayed.night, drizzle: displayed.drizzle)
        ZStack(alignment: .top) {
            CottageScene(
                land: displayed,
                water: journal.data.waterCount,
                quiet: journal.data.quiet
            )
            .ignoresSafeArea()

            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.fern)
                        .frame(width: 48, height: 48)
                        .background {
                            Circle()
                                .fill(
                                    Color.cardSurface.opacity(0.94).shadow(
                                        .drop(color: .black.opacity(0.14), radius: 10, x: 0, y: 3)))
                                .overlay(Circle().strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Close"))

                Spacer()

                Button {
                    playing.toggle()
                    SoundManager.shared.updateAmbience(playing ? ambience : nil)
                } label: {
                    Image(systemName: playing ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(playing ? Color.paper : Color.fern)
                        .frame(width: 48, height: 48)
                        .background {
                            Circle()
                                .fill(
                                    (playing ? Color.fern : Color.cardSurface.opacity(0.94)).shadow(
                                        .drop(color: .black.opacity(0.14), radius: 10, x: 0, y: 3)))
                                .overlay(
                                    Circle().strokeBorder(
                                        playing ? Color.paper.opacity(0.18) : Color.primary.opacity(0.08),
                                        lineWidth: 1)
                                )
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Ambient sound"))
                .accessibilityAddTraits(playing ? .isSelected : [])
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                if !Task.isCancelled { now = Date() }
            }
        }
        .onChange(of: ambience) { _, next in
            if playing { SoundManager.shared.updateAmbience(next) }
        }
        .onChange(of: phase) { _, state in
            if state == .background {
                playing = false
                SoundManager.shared.silencePad()
            }
        }
        .onDisappear { SoundManager.shared.silencePad() }
    }
}
