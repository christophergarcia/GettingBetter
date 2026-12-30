import SwiftUI

struct ContentView: View {
    @Environment(Journal.self) private var journal
    @Environment(\.scenePhase) private var phase

    @Environment(\.appLocked) private var locked
    #if targetEnvironment(simulator)
    @State private var reviewFilm = ProcessInfo.processInfo.environment["GARDEN_REVIEW_TAB"] == "film"
    @State private var reviewYear = ProcessInfo.processInfo.environment["GARDEN_REVIEW_TAB"] == "year"
    #endif
    @State private var pending: Shortcut?
    @State private var presented: Shortcut?

    private enum Shortcut: String, Identifiable {
        case relax, checkin, memory
        var id: String { rawValue }
    }

    private func openShortcut() {
        guard !locked, phase == .active, let pending else { return }
        self.pending = nil
        guard journal.data.welcomed else { return }
        if pending == .memory && journal.data.goals.isEmpty {
            journal.destination = .plan
            return
        }
        presented = pending
    }

    private func recordVisit(_ state: ScenePhase) {
        guard !journal.preview, journal.readable, journal.data.welcomed else { return }
        let defaults = journal.vault.defaults
        let now = Date()
        if state == .active {
            let previous = defaults.object(forKey: "lastVisit") as? Date
            if WeeklyReflection.isReturning(previous, now: now) { journal.welcomeBack = true }
        } else if state == .background {
            journal.welcomeBack = false
        } else { return }
        defaults.set(now, forKey: "lastVisit")
    }

    // The vertical tab bar rescales SF Symbols, so constrain the wide mountain glyph as a template.
    private static func mountainIcon(selected: Bool) -> UIImage {
        let symbol = UIImage(systemName: selected ? "mountain.2.fill" : "mountain.2")!
        let width: CGFloat = 34
        let size = CGSize(width: width, height: width * symbol.size.height / symbol.size.width)
        return UIGraphicsImageRenderer(size: size).image { _ in
            symbol.draw(in: CGRect(origin: .zero, size: size))
        }.withRenderingMode(.alwaysTemplate)
    }

    private static let mountains = mountainIcon(selected: false)
    private static let selectedMountains = mountainIcon(selected: true)

    var body: some View {
        @Bindable var journal = journal
        TabView(selection: $journal.destination) {
            Tab(value: Journal.Destination.garden) {
                NavigationStack { GardenView() }
            } label: {
                Label {
                    Text(L(journal.space.tab))
                } icon: {
                    if journal.space == .wilderness {
                        Image(uiImage: journal.destination == .garden ? Self.selectedMountains : Self.mountains)
                    } else {
                        Image(systemName: journal.space.icon)
                    }
                }
            }
            Tab(
                L("Journey"), systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill",
                value: Journal.Destination.journey
            ) {
                NavigationStack {
                    Journey()
                        #if targetEnvironment(simulator)
                        .navigationDestination(isPresented: $reviewYear) { YearInReviewView() }
                        #endif
                }
            }
            Tab(L("Tools"), systemImage: "wind", value: Journal.Destination.tools) { NavigationStack { Tools() } }
            Tab(
                L("My Plan"), systemImage: journal.space == .garden ? "heart.text.square.fill" : "list.clipboard",
                value: Journal.Destination.plan
            ) {
                NavigationStack { MyPlan() }
            }
        }.onChange(of: phase, initial: true) { _, state in recordVisit(state) }
        #if targetEnvironment(simulator)
        .fullScreenCover(isPresented: $reviewFilm) {
            if let goal = journal.active {
                JourneyFilm(journal: journal, goal: goal, preview: true)
            }
        }
        .onAppear {
            if reviewYear { journal.destination = .journey }
            if ProcessInfo.processInfo.environment["GARDEN_REVIEW_TAB"] == "memory" {
                pending = .memory
                openShortcut()
            }
        }
        #endif
        .onOpenURL { url in
            guard url.scheme == "gettingbetter", let host = url.host, let action = Shortcut(rawValue: host) else { return }
            pending = action
            openShortcut()
        }
        .onChange(of: locked) {
            if locked { presented = nil }
            else { openShortcut() }
        }
        .onChange(of: phase) { openShortcut() }
        .sheet(item: $presented) { action in
            switch action {
            case .checkin: CheckInSheet()
            case .relax: Relax()
            case .memory:
                if let goal = journal.active ?? journal.data.goals.first {
                    AddStoryMemorySheet(goal: goal)
                }
            }
        }
        .onChange(of: journal.data.goals.map(ReminderScheduleKey.init)) {
            if !journal.preview { Task { _ = await Reminders.refresh(journal.data.goals) } }
        }
    }
}

