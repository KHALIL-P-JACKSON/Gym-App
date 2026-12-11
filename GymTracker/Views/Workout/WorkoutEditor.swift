import SwiftUI
import SwiftData

/// The workout logging experience: pick exercises, enter sets, finish
/// and save. Used as the Workout tab and, from History, to log a
/// workout that happened on a past day.
struct WorkoutEditor: View {
    /// When true, the user can pick the workout's date before saving
    /// (used when adding past workouts from History).
    var canPickDate: Bool = false
    /// Called after the user taps Done on the completion screen.
    var onFinished: () -> Void = {}
    /// When nil the editor owns a local session (used for one-off
    /// sheets like logging a past workout from History).
    var session: WorkoutSession? = nil

    @State private var localSession = WorkoutSession()

    var body: some View {
        WorkoutEditorContent(
            session: session ?? localSession,
            canPickDate: canPickDate,
            onFinished: onFinished
        )
    }
}

/// Inner view that binds to a shared or local session. Split out so
/// WorkoutEditor can own a fallback session while still using @Bindable.
private struct WorkoutEditorContent: View {
    @Bindable var session: WorkoutSession
    var canPickDate: Bool = false
    var onFinished: () -> Void = {}

    @Environment(\.modelContext) private var context
    @Query(sort: \Exercise.sortOrder) private var libraryExercises: [Exercise]
    @State private var completedWorkout: Workout?
    @State private var alert: ActiveAlert?
    @State private var searchQuery = ""
    @State private var showingExercisePicker = false
    @State private var pickerSelectionID: UUID?
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize
    enum ActiveAlert: Identifiable {
        case incompleteSets(count: Int)
        case saveFailed

        var id: String {
            switch self {
            case .incompleteSets: return "incompleteSets"
            case .saveFailed: return "saveFailed"
            }
        }
    }

