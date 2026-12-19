import SwiftUI

struct RecoveryView: View {
    var store: ProgressStore
    var onOpenCheckIn: () -> Void
    var onStartUrgeSurf: () -> Void

    @State private var showAddGoal = false
    @State private var editingGoal: RecoveryGoal?
    @State private var slipGoal: RecoveryGoal?

    var body: some View {
        ZStack {
            AmbientBackdrop(
                primary: Color(hex: 0xB2F2BB),
                secondary: Color(hex: 0xA5D8FF),
                accent: Color(hex: 0xFFE8CC),
                intensity: 0.68
            )

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    // Header
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Recovery")
                                .playfulFont(26, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                            Text("Track anything, one gentle day at a time")
                                .playfulFont(13, .semibold)
                                .foregroundStyle(PlayfulTheme.mutedInk)
                        }
                        Spacer()
                        Button {
                            SoundManager.shared.playPop(step: 2, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                            showAddGoal = true
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "plus")
                                    .font(.system(size: 14, weight: .black))
                                Text("Add")
                                    .playfulFont(14, .heavy)
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .frame(height: 38)
                            .background(Capsule().fill(Color(hex: 0x2EC4B6)).shadow(color: Color(hex: 0x2EC4B6).opacity(0.32), radius: 6, y: 3))
                        }
                        .buttonStyle(SquishCardButtonStyle())
                    }

                    // Summary stats strip
                    HStack(spacing: 10) {
                        summaryPill(store.totalDaysAcrossGoals.formatted(), "Total Days", Color(hex: 0x2EC4B6), "leaf.fill")
                        summaryPill("\(store.checkIns.count)", "Check-Ins", Color(hex: 0x9775FA), "checkmark.seal.fill")
                        summaryPill(
                            store.urgeLogs.isEmpty ? "—" : String(format: "-%.1f", max(0, store.averageUrgeDrop)),
                            "Avg Urge Drop",
                            Color(hex: 0x339AF0),
                            "water.waves"
                        )
                    }

                    // Goals list
                    ForEach(store.goals) { goal in
                        RecoveryGoalCard(
                            goal: goal,
                            onEdit: { editingGoal = goal },
                            onSlip: { slipGoal = goal }
                        )
                    }

                    // Milestone Roadmap for primary goal
                    if let primary = store.primaryGoal {
                        milestoneSection(for: primary)
                    }

                    // Recent check-ins
                    if !store.checkIns.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Recent Check-Ins")
                                    .playfulFont(18, .heavy)
                                    .foregroundStyle(PlayfulTheme.ink)
                                Spacer()
                                Button("Check In") { onOpenCheckIn() }
                                    .playfulFont(13, .heavy)
                                    .foregroundStyle(Color(hex: 0x099268))
                            }
                            ForEach(store.checkIns.prefix(4)) { entry in
                                HStack(spacing: 12) {
                                    Image(systemName: entry.mood.icon)
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 38, height: 38)
                                        .background(Circle().fill(entry.mood.color))

                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack {
                                            Text(entry.mood.label)
                                                .playfulFont(14, .heavy)
                                                .foregroundStyle(PlayfulTheme.ink)
                                            Text("· Urge \(entry.urgeLevel)/10")
                                                .playfulFont(12, .bold)
                                                .foregroundStyle(PlayfulTheme.mutedInk)
                                        }
                                        if !entry.haltFlags.isEmpty {
                                            Text(entry.haltFlags.map(\.rawValue).joined(separator: ", "))
                                                .playfulFont(11, .bold)
                                                .foregroundStyle(Color(hex: 0x7950F2))
                                        }
                                        if !entry.gratitudeNote.isEmpty {
                                            Text(entry.gratitudeNote)
                                                .playfulFont(12, .medium)
                                                .foregroundStyle(PlayfulTheme.mutedInk)
                                                .lineLimit(2)
                                        }
                                    }
                                    Spacer()
                                    Text(entry.date, style: .date)
                                        .playfulFont(11, .semibold)
                                        .foregroundStyle(PlayfulTheme.mutedInk)
                                }
                                .padding(12)
                                .tactileCard(radius: 18)
                            }
                        }
                    } else {
                        Button { onOpenCheckIn() } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "sun.max.fill")
                                    .font(.system(size: 22))
                                    .foregroundStyle(Color(hex: 0xFAB005))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Log your first HALT Check-In")
                                        .playfulFont(15, .heavy)
                                        .foregroundStyle(PlayfulTheme.ink)
                                    Text("Track mood, urges, and water your garden (+4 drops).")
                                        .playfulFont(12, .medium)
                                        .foregroundStyle(PlayfulTheme.mutedInk)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(PlayfulTheme.mutedInk)
                            }
                            .padding(16)
                            .tactileCard(radius: 22)
                        }
                        .buttonStyle(SquishCardButtonStyle())
                    }

                    // Urge Surf launcher card
                    Button { onStartUrgeSurf() } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "water.waves")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 42, height: 42)
                                .background(Circle().fill(Color(hex: 0x339AF0)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Craving right now? Ride an Urge Surf wave")
                                    .playfulFont(14, .heavy)
                                    .foregroundStyle(PlayfulTheme.ink)
                                Text("\(store.urgeLogs.count) waves surfed so far · grows a Wave Lily")
                                    .playfulFont(12, .medium)
                                    .foregroundStyle(PlayfulTheme.mutedInk)
                            }
                            Spacer()
                            Image(systemName: "play.circle.fill")
                                .font(.system(size: 26))
                                .foregroundStyle(Color(hex: 0x339AF0))
                        }
                        .padding(14)
                        .tactileCard(tint: Color(hex: 0xE7F5FF), radius: 22)
                    }
                    .buttonStyle(SquishCardButtonStyle())
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 26)
                .frame(maxWidth: 820)
                .frame(maxWidth: .infinity)
            }
        }
        .sheet(isPresented: $showAddGoal) {
            GoalEditorSheet(store: store, existing: nil)
                .presentationDetents([.large])
                .presentationCornerRadius(30)
        }
        .sheet(item: $editingGoal) { goal in
            GoalEditorSheet(store: store, existing: goal)
                .presentationDetents([.large])
                .presentationCornerRadius(30)
        }
        .sheet(item: $slipGoal) { goal in
            SlipReflectionSheet(store: store, goal: goal)
                .presentationDetents([.large])
                .presentationCornerRadius(30)
        }
    }

    private func summaryPill(_ value: String, _ label: String, _ color: Color, _ icon: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(color)
            Text(value)
                .playfulFont(18, .heavy)
                .foregroundStyle(PlayfulTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .playfulFont(10.5, .bold)
                .foregroundStyle(PlayfulTheme.mutedInk)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .tactileCard(radius: 18)
    }

    private func milestoneSection(for goal: RecoveryGoal) -> some View {
        let bestDays = goal.effectiveLongestDays()
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Garden Milestones")
                    .playfulFont(18, .heavy)
                    .foregroundStyle(PlayfulTheme.ink)
                Spacer()
                Text("\(RecoveryMilestone.all.filter { bestDays >= $0.days }.count)/\(RecoveryMilestone.all.count)")
                    .playfulFont(13, .heavy)
                    .foregroundStyle(Color(hex: 0x099268))
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(RecoveryMilestone.all) { ms in
                    let reached = bestDays >= ms.days
                    VStack(spacing: 6) {
                        ZStack {
                            Circle()
                                .fill(reached ? ms.color : Color(hex: 0xF1F3F5))
                                .frame(width: 42, height: 42)
                            Image(systemName: reached ? ms.icon : "lock.fill")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(reached ? .white : PlayfulTheme.mutedInk.opacity(0.5))
                        }
                        Text(ms.badgeLabel)
                            .playfulFont(12, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)
                        Text(ms.bloomName)
                            .playfulFont(10, .bold)
                            .foregroundStyle(reached ? Color(hex: 0x099268) : PlayfulTheme.mutedInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 6)
                    .tactileCard(tint: reached ? .white : .white.opacity(0.7), radius: 18)
                }
            }
        }
    }
}

