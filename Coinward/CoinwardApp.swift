import SwiftUI

@main
struct CoinwardApp: App {
    @State private var store = Store()

    var body: some Scene {
        let model = store
        WindowGroup {
            ContentView()
                .environment(model)
        }
    }
}
