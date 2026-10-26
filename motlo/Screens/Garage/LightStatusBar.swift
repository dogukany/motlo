import SwiftUI
import UIKit

/// A white status bar over the Garage's blue. From iOS 26 SwiftUI no longer
/// applies a status bar style, so the root controller's is set while the
/// Garage shows.
struct LightStatusBar: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        /// How many light screens are showing; a tab switch can overlap two.
        private static var showing = 0
        private static var installed: Set<ObjectIdentifier> = []

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            Self.showing += 1
            update()
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            Self.showing = max(0, Self.showing - 1)
            update()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            update()
        }

        private func update() {
            guard let root = view.window?.rootViewController ?? parent?.view.window?.rootViewController else { return }
            Self.install(on: root)
            root.setNeedsStatusBarAppearanceUpdate()
        }

        /// Gives the root controller's class a status bar style that follows
        /// `showing`, and no child to defer it to.
        private static func install(on root: UIViewController) {
            let rootClass: AnyClass = type(of: root)
            guard installed.insert(ObjectIdentifier(rootClass)).inserted else { return }
            let style: @convention(block) (UIViewController) -> UIStatusBarStyle = { controller in
                MainActor.assumeIsolated {
                    showing > 0 && controller.presentingViewController == nil ? .lightContent : .default
                }
            }
            let child: @convention(block) (UIViewController) -> UIViewController? = { _ in nil }
            class_replaceMethod(rootClass, #selector(getter: UIViewController.preferredStatusBarStyle),
                                imp_implementationWithBlock(style), "q@:")
            class_replaceMethod(rootClass, #selector(getter: UIViewController.childForStatusBarStyle),
                                imp_implementationWithBlock(child), "@@:")
        }
    }
}
