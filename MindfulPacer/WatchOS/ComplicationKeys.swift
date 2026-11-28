//
//  ComplicationKeys.swift
//  MindfulPacer
//
//  Created by Grigor Dochev on 08.02.2026.
//

import Foundation

enum ComplicationKeys {
    static let state = "monitoringState"
    static let lastUpdated = "monitoringStateLastUpdated"
    /// Opened by the Create Reflection complication; the Watch app answers with the activity list.
    static let createReflectionURL = URL(string: "mindfulpacer://create-reflection")!
}
