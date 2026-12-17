# ImerTek Scan

A free iPhone document scanner that makes searchable PDFs. Pages look exactly like the paper, with
an invisible text layer so you can search, select and copy. No ads, no accounts, no tracking. See
[ImerTek's principles](https://github.com/ImerTek/studio/blob/main/PRINCIPLES.md) and the
[app's page](https://imertek.ca/apps/scan/).

**Status:** the features for version 1.0 are built, and the App Store release is being prepared. It
isn't in the store yet.

## What it does

- Scans one page or many into a single PDF, finding and straightening the edges
- Recognises the text on the iPhone, not in the cloud
- Keeps scans in a library you can search by title or by the words on the page
- Reorders, rotates, crops, deletes and adds pages
- Shares the PDF in colour, greyscale or black and white, at the file size you choose

## Building it

You need Xcode 27.2. The app is for iPhone, iOS 27 or later. Open `Scan.xcodeproj` and run the
`Scan` scheme. The document camera doesn't work in the Simulator, so the app offers sample pages
there instead.

`Packages/ScanCore` is a Foundation-only package with the page geometry, page edits, quality
presets and file naming. Its tests run without a simulator:

```bash
cd Packages/ScanCore && swift test
```

[`docs/PLAN.md`](docs/PLAN.md) has the plan and the reasoning behind it.

## License

MIT. See [LICENSE](LICENSE).