    /// Single source of truth for which field has the keyboard open.
    /// Lives here so the keyboard toolbar ("Done") only exists once.
    @FocusState private var focusedField: SetField?
    // Keep-awake is a live AppStorage read so toggling it in Settings
    // applies to the open workout screen immediately.
    @AppStorage("settings.keepAwakeDuringWorkout") private var keepAwake = false
    @AppStorage("settings.confirmBeforeDiscarding") private var confirmDiscard = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                if session.exercises.isEmpty {
                    firstExerciseCard
                } else {
                    ForEach(session.exercises, id: \.exercise.id) { draft in
                        ExerciseCardView(
                            draft: draft,
                            onAddSet: { addSet(to: draft) },
                            onComplete: { completeExercise(draft) },
                            onEdit: { editExercise(draft) },
                            onRemoveExercise: { removeDraft(draft) },
                            onRemoveSet: { set in removeSet(set, from: draft) },
                            weightField: $focusedField,
                            repsField: $focusedField,
                            isLastExercise: draft.exercise.id == session.exercises.last?.exercise.id,
                            canFinishWorkout: session.validSetCount > 0,
                            onFinishWorkout: finishWorkout
                        )
                    }
                    Button(action: openExercisePicker) {
                        Label("Add Exercise", systemImage: "plus.circle")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.bordered)
                    .tint(Theme.primary)
                }
            }
            .padding(.top, 4)
            .padding(.horizontal, Theme.padding)
            .padding(.bottom, 8)
        }
        .background(Theme.background)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focusedField = nil }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if focusedField == nil { summaryBar }
        }
        .sheet(isPresented: $showingExercisePicker) { exercisePickerSheet }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = keepAwake }
        .onChange(of: keepAwake) { _, newValue in
            UIApplication.shared.isIdleTimerDisabled = newValue
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .fullScreenCover(item: $completedWorkout) { workout in
            WorkoutCompleteView(workout: workout) {
                completedWorkout = nil
                onFinished()
            }
        }
        .alert(item: $alert) { alert in
            switch alert {
            case .incompleteSets(let count):
                return Alert(
                    title: Text("Remove incomplete sets?"),
                    message: Text("\(count) set\(count == 1 ? "" : "s") \(count == 1 ? "has" : "have") no weight or reps and won't be saved."),
                    primaryButton: .destructive(Text("Discard & Save")) { saveWorkout() },
                    secondaryButton: .cancel(Text("Keep Editing"))
                )
            case .saveFailed:
                return Alert(
                    title: Text("Couldn't save workout"),
                    message: Text("Something went wrong while saving. Nothing was lost — please try again."),
                    dismissButton: .default(Text("OK"))
                )
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            if canPickDate {
                DatePicker(
                    "Workout Date",
                    selection: $session.date,
                    in: ...Date(),
                    displayedComponents: .date
                )
            } else {
                Text(AppFormatters.longDate(session.date))
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }

            TextField("Workout name", text: $session.name)
                .font(.title.bold())
                .textFieldStyle(.plain)
        }
    }

    // MARK: - Empty workout

    private var firstExerciseCard: some View {
        Group {
            if widthClass == .regular && !typeSize.isAccessibilitySize {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 20) {
                        firstExercisePrompt
                        firstExerciseButton
                    }
                    stackedFirstExerciseAction
                }
            } else {
                stackedFirstExerciseAction
            }
        }
        .padding(Theme.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var stackedFirstExerciseAction: some View {
        VStack(alignment: .leading, spacing: 14) {
            firstExercisePrompt
            firstExerciseButton
        }
    }

    private var firstExercisePrompt: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("Pick your first exercise", systemImage: "dumbbell")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text("Choose a preset or add your own.")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    private var firstExerciseButton: some View {
        Button(action: openExercisePicker) {
            Label("Add Exercise", systemImage: "plus")
                .font(.headline)
                .padding(.horizontal, 4)
                .frame(minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
        .tint(Theme.primary)
    }

    private func openExercisePicker() {
        focusedField = nil
        searchQuery = ""
        pickerSelectionID = nil
        showingExercisePicker = true
    }

    // MARK: - Summary bar

    /// Compact summary pinned at the bottom. The Finish Workout action
    /// itself lives inline below the most recently added exercise so it
    /// stays anchored instead of jumping as content grows.
    private var summaryBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(session.exercises.count) \(session.exercises.count == 1 ? "exercise" : "exercises")")
                    .font(.subheadline.weight(.semibold))
                Text("\(session.validSetCount) valid set\(session.validSetCount == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            if session.validSetCount > 0 {
                Text("Finish in last card ↑")
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .padding(.horizontal, Theme.padding)
        .padding(.vertical, 10)
        .background(.bar, ignoresSafeAreaEdges: .bottom)
    }

    // MARK: - Plan support

    /// Adds every exercise from a plan that isn't already in the session.
    func applyPlan(exercises: [Exercise]) {
        for exercise in exercises where !session.contains(exercise) {
            session.addExercise(exercise)
            session.exercises.last?.previousSets = WorkoutService().previousSets(for: exercise, in: context)
        }
    }

    // MARK: - Actions

    private func addExercise(_ exercise: Exercise) {
        guard !session.contains(exercise) else { return }
        session.addExercise(exercise)
        // Show the user's last recorded sets for this exercise.
        session.exercises.last?.previousSets = WorkoutService().previousSets(for: exercise, in: context)
    }

    /// Creates a custom exercise, adds it to the library, and puts it
    /// straight into the current session.
    private func createCustomExercise(name: String, muscleGroup: MuscleGroup) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let existing = libraryExercises.map(\.sortOrder).max() ?? -1
        let exercise = Exercise(
            name: trimmed,
            muscleGroup: muscleGroup.rawValue,
            category: ExerciseCategory.push.rawValue,
            isPreset: false,
            sortOrder: existing + 1
        )
        context.insert(exercise)
        try? context.save()
        addExercise(exercise)
    }

    private func addSet(to draft: DraftExercise) {
        focusedField = nil
        withAnimation(.snappy) {
            draft.isComplete = false
            draft.sets.append(DraftSet(entryUnit: AppSettings.weightUnit))
        }
    }

    private func removeSet(_ set: DraftSet, from draft: DraftExercise) {
        withAnimation(.snappy) {
            draft.isComplete = false
            draft.sets.removeAll { $0.id == set.id }
            if draft.sets.isEmpty {
                draft.sets.append(DraftSet(entryUnit: AppSettings.weightUnit))
            }
        }
    }

    /// Removes a draft by identity (not filtered-list index) so deleting
    /// while searching removes the correct exercise.
    private func removeDraft(_ draft: DraftExercise) {
        if let index = session.exercises.firstIndex(where: { $0.exercise.id == draft.exercise.id }) {
            session.removeExercise(at: index)
        }
    }

    /// Locks one exercise's values so the user can move on to the next.
    private func completeExercise(_ draft: DraftExercise) {
        guard draft.hasValidSets else { return }
        focusedField = nil
        withAnimation(.snappy) {
            draft.isComplete = true
        }
    }

    private func editExercise(_ draft: DraftExercise) {
        withAnimation(.snappy) {
            draft.isComplete = false
        }
    }

    private func finishWorkout() {
        guard session.validSetCount > 0 else { return }

        let incompleteCount = session.exercises
            .flatMap { $0.sets }
            .filter { !$0.isValid }
            .count

        // When the user disabled the discard prompt, save straight away
        // (invalid sets are still skipped by WorkoutService).
        if incompleteCount > 0, confirmDiscard {
            alert = .incompleteSets(count: incompleteCount)
        } else {
            saveWorkout()
        }
    }

    /// Saves the current session, then closes it and shows the summary.
    private func saveWorkout() {
        do {
            let saved = try WorkoutService().save(session: session, in: context)
            completedWorkout = saved
            session.reset()
        } catch {
            alert = .saveFailed
        }
    }

    private var exercisePickerSheet: some View {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let results = query.isEmpty ? libraryExercises : libraryExercises.filter {
            $0.name.localizedCaseInsensitiveContains(query)
        }
        return NavigationStack {
            GeometryReader { proxy in
                let contentWidth = proxy.size.width - 2 * Theme.padding
                let wide = AdaptiveLayoutPolicy.usesColumns(
                    width: contentWidth, regularWidth: widthClass == .regular,
                    accessibilitySize: typeSize.isAccessibilitySize
                )
                HStack(alignment: .top, spacing: 16) {
                    ScrollView {
                        ExercisePickerView(
                            exercises: results,
                            emptyMessage: query.isEmpty ? "No exercises available yet." : "No exercises match your search.",
                            isAdded: { session.contains($0) },
                            onSelect: { exercise in
                                if wide {
                                    pickerSelectionID = exercise.id
                                } else {
                                    confirmExerciseSelection(exercise)
                                }
                            },
                            onCreateCustom: createCustomExercise
                        )
                    }
                    .frame(width: wide ? (contentWidth - 16) * 0.56 : nil)
                    if wide {
                        ScrollView {
                            if let exercise = results.first(where: { $0.id == pickerSelectionID }) {
                                exercisePreview(exercise)
                            } else {
                                EmptyStateView(
                                    iconName: "dumbbell",
                                    title: "Choose an exercise",
                                    message: "Select a lift to preview your last sets."
                                )
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(Theme.padding)
            }
            .background(Theme.background)
            .searchable(text: $searchQuery, prompt: "Search exercises")
            .navigationTitle("Add Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showingExercisePicker = false }
                }
            }
        }
    }

    private func confirmExerciseSelection(_ exercise: Exercise) {
        addExercise(exercise)
        showingExercisePicker = false
    }

    private func exercisePreview(_ exercise: Exercise) -> some View {
        let previous = WorkoutService().previousSets(for: exercise, in: context)
        return VStack(alignment: .leading, spacing: 12) {
            Text(exercise.name).font(.title2.bold())
            Text(exercise.muscleGroup.capitalized)
                .foregroundStyle(Theme.secondaryText)
            if !previous.isEmpty {
                Text("Last Workout").sectionHeaderStyle()
                ForEach(previous.prefix(3)) { set in
                    Text("Set \(set.setNumber): \(AppFormatters.weightWithUnit(set.weight)) × \(set.reps)")
                        .monospacedDigit()
                }
            }
            Button {
                confirmExerciseSelection(exercise)
            } label: {
                Label("Add to Workout", systemImage: "plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.primary)
            .disabled(session.contains(exercise))
        }
        .padding(Theme.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

}
