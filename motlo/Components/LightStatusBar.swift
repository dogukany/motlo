//
//  LightStatusBar.swift
//  motlo
//
//  White time and signal over the Garage's blue, and only there: a screen
//  presented over the tabs (the onboarding) keeps its own dark one. The
//  window's root controller (or the presented one) decides the status bar,
//  and SwiftUI no longer lets a screen inside it ask (iOS 26 and later take
//  it from the colour scheme alone). So that
//  controller's own answer is replaced, once per class, by one that asks
//  whether a light screen is showing in it; the screen says so while visible.
//

import SwiftUI
import UIKit

struct LightStatusBar: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        /// How many light screens are showing, under the root controller and
        /// in a presented one; a tab switch can overlap two.
        private static var showing: [Bool: Int] = [:]
        private static var installed: Set<ObjectIdentifier> = []
        /// Where this screen was counted, so it is uncounted there.
        private var countedPresented: Bool?

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            let presented = top.presentingViewController != nil
            countedPresented = presented
            Self.showing[presented, default: 0] += 1
            update()
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            if let countedPresented {
                Self.showing[countedPresented] = max(0, (Self.showing[countedPresented] ?? 0) - 1)
            }
            countedPresented = nil
            update()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            update()
        }

        /// The controller this screen sits in: the root, or one presented over it.
        private var top: UIViewController {
            var controller: UIViewController = self
            while let parent = controller.parent { controller = parent }
            return controller
        }

        private func update() {
            let target = top.presentingViewController != nil ? top : view.window?.rootViewController ?? top
            Self.install(on: target)
            target.setNeedsStatusBarAppearanceUpdate()
        }

        /// Gives the controller's class a status bar style that follows
        /// `showing`, and no child to defer it to.
        private static func install(on controller: UIViewController) {
            let controllerClass: AnyClass = type(of: controller)
            guard installed.insert(ObjectIdentifier(controllerClass)).inserted else { return }
            let style: @convention(block) (UIViewController) -> UIStatusBarStyle = { controller in
                MainActor.assumeIsolated {
                    let presented = controller.presentingViewController != nil
                    return (showing[presented] ?? 0) > 0 ? .lightContent : .default
                }
            }
            let child: @convention(block) (UIViewController) -> UIViewController? = { _ in nil }
            class_replaceMethod(controllerClass, #selector(getter: UIViewController.preferredStatusBarStyle),
                                imp_implementationWithBlock(style), "q@:")
            class_replaceMethod(controllerClass, #selector(getter: UIViewController.childForStatusBarStyle),
                                imp_implementationWithBlock(child), "@@:")
        }
    }
}
