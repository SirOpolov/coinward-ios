import SwiftUI
import GlassLock
import GlassUI

@main
struct CoinwardApp: App {
    @State private var store = launchStore()
    @AppStorage(lockKey) private var lockEnabled = false

    init() {
        UserDefaults.standard.set(systemLanguage(), forKey: "language")
    }

    var body: some Scene {
        let model = store
        WindowGroup {
            ContentView()
                .environment(model)
                .toggleStyle(AccentToggleStyle())
                .glassApp(coinwardBrand)
                .appLock(lockEnabled, brand: coinwardBrand, reason: tr("Unlock your finances"), symbol: "chart.pie.fill")
        }
    }
}
