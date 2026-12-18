import SwiftUI
import Charts

/// Les règles communes des courbes de l'app :
/// - les dates sous l'axe ne se touchent jamais ;
/// - un toucher montre le jour le plus proche et le garde affiché, comme sur l'appli web. Avant, le détail disparaissait
///   dès qu'on levait le doigt.
enum AxeCourbe {
    /// Les rangs dont la date s'écrit sous l'axe : à pas réguliers en partant du dernier (toujours écrit), `auPlus` au plus.
    /// Sur 7 jours : 1er, 3e, 5e et 7e jour, au lieu de deux dates collées à la fin.
    static func reperes(_ n: Int, auPlus nombre: Int) -> [Int] {
        guard n > 0 else { return [] }
        let pas = max(1, Int((Double(n - 1) / Double(max(nombre - 1, 1))).rounded(.up)))
        return Array(stride(from: n - 1, through: 0, by: -pas).reversed())
    }
}

extension View {
    /// Un toucher choisit le jour (ou la séance) le plus proche, compté en rangs de 0 à `nombre - 1`, et le garde affiché ;
    /// toucher le même le cache. Un simple toucher : le défilement de la page n'est pas gêné.
    func toucherUnJour(_ choisi: Binding<Double?>, nombre: Int) -> some View {
        chartOverlay { proxy in
            GeometryReader { g in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .onTapGesture { point in
                        guard nombre > 0, let cadre = proxy.plotFrame,
                              let x = proxy.value(atX: point.x - g[cadre].minX, as: Double.self), x.isFinite else { return }
                        let rang = min(max(Int(x.rounded()), 0), nombre - 1)
                        let deja = choisi.wrappedValue.map { Int($0.rounded()) }
                        withAnimation(.snappy(duration: 0.2)) { choisi.wrappedValue = deja == rang ? nil : Double(rang) }
                    }
            }
        }
    }

    /// Pareil pour un graphique en barres dont l'axe est une catégorie (une semaine, par exemple).
    func toucherUneCategorie(_ choisie: Binding<String?>) -> some View {
        chartOverlay { proxy in
            GeometryReader { g in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .onTapGesture { point in
                        guard let cadre = proxy.plotFrame,
                              let x = proxy.value(atX: point.x - g[cadre].minX, as: String.self) else { return }
                        withAnimation(.snappy(duration: 0.2)) { choisie.wrappedValue = choisie.wrappedValue == x ? nil : x }
                    }
            }
        }
    }
}
