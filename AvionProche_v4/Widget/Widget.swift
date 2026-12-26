import WidgetKit
import SwiftUI
import AppIntents

struct Entry: TimelineEntry {
    let date: Date
    let result: Result<Plane, Error>
}

struct Refresh: AppIntent {
    static var title: LocalizedStringResource = "Actualiser"
    func perform() async throws -> some IntentResult { .result() }
}

struct Provider: TimelineProvider {
    let sample = Entry(date: .now, result: .success(Plane(name: "Airbus A320", airline: "Air France", flight: "AFR123", meters: 8200, altitude: 10500, speed: 830)))
    func placeholder(in context: Context) -> Entry { sample }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(sample) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        Task { @MainActor in
            let result = await PlaneService.load(Locator())
            completion(Timeline(entries: [Entry(date: .now, result: result)],
                                policy: .after(.now.addingTimeInterval(900))))
        }
    }
}

@main
struct AvionWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "avion", provider: Provider()) { e in
            PlaneView(result: e.result)
                .overlay(alignment: .topTrailing) {
                    Button(intent: Refresh()) { Image(systemName: "arrow.clockwise") }
                        .buttonStyle(.plain).foregroundStyle(.white.opacity(0.7))
                }
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [Color(white: 0.38), Color(white: 0.18)], startPoint: .top, endPoint: .bottom)
                }
        }
        .configurationDisplayName("Avion le plus proche")
        .supportedFamilies([.systemMedium])
    }
}
