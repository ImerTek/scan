//
//  ContentView.swift
//  Scan
//

import SwiftUI

/// Scan, see the pages, share the searchable PDF.
struct ContentView: View {

    @State private var session = ScanSession()
    @State private var isShowingScanner = false
    @State private var isConfirmingNewScan = false
    @State private var viewedPage: ViewedPage?

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Scan")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button("New Scan", systemImage: "doc.viewfinder", action: startNewScan)
                            .disabled(session.isWorking)
                    }
                    #if DEBUG
                    ToolbarItem(placement: .secondaryAction) {
                        Picker("Text Recognition", selection: $session.engine) {
                            ForEach(OCRService.Engine.allCases) { engine in
                                Text(engine.title).tag(engine)
                            }
                        }
                        .disabled(session.isWorking)
                    }
                    #endif
                }
        }
        .sheet(isPresented: $isShowingScanner) {
            DocumentScannerView { pages in
                guard let pages, !pages.isEmpty else { return }
                Task { await session.process(pages) }
            }
        }
        .sheet(item: $viewedPage) { page in
            ImageViewer(image: page.image, title: "Page \(page.number)")
        }
        .confirmationDialog("Start a new scan?", isPresented: $isConfirmingNewScan, titleVisibility: .visible) {
            Button("New Scan", role: .destructive) {
                isShowingScanner = true
            }
        } message: {
            Text("This scan isn't kept. Share it first if you want a copy.")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch session.state {
        case .empty:
            ContentUnavailableView {
                Label("No Scan Yet", systemImage: "doc.viewfinder")
            } description: {
                Text("Scan a document to make a PDF you can search, select and copy text from.")
            } actions: {
                scanButton
            }

        case .reading(let page, let total):
            ProgressView {
                Text(total == 1 ? "Reading the page…" : "Reading page \(page) of \(total)…")
            }

        case .ready(let result):
            ResultView(result: result) { index in
                viewedPage = ViewedPage(number: index + 1, image: result.pages[index])
            }

        case .failed(let message):
            ContentUnavailableView {
                Label("Couldn't Make the PDF", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                scanButton
            }
        }
    }

    private var scanButton: some View {
        Button("Scan Document", systemImage: "doc.viewfinder") {
            isShowingScanner = true
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
    }

    /// Asks first when there is a scan on screen, since a new one replaces it.
    private func startNewScan() {
        if case .ready = session.state {
            isConfirmingNewScan = true
        } else {
            isShowingScanner = true
        }
    }
}

/// A page shown full screen, keyed so `sheet(item:)` presents with its image
/// already in hand.
private struct ViewedPage: Identifiable {
    let number: Int
    let image: UIImage
    var id: Int { number }
}

/// The finished scan: its pages, and the button that shares the PDF.
private struct ResultView: View {
    let result: ScanSession.Result
    let onSelectPage: (Int) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(result.title)
                        .font(.headline)
                    Text("^[\(result.pages.count) page](inflect: true) · Searchable PDF")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 16)], spacing: 16) {
                    ForEach(result.pages.indices, id: \.self) { index in
                        Button {
                            onSelectPage(index)
                        } label: {
                            VStack(spacing: 6) {
                                Image(uiImage: result.pages[index])
                                    .resizable()
                                    .scaledToFit()
                                    .clipShape(.rect(cornerRadius: 6))
                                    .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
                                Text("Page \(index + 1)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Page \(index + 1)")
                        .accessibilityHint("Shows the page full screen")
                        .accessibilityAddTraits(.isButton)
                    }
                }
            }
            .padding()
        }
        .safeAreaInset(edge: .bottom) {
            ShareLink(
                item: result.pdfURL,
                preview: SharePreview(result.title, image: Image(uiImage: result.pages[0]))
            ) {
                Label("Share PDF", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding()
        }
    }
}

#if DEBUG
#Preview {
    ContentView()
}
#endif