struct RecoveryGoalCard: View {
    let goal: RecoveryGoal
    let onEdit: () -> Void
    let onSlip: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let now = context.date
            let ring = goal.ringDisplay(now: now)
            let days = goal.currentDays(now: now)
            let total = goal.totalRecoveryDays(now: now)
            let longest = goal.effectiveLongestDays(now: now)
            let next = goal.nextMilestone(now: now)
            let prog = goal.milestoneProgress(now: now)

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(LinearGradient(colors: [goal.category.primaryColor, goal.category.secondaryColor], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 48, height: 48)
                        Image(systemName: goal.category.icon)
                            .font(.system(size: 21, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(goal.title)
                            .playfulFont(17, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)
                        Text(goal.category.rawValue)
                            .playfulFont(12, .bold)
                            .foregroundStyle(goal.category.deepTint)
                    }

                    Spacer()

                    Menu {
                        Button { onEdit() } label: { Label("Edit goal", systemImage: "pencil") }
                        Button { onSlip() } label: { Label("Log a slip (kind reset)", systemImage: "heart.text.square") }
                    } label: {
                        Image(systemName: "ellipsis.circle.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(PlayfulTheme.mutedInk.opacity(0.65))
                    }
                }

                // Smart spacious duration ring + breakdown
                HStack(spacing: 15) {
                    ZStack {
                        Circle()
                            .stroke(goal.category.primaryColor.opacity(0.18), lineWidth: 9)
                            .frame(width: 88, height: 88)
                        Circle()
                            .trim(from: 0, to: prog)
                            .stroke(goal.category.primaryColor, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: 88, height: 88)
                        VStack(spacing: 0) {
                            Text(ring.value)
                                .playfulFont(28, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                            Text(ring.unit)
                                .playfulFont(9, .heavy)
                                .foregroundStyle(goal.category.deepTint)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        .frame(width: 62)
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        Text(goal.smartDurationText(now: now))
                            .playfulFont(16, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(goal.includesTime && days < 30
                             ? "Next bloom: **\(next.bloomName)** (\(next.badgeLabel))"
                             : "Since \(goal.startDate.formatted(.dateTime.month(.abbreviated).day().year())) · Next: **\(next.bloomName)**")
                            .playfulFont(12, .medium)
                            .foregroundStyle(PlayfulTheme.mutedInk)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 8) {
                            Text("\(total.formatted()) total days")
                                .playfulFont(11, .heavy)
                                .foregroundStyle(goal.category.deepTint)
                                .lineLimit(1)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(.white.opacity(0.85)))
                            if longest != total {
                                Text("Best: \(longest.formatted())d")
                                    .playfulFont(11, .heavy)
                                    .foregroundStyle(PlayfulTheme.mutedInk)
                                    .lineLimit(1)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(.white.opacity(0.85)))
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }

                if !goal.note.isEmpty {
                    Text(goal.note)
                        .playfulFont(12, .medium)
                        .foregroundStyle(PlayfulTheme.mutedInk)
                }

                HStack(spacing: 10) {
                    Button { onEdit() } label: {
                        Label("Edit", systemImage: "pencil")
                            .playfulFont(12, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(.white.opacity(0.85)))
                    }
                    Button { onSlip() } label: {
                        Label("Had a slip?", systemImage: "heart.fill")
                            .playfulFont(12, .heavy)
                            .foregroundStyle(PlayfulTheme.coralSOSDeep)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Color(hex: 0xFFF0F3)))
                    }
                    Spacer()
                }
            }
            .padding(16)
            .tactileCard(tint: goal.category.cardTint, radius: 26)
        }
    }
}