struct Settings: View {
    @Environment(Journal.self) private var journal
    var body: some View {
        @Bindable var journal = journal
        Form {
            NavigationLink {
                ScrollView {
                    SpacePicker().padding(18).frame(maxWidth: 560)
                }.frame(maxWidth: .infinity).paperNavBar()
                    .navigationTitle(L("Appearance")).navigationBarTitleDisplayMode(.inline)
            } label: {
                LabeledContent(L("Choose your space"), value: L(journal.space.name))
            }.accessibilityIdentifier("chooseSpace")
            if journal.space != .minimal {
                NavigationLink {
                    Form { SceneryControls() }
                        .navigationTitle(L("Scenery")).paperList()
                } label: {
                    Label(L("Scenery"), systemImage: "sun.horizon")
                }.accessibilityIdentifier("scenery")
            }
            Reminders()
            Privacy()
            Toggle(
                L("On this day"),
                isOn: Binding(
                    get: { journal.data.onThisDayEnabled ?? true },
                    set: { journal.data.onThisDayEnabled = $0 }))
            Toggle(L("Sound"), isOn: $journal.data.soundEnabled)
            Toggle(L("Haptics"), isOn: $journal.data.hapticsEnabled)
            Toggle(L("Reduce stimulation"), isOn: $journal.data.quiet)
            Toggle(
                L(journal.space == .garden ? "Hide details in the garden" : "Hide details on the home screen"),
                isOn: $journal.data.discreet)
        }.navigationTitle(L("Settings"))
            .paperList()
    }
}

struct Relax: View {
    @Environment(Journal.self) private var journal
    @Environment(\.holiday) private var holiday
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var playing = false
    @State private var now = Date()

    var body: some View {
        let land = Landscape(journal, now: now)
        let displayed = land.displayed(for: holiday, discreet: journal.data.discreet)
        let ambience = GardenAmbience(
            space: displayed.space, season: displayed.season, night: displayed.night,
            weather: displayed.scenery.weather)
        ZStack(alignment: .top) {
            if journal.space == .minimal {
                Color(hex: 0x25364D).ignoresSafeArea()
                // A stationary focus point for a quiet pause, with optional audio.
                Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1)
                    .frame(width: 120, height: 120)
                    .overlay { Circle().fill(.white.opacity(0.85)).frame(width: 12, height: 12) }
                    .frame(maxHeight: .infinity)
                    .accessibilityHidden(true)
            } else {
                CottageScene(
                    land: displayed,
                    water: journal.data.waterCount,
                    quiet: journal.data.quiet
                ).ignoresSafeArea()
            }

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
                if journal.space != .minimal {
                    Menu {
                        SceneryControls()
                    } label: {
                        Image(systemName: "sun.horizon").font(.headline)
                            .frame(width: 48, height: 48)
                            .foregroundStyle(Color.fern)
                            .background(Color.cardSurface.opacity(0.94), in: Circle())
                    }.accessibilityLabel(L("Scenery"))
                    Spacer()
                }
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

private struct SceneryControls: View {
    @Environment(Journal.self) private var journal
    var body: some View {
        @Bindable var journal = journal
        Section {
            choice(L("Time of day"), $journal.scenery.sky)
            choice(L("Weather"), $journal.scenery.weather)
        } footer: {
            Text(L("Automatic follows your local clock and changes the weather without using your location."))
        }
        if journal.space == .garden {
            Section(L("Garden")) {
                choice(L("Cottage color"), $journal.scenery.paint)
                choice(L("Flowers"), $journal.scenery.flowers)
                choice(L("Outdoor furniture"), $journal.scenery.furniture)
            }
        }
        Button(L("Reset scenery")) { journal.scenery = Scenery() }
    }

    private func choice<T: CaseIterable & RawRepresentable & Hashable>(
        _ title: String, _ value: Binding<T>
    ) -> some View where T.RawValue == String {
        Picker(title, selection: value) {
            ForEach(Array(T.allCases), id: \.self) { option in Text(L(option.rawValue)).tag(option) }
        }.pickerStyle(.menu)
    }
}
