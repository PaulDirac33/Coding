//
//  WeaponEditor.swift
//
//  Foglio per creare o modificare un'arma: nome, calibro, matricola, note, foto.
//  Il calibro è incorporato nell'arma e non si cambia se ci sono già movimenti (per un kit di conversione
//  crea un'arma separata). Un'arma con movimenti non si elimina: si archivia.
//

import SwiftUI
import UniformTypeIdentifiers
import PDFKit
import UIKit

struct WeaponEditor: View {
    @EnvironmentObject var store: DataStore
    let onClose: () -> Void
    private func dismiss() { onClose() }

    let original: Weapon?
    private let weaponID: String

    @State private var name: String
    @State private var caliberID: String
    @State private var qualification: WeaponQualification?
    @State private var serial: String
    @State private var notes: String
    @State private var newImage: Data? = nil
    @State private var removeImage = false
    @State private var newLogo: Data? = nil
    @State private var removeLogo = false
    @State private var pickingLogo = false      // il selettore di file è unico: questo dice se sceglie foto o logo
    @State private var choosingImage = false
    @State private var error: String? = nil
    @State private var confirmDelete = false
    @State private var newDenuncia: Data? = nil      // PDF scelto: si copia nella cartella Denunce al Salva
    @State private var pickingDenuncia = false       // il selettore di file è unico: questo dice se sceglie la denuncia
    @State private var showingDenuncia = false
    @State private var sheetHeight: CGFloat = 640

    init(original: Weapon?, onClose: @escaping () -> Void) {
        self.original = original
        self.onClose = onClose
        self.weaponID = original?.id ?? UUID().uuidString
        _name = State(initialValue: original?.name ?? "")
        _caliberID = State(initialValue: original?.caliberID ?? "")
        _qualification = State(initialValue: original?.qualification)
        _serial = State(initialValue: original?.serial ?? "")
        _notes = State(initialValue: original?.notes ?? "")
    }

    private var movementCount: Int {
        original == nil ? 0 : store.movementCount(forWeapon: weaponID)
    }

    private var hasImage: Bool {
        if newImage != nil { return true }
        if removeImage { return false }
        return original?.imageFile != nil
    }
    private var hasLogo: Bool {
        if newLogo != nil { return true }
        if removeLogo { return false }
        return original?.logoFile != nil
    }
    private var hasDenuncia: Bool {
        newDenuncia != nil || original?.denunciaFile != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(original == nil ? "Nuova arma" : "Modifica arma")
                .font(.headline)
                .padding(.top, 22)
                .padding(.bottom, 14)
                .reportHeight()

            ScrollView {
                fields
                    .padding(.horizontal, 16)
                    .reportHeight()
                    // A riposo il primo e l'ultimo blocco stanno fuori dalla sfumatura.
                    .padding(.top, edgeFade)
                    .padding(.bottom, edgeFade)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .mask { edgeFadeMask }
            // L'area che scorre si allarga di edgeFade sopra e sotto, così a riposo il layout non cambia.
            .padding(.top, -edgeFade)
            .padding(.bottom, -edgeFade)

            if error != nil {
                ErrorLine(text: error)
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .reportHeight()
            }

            SheetButtonBar {
                if let w = original {
                    SheetPill(w.isArchived ? "Ripristina" : "Archivia",
                              tint: Palette.desert, textColor: Color.black.opacity(0.75)) { toggleArchived(w) }
                    SheetPill("Elimina", tint: Color.white, textColor: Palette.militaryGreen) { confirmDelete = true }
                }
                SheetPill("Annulla") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                SheetPill("Salva", tint: Palette.militaryGreen) { save() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .onPreferenceChange(SheetHeightKey.self) { sheetHeight = $0 }
        .presentationDetents([.height(min(sheetHeight, 620))])   // sotto il massimo il foglio resta di vetro; il resto scorre dentro
        .onAppear {
            if caliberID.isEmpty { caliberID = store.config.calibers.first?.id ?? "" }
        }
        .fileImporter(isPresented: $choosingImage,
                      allowedContentTypes: pickingDenuncia ? [UTType.pdf] : [UTType.image]) { result in
            if pickingDenuncia {
                importDenuncia(result)
                return
            }
            switch result {
            case .success(let url):
                if pickingLogo {
                    if let png = ImagePicking.png(from: url) {
                        newLogo = png
                        removeLogo = false
                        error = nil
                    } else {
                        error = "Non riesco a leggere quell'immagine."
                    }
                } else if let jpeg = ImagePicking.jpeg(from: url) {
                    newImage = jpeg
                    removeImage = false
                    error = nil
                } else {
                    error = "Non riesco a leggere quell'immagine."
                }
            case .failure(let failure):
                error = failure.localizedDescription
            }
        }
        .confirmationDialog("Eliminare quest'arma?",
                            isPresented: $confirmDelete,
                            titleVisibility: .visible) {
            Button("Elimina", role: .destructive) { remove() }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Si elimina solo se non ha movimenti nel registro; altrimenti archiviala.")
        }
    }
    // MARK: Campi
    /// Altezza della sfumatura ai bordi alto e basso (la stessa delle pagine Armi e Dati).
    private let edgeFade: CGFloat = 16

    /// Opaca al centro, trasparente ai due bordi.
    private var edgeFadeMask: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [Color.clear, Color.black], startPoint: .top, endPoint: .bottom)
                .frame(height: edgeFade)
            Rectangle().fill(Color.black)
            LinearGradient(colors: [Color.black, Color.clear], startPoint: .top, endPoint: .bottom)
                .frame(height: edgeFade)
        }
    }