struct GoalEditorSheet: View {
    var store: ProgressStore
    let existing: RecoveryGoal?
    @Environment(\.dismiss) private var dismiss

    @State private var category: RecoveryCategory
    @State private var title: String
    @State private var startDate: Date
    @State private var includesTime: Bool
    @State private var note: String

    init(store: ProgressStore, existing: RecoveryGoal?) {
        self.store = store
        self.existing = existing
        _category = State(initialValue: existing?.category ?? .substances)
        _title = State(initialValue: existing?.title ?? "")
        _startDate = State(initialValue: existing?.startDate ?? Date())
        _includesTime = State(initialValue: existing?.includesTime ?? false)
        _note = State(initialValue: existing?.note ?? "")
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackdrop(primary: category.primaryColor, secondary: category.secondaryColor, accent: Color(hex: 0xFFF3BF), intensity: 0.55)
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("What are you recovering from or building?")
                            .playfulFont(15, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(RecoveryCategory.allCases) { cat in
                                let selected = category == cat
                                Button {
                                    category = cat
                                    if title.isEmpty { title = cat.suggestedTitle }
                                } label: {
                                    VStack(spacing: 5) {
                                        Image(systemName: cat.icon)
                                            .font(.system(size: 16, weight: .bold))
                                        Text(cat.rawValue)
                                            .playfulFont(10.5, .bold)
                                            .multilineTextAlignment(.center)
                                            .lineLimit(2)
                                    }
                                    .foregroundStyle(selected ? .white : PlayfulTheme.ink)
                                    .frame(maxWidth: .infinity, minHeight: 62)
                                    .padding(.horizontal, 4)
                                    .background(RoundedRectangle(cornerRadius: 16).fill(selected ? cat.primaryColor : .white.opacity(0.92)))
                                }
                                .buttonStyle(SquishCardButtonStyle())
                            }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Goal name")
                                .playfulFont(13, .bold)
                                .foregroundStyle(PlayfulTheme.mutedInk)
                            TextField(category.suggestedTitle, text: $title)
                                .playfulFont(15, .semibold)
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 14).fill(.white))
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text(includesTime ? "Start date & time" : "Start date")
                                .playfulFont(13, .bold)
                                .foregroundStyle(PlayfulTheme.mutedInk)

