# Migration: GetX to Bloc/Cubit

- Before: tag `getx-baseline`, branch `legacy/getx`
- After: branch `feature/migrate-to-bloc`, one commit per step
- Tests: [inventory before](test-inventory.md), [comparison after](test-comparison.md), [device checklist](device-checklist.md)

## Why

GetX handled state, navigation, dependency injection and dialogs. Controllers opened sheets, showed messages and changed screens, so their logic was hard to test without running the UI. The goal was to separate these jobs and test the logic alone.

## What changed

| | Before | After |
|---|---|---|
| State | `GetxController`, `.obs`, `Obx` | Cubit or Bloc, immutable states |
| Navigation | `GetPage`, `Get.toNamed` | go_router |
| Dependency injection | `Bindings`, `Get.find` | get_it for services, `BlocProvider` for Cubits and Blocs |
| Dialogs, sheets, messages | `Get.dialog`, `Get.bottomSheet`, `Get.snackbar` | Standard Flutter |

`lib/domain` and `lib/data` did not change at all.

## Cubit or Bloc

| Screen | Choice | Reason |
|---|---|---|
| History detail, Result | Cubit | Load one item, a few actions |
| Home | Cubit | A list, a filter, direct actions |
| Processing | Cubit | One pipeline that runs once |
| Face editor | Bloc | Undo/redo works on a history of user actions |
| Document editor | Bloc | Many actions that must be refused while work runs |
| OCR text search | `StatefulWidget` | Only one widget uses it |

## Design rules

1. **No UI in a Cubit or Bloc.** The page shows messages and changes screen, from a listener.
2. **One-time messages are unique objects** (`Notice`), so the same error shown twice is seen twice.
3. **States are immutable.** `ScanPage` was changed in place before; now each change makes a new one.
4. **get_it holds services only.** The route creates the Cubit or Bloc, which closes with its screen.

Navigation moved in one commit near the end, because an app has one router. Until then, migrated pages still used GetX for navigation only.

## Trade-offs

- **More code.** `lib/presentation`, `lib/core` and `main.dart` together grew from 4,338 to 4,974 lines (about 15%), mostly events, states and `copyWith`.
- **One-time actions are less direct.** `Get.snackbar(...)` was one line. Now a message goes through the state and a listener.
- **Setting a field back to null** needs a special `copyWith` in the document editor.
- **Closing needs care.** A Cubit throws if it emits after closing, so each one checks for it, and tests cover it.
- **Not the newest packages.** The latest flutter_bloc, bloc_test and go_router need a newer Flutter. Upgrading Flutter was kept out of this work.

## Visible changes

- Messages use the standard Flutter style at the bottom. Some were at the top before.
- Page transitions may look slightly different.
- On the web, opening an editor address without a photo goes to Home.

## Known issue, not changed

If a face preview fails to render, the previous preview stays on screen and can still be saved, with a title that describes the new choice. The GetX version did the same. It should be fixed separately.
