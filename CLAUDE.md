# Scan - Development Guide

**A free iPhone document scanner from ImerTek that makes searchable PDFs**

## Project Overview

Scan photographs paper with VisionKit's document camera and saves each scan as a PDF in which the
page looks exactly like the paper and an invisible OCR text layer makes it searchable, selectable
and copyable. It replaces Adobe Scan for its owner, and is given away free on the App Store.

Studio rules live in [ImerTek/studio](https://github.com/ImerTek/studio). `PRINCIPLES.md` there is
binding: no ads, accounts, tracking or analytics; everything stays on the device and works
offline; one job, no upsells. Anything that would change the App Store privacy label ("Data Not
Collected") or the app's page on imertek.ca needs the owner's decision first.

**Current Status:** version 1.0 released on the App Store (January 2027); see `CHANGELOG.md`. Phase 1 made a searchable PDF from any
number of pages; Phase 2 keeps scans in a library. A SwiftData `Scan` holds the title, date and
ordered pages; each page keeps its image UUID (files in `ImageStorageService`, Application
Support) and its recognised lines, so `ScanPDF` redraws the PDF from the stored pages whenever it's
shared. Search covers titles and text. Text is read with Vision's `RecognizeDocumentsRequest`.
Phase 3 added page editing (reorder, delete, rotate, crop, add pages) and output settings (colour,
greyscale, black and white; Small, Standard and Best), all stored as edits and applied by
`PageRenderer` when a page is drawn, so the stored image stays the original. The `Scan` stores
its settings as raw strings behind computed properties: a stored enum property reverted to its
default on save. `ScanPage` decodes `turn` and `crop` with `decodeIfPresent` so Phase 2 libraries
still open; `LibraryMigrationTests` guards that.
`Packages/ScanCore` holds the page geometry, page edits, quality presets and file naming. The
roadmap is Phase 1 (scan to searchable PDF to share sheet), Phase 2 (library and search), Phase 3
(page editing and quality), Phase 4 (App Store). The plan, with the reasoning behind it, is
[`docs/PLAN.md`](docs/PLAN.md); read it before starting a phase. Phase 4 decisions so far: the
store name is **ImerTek Scan** (the home-screen name stays "Scan"), and the privacy label is "Data
Not Collected". The app icon is `Scan/AppIcon.icon`, an Icon Composer document with SVG layers;
its default, dark and tinted colours are in `icon.json`, so edit it there or in Icon Composer.

## Tech Stack

- **Xcode:** 27.2. The project is in Xcode 27's text format, `Scan.xcodeproj/project.xcproj`,
  not `project.pbxproj`. It is readable and diffable, and safe to edit by hand while Xcode is
  closed. Quit Xcode before editing it or moving files.
- **iOS Target:** 27.0, iPhone only (`TARGETED_DEVICE_FAMILY = 1`). The app is built for its
  owner's phone, so it targets the current iOS: use new APIs freely, with no `#available`
  checks.
- **Swift:** 5.0 language mode, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`,
  `SWIFT_APPROACHABLE_CONCURRENCY = YES`, `MemberImportVisibility` on.
- SwiftUI, SwiftData, VisionKit (`VNDocumentCameraViewController`), Vision OCR, PDF output through
  `UIGraphicsPDFRenderer`.

## ScanCore and its boundary rule

`Packages/ScanCore` is a local Swift package (swift-tools 6.0, iOS 18 / macOS 15) linked to the
Scan target. It holds the logic that can be tested without a simulator: mapping Vision's
normalised, bottom-left text boxes to top-left PDF page points; page rotation; page size; scan
titles and PDF file names; moving the text with a crop or turn, and the crop handles; the quality
presets and the size estimate.

- **ScanCore imports Foundation only.** No SwiftUI, UIKit, SwiftData, Vision, PDFKit or
  CoreGraphics. The app maps framework types to ScanCore's at the edge.
- It builds in Swift 6 language mode and doesn't inherit MainActor. Make its types `Sendable`
  value types, and mark what the app uses `public`.
- It stays at iOS 18 / macOS 15 so its tests run on macOS with `swift test`. Don't raise it to
  match the app.

## Code carried over from GFPriceChecker

Phase 1 copies proven pieces from the archived
[CuWilliams/GFPriceChecker](https://github.com/CuWilliams/GFPriceChecker) (same author, MIT), in
one commit that names the source: `DocumentScannerView` (changed to return every page),
`SubstituteScannerView`, `ScannerImageProvider`, `SampleScanImages`, `OCRService.extractText`,
`ImageViewer` and `ErrorHandler`. Phase 2 copied `ImageStorageService` from the same source
commit (`502ee12`), adapted to one folder of pages that tests can point at a temporary folder.
`ImageViewer` has since been replaced by `PDFPageViewer`, which shows the page as the shared
PDF so its text can be selected in the app.

`scripts/app-store-screenshots.sh` retakes the App Store screenshots. It runs `ScreenshotTests`
(skipped otherwise) against `-sampleLibrary`, a DEBUG-only library of invented documents. The
listing text is `docs/app-store/listing.md`.

UI tests launch the app with `-temporaryLibrary` (DEBUG only), which gives it an in-memory
library and a temporary page folder, so each run starts empty.

Known facts that came with them:
- `VNDocumentCameraViewController` never returns an image in the Simulator, and its `isSupported`
  reports `true` there anyway. Choose the substitute scanner with `targetEnvironment(simulator)`.
- SwiftUI sheets can present before the state they read commits; drive them off a separate
  trigger, or keep that state in a view model.
- `&&` and `||` take autoclosures, so neither side can `await`; nest the `if`s instead.

## Testing

**Claude is authorized to build and run the automated tests in this project.** This overrides the
global "the user runs tests" default. Run them after code changes, and report failures with their
output. The owner still does anything that needs a camera, real paper or a look at the screens.

- **ScanCore:** `cd Packages/ScanCore && swift test` (Swift Testing, no simulator).
- **App:** `xcodebuild test -project Scan.xcodeproj -scheme Scan -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0' -parallel-testing-enabled NO`.
  Keep `OS=`: only the iOS 27.0 runtime can run a 27.0 app, and its iPhones are the 18 Pro, 18 Pro
  Max, 17, 17e and Air. Without `-parallel-testing-enabled NO` xcodebuild clones a second simulator
  and can fail to boot it. Swift Testing prints no "Test case" lines; grep for `"✘|✔|Test run with|TEST (SUCCEEDED|FAILED)|error:"`.
- The UI tests take over two minutes, most of it the template's launch-performance test. For
  routine runs add `-only-testing:ScanTests` and run the full set before a PR. Long runs go in
  the background with a raised timeout.
- Swift Testing, not XCTest. Use in-memory SwiftData containers and keep the `ModelContainer`
  alive while its context is in use.
- Prove a new test can fail: break what it guards, watch it go red, revert.
- In a `List` in edit mode, the red minus control isn't an accessibility element and swiping
  does nothing; UI tests tap the row's leading edge by coordinate (`testEditingPages`).
- The searchable-PDF test builds a PDF from a sample image and checks `PDFDocument.string`
  contains the sample's words.
- The owner does the device testing: real scans, then searching and selecting text in Files and
  Preview.

## Git Workflow

Branch `main`; feature branches `claude/<description>`. Imperative commit messages ending with the
Co-Authored-By line. Clean build with zero warnings before a PR.
