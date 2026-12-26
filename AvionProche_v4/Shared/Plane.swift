import CoreLocation
import UIKit
import Vision
import CoreImage

struct Plane {
    var name: String
    var airline: String
    var flight: String
    var meters: Double
    var altitude: Int?
    var photo: UIImage?
    var date = Date()
    var speed: Int? = nil
    var distance: String {
        meters < 1000 ? "\(Int(meters)) m" : String(format: "%.1f km", meters / 1000)
    }
}

@MainActor
final class Locator: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<CLLocation?, Never>?
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }
    func askPermission() { manager.requestWhenInUseAuthorization() }
    func current() async -> CLLocation? {
        let status = manager.authorizationStatus
        guard status == .authorizedWhenInUse || status == .authorizedAlways else { return nil }
        if waiting != nil { return manager.location }
        return await withCheckedContinuation { c in
            waiting = c
            manager.requestLocation()
        }
    }
    private func finish(_ l: CLLocation?) { waiting?.resume(returning: l); waiting = nil }
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) {
        Task { @MainActor in finish(l.last) }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError e: Error) {
        Task { @MainActor in finish(manager.location) }
    }
}

enum PlaneError: LocalizedError {
    case noLocation, noPlane
    var errorDescription: String? {
        self == .noLocation ? "Autorise la position" : "Aucun avion trouvé"
    }
}

enum PlaneService {
    static func json(_ url: String) async throws -> [String: Any] {
        guard let u = URL(string: url) else { throw URLError(.badURL) }
        var r = URLRequest(url: u)
        r.timeoutInterval = 10
        let (data, _) = try await URLSession.shared.data(for: r)
        return (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
    }

    static func nearest(to here: CLLocation, maxMeters: Double = .infinity) async throws -> Plane {
        let c = here.coordinate
        let root = try await json("https://api.adsb.lol/v2/lat/\(c.latitude)/lon/\(c.longitude)/dist/100")
        let all = root["ac"] as? [[String: Any]] ?? []
        // Vols commerciaux et cargo en l'air : indicatif type AFR123, pas de militaires
        let found: [([String: Any], Double)] = all.compactMap { a in
            guard let lat = a["lat"] as? Double, let lon = a["lon"] as? Double,
                  a["alt_baro"] is NSNumber,
                  ((a["dbFlags"] as? Int ?? 0) & 1) == 0,
                  let call = (a["flight"] as? String)?.trimmingCharacters(in: .whitespaces),
                  call.range(of: "^[A-Z]{3}[0-9]", options: .regularExpression) != nil,
                  !["A1", "A7", "B1", "B4"].contains(a["category"] as? String ?? "")
            else { return nil }
            return (a, here.distance(from: CLLocation(latitude: lat, longitude: lon)))
        }
        guard let (a, meters) = found.min(by: { $0.1 < $1.1 }), meters <= maxMeters else { throw PlaneError.noPlane }
        let hex = a["hex"] as? String ?? ""
        let call = (a["flight"] as? String ?? "").trimmingCharacters(in: .whitespaces)
        let info = (try? await json("https://api.adsbdb.com/v0/aircraft/\(hex)?callsign=\(call)"))?["response"] as? [String: Any]
        let craft = info?["aircraft"] as? [String: Any]
        let route = info?["flightroute"] as? [String: Any]
        let airline = (route?["airline"] as? [String: Any])?["name"] as? String
        var photo: UIImage?
        if let s = craft?["url_photo_thumbnail"] as? String, let u = URL(string: s),
           let (d, _) = try? await URLSession.shared.data(from: u) {
            photo = UIImage(data: d).map(cutout)
        }
        let model = [craft?["manufacturer"] as? String, craft?["type"] as? String]
            .compactMap { $0 }.joined(separator: " ")
        return Plane(
            name: model.isEmpty ? (a["t"] as? String ?? "Modèle inconnu") : model,
            airline: airline ?? "Compagnie inconnue",
            flight: call, meters: meters,
            altitude: (a["alt_baro"] as? NSNumber).map { Int($0.doubleValue * 0.3048) },
            photo: photo,
            speed: (a["gs"] as? NSNumber).map { Int($0.doubleValue * 1.852) })
    }

    // Détoure l'avion ; garde la photo d'origine si ça échoue
    static func cutout(_ image: UIImage) -> UIImage {
        guard let cg = image.cgImage else { return image }
        let handler = VNImageRequestHandler(cgImage: cg)
        let request = VNGenerateForegroundInstanceMaskRequest()
        guard (try? handler.perform([request])) != nil,
              let mask = request.results?.first,
              let buffer = try? mask.generateMaskedImage(ofInstances: mask.allInstances, from: handler, croppedToInstancesExtent: true)
        else { return image }
        let ci = CIImage(cvPixelBuffer: buffer)
        guard let out = CIContext().createCGImage(ci, from: ci.extent) else { return image }
        return UIImage(cgImage: out)
    }

    @MainActor
    static func load(_ locator: Locator) async -> Result<Plane, Error> {
        guard let here = await locator.current() else { return .failure(PlaneError.noLocation) }
        do { return .success(try await nearest(to: here)) } catch { return .failure(error) }
    }
}
