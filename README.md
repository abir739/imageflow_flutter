# ImageFlow - Smart Image Processing App

An intelligent Flutter application that automatically detects and processes images using ML Kit. Supports face detection with B&W filtering and document scanning with OCR text extraction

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



## Features

### Core Functionality
- **Automatic Content Detection** - AI-powered classification (Face vs Document)
- **Multi-Face Processing** - Detects and processes multiple faces in a single image
- **Accurate Recognition** - Uses Google ML Kit for reliable detection
- **Document Scanning** - Smart edge detection with perspective correction
- **PDF Generation** - Converts scanned documents to searchable PDFs
- **OCR Text Extraction** - Extracts and displays text from documents with search capability
- **Processing History** - Saves all processed items with thumbnails and metadata

### Smart Processing
- **Dual Face Detectors** - Strict + Relaxed detection for better accuracy
- **Auto Document Cropping** - Detects paper boundaries using color analysis
- **Contrast Enhancement** - Improves document readability automatically
- **Before/After Comparison** - Toggle view for face processing results

## Key Features Explained

### Face Detection & Processing

1. Detect faces using ML Kit (dual detector strategy)
2. Extract face bounding boxes
3. Crop each face region
4. Apply grayscale filter
5. Composite processed faces back to original image
6. Save result with metadata


### Document Scanning

1. Detect text regions using ML Kit OCR
2. Identify document edges via color analysis
3. Crop to detected boundaries
4. Apply perspective correction
5. Enhance contrast for readability
6. Generate PDF with embedded text
7. Extract searchable OCR text

### History & Management

1. Processing History: View all previously processed images
2. Metadata Display: Type, date, file size for each item
3. Quick Actions: Open PDFs, view details, delete items
4. Organized Storage: Automatic file organization (outputs, thumbnails, PDFs)


##  Architecture

### Clean Architecture Layers
```
lib/
├── data/
│   ├── datasources/     # ML Kit & Image Processing
│   ├── models/          # Data Models
│   └── repositories/    # Repository Implementations
├── domain/
│   ├── entities/        # Business Entities
│   └── repositories/    # Repository Interfaces
└── presentation/
    ├── home/           # Home Screen
    ├── capture/        # Image Capture
    ├── processing/     # Processing Screen
    ├── result/         # Result Display
    └── history_detail/ # Detail View
```

### Design Patterns

- **Repository Pattern** - Separation of data sources
- **Dependency Injection** - Using GetX bindings
- **Reactive Programming** - GetX state management
- **SOLID Principles** - Clean, maintainable code


## Tech Stack

| Category             |    Technology               |
|----------------------|-----------------------------|
| Framework            | Flutter 3.10.8              |
| Language             | Dart 3.0+                   |
| State Management     | GetX 4.7.3                  |
| ML & Computer Vision | Google ML Kit               |
| Image Processing     | Image Package 4.5.0         |
| PDF Generation       | PDF 3.11.3                  |
| Local Storage        | Hive 2.2.3                  |
| File Handling        | Path Provider 2.1.2         |

##  Dependencies
```yaml
dependencies:
  # State Management
  get: ^4.7.3
  
  # ML Kit & AI
  google_mlkit_face_detection: ^0.13.2
  google_mlkit_text_recognition: ^0.15.1
  
  # Image Processing
  image: ^4.5.0
  image_picker: ^1.2.1
  
  # Storage
  hive: ^2.2.3
  hive_flutter: ^1.1.0
  path_provider: ^2.1.2
  
  # PDF & Files
  pdf: ^3.11.3
  open_file: ^3.5.11
  
  # Utilities
  intl: ^0.20.2