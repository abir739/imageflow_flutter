# Device checklist

Manual checks on a real phone after the migration. Install over the old version, so the existing history is tested too.

## Result

17 December 2026, Samsung SM-A566B, Android 17, release build: the main flows (scan to PDF, faces, leaving an editor, history, errors) were tested by hand and all worked.

Not tested: keeping the history when updating from the GetX version, because this was a fresh install.

The list below is kept blank for the next test.

## Start

- [ ] The app opens on Home and the old history is still there
- [ ] Filters All, Documents and Faces show the right items and counts

## Scan two pages into one PDF

- [ ] Scan document > Take a photo: the page corners are found
- [ ] Dragging a corner is smooth, and the magnifier follows
- [ ] "Detected" and "Full image" work
- [ ] Next, then try each look: Original, Magic Color, Grayscale, B&W
- [ ] Add page > Choose from gallery, then Next: "Save PDF · 2 pages" appears
- [ ] Hold and drag a page to reorder it
- [ ] Save: the result opens, "Open PDF" shows both pages in the right order
- [ ] Search in the extracted text highlights matches; Copy works
- [ ] Done: the scan is first in the history

## Protect faces

- [ ] Protect faces with a group photo: all faces are outlined
- [ ] Pixelate, then tap two faces to exclude them: the preview follows
- [ ] Tap several faces quickly: the preview ends on the last choice
- [ ] Undo, Redo, and "Undo all changes" in the menu
- [ ] Hold the photo: the original is shown; let go: the preview returns
- [ ] Save: Before and After show the right images
- [ ] Share opens the share sheet

## Leaving without saving

- [ ] Back (gesture and arrow) in each editor asks "Leave without saving?"
- [ ] Keep editing: nothing is lost
- [ ] Retake photo: the new photo opens in the same tool
- [ ] Retake, then cancel the camera: still editing
- [ ] Discard: back on Home, nothing is added to the history
- [ ] On a page just added, back removes only that page

## History and errors

- [ ] Open an item, delete it: Home updates and a message appears
- [ ] Long press an item on Home and delete it
- [ ] Protect faces with a photo without faces: a clear message, and Go Back works
- [ ] Messages at the bottom are readable and do not stay too long
- [ ] Put the app in the background while editing, come back: still editing