                            HStack(spacing: 10) {
                                DatePicker("Start date", selection: $startDate, in: ...Date(), displayedComponents: .date)
                                    .labelsHidden()
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white))

                                if includesTime {
                                    DatePicker("Start time", selection: $startDate, displayedComponents: .hourAndMinute)
                                        .labelsHidden()
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white))
                                        .transition(.scale(scale: 0.9).combined(with: .opacity))

                                    Button {
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                                            includesTime = false
                                        }
                                        SoundManager.shared.playPop(step: 1, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.system(size: 20))
                                            .foregroundStyle(PlayfulTheme.mutedInk.opacity(0.65))
                                    }
                                    .accessibilityLabel("Remove start time")
                                    .transition(.opacity)
                                } else {
                                    Button {
                                        withAnimation(.spring(response: 0.32, dampingFraction: 0.74)) {
                                            includesTime = true
                                        }
                                        SoundManager.shared.playPop(step: 3, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                                    } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: "clock.fill")
                                                .font(.system(size: 12.5, weight: .bold))
                                            Text("Add time")
                                                .playfulFont(12.5, .heavy)
                                                .lineLimit(1)
                                        }
                                        .foregroundStyle(category.deepTint)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 10)
                                        .background(
                                            Capsule()
                                                .fill(.white.opacity(0.95))
                                                .overlay(
                                                    Capsule()
                                                        .strokeBorder(category.primaryColor.opacity(0.45), lineWidth: 1.5)
                                                )
                                                .shadow(color: category.primaryColor.opacity(0.14), radius: 5, y: 2)
                                        )
                                    }
                                    .buttonStyle(SquishCardButtonStyle())
                                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                                }

                                Spacer(minLength: 0)
                            }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Personal reminder (optional)")
                                .playfulFont(13, .bold)
                                .foregroundStyle(PlayfulTheme.mutedInk)
                            TextField("Why this matters to me…", text: $note, axis: .vertical)
                                .playfulFont(14, .medium)
                                .lineLimit(2...4)
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 14).fill(.white))
                        }

                        Button {
                            if var updated = existing {
                                updated.category = category
                                updated.title = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? category.suggestedTitle : title
                                updated.includesTime = includesTime
                                updated.startDate = includesTime ? startDate : Calendar.current.startOfDay(for: startDate)
                                updated.note = note
                                store.updateGoal(updated)
                            } else {
                                store.addGoal(title: title, category: category, startDate: startDate, includesTime: includesTime, note: note)
                            }
                            SoundManager.shared.playPop(step: 4, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                            dismiss()
                        } label: {
                            Text(existing == nil ? "Start Tracking (+2 Drops)" : "Save Changes")
                                .playfulFont(17, .heavy)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(ChunkyButtonStyle(
                            topColor: category.primaryColor,
                            bottomColor: category.deepTint,
                            cornerRadius: 20,
                            verticalPadding: 14
                        ))

                        if let existing, store.goals.count > 1 {
                            Button(role: .destructive) {
                                store.deleteGoal(id: existing.id)
                                dismiss()
                            } label: {
                                Text("Remove goal")
                                    .playfulFont(14, .bold)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                            }
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle(existing == nil ? "New Recovery Goal" : "Edit Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

struct SlipReflectionSheet: View {
    var store: ProgressStore
    let goal: RecoveryGoal
    @Environment(\.dismiss) private var dismiss

    @State private var trigger = ""
    @State private var kindness = "Recovery isn't a straight line. Coming right back is strength."
    @State private var restartNow = Date()
    @State private var includesTime = false

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackdrop(primary: Color(hex: 0xFFC078), secondary: Color(hex: 0xFFDEEB), accent: Color(hex: 0xD0BFFF), intensity: 0.6)
                ScrollView {
                    VStack(spacing: 16) {
                        BreatheBuddyView(
                            phase: .holdFull,
                            fullness: 0.72,
                            primaryColor: PlayfulTheme.coralSOS,
                            secondaryColor: Color(hex: 0xFFC078),
                            accessory: store.selectedAccessory,
                            size: 102
                        )

                        Text("Nothing you built is lost.")
                            .playfulFont(24, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)
                            .multilineTextAlignment(.center)

                        Text("In evidence-based recovery, a slip is data—not failure. Your **\(goal.currentDays()) days** move into your preserved total (**\(goal.totalRecoveryDays()) days**), and every single flower in your garden stays alive.")
                            .playfulFont(14, .medium)
                            .foregroundStyle(PlayfulTheme.mutedInk)
                            .multilineTextAlignment(.center)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("What was happening right before? (optional)")
                                .playfulFont(13, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                            TextField("e.g., exhausted after work, feeling isolated…", text: $trigger, axis: .vertical)
                                .playfulFont(14, .medium)
                                .lineLimit(2...4)
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0xF8F9FA)))
                        }
                        .padding(16)
                        .tactileCard(radius: 22)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("A kind note to yourself")
                                .playfulFont(13, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                            TextField("What would you say to a friend?", text: $kindness, axis: .vertical)
                                .playfulFont(14, .medium)
                                .lineLimit(2...4)
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0xF8F9FA)))
                        }
                        .padding(16)
                        .tactileCard(radius: 22)

                        VStack(alignment: .leading, spacing: 8) {
                            Text(includesTime ? "Restart date & time" : "Restart date")
                                .playfulFont(13, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                            HStack(spacing: 10) {
                                DatePicker("Restart date", selection: $restartNow, in: ...Date(), displayedComponents: .date)
                                    .labelsHidden()
                                if includesTime {
                                    DatePicker("Restart time", selection: $restartNow, displayedComponents: .hourAndMinute)
                                        .labelsHidden()
                                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                                    Button {
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                                            includesTime = false
                                        }
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.system(size: 19))
                                            .foregroundStyle(PlayfulTheme.mutedInk.opacity(0.65))
                                    }
                                    .accessibilityLabel("Remove restart time")
                                } else {
                                    Button {
                                        withAnimation(.spring(response: 0.32, dampingFraction: 0.74)) {
                                            includesTime = true
                                        }
                                    } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: "clock.fill")
                                                .font(.system(size: 11.5, weight: .bold))
                                            Text("Add time")
                                                .playfulFont(12, .heavy)
                                                .lineLimit(1)
                                        }
                                        .foregroundStyle(Color(hex: 0x099268))
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 8)
                                        .background(
                                            Capsule()
                                                .fill(Color(hex: 0xE6FCF5))
                                                .overlay(Capsule().strokeBorder(Color(hex: 0x2EC4B6).opacity(0.45), lineWidth: 1.5))
                                        )
                                    }
                                    .buttonStyle(SquishCardButtonStyle())
                                }
                                Spacer(minLength: 0)
                            }
                        }
                        .padding(16)
                        .tactileCard(radius: 20)

                        Button {
                            store.recordCompassionateSlip(
                                goalID: goal.id,
                                triggerNote: trigger,
                                compassionateNote: kindness,
                                restartAt: restartNow,
                                includesTime: includesTime
                            )
                            SoundManager.shared.playPop(step: 3, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                            dismiss()
                        } label: {
                            Text("Save Reflection & Begin Again (+2 Drops)")
                                .playfulFont(16, .heavy)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(ChunkyButtonStyle(
                            topColor: Color(hex: 0x38D9A9),
                            bottomColor: Color(hex: 0x099268),
                            cornerRadius: 20,
                            verticalPadding: 14
                        ))
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Compassionate Reset")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
