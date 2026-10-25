//
//  LightStatusBar.swift
//  motlo
//
//  White time and signal over the Garage's blue. The window's root controller
//  decides the status bar, and SwiftUI no longer lets a screen inside a tab
//  ask for it (iOS 26 and later take it from the colour scheme alone). So the
//  root controller's own answer is replaced, once, by one that asks whether a
//  light screen is showing; the screen says so while it is visible. A screen
//  presented over the tabs (the onboarding) keeps the default.
//

import SwiftUI
import UIKit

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
