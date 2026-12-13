import SwiftUI
import SwiftData

struct SelectActivityView: View {
    let selection: ActivitySelectionInfo

    @Query(sort: \Activity.name) private var activities: [Activity]
    @Environment(\.dismissSheet) private var dismissSheet

    var body: some View {
        NavigationStack {
            List {
                if activities.isEmpty {
                    if selection.isManual {
                        WatchEmptyState(title: "Activities Not Synced", symbol: "iphone",
                                        message: "Open MindfulPacer on your iPhone to sync your activities, then try again.")
                    } else {
                        WatchEmptyState(title: "Activities Not Synced", symbol: "iphone",
                                        message: "Open MindfulPacer on your iPhone to sync activities. You can add details later.")
                    }
                } else {
                    Section {
                        ForEach(activities) { activity in
                            NavigationLink {
                                SelectSubactivityView(selection: selection, activity: activity)
                            } label: {
                                WatchActivityLabel(name: activity.name, symbol: activity.icon)
                            }
                        }
                    } header: {
                        Text("What were you doing?")
                    }
                }
            }
            .navigationTitle("Activity")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // A reminder's reflection is kept for later; a reflection started here has nothing to come back to.
                    if selection.isManual {
                        Button("Cancel", systemImage: "xmark") { dismissSheet() }
                            .accessibilityIdentifier("watch.activity.cancel")
                    } else {
                        Button("Later") {
                            Services.shared.systemDelegate.saveReflection(for: selection, activity: nil, subactivity: nil)
                            dismissSheet()
                        }
                        .accessibilityIdentifier("watch.activity.later")
                    }
                }
            }
        }
    }
}

struct SelectSubactivityView: View {
    let selection: ActivitySelectionInfo
    let activity: Activity
    @Environment(\.dismissSheet) private var dismissSheet

    var body: some View {
        List {
            Section {
                Button {
                    save(nil)
                } label: {
                    Label("Use \(activity.name)", systemImage: "checkmark")
                        .foregroundStyle(Color.accentColor)
                }
                ForEach((activity.subactivities ?? []).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) { subactivity in
                    Button { save(subactivity) } label: {
                        WatchActivityLabel(name: subactivity.name, symbol: subactivity.icon)
                    }
                }
            } header: {
                Text("Choose an activity")
            }
        }
        .navigationTitle(activity.name)
    }

    private func save(_ subactivity: Subactivity?) {
        Services.shared.systemDelegate.saveReflection(for: selection, activity: activity, subactivity: subactivity)
        dismissSheet()
    }
}

private struct WatchActivityLabel: View {
    let name: String
    let symbol: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.body)
                .foregroundStyle(Color.accentColor)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(name).font(.body).foregroundStyle(Color.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    SelectActivityView(selection: .manual()).modelContainer(.preview)
}
