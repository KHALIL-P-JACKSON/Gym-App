# GymTracker on iPhone Duo

## Implementation plan

1. Keep the native six-tab shell. Let the SDK place the tabs and toolbar, and keep interactive content in the system safe area. Use horizontal size class, available content width, and Dynamic Type rather than model identifiers or screen pixels. Keep iOS 17 as the deployment target.
2. Start with the workout path. Keep one shared, autosaved draft and existing set IDs, keyboard focus binding, save service, and unit conversion. On a narrow screen, show set entry first and make Last Workout expandable. When there is room, put the same fields beside previous sets. Use the system numeric keyboards rather than the illustrative keypad. Keep historical workout entry on its own session.
3. Adapt the rest of the app without changing its data model: resume from Home, browse plans and previous workouts with details alongside them, choose a lift beside its chart, group Settings by task, and give the editor and completion screens two panes when they fit. For destructive actions keep the confirmation and a separate group.
4. Verify with the existing persistence and iOS build checks, then use Xcode 27.1+ Device Hub for the physical layout, system bars, and focus handoff before merging. The screenshots are design references, not exact system chrome.

## Review checklist

- [ ] Folded iPhone Duo: check all six tabs in portrait and landscape, including gaps beside the system controls. Repeat at large Dynamic Type and on a non-folding iPhone.
- [ ] Start Bench Press, type part of a weight or reps value, unfold/refold with the keyboard up, then continue editing. Check the same row, values, and focus, go Home and Resume, then force-quit and restore the draft.
- [ ] Finish a workout with an incomplete set, test both discard choices, and verify History has exactly one saved workout. Confirm logging a past workout never changes the active session.
- [ ] Add an exercise (preset/custom), create and apply a plan, edit a past session, then use the Progress picker and verify previous best and estimated 1RM. Check narrow Split View and partially folded poses.
- [ ] Change lb/kg and theme; export CSV through the native share sheet. On sample data only, verify the delete-all confirmation and cancel path.
- [ ] VoiceOver: distinguish weight/reps and remove-set controls; verify reading and focus order with two panes.

References: [Apple’s design guide](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo), [Device Hub and SDK guidance](https://developer.apple.com/iphone-duo/prepare/).
