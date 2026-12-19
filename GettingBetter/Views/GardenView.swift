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
    @State private var watered = false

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
                                    celebration = g
                                }
                            }
                            .frame(
                                width: split ? proxy.size.width * 0.51 : nil,
                                height: split
                                    ? max(336, proxy.size.height - 48)
                                    : min(410, max(238, proxy.size.height * 0.51)))
                        VStack(spacing: 14) {
                            if type.isAccessibilitySize || !journal.data.welcomed { actions }
                            if journal.data.welcomed { progress(context.date, land) } else { welcome }
                            if !type.isAccessibilitySize && journal.data.welcomed { actions }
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
                    .frame(maxWidth: 1050).padding(.horizontal, 18).padding(.vertical, 8)
                }.frame(maxWidth: .infinity)
            }
        }
        .background(Color.paper.ignoresSafeArea())
        .navigationTitle(L("My garden"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if type.isAccessibilitySize {
                    NavigationLink {
                        Support()
                    } label: {
                        Label(L("I’m struggling now"), systemImage: "heart.fill")
                    }
                    .tint(Color(hex: 0xB0495B))
                }
                Button {
                    relax = true
                } label: {
                    Label(L("Relax"), systemImage: "arrow.up.left.and.arrow.down.right")
                }
                NavigationLink {
                    Settings()
                } label: {
                    Label(L("Settings"), systemImage: "gearshape")
                }
            }
        }
        .fullScreenCover(isPresented: $relax) { Relax() }
        .sheet(item: $celebration) { goal in
            Celebration(goal: goal).onAppear {
                if !(journal.data.celebrated ?? []).contains(goal.id) {
                    journal.data.celebrated = (journal.data.celebrated ?? []) + [goal.id]
                }
            }
        }
        .sheet(isPresented: $check) { CheckInSheet() }
        .sheet(item: $editing) { GoalEditor(goal: $0) }
        .sheet(item: $keep) { KeepsakeEditor(item: $0) }
    }

    private func scene(_ land: Landscape) -> some View {
        CottageScene(land: land, water: journal.data.waterCount, quiet: journal.data.quiet) { name in
            if let plot = journal.data.goals.first(where: { $0.id.uuidString == name }) {
                journal.selected = plot.id
                selection = ""
            } else if let k = journal.data.keepsakes.first(where: { $0.sceneID == name }) {
                keep = k
            } else {
                selection = L(name == "Seed" ? Growth.labels[min(2, land.stage)] : name)
            }
            feedback()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Cottage garden") + " · " + L(Growth.labels[land.stage]))
        .overlay(alignment: .bottomTrailing) {
            HStack {
                if !selection.isEmpty {
                    Text(selection).font(.callout.bold()).padding(10).background(.regularMaterial, in: .capsule)
                }
                Spacer()
                Button {
                    journal.data.waterCount += 1
                    watered = true
                    selection = L("Thank you!")
                    feedback()
                } label: {
                    Label(L("Water"), systemImage: watered ? "checkmark" : "drop.fill")
                        .font(.callout.bold()).padding(.horizontal, 15).frame(minHeight: 44)
                        .background(.regularMaterial, in: .capsule)
                }.accessibilityIdentifier("water")
            }.padding(12)
        }
        .clipShape(.rect(cornerRadius: 30))
        .accessibilityAction(named: L("Water")) {
            journal.data.waterCount += 1
            watered = true
            feedback()
        }
        .task(id: journal.data.waterCount) {
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled && watered {
                watered = false
                selection = ""
            }
        }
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
                                selection = ""
                            }
                        }
                        Button(L("Edit journey")) { editing = goal }
                    } label: {
                        Label(goal.title, systemImage: "chevron.down.circle").font(.headline)
                    }
                } else {
                    Text(L("Room to grow")).font(.headline)
                }
                Spacer()
                NavigationLink {
                    Discoveries(land: land)
                } label: {
                    Label(L("Collection"), systemImage: "books.vertical.fill").labelStyle(.iconOnly)
                        .frame(minWidth: 44, minHeight: 44)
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
    private var actions: some View {
        VStack(spacing: 12) {
            NavigationLink {
                Support()
            } label: {
                Label(L("I’m struggling now"), systemImage: "heart.fill").frame(maxWidth: .infinity, minHeight: 28)
            }.buttonStyle(.borderedProminent).tint(Color(hex: 0x983E54)).accessibilityIdentifier("support")
            Button {
                check = true
            } label: {
                Label(L("Check in"), systemImage: "sun.max.fill")
            }
            .accessibilityIdentifier("checkIn")
            .frame(minHeight: 44)
        }
    }
    private var welcome: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Welcome to Getting Better")).font(.headline)
            Text(L("Start today or bring your history. Your garden keeps growing even when you take a break."))
            Button(L("Start a journey")) { editing = RecoveryGoal(title: "", category: .custom) }
                .buttonStyle(.borderedProminent)
            Button(L("Explore first")) { journal.data.welcomed = true }
        }.panel()
    }
}

struct Discoveries: View {
    var land: Landscape
    var items: [String] {
        var names = Array(Growth.labels.prefix(land.stage + 1))
        names.append(contentsOf: ["Cottage", "Rabbit", "Fireflies"])
        if land.stage >= 7 { names.append("Bluebird") }
        return names + journal.data.discoveries
    }
    @Environment(Journal.self) private var journal
    var body: some View {
        List {
            Section(L("Your landscape")) {
                ForEach(items, id: \.self) { name in
                    Label(L(name), systemImage: "leaf")
                }
            }
            ForEach(journal.data.keepsakes) { KeepsakeDetail(item: $0) }
        }.navigationTitle(L("Collection"))
    }
}
