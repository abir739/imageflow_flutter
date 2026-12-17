# Test comparison: before and after the migration

Before: tag `getx-baseline`, see [test-inventory.md](test-inventory.md).
After: branch `feature/migrate-to-bloc`, Flutter 3.41.1.

| | Before (GetX) | After (Bloc/Cubit) |
|---|---|---|
| `flutter analyze` | No issues | No issues |
| `flutter test` | 73 passed | 157 passed |

| Of the 157 tests | Count |
|---|---|
| Unchanged | 52 |
| Rewritten | 21 |
| New | 84 |
| Removed | 0 |

## Unchanged (52)

These test files are identical to the baseline.

| File | Tests |
|---|---|
| `test/domain/` (4 files) | 24 |
| `test/data/` (4 files) | 25 |
| `test/presentation/format_when_test.dart` | 3 |

`lib/domain` and `lib/data` are also identical to the baseline:

```bash
git diff getx-baseline -- lib/domain lib/data test/domain test/data
```

## Rewritten (21)

Same test names. "Checks" is the number of `expect(...)` calls.

| File | Tests | Checks before | Checks after |
|---|---|---|---|
| `document_editor_test.dart` | 6 | 40 | 40 |
| `face_editor_test.dart` | 6 | 38 | 38 |
| `home_page_test.dart` | 5 | 22 | 23 |
| `processing_test.dart` | 3 | 6 | 8 |
| `widget_test.dart` | 1 | 3 | 3 |

What changed in them:

- Setup: routes use go_router, and fakes are passed to the Cubit or Bloc (or registered in get_it).
- `Get.currentRoute` and `Get.arguments` became the go_router path and `extra`.
- `controller.x.value` became `bloc.state.x`.
- The home test about "Done" now opens the real result screen. Before, it used a stand-in button.

## New (84)

| File | Tests | Covers |
|---|---|---|
| `history_detail_test.dart` | 8 | History detail screen |
| `result_page_test.dart` | 5 | Result screen and text search |
| `history_detail_cubit_test.dart` | 8 | Cubit |
| `result_cubit_test.dart` | 6 | Cubit |
| `home_cubit_test.dart` | 7 | Cubit |
| `processing_cubit_test.dart` | 8 | Cubit |
| `face_editor_bloc_test.dart` | 15 | Bloc: undo/redo, quick taps, saving, file cleanup |
| `document_editor_bloc_test.dart` | 21 | Bloc: corners, looks, pages, saving, file cleanup |
| `app_router_test.dart` | 6 | Complete flows through the real routes |

The first two files (13 tests) were written and passed on the GetX code first. Their setup was then updated, so they show that these two screens still behave the same.

## Not covered by automated tests

- The real camera, gallery, share sheet and PDF viewer.
- ML Kit on a real photo.
- Smoothness when dragging corners.

These are in the [device checklist](device-checklist.md).
