import SwiftUI
import SwiftData

/// Chronological list of completed workouts. Also offers "Add Workout"
/// so you can log sessions you did before the app was installed.
struct HistoryView: View {
    @Query(sort: \Workout.date, order: .reverse) private var workouts: [Workout]

    @State private var showWorkoutEditor = false
    @State private var selection: UUID?
    @State private var preferredColumn: NavigationSplitViewColumn = .sidebar

    var body: some View {
        NavigationSplitView(preferredCompactColumn: $preferredColumn) {
            Group {
                if workouts.isEmpty {
                    EmptyStateView(
                        iconName: "clock.arrow.circlepath",
                        title: "No workouts yet",
                        message: "Record your first workout and it will show up here."
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(Theme.padding)
                } else {
                    List(selection: $selection) {
                        ForEach(workouts) { workout in
                            NavigationLink(value: workout.id) {
                                WorkoutRow(workout: workout)
                            }
                            .listRowBackground(Theme.background)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Theme.background)
            .navigationTitle("History")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showWorkoutEditor = true
                    } label: {
                        Label("Add Workout", systemImage: "plus")
                    }
                }
            }
        } detail: {
            if let workout = workouts.first(where: { $0.id == selection }) {
                WorkoutDetailView(workout: workout) {
                    selection = nil
                    preferredColumn = .sidebar
                }
                .id(workout.id)
            } else {
                EmptyStateView(
                    iconName: "calendar",
                    title: "Choose a workout",
                    message: "Select a saved workout to see its details."
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.background)
            }
        }
        .sheet(isPresented: $showWorkoutEditor) {
            NavigationStack {
                WorkoutEditor(canPickDate: true) {
                    showWorkoutEditor = false
                }
                .navigationTitle("Add Workout")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showWorkoutEditor = false }
                    }
                }
            }
            .presentationDetents([.large])
        }
    }

}

/// A single history entry card.
private struct WorkoutRow: View {
    let workout: Workout

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(workout.name)
                    .font(.headline)
                Spacer()
                Text(AppFormatters.relativeDate(workout.date))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.secondaryText)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    rowMetrics
                }
                VStack(alignment: .leading, spacing: 4) {
                    rowMetrics
                }
            }
            .font(.caption)
            .foregroundStyle(Theme.secondaryText)
        }
        .padding(Theme.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    @ViewBuilder
    private var rowMetrics: some View {
        Label("\(workout.exerciseCount) exercises", systemImage: "figure.strengthtraining.traditional")
        Label("\(workout.setCount) sets", systemImage: "number")
        Label(AppFormatters.volume(workout.totalVolume), systemImage: "scalemass")
    }
}

#Preview {
    HistoryView()
        .modelContainer(PreviewData.container)
}