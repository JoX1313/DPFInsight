import Foundation
import SwiftData

@Model
final class Vehicle {
    @Attribute(.unique) var id: UUID
    var brand: String
    var name: String
    var engine: String
    var created: Date
    init(brand: String, name: String, engine: String) {
        id = UUID()
        created = Date()
        self.brand = brand
        self.name = name
        self.engine = engine
    }
}

enum Endpoint: Hashable, Sendable, Codable {
    case bluetooth(UUID)
    case wifi(host: String, port: UInt16)
}

struct Adapter: Identifiable, Sendable, Codable {
    let id: Endpoint
    let name: String
}

@MainActor protocol AdapterTransport: AnyObject {
    func disconnect()
    func request(_ command: ELMCommand, completion: @escaping (String?) -> Void)
}

enum Reading: Sendable {
    case number(Double)
    case text(String)
}

enum Metric: String, CaseIterable, Identifiable, Sendable {
    case load, calculated, measured, ash, distance, elapsed, duration
    case egrA, egrB, pulse1, pulse2, pulse3, rawDelta, engineType
    case ashLimit, sinceFuel, interrupted
    case inlet, outlet, surface, pressure, highEGR, lowEGR, post1, post2, post3
    case oil, coolant, voltage, rpm, speed, engine, ecu
    var id: String { rawValue }
    var info: (title: LocalizedStringResource, unit: String, detail: LocalizedStringResource, icon: String) {
        switch self {
        case .engineType: return ("Typ silnika / ECU", "", "Nazwa systemu przekazana przez sterownik.", "cpu")
        case .rawDelta: return ("Ciśnienie · 14F5", "RAW", "Wartość surowa. Skala niepotwierdzona.", "gauge.with.dots.needle.50percent")
        case .egrA: return ("EGR A", "%", "Pozycja lub wysterowanie EGR według ECU.", "arrow.triangle.2.circlepath")
        case .egrB: return ("EGR B", "%", "Pozycja lub wysterowanie EGR według ECU.", "arrow.triangle.2.circlepath")
        case .pulse1: return ("Dotrysk 1 · ms", "ms", "Czas impulsu, nie masa paliwa.", "drop")
        case .pulse2: return ("Dotrysk 2 · ms", "ms", "Czas impulsu, nie masa paliwa.", "drop")
        case .pulse3: return ("Dotrysk 3 · ms", "ms", "Czas impulsu, nie masa paliwa.", "drop")
        case .load: return ("Zapełnienie", "%", "Szacunkowe obciążenie filtra sadzą. Nie określa zużycia filtra.", "circle.dashed")
        case .calculated: return ("Sadza obliczona", "g", "Masa sadzy oszacowana przez model pracy silnika w sterowniku.", "scalemass")
        case .measured: return ("Sadza zmierzona", "g", "Drugie oszacowanie na podstawie oporu przepływu i temperatury spalin.", "scalemass.fill")
        case .ash: return ("Masa popiołu", "g", "Niepalne pozostałości gromadzące się w filtrze również po zakończeniu regeneracji.", "square.stack.3d.up")
        case .ashLimit: return ("Limit popiołu", "g", "Limit masy popiołu zapisany w sterowniku.", "scalemass")
        case .sinceFuel: return ("Paliwo od regeneracji", "L", "Paliwo zużyte od ostatniej regeneracji.", "fuelpump")
        case .interrupted: return ("Przerwane regeneracje", "", "Licznik przerwanych regeneracji według sterownika.", "pause.circle")
        case .distance: return ("Od regeneracji", "km", "Dystans od ostatniej zakończonej regeneracji.", "road.lanes")
        case .elapsed: return ("Czas od regeneracji", "min", "Czas pracy silnika od ostatniej zakończonej regeneracji.", "clock")
        case .duration: return ("Czas wypalania", "min", "Czas trwania bieżącej regeneracji. Poza cyklem wskaźnik jest nieaktywny.", "timer")
        case .inlet: return ("Przed filtrem", "°C", "Temperatura spalin na wejściu do filtra DPF.", "thermometer.medium")
        case .outlet: return ("Za filtrem", "°C", "Temperatura spalin na wyjściu z filtra.", "thermometer.medium")
        case .surface: return ("Powierzchnia DPF", "°C", "Temperatura powierzchni filtra według sterownika.", "thermometer.high")
        case .pressure: return ("Różnica ciśnień", "hPa", "Różnica ciśnienia przed i za filtrem. Zależy między innymi od przepływu spalin.", "gauge.with.dots.needle.50percent")
        case .highEGR: return ("EGR wysokiego ciśnienia", "%", "Stopień zamknięcia zaworu recyrkulacji spalin w obiegu wysokiego ciśnienia.", "arrow.triangle.2.circlepath")
        case .lowEGR: return ("EGR niskiego ciśnienia", "%", "Stopień zamknięcia zaworu recyrkulacji spalin w obiegu niskiego ciśnienia.", "arrow.triangle.2.circlepath")
        case .post1: return ("Dotrysk 1", "mg/skok", "Pierwsza dodatkowa dawka paliwa po wtrysku głównym.", "drop")
        case .post2: return ("Dotrysk 2", "mg/skok", "Druga dodatkowa dawka paliwa po wtrysku głównym.", "drop")
        case .post3: return ("Dotrysk 3", "mg/skok", "Trzecia dodatkowa dawka paliwa po wtrysku głównym.", "drop")
        case .oil: return ("Olej silnikowy", "°C", "Temperatura oleju silnikowego.", "oilcan")
        case .coolant: return ("Płyn chłodniczy", "°C", "Temperatura płynu w układzie chłodzenia silnika.", "thermometer.medium")
        case .voltage: return ("Napięcie", "V", "Napięcie instalacji elektrycznej pojazdu.", "bolt")
        case .rpm: return ("Obroty silnika", "obr./min", "Liczba obrotów wału korbowego w ciągu minuty.", "tachometer")
        case .speed: return ("Prędkość", "km/h", "Prędkość pojazdu według sterownika.", "speedometer")
        case .engine: return ("Kod silnika", "", "Tekstowy identyfikator wariantu silnika. Bez jednostki fizycznej.", "engine.combustion")
        case .ecu: return ("Sterownik ECU", "", "Numer części i wersja oprogramowania sterownika silnika. Bez jednostki fizycznej.", "cpu")
        }
    }

    var digits: Int {
        switch self {
        case .pulse1, .pulse2, .pulse3: return 3
        case .calculated, .measured, .post1, .post2, .post3: return 2
        case .voltage, .ash, .ashLimit, .sinceFuel, .duration: return 1
        default: return 0
        }
    }
}
