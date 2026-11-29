//
//  SubstituteScannerView.swift
//  Scan
//
//  Created by Claude Code on 2026-09-13.
//  Carried over from GFPriceChecker (MIT), changed to return several pages.
//

import PhotosUI
import SwiftUI

/// Stands in for the document camera wherever it is unavailable.
///
/// `VNDocumentCameraViewController` never returns an image in the Simulator.
/// Every scan starts with the camera, so without this the app cannot be run at
/// all off-device — not for a demo, and not during ordinary development either.
///
/// It offers the same contract as the real scanner: the pages in order, or
/// `nil` for cancelled.
///
/// Two sources, plus a third in DEBUG:
/// - the photo library, which is how a real photo of a page gets in (drag some
///   onto the Simulator window first); each photo picked is one page;
/// - in DEBUG, `SampleScanImages`, drawn on the spot, so the flow can be walked
///   with nothing set up at all;
/// - in DEBUG, `ScannerImageProvider`, which supplies a scan with no UI shown.
struct SubstituteScannerView: View {

    // MARK: - Properties

    /// Matches `DocumentScannerView`: the pages in order, or `nil` if cancelled.
    let completion: ([UIImage]?) -> Void

    // MARK: - Environment

    @Environment(\.dismiss) private var dismiss

    // MARK: - State

    @State private var photoSelection: [PhotosPickerItem] = []
    @State private var isLoadingPhotos = false
    @State private var photoLoadFailed = false

    /// True when `ScannerImageProvider` has a scan waiting, in which case no
    /// picker is drawn — showing one for a frame would land in a recording.
    @State private var isSupplyingProgrammatically: Bool

    /// The queued scan's first page, shown while the sheet is up. A recording
    /// otherwise shows a blank white sheet rising and falling for every scan,
    /// where on a device the viewer would see the camera on the page.
    @State private var suppliedImage: UIImage?

    /// How long the queued page holds once the sheet is up, so a viewer sees
    /// what was scanned before the sheet goes.
    private static let suppliedImageSeconds: Double = 1.0

    init(completion: @escaping ([UIImage]?) -> Void) {
        self.completion = completion
        #if DEBUG
        _isSupplyingProgrammatically = State(initialValue: ScannerImageProvider.hasPendingScans)
        #else
        _isSupplyingProgrammatically = State(initialValue: false)
        #endif
    }

    // MARK: - Body

    var body: some View {
        Group {
            if isSupplyingProgrammatically {
                ZStack {
                    Color.black.ignoresSafeArea()
                    if let suppliedImage {
                        Image(uiImage: suppliedImage)
                            .resizable()
                            .scaledToFit()
                            .padding(24)
                            .accessibilityHidden(true)
                    }
                }
            } else {
                picker
            }
        }
        .task {
            #if DEBUG
            if let supplied = ScannerImageProvider.takeNext() {
                suppliedImage = supplied.first
                try? await Task.sleep(for: .seconds(Self.suppliedImageSeconds))
                finish(with: supplied)
            }
            #endif
        }
    }

    private var picker: some View {
        NavigationStack {
            List {
                Section {
                    Label {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Camera Unavailable")
                                .font(.headline)
                            Text("The document scanner needs a physical device. Use photos or a sample instead.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "camera.metering.unknown")
                            .foregroundStyle(.orange)
                    }
                    .accessibilityElement(children: .combine)
                }

                Section {
                    PhotosPicker(
                        selection: $photoSelection,
                        selectionBehavior: .ordered,
                        matching: .images
                    ) {
                        Label("Choose Photos", systemImage: "photo.on.rectangle")
                    }
                    .accessibilityHint("Opens the photo library to pick images in place of scanned pages")

                    if isLoadingPhotos {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("Loading photos…")
                                .foregroundStyle(.secondary)
                        }
                    }

                    if photoLoadFailed {
                        Label("A photo could not be read. Try others.", systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                } header: {
                    Text("From Your Photos")
                } footer: {
                    Text("Each photo becomes one page, in the order you pick them.")
                }

                #if DEBUG
                Section {
                    ForEach(SampleScanImages.catalog) { sample in
                        Button {
                            finish(with: sample.pages())
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(sample.title)
                                Text(sample.detail)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityHint("Uses this sample in place of a scan")
                    }
                } header: {
                    Text("Sample Scans")
                } footer: {
                    Text("Drawn by the app, and readable by OCR. Debug builds only.")
                }
                #endif
            }
            .navigationTitle("Scan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        finish(with: nil)
                    }
                }
            }
        }
        .onChange(of: photoSelection) { _, selection in
            guard !selection.isEmpty else { return }
            loadPhotos(selection)
        }
    }

    // MARK: - Actions

    /// Dismisses first, then reports, matching how the real scanner's coordinator
    /// orders the two.
    private func finish(with pages: [UIImage]?) {
        dismiss()
        completion(pages)
    }

    private func loadPhotos(_ selection: [PhotosPickerItem]) {
        isLoadingPhotos = true
        photoLoadFailed = false

        Task {
            var pages: [UIImage] = []
            for item in selection {
                let data = try? await item.loadTransferable(type: Data.self)
                guard let data, let image = UIImage(data: data) else {
                    isLoadingPhotos = false
                    photoLoadFailed = true
                    photoSelection = []
                    return
                }
                pages.append(image)
            }

            isLoadingPhotos = false
            finish(with: pages)
        }
    }
}

#if DEBUG
// MARK: - Preview

#Preview {
    SubstituteScannerView { _ in }
}
#endif
