# Test inventory before the migration (GetX baseline)

State of the test suite before moving from GetX to Bloc/Cubit.

- Commit: `4d11642` (tag `getx-baseline`, branch `legacy/getx`)
- Flutter 3.41.1, Dart 3.11.0, on Windows
- `flutter analyze`: no issues found
- `flutter test`: 73 passed, 0 failed, 0 skipped

## Summary

73 tests are declared in 14 files.

| Group | Files | Tests | Uses GetX | Plan |
|---|---|---|---|---|
| Domain | 4 | 24 | No | Keep unchanged |
| Data | 4 | 25 | No | Keep unchanged |
| Presentation, no GetX | 1 | 3 | No | Keep unchanged |
| UI | 4 | 20 | Yes | Rewrite, same or stronger checks |
| App start | 1 | 1 | Yes | Rewrite, same or stronger checks |
| **Total** | **14** | **73** | 21 yes, 52 no | 52 unchanged, 21 rewritten |

## Domain and data: no GetX (49 tests)

| File | Tests | Covers |
|---|---|---|
| `test/domain/face_region_test.dart` | 5 | Face shape from contour or ellipse, growing, size |
| `test/domain/image_analysis_test.dart` | 7 | Face or document classification rules |
| `test/domain/pixel_rect_test.dart` | 5 | Rectangle size, clamp, inflate, union |
| `test/domain/quad_test.dart` | 7 | Corner order, area, convexity, contains, scale |
| `test/data/document_scanner_test.dart` | 11 | Page detection, perspective, scan filters, PDF export |
| `test/data/face_effects_test.dart` | 8 | Blur, pixelate, B&W, soft edges, EXIF removal |
| `test/data/processed_item_model_test.dart` | 2 | Hive map format, old entries |
| `test/data/storage_cleanup_test.dart` | 4 | Deleting unused files safely |

`lib/domain` and `lib/data` do not import GetX either.

## Presentation without GetX (3 tests)

| File | Tests | Covers |
|---|---|---|
| `test/presentation/format_when_test.dart` | 3 | Friendly dates |

`fake_history_repository.dart` and `fake_photo_picker.dart` are helpers with no GetX and no tests.

## UI tests that use GetX (21 tests)

"Checks" is the number of `expect(...)` calls. It is used later to make sure a rewritten test is not weaker.

| File | Tests | Checks | GetX used for |
|---|---|---|---|
| `test/presentation/document_editor_test.dart` | 6 | 40 | Services, routes, arguments, `DocumentEditorController` state |
| `test/presentation/face_editor_test.dart` | 6 | 38 | Services, routes, arguments, `FaceEditorController` state |
| `test/presentation/home_page_test.dart` | 5 | 22 | Services, routes, arguments, `ResultController.done` |
| `test/presentation/processing_test.dart` | 3 | 6 | Services, routes, arguments, `ProcessingController` state |
| `test/widget_test.dart` | 1 | 3 | Services (`initialBinding`) |

### Test names

**document_editor_test.dart**
1. corners step, then filter step with working chips
2. hint asks for manual corners when no page was found
3. back on the corners step offers a new photo, no save
4. adds, reorders and removes pages, then saves one PDF
5. back on a page just added cancels it; then asks to save
6. a cancelled picker adds nothing

**face_editor_test.dart**
1. all faces start selected and are blurred
2. changing effect and faces re-renders; none disables Save
3. the privacy note is shown
4. undo, redo and undo all changes restore earlier choices
5. back asks first: keep editing stays, discard leaves
6. retake starts over with the new photo; cancel stays

**home_page_test.dart**
1. history shows newest first and filters by type
2. the list follows history changes from any screen
3. the list still follows changes after Done on a result
4. smart capture lets the analysis decide
5. a tool opens its editor directly

**processing_test.dart**
1. without a mode the analysis decides
2. the document tool scans even a photo with a face
3. the face tool explains when there is no face

**widget_test.dart**
1. app starts on the home screen with an empty history

## Gaps in the current tests

- **History detail screen:** no tests.
- **Result screen:** only the "Done" button is tested, inside a home test. Loading the item, OCR text and sharing are not tested.

A regression on these two screens would not be noticed by the current suite, so tests should be added for them before they are migrated.
