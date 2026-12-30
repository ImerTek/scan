# App Store listing: ImerTek Scan

Draft for version 1.0. Each heading is a field in App Store Connect, with Apple's limit.
Primary language: English (Canada).

## Name (30 characters)

ImerTek Scan

## Subtitle (30 characters)

Paper into searchable PDFs

## Promotional text (170 characters)

Scan paper into PDFs you can search, select and copy from. Free, with no ads, no account and no tracking. Your scans stay on your iPhone unless you share them.

## Description (4,000 characters, plain text)

ImerTek Scan turns paper into searchable PDFs.

Point your iPhone at a page. The app finds the edges, straightens the page and cleans it up. The PDF looks just like the paper, with an invisible layer of text on top, so you can search it, select a line and copy it.

SCAN
• Scan one page or many into a single PDF
• Edges are found and straightened for you
• Text is recognised on your iPhone, not in the cloud

FIND
• Keep your scans in a library on your iPhone
• Search by title, or by the words on the page
• Open a page to select and copy its text

FIX
• Reorder, rotate, crop and delete pages
• Add pages to a scan later

SHARE
• Choose colour, greyscale or black and white
• Choose a file size, and see an estimate before you share
• Send the PDF to Files, Mail, Messages or AirDrop

FREE AND PRIVATE
ImerTek Scan is free. There are no ads, subscriptions or in-app purchases, and there's no account to create. It works offline and collects no data. Your scans leave your iPhone only when you share them, or as part of your own device backup.

The source code is public, at github.com/ImerTek/scan.

Text recognition is set up for English, and does best with clear print. Handwriting, faint receipts and creased pages may not be read correctly, so check anything important against the original.

Requires an iPhone with iOS 27 or later.

## Keywords (100 bytes)

scanner,document,ocr,receipt,text,copy,letter,offline,private,page,crop,contract,form,recipe,convert

## What's New

Not asked for on a first version.

## URLs

- Support: https://imertek.ca/apps/scan/support/
- Marketing: https://imertek.ca/apps/scan/
- Privacy policy: https://imertek.ca/apps/scan/privacy/

## Other fields

- Category: Productivity; secondary: Utilities
- Price: free
- Copyright: 2026 Curtis Williams
- App privacy: Data Not Collected
- Sign-in required for review: no

## Notes for App Review

Limit: 4,000 characters. These answer Apple's Guideline 2.1 information request of December 2026.
Sent to Apple, with the screen recording attached, on December 30, 2026.

**1. Screen recording**
Attached. It was recorded on a physical iPhone 13 running iOS 27.2.1, and begins with launching the app. The app has no accounts, no user-generated content shared between users, and no paid content, so those flows do not apply. Personal contact details and unrelated apps have been blurred for privacy; the app itself is otherwise shown as recorded.

**2. Purpose and audience**
ImerTek Scan turns paper documents into searchable PDFs. It is for anyone who wants to keep or send letters, receipts, forms or other printed pages. A photo of a page can't easily be searched or filed. The app straightens each page, recognises its text on the device, and creates a PDF that looks like the original, with text that can be searched, selected and copied. It is free and works offline.

**3. Setup and access**
No login, setup or sample files are needed; any printed page will work.

- Tap Scan Document, or the scan button at the top right of the library, and allow camera access.
- Photograph one or more printed pages and tap Save. The scan opens once its text has been read.
- Tap a page to view it, then press and hold a word to select text.
- Tap Edit to reorder, rotate, crop, delete or add pages.
- Choose a colour and size, then tap Share PDF to export.
- In the library, search by title or by words on the page.

**4. External services**
None. The app uses only Apple frameworks on the device, including VisionKit for scanning, Vision for text recognition, PDFKit for viewing pages and SwiftData for storage. It uses no third-party data provider, authentication service, payment processor or AI service. The developer collects no data. Scans leave the device only when the user shares them, or as part of the user's own device backup.

**5. Regional differences**
The app's features and content are the same in all regions. The interface is in English, and text recognition is configured for English.

**6. Regulated industry or protected material**
Not applicable. The app is a general-purpose document scanner, does not operate in a highly regulated industry, and includes no protected third-party material.

**7. In-App Purchase**
None. The app is free, with no in-app purchases, subscriptions or paid features.

## Screenshots

Two sets of the same five, in order. App Store Connect names the slots by kind of iPhone:

- `screenshots/`, 1320 x 2868, for the large Dynamic Island iPhones (iPhone 18 Pro Max).
- `screenshots-medium/`, 1206 x 2622, for the medium Dynamic Island iPhones (iPhone 18 Pro).
  Apple lists this set as required.

Retake them with `scripts/app-store-screenshots.sh`; the captions are in
`scripts/caption-screenshots.swift`. The documents in them are invented. The camera isn't shown,
because it doesn't run in the Simulator.