    private var fields: some View {
        VStack(spacing: 14) {
            photoBlock
            logoBlock
            detailsBlock
        }
    }

    private var photoBlock: some View {
        VStack(spacing: 12) {
            Color.clear
                .aspectRatio(16.0 / 10.0, contentMode: .fit)
                .overlay {
                    WeaponImage(weapon: original, data: newImage, removed: removeImage, maxPixel: 700)
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            mediaButtons(hasImage ? "Cambia foto…" : "Scegli foto…",
                         hasImage ? "Rimuovi foto" : nil,
                         choose: {
                             pickingLogo = false
                             pickingDenuncia = false
                             choosingImage = true
                         },
                         remove: {
                             newImage = nil
                             removeImage = true
                         })
        }
    }

    private var logoBlock: some View {
        VStack(spacing: 12) {
            Text("Logo (compare nel banner di Inserimento)")
                .font(.caption)
                .foregroundStyle(Palette.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 6)
            WeaponLogo(weapon: original, data: newLogo, removed: removeLogo)
                .frame(height: 90)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.06)))
            mediaButtons(hasLogo ? "Cambia logo…" : "Scegli logo…",
                         hasLogo ? "Rimuovi logo" : nil,
                         choose: {
                             pickingLogo = true
                             pickingDenuncia = false
                             choosingImage = true
                         },
                         remove: {
                             newLogo = nil
                             removeLogo = true
                         })
        }
    }

    private var detailsBlock: some View {
        VStack(spacing: 0) {
            fieldRow { TextField("Nome (es. Beretta 92)", text: $name) }
            separator
            fieldRow {
                LabeledContent("Calibro") {
                    CheckPicker(selection: $caliberID,
                                values: (caliberID.isEmpty ? [""] : []) + store.config.calibers.map(\.id),
                                smooth: true,
                                menuTitle: { id in id.isEmpty ? "—" : store.config.caliberLongName(id) }) { id in
                        id.isEmpty ? "—" : store.config.caliberName(id)
                    }
                    .disabled(movementCount > 0)
                }
            }
            if movementCount > 0 {
                Text("Il calibro non si cambia: ci sono già \(movementCount) movimenti con quest'arma. Per un kit di conversione crea un'altra arma.")
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
            }
            separator
            fieldRow {
                LabeledContent("Qualifica") {
                    CheckPicker(selection: $qualification,
                                values: [WeaponQualification?.none] + WeaponQualification.allCases.map { Optional($0) },
                                smooth: true) { q in
                        q?.label ?? "Non indicata"
                    }
                }
            }
            separator
            fieldRow {
                LabeledContent("Matricola") {
                    TextField("Non indicata", text: $serial)
                        .font(.body.monospacedDigit())
                        .multilineTextAlignment(.trailing)
                }
            }
            separator
            fieldRow {
                LabeledContent("Denuncia") {
                    SheetPill(hasDenuncia ? "Mostra" : "Aggiungi",
                              tint: Color.white, textColor: Palette.militaryGreen) {
                        if hasDenuncia {
                            showDenuncia()
                        } else {
                            pickingDenuncia = true
                            choosingImage = true
                        }
                    }
                }
            }
            .sheet(isPresented: $showingDenuncia) {
                DenunciaPreview(pendingData: newDenuncia,
                                savedURL: store.denunciaURL(for: original),
                                onPick: { newDenuncia = $0 },
                                onClose: { showingDenuncia = false })
            }
            separator
            fieldRow {
                TextField("Note", text: $notes, axis: .vertical)
                    .lineLimit(1...3)
                    .padding(.vertical, 12)
            }
        }
        .background(Color.white.opacity(0.07), in: .rect(cornerRadius: 20))
    }

    private func fieldRow<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 16)
            .frame(minHeight: 46)
    }

    private var separator: some View {
        Rectangle()
            .fill(Palette.line)
            .frame(height: 1)
            .padding(.leading, 16)
    }

    /// «Cambia…» e «Rimuovi…»: due pillole di vetro centrate, che si fondono al tocco.
    private func mediaButtons(_ chooseTitle: String, _ removeTitle: String?,
                              choose: @escaping () -> Void, remove: @escaping () -> Void) -> some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                SheetPill(chooseTitle, tint: Color.white, textColor: Palette.militaryGreen, action: choose)
                if let removeTitle {
                    SheetPill(removeTitle, action: remove)
                }
            }
        }
        .focusEffectDisabled()
        .frame(maxWidth: .infinity)
    }
    // MARK: Denuncia

    private func importDenuncia(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url), DenunciaPreview.isValidPDF(data) else {
                error = "Non riesco a leggere quel PDF."
                return
            }
            newDenuncia = data
            error = nil
        case .failure(let failure):
            error = failure.localizedDescription
        }
    }

    private func showDenuncia() {
        if newDenuncia == nil, store.denunciaURL(for: original) == nil {
            error = "Il PDF della denuncia non è nella cartella Denunce."
            return
        }
        showingDenuncia = true
    }

    // MARK: Azioni

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            error = "Dai un nome all'arma."
            return
        }
        guard !caliberID.isEmpty else {
            error = "Scegli il calibro (aggiungilo dalle Impostazioni se manca)."
            return
        }
        var w = original ?? Weapon(id: weaponID, name: trimmedName, caliberID: caliberID)
        w.name = trimmedName
        w.caliberID = caliberID
        w.qualification = qualification
        w.serial = serial.trimmingCharacters(in: .whitespacesAndNewlines)
        w.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        if let failure = store.saveWeapon(w, newImage: newImage, removeImage: removeImage,
                                          newLogo: newLogo, removeLogo: removeLogo,
                                          newDenuncia: newDenuncia) {
            error = failure
        } else {
            dismiss()
        }
    }

    private func toggleArchived(_ w: Weapon) {
        if let failure = store.setArchived(w.id, !w.isArchived) {
            error = failure
        } else {
            dismiss()
        }
    }

    private func remove() {
        if let failure = store.deleteWeapon(weaponID) {
            error = failure
        } else {
            dismiss()
        }
    }
}

