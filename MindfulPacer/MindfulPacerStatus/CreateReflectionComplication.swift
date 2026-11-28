//
//  CreateReflectionComplication.swift
//  MindfulPacerStatus
//
//  Created by Grigor Dochev on 28.11.2026.
//

import WidgetKit
import SwiftUI

/// Starts a reflection from the watch face: a tap opens the Watch app on its activity list.
struct CreateReflectionComplication: Widget {
    let kind: String = "MindfulPacerCreateReflection"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CreateReflectionProvider()) { _ in
            CreateReflectionEntryView()
                .containerBackground(.fill.tertiary, for: .widget)
                .widgetURL(ComplicationKeys.createReflectionURL)
        }
        .configurationDisplayName("Create Reflection")
        .description("Start a reflection on your Watch with one tap.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

/// The complication never changes, so one entry is enough.
struct CreateReflectionProvider: TimelineProvider {
    func placeholder(in context: Context) -> CreateReflectionEntry {
        CreateReflectionEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (CreateReflectionEntry) -> Void) {
        completion(CreateReflectionEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CreateReflectionEntry>) -> Void) {
        completion(Timeline(entries: [CreateReflectionEntry(date: .now)], policy: .never))
    }
}

struct CreateReflectionEntry: TimelineEntry {
    let date: Date
}

struct CreateReflectionEntryView: View {
    @Environment(\.widgetFamily) private var family

    private let symbol = "square.and.pencil"

    var body: some View {
        switch family {
        case .accessoryCircular:
            Image(systemName: symbol)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .widgetAccentable()
                .widgetLabel { Text("Reflect") }
                .accessibilityLabel(Text("Create Reflection"))

        case .accessoryRectangular:
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .widgetAccentable()

                VStack(alignment: .leading, spacing: 2) {
                    Text("MindfulPacer")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("Create Reflection")
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

        case .accessoryCorner:
            Image(systemName: symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .widgetAccentable()
                .widgetLabel { Text("Reflect") }
                .accessibilityLabel(Text("Create Reflection"))

        default:
            Label("Reflect", systemImage: symbol)
        }
    }
}

#Preview(as: .accessoryRectangular) {
    CreateReflectionComplication()
} timeline: {
    CreateReflectionEntry(date: .now)
}
