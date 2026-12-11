// Installed temporarily by the isolated simulator demo workflow; not in the app PR.
import Foundation
import SwiftData

@MainActor
enum DemoFixture {
    static func install(in context: ModelContext) throws {
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        guard workouts.isEmpty else { return }
        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        let bench = exercises.first { $0.name == "Bench Press" }!
        let shoulder = exercises.first { $0.name == "Shoulder Press" }!
        let dates = [28, 21, 14, 7, 1]
        let weights: [Double] = [155, 165, 170, 180, 185]
        for (index, daysAgo) in dates.enumerated() {
            let workout = Workout(
                date: Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now)!,
                name: index == dates.count - 1 ? "Sample Push Day" : "Sample Bench Session \(index + 1)",
                duration: Double(35 + index) * 60,
                notes: "Fictional training data for the GymTracker demo."
            )
            context.insert(workout)
            var order = 0
            for (exercise, weights, reps) in [
                (bench, [weights[index], weights[index], weights[index] - 10], 8),
                (shoulder, [80 + Double(index) * 5, 80 + Double(index) * 5], 10)
            ] {
                for (offset, weight) in weights.enumerated() {
                    let set = WorkoutSet(weight: weight, reps: reps, setNumber: offset + 1, sortOrder: order)
                    set.exercise = exercise
                    set.workout = workout
                    context.insert(set)
                    order += 1
                }
            }
        }
        PlanStore.create(name: "Sample Upper Day", exerciseNames: [bench.name, shoulder.name], in: context)
        try context.save()
    }
}
