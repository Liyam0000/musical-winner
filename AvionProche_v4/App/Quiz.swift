import SwiftUI
import MapKit

struct Airport: Equatable {
    let code, name: String
    let lat, lon: Double
    var coord: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }
}

let airports: [Airport] = """
LYS,Lyon,45.73,5.08;CDG,Paris CDG,49.01,2.55;ORY,Paris Orly,48.72,2.38;NCE,Nice,43.66,7.21;MRS,Marseille,43.44,5.22;TLS,Toulouse,43.63,1.37;BOD,Bordeaux,44.83,-0.72;NTE,Nantes,47.16,-1.61;LHR,Londres Heathrow,51.47,-0.45;AMS,Amsterdam,52.31,4.76;FRA,Francfort,50.04,8.56;MAD,Madrid,40.49,-3.57;BCN,Barcelone,41.30,2.08;FCO,Rome,41.80,12.25;LIS,Lisbonne,38.77,-9.13;GVA,Genève,46.24,6.11;IST,Istanbul,41.26,28.74;DXB,Dubaï,25.25,55.36;JFK,New York,40.64,-73.78;LAX,Los Angeles,33.94,-118.41;YUL,Montréal,45.47,-73.74;GRU,São Paulo,-23.43,-46.47;JNB,Johannesburg,-26.14,28.25;CMN,Casablanca,33.37,-7.59;HND,Tokyo Haneda,35.55,139.78;SIN,Singapour,1.36,103.99;SYD,Sydney,-33.95,151.18;RUN,La Réunion,-20.89,55.51
""".split(separator: ";").map {
    let f = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    return Airport(code: f[0], name: f[1], lat: Double(f[2])!, lon: Double(f[3])!)
}

struct QuizView: View {
    static let rounds = 10
    @State private var deck = Array(airports.shuffled().prefix(rounds))
    @State private var index = 0
    @State private var score = 0
    @State private var guess: CLLocationCoordinate2D?
    @State private var km = 0
    @State private var camera = MapCameraPosition.automatic
    @AppStorage("record") private var record = 0

    var body: some View {
        let airport = deck[min(index, deck.count - 1)]
        MapReader { map in
            Map(position: $camera) {
                if let guess {
                    Marker("Toi", coordinate: guess).tint(.orange)
                    Marker(airport.name, systemImage: "airplane", coordinate: airport.coord).tint(.green)
                    MapPolyline(coordinates: [guess, airport.coord]).stroke(.white, lineWidth: 2)
                }
            }
            .mapStyle(.imagery)
            .onTapGesture { point in
                guard guess == nil, index < deck.count, let c = map.convert(point, from: .local) else { return }
                let meters = CLLocation(latitude: c.latitude, longitude: c.longitude)
                    .distance(from: CLLocation(latitude: airport.lat, longitude: airport.lon))
                withAnimation(.spring) {
                    guess = c
                    km = Int(meters / 1000)
                    score += max(0, 1000 - km / 2)
                }
            }
        }
        .safeAreaInset(edge: .top) {
            VStack(spacing: 4) {
                if index < deck.count {
                    Text("\(index + 1)/\(deck.count) · \(score) pts").font(.caption)
                    Text(airport.code).font(.system(size: 44, weight: .heavy, design: .rounded))
                    Text(guess == nil ? "Touche la carte" : "\(airport.name) : à \(km) km")
                } else {
                    Text("Score : \(score) pts").font(.title.bold())
                    Text("Record : \(record) pts")
                }
            }
            .padding()
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
            .padding(.horizontal)
        }
        .safeAreaInset(edge: .bottom) {
            if guess != nil || index >= deck.count {
                Button(index >= deck.count ? "Rejouer" : "Suivant") { next() }
                    .buttonStyle(.borderedProminent).controlSize(.large).padding()
            }
        }
        .sensoryFeedback(.impact, trigger: guess != nil)
    }

    private func next() {
        withAnimation(.smooth) {
            if index >= deck.count {
                deck = Array(airports.shuffled().prefix(Self.rounds))
                index = 0; score = 0
            } else {
                index += 1
                if index == deck.count { record = max(record, score) }
            }
            guess = nil
            camera = .automatic
        }
    }
}
