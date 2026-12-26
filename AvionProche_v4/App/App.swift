import SwiftUI
import WidgetKit

@main
struct AvionApp: App {
    var body: some Scene { WindowGroup {
            TabView {
                ContentView().tabItem { Label("Radar", systemImage: "airplane") }
                QuizView().tabItem { Label("Quiz", systemImage: "map") }
            }
        } }
}

struct ContentView: View {
    @State private var result: Result<Plane, Error>?
    @State private var locator = Locator()
    @AppStorage("alerte") private var alerte = false
    var body: some View {
        VStack(spacing: 24) {
            if let result { PlaneView(result: result, card: true) } else { ProgressView() }
            Toggle("Alerte avion à 1 km", isOn: $alerte)
                .onChange(of: alerte, initial: true) { _, on in
                    if on { Radar.shared.start() } else { Radar.shared.stop() }
                }
            Button("Autoriser la position") { locator.askPermission() }
        }
        .padding()
        .task {
            locator.askPermission()
            while !Task.isCancelled {
                result = await PlaneService.load(locator)
                WidgetCenter.shared.reloadAllTimelines()
                try? await Task.sleep(for: .seconds(20))
            }
        }
    }
}
