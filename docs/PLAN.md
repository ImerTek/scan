# Scan: plan

Agreed in November 2026, when GFPriceChecker ended and this app was started. It replaces Adobe Scan
for its owner, whose complaint was constant upselling. The app is free, and it's the first
ImerTek app.

## Decisions

- **Output:** a searchable PDF. Each page is the scanned image, exactly as the paper looked, with
  an invisible OCR text layer on top so the text can be searched, selected and copied. The app
  doesn't rebuild the document as editable Word-style text.
- **Version 1 features:** a library of past scans with search; sharing and saving to Files; page
  editing (reorder, rotate, delete, re-crop, add pages); a size and quality choice.
- **Platform:** iPhone only, iOS 27, native SwiftUI. Free on the App Store, with no ads,
  accounts or in-app purchases.

## The searchable-PDF writer

This is the code that's genuinely new. For each page:
1. Draw the page image across the whole PDF page with `UIGraphicsPDFRenderer`. The page size
   comes from `PageGeometry.pageSize(forImage:paper:)`: the image's longer side is fitted to
   Letter's longer side.
2. Run Vision's `RecognizeDocumentsRequest`. For each recognised line, convert its box from
   Vision's normalised, bottom-left coordinates to the page's top-left points with
   `PageGeometry.pageRect(for:on:)`. A rotated page uses `PageGeometry.rotate`.
3. Draw the line's text with `CGContext.setTextDrawingMode(.invisible)`. Size the font to the
   box's height, and stretch it sideways with `PageGeometry.horizontalScale` so that it fills the
   box's width. That way a text selection highlights the printed words.

Phase 1 tried both Vision requests on real scans: the line-by-line `VNRecognizeTextRequest`, and
`RecognizeDocumentsRequest` (iOS 26), which also understands paragraphs, lists and tables.
`RecognizeDocumentsRequest` gave the better text layer, so it is the only one the app uses.

## Phases

**Phase 1: scan, then a searchable PDF, then share.**
- Copy from [CuWilliams/GFPriceChecker](https://github.com/CuWilliams/GFPriceChecker) in one
  commit that names the source: `Views/CaptureFlow/DocumentScannerView.swift` (change it to
  return every page; today it returns only `imageOfPage(at: 0)`),
  `SubstituteScannerView.swift`, `ScannerImageProvider.swift`, `SampleScanImages.swift`,
  `Services/OCRService.swift` (only `extractText(from:)`; leave the price and receipt code
  behind), `Utilities/ImageViewer.swift`, `Utilities/ErrorHandler.swift`.
  `ImageStorageService` was left for Phase 2, since nothing in Phase 1 stores images.
- Write the PDF writer, and show a share sheet for Files, Mail and AirDrop.
- Remove the template's `Item` model and list.

**Phase 2: library and search.**
- Copy `Services/ImageStorageService.swift` from GFPriceChecker, from the same commit as Phase 1
  (`502ee12`), and name the source in the commit. It stores each page image, and a thumbnail,
  under a UUID.
- A SwiftData `Scan` model: a title (defaults to `ScanNaming.defaultTitle`, editable), the
  created date, ordered pages, and the recognised text for search. Each page keeps its image UUID
  and the lines recognised on it, boxes included, so the PDF's text layer can be redrawn without
  reading the page again. The quality settings join the model in Phase 3, which is the first
  phase to use them.
- A list with thumbnails, search over titles and text, and rename and delete. Deleting a scan
  also deletes its image files.
- The PDF is generated from the stored pages each time it's shared, so an edit never leaves a
  stale file behind. File names come from `ScanNaming.pdfFileName`.

**Phase 3: page editing and quality.**
- Reorder, delete and rotate pages, and add pages by opening the scanner again.
- Re-crop is a manual rectangle crop. VisionKit returns the page already cropped and straightened,
  not the original photo.
- Colour, greyscale, or black and white (Core Image). JPEG presets of Small, Standard and Best,
  with the estimated size shown before sharing. These settings are stored on the `Scan` and
  applied when the PDF is drawn; the stored page stays the high-quality original.
- As built: each page stores its turn and crop. The crop is a normalized rectangle on the
  upright original, applied before the turn. The text layer is moved with the page
  (`PageEdits.lines` in ScanCore), so the page is never read again; a line whose centre falls
  outside the crop is dropped. `PageRenderer` draws every page the user sees, in thumbnails, in
  the page viewer and in the PDF, so what they see is what they share. Black and white uses an
  adaptive threshold against a blurred copy of the page, so a shadowed corner stays white. The
  size estimate builds the PDF from up to three sampled pages and scales up.

**Phase 4: App Store.**
- The icon is the **Lighthouse Page** (chosen by the owner, December 2026): a lighthouse whose tower
  is a page of text and whose lamp sweeps like a scanner's light, for Imer, the fisherman the
  studio is named after. As built: `Scan/AppIcon.icon`, an Icon Composer document.
- The store listing is in `docs/app-store/listing.md`, with the screenshots beside it: one set at
  1320 x 2868 for the large Dynamic Island iPhones and one at 1206 x 2622 for the medium ones,
  which App Store Connect requires.
- Privacy label: "Data Not Collected" (confirmed by the owner,
  December 2026). The app sends nothing anywhere, so the label must stay true of every release.
- The app's page on imertek.ca is live, with the screenshots: edit `src/_data/apps.json` in
  ImerTek/imertek.github.io. It lives at `/apps/scan/`, with `/privacy/` and `/support/` under it,
  for App Store Connect.
- A family TestFlight before submission (December 2026). The owner called it a light test rather
  than a thorough one, and was satisfied with it.
- **Submitted for review** (December 2026): version 1.0, build 1. The answer to App Store
  Connect's encryption question is "none", and to China's AI-generated content question "no".
  App Review asked for more information under Guideline 2.1; the answers, sent with a screen
  recording, are in `docs/app-store/listing.md`.
- **Approved and released** (January 2027). The App Store link,
  https://apps.apple.com/app/id6848790711, is on the app's page on imertek.ca. Each release is
  tagged here (`v1.0`) and described in `CHANGELOG.md`.
- **Store name: ImerTek Scan** (decided December 2026). "Scan" and "ScanTek" are both taken; ScanTek
  is also a lidar company (ScanTek 3D LLC). Reserve the name in App Store Connect when creating
  the app record. The home-screen name stays "Scan".

## Verification

- **Automated:** ScanCore's tests cover the coordinate maths, rotation included. An app test
  builds a PDF from a `SampleScanImages` image, opens it with `PDFKit.PDFDocument`, and checks
  that `.string` contains the words the sample was drawn with. To prove that test can fail, turn
  off the text layer and watch it go red.
- **On the device (owner):** scan a real multi-page letter and a receipt. Open the PDFs in Files
  and Preview, search for a word, select some text, and check that the highlight lines up with
  the print. Compare file sizes at each quality setting.
