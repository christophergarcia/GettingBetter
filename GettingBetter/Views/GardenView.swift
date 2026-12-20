import SwiftUI

struct GardenView: View {
    @Environment(Journal.self) private var journal
    @Environment(\.dynamicTypeSize) private var type
    @State private var relax = false
    @State private var celebration: RecoveryGoal?
    @State private var check = false
    @State private var editing: RecoveryGoal?
    @State private var keep: Keepsake?
    @State private var selection = ""
    @State private var selectionToken = 0
    @State private var watered = false
    @State private var waterToken = 0
    @State private var pendingCelebrationID: UUID?
    @State private var gardenVisible = true
    @State private var gardenScrolling = false
    @State private var coveredRoutes: Set<String> = []
    private var onboarding: Bool { !journal.data.welcomed }
    private var scenePaused: Bool {
        !gardenVisible || gardenScrolling || !coveredRoutes.isEmpty || relax || check || editing != nil
            || keep != nil || celebration != nil
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let land = Landscape(journal, now: context.date)
            GeometryReader { proxy in
                ScrollView {
                    let split = proxy.size.width >= 690 && !type.isAccessibilitySize
                    let layout =
                        split
                        ? AnyLayout(HStackLayout(alignment: .top, spacing: 22))
                        : AnyLayout(VStackLayout(spacing: 16))
                    layout {
                        scene(land)
                            .task(id: [journal.active?.id.uuidString ?? "", String(land.stage)]) {
                                if land.stage >= 9, let g = journal.active,
                                    !(journal.data.celebrated ?? []).contains(g.id),
                                    !journal.preview && !journal.data.discreet && !journal.data.quiet
                                        && g.tracking != .gentle
                                {
                                    if editing == nil {
                                        celebration = g
                                    } else {
                                        pendingCelebrationID = g.id
                                    }
                                }
                            }
                            .frame(
                                width: split ? proxy.size.width * 0.51 : nil,
                                height: split
                                    ? max(336, proxy.size.height - 48)
                                    : sceneHeight(proxy.size.height))
                        VStack(spacing: 14) {
                            if onboarding {
                                welcome
                                ViewThatFits(in: .horizontal) {
                                    HStack(spacing: 14) {
                                        supportButton.fixedSize(horizontal: true, vertical: false)
                                        checkInButton.fixedSize(horizontal: true, vertical: false)
                                    }
                                    actions
                                }
                            } else {
                                if type.isAccessibilitySize { actions }
                                progress(context.date, land)
                                if !type.isAccessibilitySize { actions }
                            }
                            if !journal.data.discreet {
                                ForEach(
                                    journal.data.keepsakes.filter {
                                        $0.goal == nil || $0.goal == journal.active?.id
                                    }
                                ) { k in
                                    Button {
                                        keep = k
                                    } label: {
                                        KeepsakeDetail(item: k).panel()
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: 1050).padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 24)
                }
                .onScrollPhaseChange { _, phase in
                    let scrolling = phase.isScrolling
                    if gardenScrolling != scrolling { gardenScrolling = scrolling }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear { gardenVisible = true }
        .onDisappear {
            gardenVisible = false
            gardenScrolling = false
        }
        .paperNavBar()
        .navigationTitle(L("My garden"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if type.isAccessibilitySize {
                    NavigationLink {
                        Support()
                            .onAppear { coveredRoutes.insert("support-bar") }
                            .onDisappear { coveredRoutes.remove("support-bar") }
                    } label: {
                        Label(L("I’m struggling now"), systemImage: "heart.fill")
                    }
                    .tint(Color.berry)
                }
                Button {
                    relax = true
                } label: {
                    Label(L("Relax"), systemImage: "arrow.up.left.and.arrow.down.right")
                }
                NavigationLink {
                    Settings()
                        .onAppear { coveredRoutes.insert("settings") }
                        .onDisappear { coveredRoutes.remove("settings") }
                } label: {
                    Label(L("Settings"), systemImage: "gearshape")
                }
            }
        }
        .fullScreenCover(isPresented: $relax) { Relax() }
        .sheet(item: $celebration) { goal in
            Celebration(goal: goal).onAppear {
                if goal.stage(at: Date()) >= 9, goal.tracking != .gentle,
                    !(journal.data.celebrated ?? []).contains(goal.id)
                {
                    journal.data.celebrated = (journal.data.celebrated ?? []) + [goal.id]
                }
            }
        }
        .sheet(isPresented: $check) { CheckInSheet() }
        .sheet(item: $editing, onDismiss: {
            if let id = pendingCelebrationID {
                pendingCelebrationID = nil
                if let goal = journal.data.goals.first(where: { $0.id == id }),
                    goal.stage(at: Date()) >= 9,
                    !(journal.data.celebrated ?? []).contains(goal.id),
                    !journal.preview && !journal.data.discreet && !journal.data.quiet
                        && goal.tracking != .gentle
                {
                    celebration = goal
                }
            }
        }) { GoalEditor(goal: $0) }
        .sheet(item: $keep) { KeepsakeEditor(item: $0) }
    }

    private func sceneHeight(_ available: CGFloat) -> CGFloat {
        if onboarding { return min(340, max(176, available * (type.isAccessibilitySize ? 0.30 : 0.40))) }
        return min(410, max(238, available * 0.51))
    }

    private func showSelection(_ text: String) {
        selection = text
        selectionToken &+= 1
    }

    private func scene(_ land: Landscape) -> some View {
        let displayed =
            journal.data.discreet
            ? Landscape(season: land.season, night: land.night, drizzle: land.drizzle)
            : land
        return CottageScene(
            land: displayed,
            water: journal.data.waterCount,
            quiet: journal.data.quiet,
            paused: scenePaused,
            hidden: !gardenVisible
        ) { name in
            if !journal.data.discreet,
                let plot = journal.data.goals.first(where: { $0.id.uuidString == name })
            {
                journal.selected = plot.id
                showSelection("")
            } else if !journal.data.discreet,
                let k = journal.data.keepsakes.first(where: { $0.sceneID == name })
            {
                keep = k
            } else {
                showSelection(L(name == "Seed" ? Growth.labels[min(2, displayed.stage)] : name))
            }
            feedback()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Cottage garden") + " · " + L(Growth.labels[displayed.stage]))
        .overlay(alignment: .bottomTrailing) {
            let layout = type.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 6))
                : AnyLayout(HStackLayout(spacing: 8))
            layout {
                if !selection.isEmpty {
                    Text(selection).font(.callout.bold()).padding(10)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                if !type.isAccessibilitySize { Spacer(minLength: 0) }
                Button(action: water) {
                    Label(L("Water"), systemImage: watered ? "checkmark" : "drop.fill")
                        .font(.callout.bold()).padding(.horizontal, 15).frame(minHeight: 44)
                        .background(.regularMaterial, in: .capsule)
                }.accessibilityIdentifier("water")
            }.padding(12)
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .accessibilityAction(named: L("Water")) { water() }
        .task(id: waterToken) {
            guard waterToken > 0 else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { watered = false }
        }
        .task(id: selectionToken) {
            guard selectionToken > 0, !selection.isEmpty else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { selection = "" }
        }
    }
    private func water() {
        journal.data.waterCount = Archive.increment(journal.data.waterCount)
        watered = true
        waterToken &+= 1
        showSelection(L("Thank you!"))
        feedback()
    }

    private func feedback() {
        SoundManager.shared.playPop(
            step: 4, soundEnabled: journal.data.soundEnabled, hapticsEnabled: journal.data.hapticsEnabled)
    }
    private func progress(_ date: Date, _ land: Landscape) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                if let goal = journal.active, !journal.data.discreet {
                    Menu {
                        ForEach(journal.data.goals) { g in
                            Button(g.title) {
                                journal.selected = g.id
                                showSelection("")
                            }
                        }
                        Button(L("Edit journey")) { editing = goal }
                    } label: {
                        Label(goal.title, systemImage: "chevron.down.circle").font(.headline)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Text(L("Room to grow")).font(.headline)
                }
                Spacer()
                if !journal.data.discreet {
                    NavigationLink {
                        Discoveries(land: land)
                            .onAppear { coveredRoutes.insert("collection") }
                            .onDisappear { coveredRoutes.remove("collection") }
                    } label: {
                        Label(L("Collection"), systemImage: "books.vertical.fill").labelStyle(.iconOnly)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                }
            }
            if let goal = journal.active, !journal.data.discreet {
                Text(goal.duration(date)).font(.title.bold())
                Button {
                    celebration = goal
                } label: {
                    Label(L(Growth.labels[land.stage]), systemImage: "sparkles").font(.subheadline.bold()).frame(
                        minHeight: 44)
                }.accessibilityIdentifier("celebrate")
            } else {
                Text(L("Take a moment for yourself.")).foregroundStyle(.secondary)
            }
        }.panel()
    }
    private var supportButton: some View {
        NavigationLink {
            Support()
                .onAppear { coveredRoutes.insert("support") }
                .onDisappear { coveredRoutes.remove("support") }
        } label: {
            Label(L("I’m struggling now"), systemImage: "heart.fill")
                .font(.body.weight(.semibold)).multilineTextAlignment(.center)
                .padding(.vertical, 4).frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.borderedProminent).tint(Color.berry)
        .accessibilityIdentifier("support")
    }

    private var checkInButton: some View {
        Button { check = true } label: {
            Label(L("Check in"), systemImage: "sun.max.fill")
                .padding(.horizontal, 8).frame(minHeight: 44)
        }.accessibilityIdentifier("checkIn")
    }

    private var actions: some View {
        VStack(spacing: 10) {
            supportButton
            checkInButton
        }
    }

    private var welcome: some View {
        VStack(spacing: 0) {
            Text(L("Welcome to Getting Better"))
                .font(.title3.bold())
            Text(L("Choose your start date and watch your garden grow."))
                .font(.body).foregroundStyle(.secondary).padding(.top, 8).padding(.bottom, 20)
            Button {
                editing = RecoveryGoal(title: "", category: .custom)
            } label: {
                Label(L("Start a journey"), systemImage: "leaf.fill")
                    .font(.headline)
                    .padding(.horizontal, 20).padding(.vertical, 15)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.paper)
            .background(Color.fern, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityIdentifier("startJourney")
            Button { journal.data.welcomed = true } label: {
                Text(L("Explore first")).font(.body.weight(.medium))
                    .padding(.horizontal, 16).frame(minHeight: 44)
            }
            .padding(.top, 8)
            .accessibilityIdentifier("explore")
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 4).padding(.top, 4)
        .panel()
    }
}

struct Discoveries: View {
    var land: Landscape
    var items: [String] {
        var names = Array(Growth.labels.prefix(land.stage + 1))
        names.append(contentsOf: ["Cottage", "Rabbit", "Fireflies"])
        if land.stage >= 7 { names.append("Bluebird") }
        for item in journal.data.discoveries where !names.contains(item) { names.append(item) }
        return names
    }
    @Environment(Journal.self) private var journal
    var body: some View {
        List {
            if journal.data.discreet {
                Text(L("Take a moment for yourself.")).foregroundStyle(.secondary)
            } else {
                Section(L("Your landscape")) {
                    ForEach(items, id: \.self) { name in
                        Label(L(name), systemImage: "leaf")
                    }
                }
                ForEach(journal.data.keepsakes) { KeepsakeDetail(item: $0) }
            }
        }.navigationTitle(L("Collection"))
        .paperList()
    }
}
