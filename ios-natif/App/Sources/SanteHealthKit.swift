import Foundation
import HealthKit
import AskesisCoeur

/// Apple Santé par HealthKit, en lecture seule : les pas, le poids, la masse grasse et les séances de sport. Les jours sont ceux de
/// l'appareil (minuit à minuit, dans son fuseau).
final class SanteHealthKit: SourceSante, @unchecked Sendable {
    private let magasin = HKHealthStore()

    func disponible() async -> Bool { HKHealthStore.isHealthDataAvailable() }

    /// Tout ce que l'app lit. La distance et le cœur moyen ne servent qu'aux séances.
    private static let types: Set<HKObjectType> = {
        var t: Set<HKObjectType> = [HKQuantityType(.stepCount), HKQuantityType(.bodyMass), HKQuantityType(.bodyFatPercentage), HKObjectType.workoutType(),
                                    HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling), HKQuantityType(.distanceSwimming), HKQuantityType(.heartRate)]
        if #available(iOS 18.0, *) { t.insert(HKQuantityType(.distanceRowing)) }
        return t
    }()

    /// iOS ne montre à la personne que ce qu'elle n'a pas encore vu.
    func demanderAcces() async { try? await magasin.requestAuthorization(toShare: [], read: Self.types) }

    func toutDemande() async -> Bool {
        await withCheckedContinuation { suite in
            magasin.getRequestStatusForAuthorization(toShare: [], read: Self.types) { statut, _ in suite.resume(returning: statut != .shouldRequest) }
        }
    }

    /// Le jour « AAAA-MM-JJ » de cette date, à l'heure de l'appareil.
    private static func jour(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }

    /// L'heure de cette date, de 0 à 24, à l'heure de l'appareil.
    private static func heure(_ date: Date) -> Double {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
    }

    /// Minuit de ce jour, à l'heure de l'appareil.
    private static func debut(_ jour: String) -> Date {
        let p = jour.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return Date() }
        return Calendar.current.date(from: DateComponents(year: p[0], month: p[1], day: p[2])) ?? Date()
    }

    func pas(depuis jour: String) async -> [Sante.Echantillon] {
        let debut = Self.debut(jour), fin = Date()
        return await withCheckedContinuation { suite in
            let requete = HKStatisticsCollectionQuery(quantityType: HKQuantityType(.stepCount),
                                                       quantitySamplePredicate: HKQuery.predicateForSamples(withStart: debut, end: fin),
                                                       options: .cumulativeSum, anchorDate: debut, intervalComponents: DateComponents(day: 1))
            requete.initialResultsHandler = { _, resultats, _ in
                var sortie: [Sante.Echantillon] = []
                resultats?.enumerateStatistics(from: debut, to: fin) { stat, _ in
                    if let somme = stat.sumQuantity() { sortie.append(Sante.Echantillon(jour: Self.jour(stat.startDate), valeur: somme.doubleValue(for: .count()))) }
                }
                suite.resume(returning: sortie)
            }
            magasin.execute(requete)
        }
    }

    func pesees(depuis jour: String, limite: Int) async -> [Sante.Echantillon] {
        await echantillons(HKQuantityType(.bodyMass), unite: .gramUnit(with: .kilo), depuis: jour, limite: limite)
    }

    func masseGrasse(depuis jour: String, limite: Int) async -> [Sante.Echantillon] {
        await echantillons(HKQuantityType(.bodyFatPercentage), unite: .percent(), depuis: jour, limite: limite)
    }

    // MARK: Les séances

    func seances(depuis jour: String) async -> [Sante.Seance] {
        let debut = Self.debut(jour)
        return await withCheckedContinuation { suite in
            let requete = HKSampleQuery(sampleType: HKObjectType.workoutType(), predicate: HKQuery.predicateForSamples(withStart: debut, end: Date()), limit: 300,
                                        sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]) { _, liste, _ in
                suite.resume(returning: (liste as? [HKWorkout] ?? []).compactMap { Self.seance($0) })
            }
            magasin.execute(requete)
        }
    }

    private static func seance(_ w: HKWorkout) -> Sante.Seance? {
        guard let sport = sport(w.workoutActivityType) else { return nil }
        let distance = distance(w.workoutActivityType).flatMap { w.statistics(for: $0)?.sumQuantity() } ?? w.totalDistance
        let coeur = w.statistics(for: HKQuantityType(.heartRate))?.averageQuantity()
        return Sante.Seance(id: w.uuid.uuidString, type: sport.type, note: sport.note, jour: jour(w.startDate), debut: w.startDate.timeIntervalSince1970, minutes: w.duration / 60,
                            km: distance.map { $0.doubleValue(for: .meterUnit(with: .kilo)) }, bpm: coeur.map { $0.doubleValue(for: .count().unitDivided(by: .minute())) })
    }

    /// Le sport de l'app, et le nom exact quand elle n'en a qu'un voisin. La marche est déjà dans les pas, la musculation dans les
    /// séances de l'app.
    private static func sport(_ activite: HKWorkoutActivityType) -> (type: String, note: String)? {
        switch activite {
        case .running: return ("course", "")
        case .cycling: return ("cyclisme", "")
        case .swimming: return ("natation", "")
        case .rowing: return ("rameur", "")
        case .highIntensityIntervalTraining: return ("hiit", "")
        case .soccer: return ("foot", "Football")
        case .basketball: return ("foot", "Basket")
        case .handball: return ("foot", "Handball")
        case .rugby: return ("foot", "Rugby")
        case .volleyball: return ("foot", "Volley")
        case .hockey: return ("foot", "Hockey")
        case .tennis: return ("foot", "Tennis")
        case .badminton: return ("foot", "Badminton")
        case .squash: return ("foot", "Squash")
        default: return nil
        }
    }

    private static func distance(_ activite: HKWorkoutActivityType) -> HKQuantityType? {
        switch activite {
        case .running: return HKQuantityType(.distanceWalkingRunning)
        case .cycling: return HKQuantityType(.distanceCycling)
        case .swimming: return HKQuantityType(.distanceSwimming)
        case .rowing:
            if #available(iOS 18.0, *) { return HKQuantityType(.distanceRowing) }
            return nil
        default: return nil
        }
    }

    /// Les mesures, la plus récente d'abord, chacune avec son heure (la première du matin est gardée pour un jour).
    private func echantillons(_ type: HKQuantityType, unite: HKUnit, depuis jour: String, limite: Int) async -> [Sante.Echantillon] {
        let debut = Self.debut(jour)
        return await withCheckedContinuation { suite in
            let requete = HKSampleQuery(sampleType: type, predicate: HKQuery.predicateForSamples(withStart: debut, end: Date()), limit: limite,
                                        sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]) { _, liste, _ in
                suite.resume(returning: (liste as? [HKQuantitySample] ?? []).map { Sante.Echantillon(jour: Self.jour($0.startDate), valeur: $0.quantity.doubleValue(for: unite), heure: Self.heure($0.startDate)) })
            }
            magasin.execute(requete)
        }
    }
}
