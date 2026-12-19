import SwiftUI

@main
struct GettingBetterApp: App {
    @State private var journal = Journal()
    var body: some Scene {
        WindowGroup {
            if journal.readable {
                ProtectedRoot()
                    .environment(journal)
                    .fontDesign(.rounded)
                    .tint(.fern)
                    .overlay(alignment: .top) {
                        if journal.failure {
                            Button(L("Changes not saved. Retry")) { journal.save() }
                                .buttonStyle(.borderedProminent).tint(.red)
                        }
                    }
            } else {
                ContentUnavailableView(
                    L("Your journal couldn’t open"), systemImage: "lock",
                    description: Text(
                        L("Your records haven’t been replaced. Unlock your device and reopen the app.")))
            }
        }
    }
}
