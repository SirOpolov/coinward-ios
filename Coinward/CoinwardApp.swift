import SwiftUI
import SwiftData

@main
struct CoinwardApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [Profile.self, Member.self, Plan.self, Entry.self, Payment.self])
    }
}
