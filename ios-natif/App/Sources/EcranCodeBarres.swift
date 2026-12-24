import SwiftUI
import Vision
import VisionKit
import AVFoundation
import AskesisCoeur

/// Le code-barres d'un produit : la caméra le lit (ou on le tape), le produit s'affiche — sous notre nom s'il est déjà
/// dans notre base —, on règle la quantité et on l'ajoute au repas. Rien nulle part : la saisie à la main, avec le
/// code, pour que le produit soit reconnu la prochaine fois.
struct EcranCodeBarres: View {
    private enum Champ: Hashable {
        case code, quantite
    }

    let modele: ModeleAjout
    /// Un code tapé dans la recherche de la feuille : cherché tout de suite, sans caméra (`chercherCodeDepuisRecherche`).
    var codeDepart: String? = nil
    /// Passe à la saisie à la main (produit introuvable, fiche sans calories).
    let aLaMain: (Repas.Saisie) -> Void
    /// Un produit vient d'être ajouté au repas.
    let ajoute: () -> Void
    @State private var code = ""
    @State private var cherche = false
    @State private var numero = 0
    @State private var produit: ProduitScanne?
    @State private var quantite = "100"
    @State private var question: String?
    @State private var aCompleter: Repas.Saisie?
    @State private var camera = false
    @FocusState private var champ: Champ?
    @Environment(\.ecranDeDemonstration) private var demonstration

    private var codePropre: String { code.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Ce que vaudra la quantité tapée (100 si rien n'est tapé).
    private func apercu(_ p: ProduitScanne) -> String {
        let tape = Repas.nombreSaisi(quantite), q = tape != 0 ? tape : 100
        return "\(ModeleRepas.nombre(p.kcal100 * q / 100)) kcal pour \(ModeleRepas.nombre(q, decimales: 1))\u{a0}\(p.uniteMontree)"
    }

    var body: some View {
        Form {
            if camera {
                Section {
                    LecteurDeCodes(actif: produit == nil && !cherche && question == nil && aCompleter == nil) { lu in
                        code = lu
                        chercher()
                    }
                    .frame(height: 220)
                    .listRowInsets(EdgeInsets())
                    .accessibilityLabel("Caméra : vise le code-barres du produit")
                } footer: {
                    Text("Vise le code-barres du produit.")
                }
            }
            Section {
                HStack {
                    TextField("ex : 3017620422003", text: $code)
                        .keyboardType(.numberPad)
                        .monospacedDigit()
                        .focused($champ, equals: .code)
                        .accessibilityLabel("Code-barres")
                    Button { chercher() } label: { Text("Chercher").toucherLarge() }
                        .buttonStyle(.borderless)
                        .disabled(codePropre.isEmpty || cherche)
                }
            } header: {
                Text(camera ? "Ou tape le code" : "Code-barres")
            } footer: {
                if cherche {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Recherche du produit…")
                    }
                }
            }
            if let p = produit {
                Section {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.titre)
                        Text(p.provenance).font(.caption).foregroundStyle(Theme.gris)
                    }
                    .accessibilityElement(children: .combine)
                    HStack {
                        Text("Quantité")
                        Spacer()
                        TextField("100", text: $quantite)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 90)
                            .focused($champ, equals: .quantite)
                            .accessibilityLabel("Quantité en \(p.uniteMontree == "ml" ? "millilitres" : "grammes")")
                        Text(p.uniteMontree).foregroundStyle(Theme.gris).frame(width: 28, alignment: .leading)
                    }
                    Button {
                        ajouterAuRepas(p)
                    } label: {
                        Text("Ajouter au repas").fontWeight(.semibold).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(BoutonOlive())
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                } header: {
                    Text("Produit trouvé")
                } footer: {
                    Text(p.sansDonnees ? "Cette fiche n'indique aucune calorie : elle sera à compléter." : apercu(p)).monospacedDigit()
                }
                if camera {
                    Section {
                        Button("Lire un autre code") {
                            produit = nil
                            code = ""
                        }
                    }
                }
            }
            Section {
                Button("Saisir ce produit à la main") { aLaMain(saisie(modele.saisieAvecCode(code))) }
            } footer: {
                Text("Rien ne correspond à ce code-barres ? Note le produit à la main, avec son code : il sera reconnu la prochaine fois.")
            }
        }
        .navigationTitle("Code-barres")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("OK") { champ = nil }.fontWeight(.semibold)
            }
        }
        .alert("Produit introuvable", isPresented: Binding(get: { question != nil }, set: { _ in })) {
            Button("Saisir à la main") {
                question = nil
                aLaMain(saisie(modele.saisieAvecCode(code)))
            }
            Button("Annuler", role: .cancel) { question = nil }
        } message: {
            Text(question ?? "")
        }
        .alert("Fiche incomplète", isPresented: Binding(get: { aCompleter != nil }, set: { _ in })) {
            Button("Compléter à la main") {
                let remplie = aCompleter
                aCompleter = nil
                if let remplie { aLaMain(remplie) }
            }
            Button("Revenir au scanner", role: .cancel) {
                aCompleter = nil
                produit = nil
            }
        } message: {
            Text(RechercheAliments.questionSansCalories)
        }
        .task {
            // Pour les captures : un code déjà tapé, et son produit.
            if demonstration == "code" {
                code = "3033490004743"
                chercher()
                return
            }
            // Le code vient de la recherche : il est déjà là, pas de caméra.
            if let codeDepart {
                code = codeDepart
                chercher()
                return
            }
            camera = await LecteurDeCodes.disponible()
            if !camera { champ = .code }
        }
    }

    /// Une saisie à la main part de 100, comme celle de la feuille d'ajout.
    private func saisie(_ s: Repas.Saisie) -> Repas.Saisie {
        var remplie = s
        if remplie.quantite.isEmpty { remplie.quantite = "100" }
        return remplie
    }

    private func chercher() {
        let lu = codePropre
        guard !lu.isEmpty else { return }
        champ = nil
        produit = nil
        cherche = true
        numero += 1
        let moi = numero
        Task {
            let suite = await modele.chercherCode(lu)
            // Un code lu ensuite a pris le relais.
            guard moi == numero else { return }
            cherche = false
            switch suite {
            case .trouve(let p):
                quantite = "100"
                withAnimation { produit = p }
            case .introuvable(let texte):
                question = texte
            }
        }
    }

    private func ajouterAuRepas(_ p: ProduitScanne) {
        champ = nil
        switch modele.ajouter(p, quantite: quantite) {
        case .ajoute: ajoute()
        case .aCompleter(let remplie): aCompleter = remplie
        }
    }
}

