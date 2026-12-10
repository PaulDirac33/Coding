//
//  DenunciaPreview.swift
//
//  Anteprima del PDF della denuncia di un'arma (foglio che si apre da «Mostra…» nell'editor dell'arma).
//  Il PDF sta nella cartella «Denunce» accanto a movimenti.csv; qui lo si legge, lo si sostituisce («Cambia file…»)
//  o lo si mostra nel Finder. Un PDF appena scelto si copia nella cartella Denunce solo quando salvi l'arma.
//

import SwiftUI
import UniformTypeIdentifiers
import PDFKit
import AppKit

/// Il PDF a tutto foglio e sotto tre tasti di vetro centrati, come sull'iPhone. «Mostra nel Finder» seleziona il PDF
/// già copiato nella cartella Denunce (non l'originale); «Cambia file» ne sceglie un altro; «Chiudi» chiude l'anteprima.
struct DenunciaPreview: View {
    let savedURL: URL?                       // PDF già copiato nella cartella Denunce
    let onPick: (Data) -> Void               // nuovo PDF scelto con «Cambia file…»: lo tiene il foglio dell'arma
    let onClose: () -> Void

    @State private var document: PDFDocument?
    @State private var isPending: Bool       // il PDF mostrato non è ancora nella cartella Denunce (si copia al Salva)
    @State private var choosing = false
    @State private var message: String? = nil

    init(pendingData: Data?, savedURL: URL?, onPick: @escaping (Data) -> Void, onClose: @escaping () -> Void) {
        self.savedURL = savedURL
        self.onPick = onPick
        self.onClose = onClose
        if let pendingData {
            _document = State(initialValue: PDFDocument(data: pendingData))
            _isPending = State(initialValue: true)
        } else {
            _document = State(initialValue: savedURL.flatMap { PDFDocument(url: $0) })
            _isPending = State(initialValue: false)
        }
    }

    static func isValidPDF(_ data: Data) -> Bool {
        PDFDocument(data: data) != nil
    }

    /// «Mostra nel Finder» serve solo quando il PDF mostrato è già nella cartella Denunce.
    private var revealURL: URL? { isPending ? nil : savedURL }

    var body: some View {
        VStack(spacing: 0) {
            if let document {
                PDFKitView(document: document)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "doc.questionmark")
                        .font(.system(size: 40))
                        .foregroundStyle(Palette.muted)
                    Text("PDF non leggibile")
                        .foregroundStyle(Palette.muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            if message != nil {
                ErrorLine(text: message)
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
            }

            SheetButtonBar {
                SheetPill("Mostra nel Finder", tint: Palette.militaryGreen) {
                    if let revealURL { NSWorkspace.shared.activateFileViewerSelecting([revealURL]) }
                }
                .disabled(revealURL == nil)
                SheetPill("Cambia file", tint: Color.white, textColor: Palette.militaryGreen) {
                    message = nil
                    choosing = true
                }
                SheetPill("Chiudi", tint: Color.black, textColor: Color.white) { onClose() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .frame(minWidth: 620, idealWidth: 700, minHeight: 640, idealHeight: 820)
        .fileImporter(isPresented: $choosing, allowedContentTypes: [UTType.pdf]) { result in
            replace(with: result)
        }
    }

    /// Il nuovo PDF prende il posto di quello mostrato; si copia nella cartella Denunce quando salvi l'arma.
    private func replace(with result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url), let new = PDFDocument(data: data) else {
                message = "Non riesco a leggere quel PDF."
                return
            }
            document = new
            isPending = true
            message = nil
            onPick(data)
        case .failure(let failure):
            message = failure.localizedDescription
        }
    }
}

private struct PDFKitView: NSViewRepresentable {
    let document: PDFDocument

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.backgroundColor = .clear
        view.document = document
        return view
    }

    func updateNSView(_ view: PDFView, context: Context) {
        if view.document !== document { view.document = document }
    }
}
