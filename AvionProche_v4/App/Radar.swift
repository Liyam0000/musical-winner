import CoreLocation
import UserNotifications

@MainActor
final class Radar: NSObject, CLLocationManagerDelegate, UNUserNotificationCenterDelegate {
    static let shared = Radar()
    private let manager = CLLocationManager()
    private var loop: Task<Void, Never>?
    private var seen: [String: Date] = [:]

    func start() {
        guard loop == nil else { return }
        UNUserNotificationCenter.current().delegate = self
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.allowsBackgroundLocationUpdates = true
        manager.pausesLocationUpdatesAutomatically = false
        manager.showsBackgroundLocationIndicator = true
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
        loop = Task {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            while !Task.isCancelled {
                await check()
                try? await Task.sleep(for: .seconds(15))
            }
        }
    }
    func stop() {
        loop?.cancel(); loop = nil
        manager.stopUpdatingLocation()
    }
    private func check() async {
        guard let here = manager.location,
              let p = try? await PlaneService.nearest(to: here, maxMeters: 1000),
              Date().timeIntervalSince(seen[p.flight] ?? .distantPast) > 600 else { return }
        seen[p.flight] = Date()
        let n = UNMutableNotificationContent()
        n.title = "✈️ Avion à \(p.distance)"
        n.body = "\(p.flight) · \(p.airline) · \(p.name)"
        n.sound = .default
        try? await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: p.flight, content: n, trigger: nil))
    }
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) {}
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError e: Error) {}
    nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }
}
