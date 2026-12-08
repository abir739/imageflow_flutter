# ImageFlow - Smart Image Processing App

A Flutter app that looks at a photo and knows what to do with it. Photos of people open a **privacy editor** that blurs, pixelates or greys out faces and strips location data. Photos of paper open a **document scanner** that finds the page, flattens it and saves one or more pages as a PDF with searchable text. Everything runs on the device: no uploads, no account.

## Screenshots

### Home & Processing
<table>
  <tr>
    <td><img src="https://github.com/abir739/imageflow_flutter/blob/main/screenshots/home.jpeg" width="250"/></td>
    <td><img src="https://github.com/abir739/imageflow_flutter/blob/main/screenshots/capture.jpeg" width="250"/></td>
    <td><img src="https://github.com/abir739/imageflow_flutter/blob/main/screenshots/processing_document.jpeg" width="250"/></td>
     <td><img src="https://github.com/abir739/imageflow_flutter/blob/main/screenshots/OCR_text.jpeg" width="250"/></td>
    <td><img src="https://github.com/abir739/imageflow_flutter/blob/main/screenshots/processing_faces.jpeg" width="250"/></td>
  </tr>
  <tr>
    <td align="center">Home Screen</td>
    <td align="center">Image Capture</td>
    <td align="center">Document Processing</td>
    <td align="center">OCR Text Extraction</td>
    <td align="center">Face Processing</td>
  </tr>
</table>

### Results
<table>
  <tr>
    <td><img src="https://github.com/abir739/imageflow_flutter/blob/main/screenshots/face_result_after.jpeg" width="250"/></td>
    <td><img src="https://github.com/abir739/imageflow_flutter/blob/main/screenshots/face_result_before.jpeg" width="250"/></td>
    <td><img src="https://github.com/abir739/imageflow_flutter/blob/main/screenshots/document_result.jpeg" width="250"/></td>
    <td><img src="https://github.com/abir739/imageflow_flutter/blob/main/screenshots/detail_document.jpeg" width="250"/></td>
    <td><img src="https://github.com/abir739/imageflow_flutter/blob/main/screenshots/detail_face.jpeg" width="250"/></td>
  </tr>
  <tr>
    <td align="center">Face Result After</td>
    <td align="center">Face Result Before</td>
    <td align="center">Document Result</td>
    <td align="center">Detail View Document</td>
    <td align="center">Detail View Face</td>
  </tr>
</table>

## Video Demo