// MARK: - Anteprima della denuncia

/// Il PDF a tutto foglio e sotto due tasti di vetro centrati. «Mostra file» apre l'app File sul PDF
/// copiato nella cartella Denunce (non sull'originale); «Chiudi» chiude l'anteprima.
struct DenunciaPreview: View {
    let savedURL: URL?                       // PDF già copiato nella cartella Denunce
    let onPick: (Data) -> Void               // nuovo PDF scelto con «Cambia file»: lo tiene il foglio dell'arma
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

    /// «Mostra file» serve solo quando il PDF mostrato è già nella cartella Denunce.
    private var revealURL: URL? { isPending ? nil : savedURL }

    var body: some View {
        VStack(spacing: 0) {
            if let document {
                PDFKitView(document: document)
            } else {
                ContentUnavailableView("PDF non leggibile", systemImage: "doc.questionmark")
                    .frame(maxHeight: .infinity)
            }

            if message != nil {
                ErrorLine(text: message)
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
            }

            SheetButtonBar {
                SheetPill("Mostra file", tint: Palette.militaryGreen) {
                    if let revealURL { FilesApp.reveal(revealURL) }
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
        .ignoresSafeArea(.container, edges: .bottom)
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

private struct PDFKitView: UIViewRepresentable {
    let document: PDFDocument

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.backgroundColor = .clear
        view.document = document
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        if view.document !== document { view.document = document }
    }
}

/// Apre l'app File sul file indicato.
enum FilesApp {
    @MainActor
    static func reveal(_ url: URL) {
        let link = url.absoluteString.replacingOccurrences(of: "file://", with: "shareddocuments://")
        guard let target = URL(string: link) else { return }
        UIApplication.shared.open(target)
    }
}
