# Scan (working name)

An ImerTek app: a free iPhone document scanner that makes searchable PDFs. Pages look exactly like
the paper, with an invisible text layer so you can search, select and copy. No ads, no accounts,
no tracking. See [ImerTek's principles](https://github.com/ImerTek/studio/blob/main/PRINCIPLES.md).

**Status:** early development. The Xcode project (`Scan.xcodeproj`, iOS 27, iPhone only) is still
Apple's SwiftUI and SwiftData template. `Packages/ScanCore` is the Foundation-only package for the
page geometry (where recognised text sits on a page, page rotation) and file naming. Run its tests
with:

```bash
cd Packages/ScanCore && swift test
```

## License

MIT. See [LICENSE](LICENSE).
