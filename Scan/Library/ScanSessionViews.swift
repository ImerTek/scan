//
//  ScanSessionViews.swift
//  Scan
//

import SwiftUI

/// Covers the screen while scanned pages are read and saved.
struct ProgressOverlay: View {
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
    /// Shows why `session` couldn't save its pages, until the message is dismissed.
    func scanFailureAlert(for session: ScanSession) -> some View {
        alert(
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
