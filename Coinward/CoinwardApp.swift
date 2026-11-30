import SwiftUI

@main
struct CoinwardApp: App {
    @State private var store = launchStore()

    init() {
        UserDefaults.standard.set(systemLanguage(), forKey: "language")
    }

    var body: some Scene {
        let model = store
        WindowGroup {
            RootView()
                .environment(model)
        }
    }
}

/// Applies theme, accent colour and language to the whole app, and keeps it behind the lock.
///
/// The language is the iPhone language for this app at launch. Choosing one in Settings switches every text at once
/// by rebuilding the views, and also sets it for system dialogs from the next launch.
/// With the lock on, the app locks when it goes to the background and asks for Face ID once when it comes back,
/// not after the prompt itself made the app inactive, so a cancelled prompt never loops. Whenever the app is not
/// active, a cover hides every amount from the app switcher. Both sit in a `Shield` window above every sheet.
struct RootView: View {
    @Environment(\.scenePhase) private var phase
    @AppStorage("language") private var language = systemLanguage()
    @AppStorage("theme") private var theme = 0
    @AppStorage("accent") private var accent = ""
    @AppStorage("lock") private var lockEnabled = false
    @State private var locked = UserDefaults.standard.bool(forKey: "lock")
    @State private var checking = false
    @State private var asks = true
    @State private var shield = Shield()

    var body: some View {
        ContentView()
            .id(language)
            .environment(\.locale, Locale(identifier: language))
            .tint(themeColor(accent))
            .preferredColorScheme(themeScheme(theme))
            .onChange(of: language) { _, new in
                UserDefaults.standard.set([new], forKey: "AppleLanguages")
            }
            .onChange(of: phase, initial: true) { _, new in
                if new == .background {
                    locked = lockEnabled
                    asks = true
                }
                if new == .active && asks {
                    asks = false
                    if lockEnabled && locked {
                        unlock()
                    }
                }
                cover(new)
            }
            .onChange(of: locked) {
                cover(phase)
            }
            .onChange(of: lockEnabled) {
                cover(phase)
            }
    }

    /// Shows the lock screen while locked, the privacy cover while not active, and nothing otherwise.
    private func cover(_ current: ScenePhase) {
        if lockEnabled && locked {
            shield.show(styled(LockScreen { unlock() }))
        } else if current != .active {
            shield.show(styled(PrivacyCover()))
        } else {
            shield.hide()
        }
    }

    private func styled(_ content: some View) -> some View {
        content
            .environment(\.locale, Locale(identifier: language))
            .tint(themeColor(accent))
            .preferredColorScheme(themeScheme(theme))
    }

    private func unlock() {
        guard !checking else { return }
        checking = true
        Task {
            if await authenticate() {
                locked = false
            }
            checking = false
        }
    }
}
