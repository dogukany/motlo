import SwiftUI
import UIKit

/// motlo stands upright, but the live trip turns with a phone in a car
/// mount. Info.plist lists landscape so this delegate can allow it while that
/// screen shows; everywhere else it answers portrait.
final class AppDelegate: NSObject, UIApplicationDelegate {
    static var orientations: UIInterfaceOrientationMask = .portrait

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        Self.orientations
    }
}

extension View {
    /// Turns with the phone while shown; back upright when it goes.
    func turnsWithThePhone() -> some View {
        onAppear { Self.allow(.allButUpsideDown) }
            .onDisappear { Self.allow(.portrait) }
    }

    private static func allow(_ orientations: UIInterfaceOrientationMask) {
        AppDelegate.orientations = orientations
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.keyWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            if orientations == .portrait {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait))
            }
        }
    }
}
