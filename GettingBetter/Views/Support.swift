import SwiftUI

struct Support: View {
    @Environment(Journal.self) private var journal
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let data = journal.data
        let pins = data.supportPins ?? []
        let visible = data.supportKeepsakes
        let others = visible.filter { !pins.contains(.keepsake($0.id)) }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 15) {
                header
                NavigationLink { QuietSupport() } label: {
                    Label(L("One step at a time"), systemImage: "leaf")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                }.gardenProminentButton()
                QuickHelp().panel()
                NavigationLink {
                    SupportPreferences()
                } label: {
                    HStack {
                        Label(L("Personalize support"), systemImage: "pin")
                        Spacer()
                        Image(systemName: "chevron.forward").accessibilityHidden(true)
                    }.font(.headline).frame(minHeight: 44)
                }.accessibilityIdentifier("personalize")
                if !pins.isEmpty {
                    ForEach(Exercise.allCases.filter { pins.contains(.exercise($0.rawValue)) }) { exercise in
                        NavigationLink {
                            PracticeView(exercise: exercise)
                        } label: {
                            HStack {
                                PracticeIcon(exercise: exercise)
                                Text(L(exercise.guide.title)).font(.headline)
                                Spacer()
                                Image(systemName: "chevron.forward").accessibilityHidden(true)
                            }.panel()
                        }.buttonStyle(.plain).accessibilityIdentifier("pinned-" + exercise.rawValue)
                    }
                    people(data.safeContacts.filter { pins.contains(.person($0.id)) })
                    plans(data.ifThenPlans.filter { pins.contains(.plan($0.id)) })
                    ForEach(visible.filter { pins.contains(.keepsake($0.id)) }) { KeepsakeDetail(item: $0).panel() }
                    ForEach(data.goals) { goal in
                        ForEach((goal.memories ?? []).filter { pins.contains(.memory($0.id)) }) { memory in
                            Label(memory.text, systemImage: "bookmark").panel()
                        }
                    }
                }
                if journal.active != nil { encouragement }
                toolsSection
                if !others.isEmpty || !data.reasonsWhy.isEmpty { reasonsSection(others) }
                let contacts = data.safeContacts.filter { !pins.contains(.person($0.id)) }
                if !contacts.isEmpty {
                    sectionHeader("Trusted people", icon: "person.2.fill")
                    people(contacts)
                }
                let responses = data.ifThenPlans.filter { !pins.contains(.plan($0.id)) }
                if !responses.isEmpty {
                    sectionHeader("Coping plans", icon: "list.bullet.clipboard")
                    plans(responses)
                }
            }
            .frame(maxWidth: 680, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.top, 4)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity)
        }
        .paperNavBar()
        .navigationBarTitleDisplayMode(.inline)
    }

    private func people(_ contacts: [SafeContact]) -> some View {
        ForEach(contacts) { PersonRow(contact: $0).panel() }
    }

    private func plans(_ responses: [IfThenPlan]) -> some View {
        ForEach(responses) { plan in
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.cue).font(.headline)
                Text(plan.action).foregroundStyle(Color.primary.opacity(0.72))
            }.panel()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Image(systemName: journal.space.supportIcon)
                    .font(.headline)
                    .foregroundStyle(Color.berry)
                    .frame(width: 38, height: 38)
                    .background(Color.berry.opacity(0.13), in: .circle)
                    .accessibilityHidden(true)
                Text(L("Take a moment.")).font(.title.bold()).accessibilityAddTraits(.isHeader)
            }
            Text(L("You can pause here, reach out or choose one small step."))
                .font(.subheadline)
                .foregroundStyle(Color.primary.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var encouragement: some View {
        HStack(spacing: 12) {
            Image(systemName: journal.space.icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.fern)
                .frame(width: 36, height: 36)
                .background(Color.fern.opacity(0.14), in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                if let goal = journal.active {
                    Text(goal.duration(Date())).font(.headline)
                }
                Text(L("The effort you’ve made still counts."))
                    .font(.subheadline)
                    .foregroundStyle(Color.primary.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.fern.opacity(0.09), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    @ViewBuilder private var toolsSection: some View {
        let exercises = [Exercise.ground, .breathe, .urge, .kind].filter {
            journal.data.supportPins?.contains(.exercise($0.rawValue)) != true
        }
        if !exercises.isEmpty {
            sectionHeader("Tools", icon: "wind")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12),
                                     count: type.isAccessibilitySize ? 1 : 2), spacing: 12) {
                ForEach(exercises) { toolTile($0) }
            }
        }
    }

    private func toolTile(_ exercise: Exercise) -> some View {
        NavigationLink {
            PracticeView(exercise: exercise)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                PracticeIcon(exercise: exercise)
                Text(L(exercise.guide.title))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
            .cardBackground(cornerRadius: 20, shadowRadius: 7, shadowY: 3)
        }
        .buttonStyle(.plain)
    }

    private func reasonsSection(_ pauseKeepsakes: [Keepsake]) -> some View {
        LazyVStack(alignment: .leading, spacing: 10) {
            sectionHeader("What matters to me", icon: journal.space == .garden ? "sparkles" : "bookmark")
            ForEach(pauseKeepsakes) { KeepsakeDetail(item: $0).panel() }
            if !journal.data.reasonsWhy.isEmpty {
                let reasons = journal.data.reasonsWhy
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(reasons.indices, id: \.self) { index in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: journal.space.icon)
                                .font(.caption)
                                .foregroundStyle(Color.fern)
                                .padding(.top, 4)
                                .accessibilityHidden(true)
                            Text(reasons[index])
                        }
                    }
                }.panel()
            }
        }
    }

    private func sectionHeader(_ key: String, icon: String) -> some View {
        Label(L(key), systemImage: icon)
            .font(.headline)
            .foregroundStyle(.primary)
            .padding(.horizontal, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

struct QuickHelp: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("US crisis support"))
                .accessibilityAddTraits(.isHeader)
                .font(.headline)
                .foregroundStyle(.primary)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { crisisButtons }
                VStack(spacing: 10) { crisisButtons }
            }
            Divider()
            VStack(spacing: 0) {
                Link(destination: URL(string: "tel:911")!) {
                    row(icon: "cross.case.fill", iconColor: Color.berry, title: L("Emergency") + " · 911", trailing: "phone.fill")
                }
                .buttonStyle(.plain)
                NavigationLink {
                    Directory()
                } label: {
                    row(icon: "list.bullet.rectangle.fill", iconColor: Color.fern, title: L("Professional resources"), trailing: "chevron.forward")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("resources")
            }
        }
    }

    @ViewBuilder private var crisisButtons: some View {
        Link(destination: URL(string: "tel:988")!) {
            Label(L("Call") + " 988", systemImage: "phone.fill")
                .font(.headline)
                .foregroundStyle(scheme == .dark ? Color.paper : .white)
                .padding(.vertical, 12)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Color.berry, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        Link(destination: URL(string: "sms:988")!) {
            Label(L("Text") + " 988", systemImage: "message.fill")
                .font(.headline)
                .foregroundStyle(Color.berry)
                .padding(.vertical, 12)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Color.berry.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func row(icon: String, iconColor: Color, title: String, trailing: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(iconColor)
                .frame(width: 28)
                .accessibilityHidden(true)
            Text(title)
                .font(.body.weight(.medium))
                .foregroundStyle(.primary)
            Spacer()
            Image(systemName: trailing)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 8)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

struct Directory: View {
    private func phone(_ title: String, _ number: String) -> some View {
        Link(destination: URL(string: "tel:" + number.filter(\.isNumber))!) {
            VStack(alignment: .leading, spacing: 6) {
                Text(L(title)).foregroundStyle(.primary)
                Label(number, systemImage: "phone.fill").bold()
            }.padding(.vertical, 6)
        }
    }
    var body: some View {
        List {
            Section(L("United States")) {
                phone("Emergency", "911")
                phone("Crisis support", "988")
                Link(L("Text") + " 988", destination: URL(string: "sms:988")!)
                phone("SAMHSA treatment referrals", "1-800-662-4357")
            }
            DisclosureGroup(L("Kern County, California")) {
                phone("Mental health access", "800-991-5272")
                phone("Substance use access", "866-266-4898")
            }
            Section(L("Sources")) {
                Link("911.gov", destination: URL(string: "https://www.911.gov/calling-911/")!)
                Link("988 Lifeline", destination: URL(string: "https://988lifeline.org")!)
                Link(
                    "SAMHSA",
                    destination: URL(string: "https://www.samhsa.gov/find-help/helplines/national-helpline")!)
                Link(
                    "Kern BHRS",
                    destination: URL(
                        string: "https://www.kernbhrs.org/services/substance-use/substance-use-access-line")!)
                Text(
                    L(
                        "Checked December 19, 2026. Calls, texts and websites require service. Outside the US, use local services."
                    ))
            }
        }.navigationTitle(L("Professional resources")).navigationBarTitleDisplayMode(.inline)
        .paperList()
    }
}

private struct SupportPreferences: View {
    @Environment(Journal.self) private var journal

    var body: some View {
        let data = journal.data
        let visible = data.supportKeepsakes
        List {
            Section {
                ForEach(Exercise.allCases) { exercise in
                    pin(.exercise(exercise.rawValue), L(exercise.guide.title))
                        .accessibilityIdentifier("pin-" + exercise.rawValue)
                }
            } header: {
                Text(L("Pin items to the top of Support."))
                    .font(.body).textCase(nil).foregroundStyle(.primary)
            }
            if !data.safeContacts.isEmpty {
                Section(L("Trusted people")) {
                    ForEach(data.safeContacts) { pin(.person($0.id), $0.name) }
                }
            }
            if !data.ifThenPlans.isEmpty {
                Section(L("Coping plans")) {
                    ForEach(data.ifThenPlans) { pin(.plan($0.id), $0.cue + " · " + $0.action) }
                }
            }
            if !visible.isEmpty {
                Section(L("What matters to me")) {
                    ForEach(visible) { pin(.keepsake($0.id), $0.name) }
                }
            }
            ForEach(data.goals) { goal in
                if let memories = goal.memories, !memories.isEmpty {
                    Section(goal.title) {
                        ForEach(memories) { pin(.memory($0.id), $0.text) }
                    }
                }
            }
        }
        .paperList()
        .navigationTitle(L("Personalize support"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func pin(_ item: SupportPin, _ title: String) -> some View {
        Toggle(title, isOn: Binding(
            get: { journal.data.supportPins?.contains(item) == true },
            set: { journal.data.setPinned(item, $0) }
        )).frame(minHeight: 44)
    }
}
