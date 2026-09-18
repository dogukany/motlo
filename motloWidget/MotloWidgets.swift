//
//  MotloWidgets.swift
//  motloWidget
//
//  The widgets: what's next (Home Screen and Lock Screen) and, with Pro,
//  everything coming up.
//

import SwiftUI
import WidgetKit

@main
struct MotloWidgets: WidgetBundle {
    var body: some Widget {
        NextWidget()
        UpcomingWidget()
    }
}
