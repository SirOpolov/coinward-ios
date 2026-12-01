import LocalAuthentication
import SwiftUI
import UIKit

/// True when the iPhone has a passcode, so the app lock can use Face ID, Touch ID or the passcode.
func canLock() -> Bool {
    var error: NSError?
    return LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
}

/// The name of the lock on this iPhone: "Face ID", "Touch ID", "Optic ID" or "Passcode".
func lockName() -> String {
    let context = LAContext()
    var error: NSError?
    _ = context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    switch context.biometryType {
    case .faceID: return "Face ID"
    case .touchID: return "Touch ID"
    case .opticID: return "Optic ID"
    default: return tr("Passcode")
    }
}

/// Asks for Face ID, Touch ID or the passcode with a new context every time. True when the owner confirmed,
/// and also when the iPhone has no passcode at all, so nobody is ever locked out of their data.
@MainActor
func authenticate() async -> Bool {
    let context = LAContext()
    var error: NSError?
    guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return true }
    return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: tr("Unlock your finances"))) ?? false
}

/// The screen over the app while it is locked, with a button to try again after a cancelled prompt.
struct LockScreen: View {
    let unlock: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "lock.fill")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text("Coinward is locked")
                .font(.title2.bold())
            Button(action: unlock) {
                Label("Unlock", systemImage: "lock.open")
                    .font(.headline)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
    }
}

/// An opaque cover while the app is not active, so the app switcher never shows any amounts.
struct PrivacyCover: View {
    var body: some View {
        Image(systemName: "chart.pie.fill")
            .font(.system(size: 64))
            .foregroundStyle(.tint)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: .systemBackground))
            .accessibilityHidden(true)
    }
}

/// A window above the app and every sheet, so the lock screen and the privacy cover hide everything,
/// also forms and sheets that were open when the app left the foreground.
@MainActor
final class Shield {
    private var window: UIWindow?

    /// Shows `content` above everything in the app's window scene, replacing what was shown before.
    func show(_ content: some View) {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let window = window ?? UIWindow(windowScene: scene)
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.alert.rawValue + 1)
        window.overrideUserInterfaceStyle = demoStyle()
        window.rootViewController = UIHostingController(rootView: content)
        window.isHidden = false
        self.window = window
    }

    /// Removes the window, so the app is visible again.
    func hide() {
        window?.isHidden = true
        window = nil
    }
}
