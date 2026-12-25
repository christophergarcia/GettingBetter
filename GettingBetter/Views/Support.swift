import SwiftUI

struct Support: View {
    @Environment(Journal.self) private var journal
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let pauseKeepsakes = journal.data.keepsakes.filter(\.showInPause)
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                header
                QuickHelp().panel()
                if journal.active != nil {
                    encouragement
                }
                toolsSection
                if !pauseKeepsakes.isEmpty || !journal.data.reasonsWhy.isEmpty {
                    reasonsSection(pauseKeepsakes)
                }
                if !journal.data.safeContacts.isEmpty {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        sectionHeader("Trusted people", icon: "person.2.fill")
                        ForEach(journal.data.safeContacts) { PersonRow(contact: $0).panel() }
                    }
                }
                if !journal.data.ifThenPlans.isEmpty {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        sectionHeader("Coping plans", icon: "list.bullet.clipboard")
                        ForEach(journal.data.ifThenPlans) { plan in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(plan.cue).font(.headline)
                                Text(plan.action).foregroundStyle(.secondary)
                            }.panel()
                        }
                    }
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

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Image(systemName: journal.space.supportIcon)
                    .font(.headline)
                    .foregroundStyle(Color.berry)
                    .frame(width: 38, height: 38)
                    .background(Color.berry.opacity(0.13), in: .circle)
                    .accessibilityHidden(true)
                Text(L("Take a moment.")).font(.title.bold())
            }
            Text(L("You can pause here, reach out or choose one small step."))
                .font(.subheadline)
                .foregroundStyle(.secondary)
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
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.fern.opacity(0.09), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var toolsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionHeader("Tools", icon: "wind")
            if type.isAccessibilitySize {
                VStack(spacing: 12) {
                    toolTile(.ground)
                    toolTile(.breathe)
                    toolTile(.urge)
                    toolTile(.kind)
                }
            } else {
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        toolTile(.ground)
                        toolTile(.breathe)
                    }
                    HStack(spacing: 12) {
                        toolTile(.urge)
                        toolTile(.kind)
                    }
                }
            }
        }
    }

    private func toolTile(_ exercise: Exercise) -> some View {
        NavigationLink {
            PracticeView(exercise: exercise)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: exercise.guide.icon)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.fern)
                    .frame(width: 36, height: 36)
                    .background(Color.fern.opacity(0.12), in: .circle)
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
                            Text(reasons[index])
                        }
                    }
                }.panel()
            }
        }
    }

    private func sectionHeader(_ key: String, icon: String) -> some View {
        Label(L(key), systemImage: icon)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
    }
}

struct QuickHelp: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("US crisis support"))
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
                    row(icon: "list.bullet.rectangle.fill", iconColor: Color.fern, title: L("Professional resources"), trailing: "chevron.right")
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
