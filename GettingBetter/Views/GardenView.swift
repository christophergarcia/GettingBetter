import SwiftUI

struct GardenView: View {
    private enum OverviewSection { case progress, actions }

    @Environment(\.holiday) private var holiday
    @Environment(Journal.self) private var journal
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.homeSpace) private var space
    private var tending: String { space == .wilderness ? "Tend fire" : "Water" }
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
    @State private var viewport = GardenViewport()
    @State private var coveredRoutes: Set<String> = []
    private var onboarding: Bool { !journal.data.welcomed }
    private var sceneCovered: Bool {
        !coveredRoutes.isEmpty || relax || editing != nil || keep != nil || celebration != nil || check
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let land = Landscape(journal, now: context.date)
            GeometryReader { proxy in
                ScrollView {
                    let split = proxy.size.width >= 690 && !type.isAccessibilitySize && (onboarding || space != .minimal)
                    let layout =
                        split
                        ? AnyLayout(HStackLayout(alignment: .top, spacing: 22))
                        : AnyLayout(VStackLayout(spacing: 16))
                    layout {
                        if onboarding {
                            SpacePicker().frame(width: split ? proxy.size.width * 0.48 : nil)
                        } else if space != .minimal {
                            scene(land)
                                .frame(
                                    width: split ? proxy.size.width * 0.51 : nil,
                                    height: split
                                        ? max(336, proxy.size.height - 48)
                                        : min(410, max(238, proxy.size.height * 0.51)))
                        } else {
                            // Keep the plot mounted while the lazy photo list scrolls past it.
                            VStack(spacing: 14) {
                                overview(context.date, land)
                                if journal.active != nil, !journal.data.discreet { totals }
                            }
                        }
                        LazyVStack(spacing: 14) {
                            if onboarding {
                                welcome
                                ViewThatFits(in: .horizontal) {
                                    HStack(spacing: 14) {
                                        supportButton.fixedSize(horizontal: true, vertical: false)
                                        checkInButton.fixedSize(horizontal: true, vertical: false)
                                    }
                                    actions
                                }
                            } else if space != .minimal {
                                overview(context.date, land)
                            }
                            if !journal.data.discreet {
                                let goalID = journal.active?.id
                                ForEach(journal.data.keepsakes.filter { $0.goal == nil || $0.goal == goalID }) { k in
                                    Button {
                                        keep = k
                                    } label: {
                                        KeepsakeDetail(item: k).panel()
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                    }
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
                    .frame(maxWidth: split ? 1050 : 600).padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 24)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear { gardenVisible = true }
        .onDisappear {
            gardenVisible = false
            viewport.scrolling = false
        }
        .paperNavBar { phase in viewport.scrolling = phase.isScrolling }
        .onChange(of: space) {
            selection = ""
            watered = false
        }
        .navigationTitle(onboarding ? "Getting Better" : L(space.home))
        .navigationBarTitleDisplayMode(.inline)
        // A collapsing bar changes the available height and reframes the 3D garden mid-scroll.
        .fixedNavigationBar()
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if type.isAccessibilitySize {
                    NavigationLink {
                        Support()
                            .onAppear { coveredRoutes.insert("support-bar") }
                            .onDisappear { coveredRoutes.remove("support-bar") }
                    } label: {
                        Label(L("I’m struggling now"), systemImage: space.supportIcon)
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

    private func showSelection(_ text: String) {
        selection = text
        selectionToken &+= 1
    }

    private func scene(_ land: Landscape) -> some View {
        let displayed = land.displayed(for: holiday, discreet: journal.data.discreet)
        let decoration = space == .garden ? holiday : .ordinary
        let description = space == .wilderness
            ? L("Mountain retreat") + " · " + L(HomeSpace.trail[displayed.stage])
            : L("Cottage garden") + " · " + L(Growth.labels[displayed.stage]) + " · " + L(holiday.visitor.rawValue)
        let cottage = CottageScene(
            land: displayed,
            water: journal.data.waterCount,
            quiet: journal.data.quiet,
            hidden: !gardenVisible || journal.destination != .garden,
            frozen: sceneCovered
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
        return GardenScene(viewport: viewport, scene: cottage)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(description)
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
                    Label(L(tending), systemImage: watered ? "checkmark" : (space == .wilderness ? "flame" : "drop.fill"))
                        .font(.callout.bold()).padding(.horizontal, 15).frame(minHeight: 44)
                        .background(.regularMaterial, in: .capsule)
                }.accessibilityIdentifier(space == .wilderness ? "tendFire" : "water")
            }.padding(12)
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(alignment: .topLeading) {
            switch decoration {
            case .christmas: SantaHat().offset(x: -15, y: -24)
            case .newYear: CornerHat(draw: PartyHat.draw).offset(x: -27, y: -51)
            case .halloween: CornerHat(draw: WitchHat.draw).offset(x: -27, y: -51)
            case .thanksgiving: CornerHat(draw: TurkeyHat.draw).offset(x: -27, y: -51)
            case .ordinary: EmptyView()
            }
        }
        .padding(.top, CornerHat.room(for: decoration))
        .accessibilityAction(named: L(tending)) { water() }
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
        showSelection(L(space == .wilderness ? "Fire tended" : "Thank you!"))
        feedback()
    }

    private func feedback() {
        SoundManager.shared.playPop(
            step: 4, soundEnabled: journal.data.soundEnabled, hapticsEnabled: journal.data.hapticsEnabled)
    }

    private func overview(_ date: Date, _ land: Landscape) -> some View {
        // Keep the same controls when Dynamic Type moves them above progress.
        let sections: [OverviewSection] = type.isAccessibilitySize ? [.actions, .progress] : [.progress, .actions]
        return ForEach(sections, id: \.self) { section in
            switch section {
            case .progress: progress(date, land)
            case .actions: actions
            }
        }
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
                    Text(L(space == .garden ? "Room to grow" : "Take a pause")).font(.headline)
                }
                Spacer()
                if !journal.data.discreet {
                    NavigationLink {
                        Discoveries(land: land)
                            .onAppear { coveredRoutes.insert("collection") }
                            .onDisappear { coveredRoutes.remove("collection") }
                    } label: {
                        Label(L(space.collection), systemImage: space == .garden ? "books.vertical.fill" : "list.bullet").labelStyle(.iconOnly)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                }
            }
            if let goal = journal.active, !journal.data.discreet {
                let labels = space.labels(streakFree: goal.tracking == .gentle)
                let stage = min(land.stage, labels.count - 1)
                Text(goal.duration(date)).font(space == .minimal ? .largeTitle.weight(.semibold) : .title.bold())
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    celebration = goal
                } label: {
                    if space == .minimal {
                        Label {
                            if goal.tracking == .gentle {
                                Text(L("Milestones"))
                            } else {
                                Text(L("Furthest milestone") + " · " + L(labels[stage]))
                            }
                        } icon: {
                            Image(systemName: "flag")
                        }
                        .font(.subheadline).multilineTextAlignment(.leading).frame(minHeight: 44)
                    } else {
                        Label(L(labels[stage]), systemImage: space == .garden ? "sparkles" : "flag")
                            .font(.subheadline.bold()).frame(minHeight: 44)
                    }
                }.accessibilityIdentifier("celebrate")
                if space == .minimal, goal.tracking != .gentle {
                    Divider()
                    MomentsView(goal: goal, now: date, stage: stage).id(goal.id)
                }
            } else {
                if journal.data.discreet {
                    Text(L("Take a moment for yourself.")).foregroundStyle(.secondary)
                } else {
                    Button(L("Start a journey")) { editing = RecoveryGoal(title: "", category: .custom) }
                        .frame(minHeight: 44)
                }
            }
        }.panel()
    }

    private var totals: some View {
        let layout = type > .large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 16))
        return layout {
            Text(L("All journeys")).fontWeight(.semibold)
            Text(L("Check-ins") + " · " + journal.data.checkIns.count.formatted())
            Text(L("Sessions") + " · " + journal.data.sessionCount.formatted())
        }
        .font(.subheadline)
        .foregroundStyle(Color.berry)
        .fixedSize(horizontal: false, vertical: true)
        .panel()
    }

    private var supportButton: some View {
        NavigationLink {
            Support()
                .onAppear { coveredRoutes.insert("support") }
                .onDisappear { coveredRoutes.remove("support") }
        } label: {
            Label(L("I’m struggling now"), systemImage: space.supportIcon)
                .font(.body.weight(.semibold)).multilineTextAlignment(.center)
                .padding(.vertical, 4).frame(maxWidth: .infinity, minHeight: 44)
        }
        .gardenProminentButton().tint(Color.berry)
        .accessibilityIdentifier("support")
    }

    private var checkInButton: some View {
        Button { check = true } label: {
            Label(L("Check in"), systemImage: space == .garden ? "sun.max.fill" : "square.and.pencil")
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12).padding(.vertical, 6).frame(minHeight: 44)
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
            Button {
                editing = RecoveryGoal(title: "", category: .custom)
            } label: {
                Label(L("Start a journey"), systemImage: space.icon)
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
        .padding(.top, 4)
    }
}

private struct SantaHat: View {
    var body: some View {
        Canvas { context, _ in
            // The tip folds down the outside of the garden, behind the curved cuff.
            let cap = Path { p in
                p.move(to: CGPoint(x: 23, y: 52))
                p.addQuadCurve(to: CGPoint(x: 20, y: 22), control: CGPoint(x: 13, y: 34))
                p.addQuadCurve(to: CGPoint(x: 11, y: 47), control: CGPoint(x: 12, y: 30))
                p.addLine(to: CGPoint(x: 6, y: 47))
                p.addCurve(
                    to: CGPoint(x: 28, y: 3), control1: CGPoint(x: 3, y: 22), control2: CGPoint(x: 11, y: 7))
                p.addCurve(
                    to: CGPoint(x: 69, y: 23), control1: CGPoint(x: 45, y: -2), control2: CGPoint(x: 59, y: 9)
                )
                p.closeSubpath()
            }
            context.fill(
                cap,
                with: .linearGradient(
                    Gradient(colors: [Color(hex: 0xD65D54), Color(hex: 0xB6383C), Color(hex: 0x842C38)]),
                    startPoint: CGPoint(x: 36, y: 5), endPoint: CGPoint(x: 48, y: 41)))
            let fold = Path { p in
                p.move(to: CGPoint(x: 7, y: 43))
                p.addQuadCurve(to: CGPoint(x: 24, y: 15), control: CGPoint(x: 10, y: 22))
                p.addQuadCurve(to: CGPoint(x: 22, y: 44), control: CGPoint(x: 16, y: 29))
                p.addLine(to: CGPoint(x: 16, y: 34))
                p.addLine(to: CGPoint(x: 11, y: 44))
            }
            context.fill(fold, with: .color(Color(hex: 0x7C2433, alpha: 0.42)))

            let fleece = Gradient(colors: [
                Color(hex: 0xFFFEF7), Color(hex: 0xF8EBD6), Color(hex: 0xE5C9AB),
            ])
            let cuff = Path { p in
                p.move(to: CGPoint(x: 17, y: 48))
                p.addQuadCurve(to: CGPoint(x: 64, y: 16), control: CGPoint(x: 36, y: 23))
                p.addCurve(
                    to: CGPoint(x: 70, y: 32), control1: CGPoint(x: 75, y: 11),
                    control2: CGPoint(x: 81, y: 29))
                p.addQuadCurve(to: CGPoint(x: 30, y: 60), control: CGPoint(x: 46, y: 40))
                p.addCurve(
                    to: CGPoint(x: 17, y: 48), control1: CGPoint(x: 22, y: 70), control2: CGPoint(x: 8, y: 58)
                )
            }
            context.fill(
                cuff,
                with: .linearGradient(
                    fleece, startPoint: CGPoint(x: 35, y: 26), endPoint: CGPoint(x: 47, y: 45)))
            context.stroke(cuff, with: .color(.brown.opacity(0.18)), lineWidth: 0.7)
            let pom = Path(ellipseIn: CGRect(x: 0, y: 39, width: 19, height: 19))
            context.fill(
                pom,
                with: .radialGradient(fleece, center: CGPoint(x: 7, y: 44), startRadius: 2, endRadius: 15))
        }
        .frame(width: 80, height: 68)
        .shadow(color: Color(hex: 0x56251C, alpha: 0.20), radius: 2, y: 2)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// A seasonal hat perched on the garden's top-left corner, drawn upright around the
/// middle of its brim and tilted to sit along the corner like the Santa hat.
private struct CornerHat: View {
    let draw: (inout GraphicsContext) -> Void

    static func room(for holiday: Holiday) -> CGFloat {
        switch holiday {
        case .ordinary: 0
        case .christmas: 20
        case .newYear: 34
        case .halloween, .thanksgiving: 26
        }
    }

    var body: some View {
        Canvas { context, _ in
            context.translateBy(x: 55, y: 62)
            context.rotate(by: .degrees(-30))
            draw(&context)
        }
        .frame(width: 110, height: 100)
        .shadow(color: Color(hex: 0x2A2030, alpha: 0.20), radius: 2, y: 2)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private enum PartyHat {
    static func draw(_ context: inout GraphicsContext) {
        context.scaleBy(x: 1.15, y: 1.15)
        let cone = Path { p in
            p.move(to: CGPoint(x: -18, y: 0))
            p.addLine(to: CGPoint(x: -0.5, y: -40))
            p.addQuadCurve(to: CGPoint(x: 2.5, y: -40), control: CGPoint(x: 1, y: -42))
            p.addLine(to: CGPoint(x: 18, y: 0))
            p.addQuadCurve(to: CGPoint(x: -18, y: 0), control: CGPoint(x: 0, y: 5))
        }
        context.fill(
            cone,
            with: .linearGradient(
                Gradient(colors: [Color(hex: 0x6A7DC0), Color(hex: 0x4A5C96), Color(hex: 0x2F3C6B)]),
                startPoint: CGPoint(x: -14, y: -20), endPoint: CGPoint(x: 16, y: -14)))

        // Polka dots and a soft shine, kept inside the cone.
        var inside = context
        inside.clip(to: cone)
        let dots: [(CGFloat, CGFloat, CGFloat, UInt32)] = [
            (-9, -6, 3, 0xF2C75C), (6, -10, 2.8, 0xF4A3B8), (-2, -19, 2.6, 0xFFFDF6),
            (4, -27, 2.2, 0xF2C75C), (-5, -30, 1.8, 0xF4A3B8), (12, -2, 2.4, 0xFFFDF6),
            (1, -35, 1.5, 0xFFFDF6), (-1, -4, 2, 0xF4A3B8),
        ]
        for (x, y, r, hex) in dots {
            inside.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: hex)))
        }
        let shine = Path { p in
            p.move(to: CGPoint(x: -11, y: -5))
            p.addLine(to: CGPoint(x: -2, y: -33))
        }
        inside.stroke(shine, with: .color(.white.opacity(0.28)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

        // Ruffled tinsel trim along the base.
        let gold = Gradient(colors: [Color(hex: 0xFFF1B8), Color(hex: 0xEFC35A), Color(hex: 0xC48F2C)])
        for i in 0..<9 {
            let x = -21 + CGFloat(i) * 5.25
            let y = 2.5 * (1 - pow(x / 19, 2))
            let puff = Path(ellipseIn: CGRect(x: x - 3.4, y: y - 3.4, width: 6.8, height: 6.8))
            context.fill(
                puff,
                with: .radialGradient(gold, center: CGPoint(x: x - 1, y: y - 1.5), startRadius: 0.5, endRadius: 4.5))
        }

        // A fluffy pom-pom on the tip.
        let top = CGPoint(x: 1, y: -42)
        for i in 0..<8 {
            let a = Double(i) * .pi / 4
            let c = CGPoint(x: top.x + cos(a) * 4, y: top.y + sin(a) * 4)
            let hex: UInt32 = i.isMultiple(of: 2) ? 0xF4A3B8 : 0xF2C75C
            context.fill(Path(ellipseIn: CGRect(x: c.x - 3, y: c.y - 3, width: 6, height: 6)), with: .color(Color(hex: hex)))
        }
        context.fill(
            Path(ellipseIn: CGRect(x: top.x - 4, y: top.y - 4, width: 8, height: 8)),
            with: .radialGradient(
                Gradient(colors: [.white, Color(hex: 0xFBE3EA)]), center: CGPoint(x: top.x - 1, y: top.y - 1),
                startRadius: 0.5, endRadius: 5))

        // Confetti flecks tumbling off the hat.
        let confetti: [(CGFloat, CGFloat, Double, UInt32)] = [
            (-19, -27, 25, 0xF4A3B8), (15, -31, -30, 0xF2C75C), (-25, -12, 60, 0x7FD1C4),
            (22, -18, 15, 0xF4A3B8), (-12, -44, -20, 0x7FD1C4),
        ]
        for (x, y, angle, hex) in confetti {
            var fleck = context
            fleck.translateBy(x: x, y: y)
            fleck.rotate(by: .degrees(angle))
            fleck.fill(
                Path(roundedRect: CGRect(x: -2.2, y: -1, width: 4.4, height: 2), cornerRadius: 0.8),
                with: .color(Color(hex: hex)))
        }
    }
}

private enum WitchHat {
    static func draw(_ context: inout GraphicsContext) {
        let purple = Gradient(colors: [Color(hex: 0x7E57A0), Color(hex: 0x5A3A78), Color(hex: 0x3B2552)])
        let brim = Path(ellipseIn: CGRect(x: -32, y: -6, width: 64, height: 13))
        context.fill(
            brim,
            with: .linearGradient(purple, startPoint: CGPoint(x: 0, y: -6), endPoint: CGPoint(x: 0, y: 7)))

        // A floppy cone whose tip droops over to the left.
        let cone = Path { p in
            p.move(to: CGPoint(x: -15, y: 0))
            p.addCurve(to: CGPoint(x: -5, y: -30), control1: CGPoint(x: -13, y: -13), control2: CGPoint(x: -8, y: -23))
            p.addQuadCurve(to: CGPoint(x: -25, y: -33), control: CGPoint(x: -13, y: -40))
            p.addQuadCurve(to: CGPoint(x: 4, y: -38), control: CGPoint(x: -10, y: -51))
            p.addCurve(to: CGPoint(x: 15, y: 0), control1: CGPoint(x: 8, y: -26), control2: CGPoint(x: 13, y: -12))
            p.addQuadCurve(to: CGPoint(x: -15, y: 0), control: CGPoint(x: 0, y: 4))
        }
        context.fill(
            cone,
            with: .linearGradient(purple, startPoint: CGPoint(x: -14, y: -24), endPoint: CGPoint(x: 15, y: -8)))

        var inside = context
        inside.clip(to: cone)
        // A stitched patch and an orange band with a gold buckle.
        var patch = inside
        patch.translateBy(x: 4, y: -21)
        patch.rotate(by: .degrees(12))
        let square = Path(roundedRect: CGRect(x: -4, y: -4, width: 8, height: 8), cornerRadius: 1)
        patch.fill(square, with: .color(Color(hex: 0x9C79BA)))
        patch.stroke(square, with: .color(Color(hex: 0xF5E9FF, alpha: 0.8)), style: StrokeStyle(lineWidth: 0.7, dash: [1.4, 1.2]))
        inside.fill(Path(CGRect(x: -20, y: -9, width: 40, height: 8)), with: .color(Color(hex: 0xF0893A)))
        inside.fill(Path(CGRect(x: -20, y: -9, width: 40, height: 1.6)), with: .color(Color(hex: 0xFFB774)))
        context.stroke(
            Path(roundedRect: CGRect(x: -4, y: -9.5, width: 8, height: 9), cornerRadius: 1.5),
            with: .color(Color(hex: 0xF7D774)), lineWidth: 1.8)

        // A tiny star dangling from the droopy tip.
        let string = Path { p in
            p.move(to: CGPoint(x: -24, y: -33))
            p.addQuadCurve(to: CGPoint(x: -24, y: -22), control: CGPoint(x: -26, y: -27))
        }
        context.stroke(string, with: .color(Color(hex: 0xF7D774, alpha: 0.9)), lineWidth: 0.8)
        let star = Path { p in
            for i in 0..<10 {
                let r: CGFloat = i.isMultiple(of: 2) ? 4.6 : 2
                let a = Double(i) * .pi / 5 - .pi / 2
                let pt = CGPoint(x: -24 + cos(a) * r, y: -18.5 + sin(a) * r)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
        }
        context.fill(star, with: .color(Color(hex: 0xF7D774)))
    }
}

private enum TurkeyHat {
    static func draw(_ context: inout GraphicsContext) {
        // A fan of tail feathers behind the plush body.
        let feathers: [(Double, UInt32, UInt32)] = [
            (-72, 0xC9483B, 0xE77A63), (-36, 0xE8873A, 0xF6B06A), (0, 0xF2C24F, 0xFBE08F),
            (36, 0xE8873A, 0xF6B06A), (72, 0xC9483B, 0xE77A63),
        ]
        for (angle, outer, inner) in feathers {
            var f = context
            f.translateBy(x: 0, y: -10)
            f.rotate(by: .degrees(angle))
            f.fill(Path(ellipseIn: CGRect(x: -7, y: -31, width: 14, height: 28)), with: .color(Color(hex: outer)))
            f.fill(Path(ellipseIn: CGRect(x: -3.5, y: -27, width: 7, height: 18)), with: .color(Color(hex: inner)))
        }

        // Little drumstick legs dangling from each side.
        for side in [-1.0, 1.0] {
            var leg = context
            leg.translateBy(x: 16 * side, y: -2)
            leg.rotate(by: .degrees(-28 * side))
            let bone = Color(hex: 0xFAF0DC)
            leg.fill(Path(roundedRect: CGRect(x: -1.6, y: 4, width: 3.2, height: 11), cornerRadius: 1.6), with: .color(bone))
            leg.fill(Path(ellipseIn: CGRect(x: -4, y: 13, width: 4.4, height: 4.4)), with: .color(bone))
            leg.fill(Path(ellipseIn: CGRect(x: -0.4, y: 13, width: 4.4, height: 4.4)), with: .color(bone))
            leg.fill(
                Path(ellipseIn: CGRect(x: -5, y: -3, width: 10, height: 12)),
                with: .linearGradient(
                    Gradient(colors: [Color(hex: 0xB77B47), Color(hex: 0x8A5530)]),
                    startPoint: CGPoint(x: -4, y: -3), endPoint: CGPoint(x: 4, y: 9)))
        }

        // The round, plush body.
        let body = Path { p in
            p.move(to: CGPoint(x: -20, y: 0))
            p.addCurve(to: CGPoint(x: 20, y: 0), control1: CGPoint(x: -21, y: -30), control2: CGPoint(x: 21, y: -30))
            p.addQuadCurve(to: CGPoint(x: -20, y: 0), control: CGPoint(x: 0, y: 5))
        }
        context.fill(
            body,
            with: .linearGradient(
                Gradient(colors: [Color(hex: 0xB47A48), Color(hex: 0x8E5A33), Color(hex: 0x6E4325)]),
                startPoint: CGPoint(x: -10, y: -22), endPoint: CGPoint(x: 10, y: 2)))
        context.stroke(
            Path { p in
                p.move(to: CGPoint(x: -19, y: -1))
                p.addQuadCurve(to: CGPoint(x: 19, y: -1), control: CGPoint(x: 0, y: 3))
            }, with: .color(Color(hex: 0xF3E2C4)), style: StrokeStyle(lineWidth: 3, lineCap: .round))

        // A goofy face with googly eyes looking two ways.
        let head = CGPoint(x: -3, y: -24)
        context.fill(
            Path(ellipseIn: CGRect(x: head.x - 8, y: head.y - 8, width: 16, height: 16)),
            with: .radialGradient(
                Gradient(colors: [Color(hex: 0xC89062), Color(hex: 0x9A643A)]),
                center: CGPoint(x: head.x - 2, y: head.y - 3), startRadius: 1, endRadius: 10))
        for (dx, look) in [(-3.6, CGPoint(x: -0.9, y: 0.5)), (3.2, CGPoint(x: 1, y: -0.6))] {
            let eye = CGPoint(x: head.x + dx, y: head.y - 2.5)
            context.fill(Path(ellipseIn: CGRect(x: eye.x - 2.9, y: eye.y - 2.9, width: 5.8, height: 5.8)), with: .color(.white))
            context.fill(
                Path(ellipseIn: CGRect(x: eye.x + look.x - 1.4, y: eye.y + look.y - 1.4, width: 2.8, height: 2.8)),
                with: .color(Color(hex: 0x2A1E18)))
        }
        let beak = Path { p in
            p.move(to: CGPoint(x: head.x - 2.6, y: head.y + 1))
            p.addLine(to: CGPoint(x: head.x + 2.6, y: head.y + 1))
            p.addLine(to: CGPoint(x: head.x, y: head.y + 4.6))
            p.closeSubpath()
        }
        context.fill(beak, with: .color(Color(hex: 0xF2A93B)))
        context.fill(
            Path(roundedRect: CGRect(x: head.x + 0.6, y: head.y + 3, width: 3, height: 6.5), cornerRadius: 1.5),
            with: .color(Color(hex: 0xD9473E)))
    }
}

struct Discoveries: View {
    @Environment(\.holiday) private var holiday
    var land: Landscape
    var items: [String] {
        let space = journal.space
        var names = Array(space.labels(streakFree: journal.active?.tracking == .gentle).prefix(land.stage + 1))
        guard space == .garden else { return names }
        names.append(contentsOf: ["Cottage", holiday.visitor.rawValue, "Fireflies"])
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
                Section(L(journal.space == .minimal ? "Milestones" : "Your landscape")) {
                    ForEach(items, id: \.self) { name in
                        Label(L(name), systemImage: journal.space == .garden ? "leaf" : "checkmark")
                    }
                }
                ForEach(journal.data.keepsakes) { KeepsakeDetail(item: $0) }
            }
        }.navigationTitle(L(journal.space.collection))
        .paperList()
    }
}
