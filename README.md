# Scan (working name)

An ImerTek app: a free iPhone document scanner that makes searchable PDFs. Pages look exactly like
the paper, with an invisible text layer so you can search, select and copy. No ads, no accounts,
no tracking. See [ImerTek's principles](https://github.com/ImerTek/studio/blob/main/PRINCIPLES.md).

**Status:** early development. So far only `Packages/ScanCore` exists: the Foundation-only
package for the page geometry (where recognised text sits on a page, page rotation) and file
naming. Run its tests with:

```bash
cd Packages/ScanCore && swift test
```

The Xcode app project comes next.

## License

MIT. See [LICENSE](LICENSE).
