import SwiftUI

struct Support: View {
    @Environment(Journal.self) private var journal
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(L("Take a moment.")).font(.largeTitle.bold())
                Text(L("You can pause here, reach out or choose one small step."))
                QuickHelp().panel()
                if let goal = journal.active {
                    Text(goal.duration(Date())).font(.title2.bold())
                }
                Text(L("The effort you’ve made still counts."))
                ForEach(journal.data.keepsakes.filter(\.showInPause)) { KeepsakeDetail(item: $0) }
                ForEach(Array(journal.data.reasonsWhy.enumerated()), id: \.offset) { row in Text(row.element) }
                ForEach(journal.data.safeContacts) { PersonRow(contact: $0).panel() }
                ForEach(journal.data.ifThenPlans) { plan in
                    VStack(alignment: .leading) {
                        Text(plan.cue).bold()
                        Text(plan.action)
                    }.panel()
                }
                ForEach([Exercise.ground, .breathe, .urge, .kind]) { e in
                    NavigationLink {
                        PracticeView(exercise: e)
                    } label: {
                        Label(L(e.guide.title), systemImage: e.guide.icon).frame(maxWidth: .infinity, minHeight: 44)
                    }.buttonStyle(.bordered)
                }
            }.padding(20)
        }.background(Color.paper).navigationBarTitleDisplayMode(.inline)
    }
}

struct QuickHelp: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("US crisis support")).font(.headline)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 22) { contacts }.fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: 8) { contacts }
            }
            Link(destination: URL(string: "tel:911")!) {
                Text(L("Emergency") + " · 911").frame(minHeight: 44)
            }
            NavigationLink { Directory() } label: {
                Text(L("Professional resources")).frame(minHeight: 44)
            }.accessibilityIdentifier("resources")
        }.buttonStyle(.borderless)
    }

    @ViewBuilder private var contacts: some View {
        Link(destination: URL(string: "tel:988")!) { Text(L("Call") + " 988").font(.headline).frame(minHeight: 44) }
        Link(destination: URL(string: "sms:988")!) { Text(L("Text") + " 988").font(.headline).frame(minHeight: 44) }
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
    }
}