/// La caméra qui lit les codes-barres (EAN-13, EAN-8, UPC-E, Code 128).
struct LecteurDeCodes: UIViewControllerRepresentable {
    /// La caméra lit tant que c'est vrai.
    let actif: Bool
    let lu: (String) -> Void

    /// La caméra peut lire des codes sur cet appareil, et l'accès est accordé (demandé la première fois).
    @MainActor
    static func disponible() async -> Bool {
        guard DataScannerViewController.isSupported else { return false }
        guard await AVCaptureDevice.requestAccess(for: .video) else { return false }
        return DataScannerViewController.isAvailable
    }

    func makeCoordinator() -> Coordinateur { Coordinateur(lu: lu) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let lecteur = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce, .code128])], qualityLevel: .balanced,
                                                recognizesMultipleItems: false, isHighFrameRateTrackingEnabled: false, isHighlightingEnabled: true)
        lecteur.delegate = context.coordinator
        return lecteur
    }

    func updateUIViewController(_ lecteur: DataScannerViewController, context: Context) {
        context.coordinator.lu = lu
        if actif {
            if !lecteur.isScanning { try? lecteur.startScanning() }
        } else if lecteur.isScanning {
            lecteur.stopScanning()
        }
    }

    static func dismantleUIViewController(_ lecteur: DataScannerViewController, coordinator: Coordinateur) {
        lecteur.stopScanning()
    }

    @MainActor
    final class Coordinateur: NSObject, DataScannerViewControllerDelegate {
        var lu: (String) -> Void

        init(lu: @escaping (String) -> Void) { self.lu = lu }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for item in addedItems {
                if case .barcode(let code) = item, let texte = code.payloadStringValue, !texte.isEmpty {
                    lu(texte)
                    return
                }
            }
        }
    }
}