You can watch the demo here:
👉 [Watch Demo](https://drive.google.com/file/d/1KCXEYCvjSpdBM5BRiFKVArzv2kuj6vQX/view?usp=sharing)


## Features

### Smart content detection
- Google ML Kit finds faces and text in a single pass over the photo
- The app decides by **area**, not by counts: a photo is a document only when it has at least 5 words and the text covers at least twice the area of the faces, so a screenshot of a post with small profile pictures is still read as a document

### Face privacy editor
- **Blur**, **Pixelate** or **B&W**, applied in the shape of each face (ML Kit face contour, with an oval fallback) and blended with soft edges instead of a hard box
- Live preview: **tap a face** to include or exclude it, **hold** the photo to compare with the original
- **Undo / Redo** each change, or **Undo all changes** at once
- Location, camera and date details (EXIF/GPS) are **removed** from the saved image
- **Share** the result directly from the app

### Document scanner
- Finds the page corners with OpenCV: edge detection first, then paper-versus-background contrast, then the text area, then the full photo as a last resort
- **Drag the corners** to adjust, with a magnifier for precision
- Perspective correction flattens the page to a straight rectangle
- Looks: **Original**, **Magic Color** (evens out shadows and lighting), **Grayscale**, **B&W**
- **Multi-page scans**: add pages from the camera or gallery, drag to reorder, remove, and give each page its own look
- Saves all pages as **one PDF**, with the **OCR text** of every page to read, search and copy

### Safe editing flow
- Going back from an editor asks first: **Save**, **Retake photo**, **Choose another photo**, **Discard** or **Keep editing**
- Unsaved copies are deleted, and files left over from an interrupted session are cleaned up at startup

### Home and history
- **Smart capture** with camera or gallery, plus **Scan document** and **Protect faces** tools that skip the automatic choice (for example, to scan a document that has a photo on it)
- Recent results with filters (All, Documents, Faces), thumbnails and friendly dates; the list refreshes itself after any save or delete
- Details screen with share and delete

## Architecture

### Clean Architecture layers
```
lib/
├── core/                 # App-wide bindings, logging
├── domain/               # Pure Dart: no Flutter, no plugins
│   ├── entities/         # Face regions, page corners (Quad), filters, effects
│   ├── errors/           # Typed processing errors with user messages
│   └── repositories/     # Repository interfaces
├── data/
│   ├── datasources/      # ML Kit, Hive
│   ├── faces/            # Face masks and effects (OpenCV), background jobs
│   ├── scanner/          # Page detection, perspective warp, scan filters
│   ├── opencv/           # Image read/write helpers (orientation, no EXIF)
│   ├── storage/          # Cleanup of unused files
│   ├── models/           # Storage models
│   └── repositories/     # Repository implementations
└── presentation/
    ├── home/             # Smart capture, tools, filtered history
    ├── processing/       # Analysis, then the right editor
    ├── face_editor/      # Privacy editor with undo/redo
    ├── document_editor/  # Corners, looks and pages of a scan
    ├── result/  history_detail/
    └── common/           # Photo picker and source sheet, leave sheet, sharing
```

### Key decisions
- **GetX** for state, navigation and dependency injection. Services are registered once at startup; each screen's binding only creates its controller
- **Heavy work off the UI thread**: every OpenCV job runs in a background isolate (`Isolate.run`) on plain Dart data, so the UI stays smooth
- **One ML pass**: the photo is analysed once and the same results drive both the classification and the editors
- **Pure domain layer**: geometry and classification rules are plain Dart, so they are tested without a device
- **Previews are cached** by settings, so undo and switching back to an earlier effect are instant
- **Hive** for fast local history storage

## Tests

71 automated tests cover the domain rules (classification, geometry, face shapes), the image processing (page detection, filters, face effects, EXIF removal, multi-page PDF), storage cleanup, and the screens (home filters and live history, tool modes, undo/redo, adding and reordering pages, leaving without saving, retaking a photo).

```bash
flutter test
```

## Tech Stack

| Category             | Technology                                   |
|----------------------|----------------------------------------------|
| Framework            | Flutter 3.41, Dart 3.11                      |
| State management     | GetX 4.7                                     |
| ML                   | Google ML Kit (face detection, text recognition) |
| Image processing     | OpenCV (opencv_dart 2.2)                     |
| PDF generation       | pdf 3.11                                     |
| Local storage        | Hive 2.2                                     |
| Sharing              | share_plus 13                                |

## Getting Started

### Prerequisites
- Flutter 3.41 or newer (Dart 3.10.8 or newer)
- Android device or emulator (ML Kit runs on Android and iOS)

### Installation
1. **Clone the repository**
   ```bash
   git clone https://github.com/abir739/imageflow_flutter.git
   cd imageflow_flutter
   ```
2. **Install dependencies**
   ```bash
   flutter pub get
   ```
3. **Run the app**
   ```bash
   flutter run
   ```

> The first build compiles the OpenCV native libraries and can take a long time (up to half an hour). Later builds are fast.

## How to Use

1. **Add a photo**: on the home screen, use **Smart capture** (Camera or Gallery), or pick a tool: **Scan document** or **Protect faces**
2. **Automatic detection**: with Smart capture, the app opens the right editor for faces or documents
3. **Faces**: choose an effect, tap faces to include or exclude them, undo if needed, then **Save** or **Share**
4. **Documents**: check the page corners, pick a look, tap **Add page** for more pages, then **Save** the PDF and read or copy the extracted text
5. **History**: filter past results, open the details, share, or long-press to delete
