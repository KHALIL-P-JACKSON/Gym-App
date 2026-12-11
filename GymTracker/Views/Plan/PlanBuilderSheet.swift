import SwiftUI
import SwiftData

/// Builder sheet for a plan: name it, then multi-select exercises from
/// the library. Used both for creating a new plan and editing an
/// existing one (preset or custom); pass `plan` to pre-fill.
struct PlanBuilderSheet: View {
    /// When non-nil the sheet edits this plan instead of creating one.
    var plan: WorkoutPlan? = nil
    let exercises: [Exercise]
    var onSave: (String, [String]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var selectedIDs: Set<UUID> = []
    @State private var didPrefill = false
    @State private var query = ""

    private var selectedNames: [String] {
        exercises.filter { selectedIDs.contains($0.id) }.map(\.name)
    }

    @ViewBuilder
    private var planDetails: some View {
        Section("Plan name") {
            TextField("e.g. Push Day Plus", text: $name)
                .textInputAutocapitalization(.words)
        }
        Section("Selected") {
            if selectedNames.isEmpty {
                Text("Choose at least one exercise.").foregroundStyle(Theme.secondaryText)
            } else {
                Text(selectedNames.joined(separator: ", "))
            }
        }
    }

    @ViewBuilder
    private var exerciseLibrary: some View {
        Section {
            TextField("Search exercises", text: $query)
        }
        ForEach(MuscleGroup.allCases) { group in
            let groupExercises = exercises.filter {
                $0.muscleGroup == group.rawValue
                    && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query))
            }
            if !groupExercises.isEmpty {
                Section(group.displayName) {
                    ForEach(groupExercises) { exercise in
                        Button {
                            if selectedIDs.contains(exercise.id) {
                                selectedIDs.remove(exercise.id)
                            } else {
                                selectedIDs.insert(exercise.id)
                            }
                        } label: {
                            HStack {
                                Text(exercise.name)
                                    .foregroundStyle(Color.primary)
                                Spacer()
                                if selectedIDs.contains(exercise.id) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Theme.primary)
                                } else {
                                    Image(systemName: "circle")
                                        .foregroundStyle(Theme.secondaryText)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                if AdaptiveLayoutPolicy.usesColumns(
                    width: proxy.size.width, regularWidth: widthClass == .regular,
                    accessibilitySize: typeSize.isAccessibilitySize, minimumWidth: 600
                ) {
                    HStack(alignment: .top, spacing: 12) {
                        Form { planDetails }
                        Form { exerciseLibrary }
                    }
                } else {
                    Form {
                        planDetails
                        exerciseLibrary
                    }
                }
            }
            .navigationTitle(plan == nil ? "New Plan" : "Edit Plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(name, selectedNames)
                    }
                    .disabled(
                        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            || selectedIDs.isEmpty
                    )
                }
            }
            .onAppear {
                // Pre-fill name + selection once when editing a plan.
                guard !didPrefill, let plan else { return }
                didPrefill = true
                name = plan.name
                let names = Set(plan.exerciseNames)
                selectedIDs = Set(exercises.filter { names.contains($0.name) }.map(\.id))
            }
        }
    }
}
