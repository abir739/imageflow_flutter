# Migration plan: GetX to Bloc/Cubit

Status: **plan, waiting for review**. No app code has changed yet.

- Start: tag `getx-baseline`, branch `legacy/getx`
- Work: branch `feature/migrate-to-bloc`, one commit per step, no squash

## Scope

| | Today | After |
|---|---|---|
| State | `GetxController`, `.obs`, `Obx` | Cubit or Bloc, immutable states |
| Navigation | `GetPage`, `Get.toNamed` | go_router |
| Dependency injection | `Bindings`, `Get.find` | get_it for services, `BlocProvider` for Cubits and Blocs |
| Dialogs, sheets, snackbars | `Get.dialog`, `Get.bottomSheet`, `Get.snackbar` | Standard Flutter, with `context` |

**Does not change:** `lib/domain` and `lib/data`. They do not import GetX today.

## Packages

| Package | Version | Note |
|---|---|---|
| flutter_bloc | ^9.1.2 | 9.1.4 needs Dart 3.14 |
| bloc_test | ^10.0.1 | 10.0.2 needs Dart 3.14 |
| go_router | ^17.5.0 | 18.x needs Flutter 3.44 |
| equatable | ^3.0.0 | latest |
| get_it | ^9.3.0 | latest |

The project uses Flutter 3.41.1 (Dart 3.11). These are the newest stable versions that support it. Upgrading Flutter at the same time would make a regression harder to explain, so it is not part of this work.

## Screen by screen

| Screen | Today | Choice | Reason |
|---|---|---|---|
| History detail | `HistoryDetailController` | Cubit | Load one item, delete it |
| Result | `ResultController` | Cubit | Load one item, before/after switch |
| OCR text (in Result) | `OcrTextController` | `StatefulWidget` | Search text used by one widget only |
| Home | `HomeController` | Cubit | A list, a filter, a few direct actions |
| Processing | `ProcessingController` | Cubit | One pipeline that runs once, no user events |
| Face editor | `FaceEditorController` | **Bloc** | Undo/redo works on a history of user actions; events describe them well |
| Document editor | `DocumentEditorController` | **Bloc** | Many actions (corners, looks, pages, save) that must be refused while work runs |

## Design rules

1. **No UI in a Cubit or Bloc.** Today controllers open sheets, show snackbars and navigate. After the migration the page does this, from a `BlocListener`.
2. **One-time messages.** A snackbar message in the state is a new object each time, so the same error shown twice is still seen twice.
3. **Immutable states.** `ScanPage` is changed in place today. It becomes immutable with `copyWith`, because Bloc compares the old and new state.
4. **get_it holds services only.** `BlocProvider` creates and closes each Cubit or Bloc. Pages do not call get_it; the route does.

## Order

Each step is one commit. `flutter analyze` and all tests must pass before the next one.

| # | Commit | Why here |
|---|---|---|
| 1 | Add tests for history detail and result, on the GetX code | These screens have almost no tests. The tests record today's behaviour first |
| 2 | Move services to get_it | Small. GetX bindings read from get_it until they are removed |
| 3 | Replace GetX dialogs, sheets and snackbars | The screens need them without GetX |
| 4 | History detail to Cubit | Smallest screen |
| 5 | Result to Cubit | Almost the same shape |
| 6 | Home to Cubit | Well tested |
| 7 | Processing to Cubit | First screen that chooses the next route |
| 8 | Face editor to Bloc | Undo/redo, live previews |
| 9 | Document editor to Bloc | Largest, and needs the immutable `ScanPage` |
| 10 | Navigation to go_router | See below |
| 11 | Remove the `get` package | Search for leftovers must return zero |

**Why navigation is one commit, near the end:** an app has one router. Running GetX routes and go_router together would need temporary code that is riskier than the change itself. Until step 10, the migrated pages still call GetX for navigation only.

## Risks and how they are tested

| Risk | Test |
|---|---|
| A Bloc throws if it emits after closing; GetX stayed silent. The user can leave while a photo is processing | `bloc_test` that closes the Cubit or Bloc during a slow fake call |
| Quick taps during a render lose the last choice | `bloc_test` with a slow fake: the last choice is the one shown |
| Temporary files are not deleted, or a saved original is deleted | Tests on `close()`: files deleted after discard, original kept after save |
| Home stops following the history after "Done" (a past bug) | The existing home test keeps this check, now with the real router |
| Page order or page look is lost when `ScanPage` becomes immutable | The existing 3-page test, plus `bloc_test` for move and remove |
| The system back button behaves differently with go_router | The existing back tests keep using the system back event |
| go_router does not keep route objects if Android restarts the app | Editors without their data go to Home instead of crashing |
| Dragging corners becomes slow | Only the corner view rebuilds; checked by hand on a phone |

## Visible changes to expect

- Snackbars use the standard Flutter style at the bottom. Today some appear at the top.
- Page transitions may look slightly different.

## Test rules

- The 52 tests without GetX stay as they are.
- The 21 tests with GetX are rewritten. Each keeps its checks or gets stronger ones. The baseline is in [test-inventory.md](test-inventory.md).
- The tests added in step 1 and all `bloc_test` tests are counted as new, not as part of the 73.
