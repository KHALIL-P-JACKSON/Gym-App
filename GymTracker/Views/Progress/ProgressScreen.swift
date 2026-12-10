import SwiftUI
import SwiftData
import Charts

/// Strength progression: pick an exercise and see your best lifts,
/// estimated 1RM, and a chart over time.
struct ProgressScreen: View {
    @Query(sort: \Exercise.sortOrder) private var exercises: [Exercise]
    @Query private var allSets: [WorkoutSet]

    @State private var selectedID: UUID?
    @State private var query = ""
    @State private var showsPicker = false
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize

    private var selectedExercise: Exercise? {
        exercises.first { $0.id == selectedID } ?? exercises.first
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let wide = AdaptiveLayoutPolicy.usesColumns(
                    width: proxy.size.width - 2 * Theme.padding, regularWidth: widthClass == .regular,
                    accessibilitySize: typeSize.isAccessibilitySize
                )
                if wide {
                    HStack(alignment: .top, spacing: 16) {
                        ScrollView { exerciseChoices }
                            .frame(width: (proxy.size.width - 2 * Theme.padding - 16) * 0.34)
                        ScrollView {
                            exerciseContent.frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(Theme.padding)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            Button {
                                query = ""
                                showsPicker = true
                            } label: {
                                HStack {
                                    Text(selectedExercise?.name ?? "Select Exercise")
                                    Spacer()
                                    Image(systemName: "chevron.up.chevron.down")
                                }
                                .padding(Theme.padding)
                                .cardStyle()
                            }
                            .buttonStyle(.plain)
                            exerciseContent
                        }
                        .padding(Theme.padding)
                    }
                }
            }
            .background(Theme.background)
            .navigationTitle("Progress")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showsPicker) {
                NavigationStack {
                    ScrollView {
                        exerciseChoices.padding(Theme.padding)
                    }
                    .navigationTitle("Choose Exercise")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showsPicker = false }
                        }
                    }
                }
            }
        }
    }

    private var exerciseChoices: some View {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let results = exercises.filter { trimmed.isEmpty || $0.name.localizedCaseInsensitiveContains(trimmed) }
        return VStack(alignment: .leading, spacing: 8) {
            TextField("Search exercises", text: $query)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel("Search exercises")
            if results.isEmpty {
                Text("No exercises found").foregroundStyle(Theme.secondaryText)
            }
            ForEach(results) { exercise in
                Button {
                    selectedID = exercise.id
                    showsPicker = false
                } label: {
                    HStack {
                        Text(exercise.name)
                        Spacer()
                        if exercise.id == selectedExercise?.id {
                            Image(systemName: "checkmark").foregroundStyle(Theme.primary)
                        }
                    }
                    .padding(12)
                    .cardStyle()
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(exercise.id == selectedExercise?.id ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var exerciseContent: some View {
        if let exercise = selectedExercise {
            content(for: exercise)
        } else {
            EmptyStateView(
                iconName: "chart.line.uptrend.xyaxis",
                title: "Choose an exercise",
                message: "Pick an exercise to see how your strength is trending."
            )
        }
    }

    // MARK: - Content

    private func content(for exercise: Exercise) -> some View {
        let sets = allSets.filter { $0.exercise?.id == exercise.id }
        let history = ProgressCalculator.performanceHistory(in: sets)
        let comparison = ProgressCalculator.bestComparison(in: history)

        return VStack(alignment: .leading, spacing: 20) {
            if history.isEmpty {
                EmptyStateView(
                    iconName: "dumbbell",
                    title: "No data for \(exercise.name)",
                    message: "Log a workout with this exercise and your progress will show up here."
                )
            } else {
                statCards(exercise: exercise, comparison: comparison)
                chart(history: history)
            }
        }
    }

    private func statCards(
        exercise: Exercise,
        comparison: ProgressCalculator.BestComparison
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(exercise.name)
                .font(.title2.weight(.bold))

            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8))
                : AnyLayout(HStackLayout(spacing: 10))
            layout {
                StatCard(
                    title: "Current Best",
                    value: setSummary(comparison.currentBest),
                    iconName: "trophy.fill",
                    accentColor: Theme.warning
                )
                StatCard(
                    title: "Previous Best",
                    value: setSummary(comparison.previousBest),
                    iconName: changeIcon(comparison),
                    accentColor: changeColor(comparison)
                )
                StatCard(
                    title: "Est. 1RM",
                    value: oneRepMaxSummary(comparison.currentBest),
                    iconName: "bolt.fill"
                )
            }
            Text("Change vs. previous workout: \(changeSummary(comparison))")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    private func chart(history: [ProgressCalculator.ExercisePerformance]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Estimated 1RM Over Time")
                .font(.headline)

            Chart(history) { performance in
                LineMark(
                    x: .value("Date", performance.date),
                    y: .value("Est. 1RM (\(AppSettings.weightUnit.abbreviation))", performance.estimatedOneRepMax)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(Theme.primary)

                PointMark(
                    x: .value("Date", performance.date),
                    y: .value("Est. 1RM (\(AppSettings.weightUnit.abbreviation))", performance.estimatedOneRepMax)
                )
                .symbolSize(40)
                .foregroundStyle(Theme.primary)
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading)
            }
            .frame(height: 240)
            .padding(12)
            .cardStyle()

            Text("Estimated 1RM uses the Epley formula (weight × (1 + reps ÷ 30)). It is an estimate, not a tested maximum.")
                .font(.caption)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    // MARK: - Formatting helpers

    private func setSummary(_ set: WorkoutSet?) -> String {
        guard let set else { return "—" }
        return "\(AppFormatters.weightWithUnit(set.weight)) × \(set.reps)"
    }

    private func oneRepMaxSummary(_ set: WorkoutSet?) -> String {
        guard let set else { return "—" }
        return AppFormatters.weightWithUnit(set.estimatedOneRepMax)
    }

    private func changeSummary(_ comparison: ProgressCalculator.BestComparison) -> String {
        guard comparison.currentBest != nil else { return "—" }
        guard comparison.previousBest != nil else { return "New" }
        let delta = comparison.change
        if delta > 0 { return "+\(AppFormatters.weightWithUnit(delta))" }
        if delta < 0 { return "\(AppFormatters.weightWithUnit(delta))" }
        return "0 \(AppSettings.weightUnit.abbreviation)"
    }

    private func changeIcon(_ comparison: ProgressCalculator.BestComparison) -> String {
        guard comparison.previousBest != nil else { return "star.fill" }
        let delta = comparison.change
        if delta > 0 { return "arrow.up.right.circle.fill" }
        if delta < 0 { return "arrow.down.right.circle.fill" }
        return "equal.circle.fill"
    }

    private func changeColor(_ comparison: ProgressCalculator.BestComparison) -> Color {
        guard comparison.previousBest != nil else { return Theme.primary }
        let delta = comparison.change
        if delta > 0 { return Theme.success }
        if delta < 0 { return Theme.warning }
        return Theme.secondaryText
    }
}

#Preview {
    ProgressScreen()
        .modelContainer(PreviewData.container)
}