import SwiftUI

struct GardenView: View {
    @Environment(\.holiday) private var holiday
    @Environment(Journal.self) private var journal
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.homeSpace) private var space
    private var tending: String { space == .coastal ? "Light beacon" : space == .wilderness ? "Tend fire" : "Water" }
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

    private var titleMode: ToolbarTitleDisplayMode {
        // Keep long titles clear of the home actions, including the extra accessibility shortcut.
        if type.isAccessibilitySize { return .large }
        if onboarding { return .inline }
        return space == .minimal || type > .large ? .large : .inlineLarge
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let land = Landscape(journal, now: context.date)
            GeometryReader { proxy in
                let wide = proxy.size.width >= 690
                // Keep the 3D scene height steady while the navigation bar shrinks during scrolling.
                let fullHeight = proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom
                let stableHeight = max(0, fullHeight - 190)
                ScrollView {
                    let split = wide && !type.isAccessibilitySize && (onboarding || space != .minimal)
                    let compact = stableHeight < 560
                    let actionsFirst = type.isAccessibilitySize || (compact && type > .large)
                    let welcomeFirst = !split && (compact || type > .large)
                    let deferActions = !actionsFirst && space != .minimal && !compact
                    let layout =
                        split
                        ? AnyLayout(HStackLayout(alignment: .top, spacing: 22))
                        : AnyLayout(VStackLayout(spacing: compact ? 12 : 16))
                    layout {
                        if onboarding {
                            if welcomeFirst {
                                welcome
                                actions
                            }
                            SpacePicker().frame(width: split ? proxy.size.width * 0.48 : nil)
                        } else if split {
                            scene(land)
                                .frame(width: proxy.size.width * 0.51, height: max(336, fullHeight - 210))
                        } else {
                            // Keep the scene and timeline mounted while the lazy photo list scrolls.
                            VStack(spacing: compact ? 12 : 16) {
                                if actionsFirst { actions }
                                VStack(spacing: 0) {
                                    if space != .minimal {
                                        scene(land, joined: true)
                                            .frame(height: min(410, max(228, stableHeight * 0.51)))
                                    }
                                    progress(context.date, land, joined: space != .minimal, compact: compact)
                                }
                                if !actionsFirst && !deferActions {
                                    actions
                                }
                                if space == .minimal, journal.active != nil, !journal.data.discreet {
                                    if compact {
                                        totals.font(.footnote).padding(.vertical, 4)
                                    } else {
                                        totals.font(.subheadline).panel()
                                    }
                                }
                            }
                        }
                        // Start the lazy stack with the visible controls so its first layout
                        // doesn't compete with freezing the scene on the first scroll frame.
                        LazyVStack(spacing: compact ? 12 : 14) {
                            if onboarding {
                                if !welcomeFirst {
                                    welcome
                                    actions
                                }
                            } else if split {
                                progress(context.date, land)
                                actions
                            } else if deferActions {
                                actions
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
                    .frame(maxWidth: split ? 1050 : 600)
                    .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 24)
                    // Expand inside the scroll view so the navigation bar spans the window.
                    .frame(maxWidth: .infinity)
                }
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
        .toolbarTitleDisplayMode(titleMode)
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
                if !onboarding && !journal.data.discreet {
                    NavigationLink {
                        StoryView()
                            .onAppear { coveredRoutes.insert("story") }
                            .onDisappear { coveredRoutes.remove("story") }
                    } label: {
                        Label(L("Your story"), systemImage: "book.pages.fill")
                    }
                    .accessibilityIdentifier("homeStory")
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

    private func scene(_ land: Landscape, joined: Bool = false) -> some View {
        let displayed = land.displayed(for: holiday, discreet: journal.data.discreet)
        let decoration = space == .garden ? holiday : .ordinary
        let description = space == .coastal
            ? L("Coastal") + " · " + L(HomeSpace.coast[displayed.stage])
            : space == .wilderness
            ? L("Mountain retreat") + " · " + L(HomeSpace.trail[displayed.stage])
            : L("Cottage garden") + " · " + L(Growth.labels[displayed.stage]) + " · " + L(holiday.visitor.rawValue)
        let cottage = CottageScene(
            land: displayed,
            water: journal.data.waterCount,
            quiet: journal.data.quiet,
            hidden: !gardenVisible || journal.destination != .garden,
            frozen: sceneCovered,
            onReady: nil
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
        return GardenScene(
            viewport: viewport, scene: cottage, description: description,
            conditions: L(displayed.scenery.sky.rawValue) + ", " + L(displayed.snowy ? "Snow" : displayed.scenery.weather.rawValue)
        )
        .id(space)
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
                    Label(L(tending), systemImage: watered ? "checkmark" : (space == .coastal ? "light.beacon.max.fill" : space == .wilderness ? "flame.fill" : "drop.fill"))
                        .labelStyle(.iconOnly)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.fern)
                        .frame(width: 50, height: 50)
                        .background(Color.cardSurface, in: .circle)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(space == .coastal ? "beacon" : space == .wilderness ? "tendFire" : "water")
            }.padding(12)
        }
        .clipShape(UnevenRoundedRectangle(
            topLeadingRadius: 28, bottomLeadingRadius: joined ? 0 : 28,
            bottomTrailingRadius: joined ? 0 : 28, topTrailingRadius: 28))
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
        showSelection(L(space == .coastal ? "Beacon lit" : space == .wilderness ? "Fire tended" : "Thank you!"))
        feedback()
    }

    private func feedback() {
        SoundManager.shared.playPop(
            step: 4, soundEnabled: journal.data.soundEnabled, hapticsEnabled: journal.data.hapticsEnabled)
    }

    private func progress(
        _ date: Date, _ land: Landscape, joined: Bool = false, compact: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: compact ? 0 : 4) {
            if journal.welcomeBack {
                HStack {
                    Text(L("Welcome back. Take today at your own pace."))
                        .font(.headline).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button { journal.welcomeBack = false } label: {
                        Image(systemName: "xmark").frame(width: 44, height: 44)
                    }.accessibilityLabel(L("Close"))
                }.foregroundStyle(Color.fern)
            }
            HStack(spacing: 8) {
                if let goal = journal.active, !journal.data.discreet {
                    Menu {
                        ForEach(journal.data.goals) { g in
                            Button {
                                journal.selected = g.id
                                showSelection("")
                            } label: {
                                if g.id == goal.id {
                                    Label(g.title, systemImage: "checkmark")
                                } else {
                                    Text(g.title)
                                }
                            }
                            .accessibilityAddTraits(g.id == goal.id ? .isSelected : [])
                        }
                        Divider()
                        Button(L("Edit journey"), systemImage: "pencil") { editing = goal }
                    } label: {
                        HStack(spacing: 6) {
                            Text(goal.title).font(.headline)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            Image(systemName: "chevron.down").font(.caption.bold())
                        }
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(.rect)
                    }
                    .accessibilityLabel(goal.title)
                } else {
                    Text(L(space == .garden ? "Room to grow" : "Take a pause")).font(.headline)
                }
                Spacer(minLength: 0)
                if !journal.data.discreet {
                    NavigationLink {
                        Discoveries(land: land)
                            .onAppear { coveredRoutes.insert("collection") }
                            .onDisappear { coveredRoutes.remove("collection") }
                    } label: {
                        Label(L(space.collection), systemImage: space == .garden ? "books.vertical.fill" : "list.bullet")
                            .labelStyle(.iconOnly)
                            .font(.headline)
                            .frame(minWidth: 44, minHeight: 44)
                            .background(Color.fern.opacity(0.09), in: Circle().inset(by: 3))
                            .contentShape(.rect)
                    }
                }
            }
            if let goal = journal.active, !journal.data.discreet {
                let labels = space.labels(streakFree: goal.tracking == .gentle)
                let stage = min(land.stage, labels.count - 1)
                Text(goal.duration(date))
                    .font(compact ? .title.bold() : .largeTitle.bold())
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Button {
                    celebration = goal
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: space == .garden ? "sparkles" : "flag.fill")
                            .accessibilityHidden(true)
                        if space == .minimal {
                            Text(goal.tracking == .gentle
                                ? L("Milestones") : L("Furthest milestone") + " · " + L(labels[stage]))
                        } else {
                            Text(L(labels[stage]))
                        }
                        Image(systemName: "chevron.forward").font(.caption.bold()).accessibilityHidden(true)
                    }
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }.accessibilityIdentifier("celebrate")
                if space == .minimal, goal.tracking != .gentle {
                    Divider().padding(.vertical, 4)
                    MomentsView(goal: goal, now: date, stage: stage, compact: compact).id(goal.id)
                }
            } else if journal.data.discreet {
                Text(L("Take a moment for yourself.")).foregroundStyle(.secondary)
            } else {
                Button {
                    editing = RecoveryGoal(title: "", category: .custom)
                } label: {
                    Label(L("Start a journey"), systemImage: "plus.circle.fill").frame(minHeight: 44)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, compact ? 8 : 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cardSurface, in: UnevenRoundedRectangle(
            topLeadingRadius: joined ? 0 : 28, bottomLeadingRadius: 28,
            bottomTrailingRadius: 28, topTrailingRadius: joined ? 0 : 28))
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
        .foregroundStyle(Color.berry)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var supportButton: some View {
        NavigationLink {
            Support()
                .onAppear { coveredRoutes.insert("support") }
                .onDisappear { coveredRoutes.remove("support") }
        } label: {
            Label(L("I’m struggling now"), systemImage: space.supportIcon)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 22)
        }
        .buttonStyle(.bordered).tint(Color.berry)
        .accessibilityIdentifier("support")
    }

    private var checkInButton: some View {
        Button { check = true } label: {
            Label(L("Check in"), systemImage: space == .garden ? "sun.max.fill" : "square.and.pencil")
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 22)
        }
        .checkInStyle(prominent: !onboarding)
        .accessibilityIdentifier("checkIn")
    }

    private var actions: some View {
        VStack(spacing: 10) {
            checkInButton
            supportButton
        }
        .font(.headline)
        .multilineTextAlignment(.center)
        .controlSize(.large)
        .buttonBorderShape(.capsule)
    }

    private var welcome: some View {
        VStack(spacing: 0) {
            Button {
                editing = RecoveryGoal(title: "", category: .custom)
            } label: {
                Label(L("Start a journey"), systemImage: space.icon)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: 32)
            }
            .gardenProminentButton()
            .controlSize(.large).buttonBorderShape(.capsule)
            .accessibilityIdentifier("startJourney")
            Button { journal.data.welcomed = true } label: {
                Text(L("Explore first")).font(.body.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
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

private extension View {
    @ViewBuilder func checkInStyle(prominent: Bool) -> some View {
        if prominent {
            gardenProminentButton()
        } else {
            buttonStyle(.bordered)
        }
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
