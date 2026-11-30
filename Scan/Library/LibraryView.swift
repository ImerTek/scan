//
//  LibraryView.swift
//  Scan
//

import SwiftData
import SwiftUI

/// The library: every scan, newest first, searchable by title and text.
/// A new scan opens as soon as it's saved.
struct LibraryView: View {

    @Environment(\.modelContext) private var modelContext
    @Environment(\.imageStore) private var imageStore

    @State private var session = ScanSession()
    @State private var path: [Scan] = []
    @State private var searchText = ""
    @State private var isShowingScanner = false

    private var library: ScanLibrary {
        ScanLibrary(context: modelContext, store: imageStore)
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScanList(searchText: searchText, onScan: { isShowingScanner = true })
                .navigationTitle("Scans")
                .searchable(text: $searchText, prompt: "Titles and text")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button("New Scan", systemImage: "doc.viewfinder") {
                            isShowingScanner = true
                        }
                        .disabled(session.isWorking)
                    }
                }
                .navigationDestination(for: Scan.self) { scan in
                    ScanDetailView(scan: scan) {
                        path.removeAll()
                    }
                }
                .overlay {
                    if session.isWorking {
                        ProgressOverlay(state: session.state)
                    }
                }
        }
        .sheet(isPresented: $isShowingScanner) {
            DocumentScannerView { pages in
                guard let pages, !pages.isEmpty else { return }
                Task {
                    if let scan = await session.process(pages, into: library) {
                        path = [scan]
                    }
                }
            }
        }
        .alert(
            "Couldn't Save the Scan",
            isPresented: Binding(
                get: { session.failureMessage != nil },
                set: { if !$0 { session.dismissFailure() } }
            ),
            presenting: session.failureMessage
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
        }
    }
}

/// The scans matching the search, filtered by SwiftData.
private struct ScanList: View {

    @Environment(\.modelContext) private var modelContext
    @Environment(\.imageStore) private var imageStore

    @Query private var scans: [Scan]
    @State private var pendingDeletion: Scan?

    private let searchText: String
    private let onScan: () -> Void

    init(searchText: String, onScan: @escaping () -> Void) {
        self.searchText = searchText
        self.onScan = onScan
        _scans = Query(filter: Scan.matching(searchText), sort: \Scan.createdAt, order: .reverse)
    }

    var body: some View {
        List {
            ForEach(scans) { scan in
                NavigationLink(value: scan) {
                    ScanRow(scan: scan)
                }
                .swipeActions(edge: .trailing) {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        pendingDeletion = scan
                    }
                }
            }
        }
        .overlay {
            if scans.isEmpty {
                if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ContentUnavailableView {
                        Label("No Scans Yet", systemImage: "doc.viewfinder")
                    } description: {
                        Text("Scan a document to make a PDF you can search, select and copy text from.")
                    } actions: {
                        Button("Scan Document", systemImage: "doc.viewfinder", action: onScan)
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)
                    }
                } else {
                    ContentUnavailableView.search(text: searchText)
                }
            }
        }
        .deleteScanConfirmation(for: $pendingDeletion) { scan in
            do {
                try ScanLibrary(context: modelContext, store: imageStore).delete(scan)
            } catch {
                ErrorHandler.shared.log(error, context: "Deleting a scan")
            }
        }
    }
}

/// A scan in the list: its first page, title, date and page count.
private struct ScanRow: View {
    let scan: Scan

    var body: some View {
        HStack(spacing: 12) {
            PageThumbnail(imageID: scan.pages.first?.imageID)
                .frame(width: 44, height: 56)

            VStack(alignment: .leading, spacing: 2) {
                Text(scan.title)
                    .font(.headline)
                    .lineLimit(2)
                Text("\(scan.createdAt, format: .dateTime.day().month().year()) · ^[\(scan.pages.count) page](inflect: true)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Covers the library while a new scan is read and saved.
private struct ProgressOverlay: View {
    let state: ScanSession.State

    var body: some View {
        ProgressView {
            Text(message)
        }
        .padding(24)
        .background(.regularMaterial, in: .rect(cornerRadius: 16))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.15))
        .ignoresSafeArea()
    }

    private var message: String {
        switch state {
        case .reading(let page, let total):
            total == 1 ? "Reading the page…" : "Reading page \(page) of \(total)…"
        case .saving:
            "Saving…"
        case .idle, .failed:
            ""
        }
    }
}

extension View {
    /// Asks before deleting the scan in `scan`, then calls `delete`.
    func deleteScanConfirmation(for scan: Binding<Scan?>, delete: @escaping (Scan) -> Void) -> some View {
        confirmationDialog(
            "Delete this scan?",
            isPresented: Binding(get: { scan.wrappedValue != nil }, set: { if !$0 { scan.wrappedValue = nil } }),
            titleVisibility: .visible,
            presenting: scan.wrappedValue
        ) { pending in
            Button("Delete Scan", role: .destructive) {
                delete(pending)
            }
        } message: { pending in
            Text("“\(pending.title)” and its pages will be removed from this iPhone.")
        }
    }
}

#if DEBUG
#Preview {
    LibraryView()
        .modelContainer(for: Scan.self, inMemory: true)
}
#endif
