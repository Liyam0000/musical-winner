import SwiftUI

struct PlaneView: View {
    let result: Result<Plane, Error>
    var card = false
    var body: some View {
        switch result {
        case .failure(let e):
            Text(e.localizedDescription).font(.caption).foregroundStyle(.white)
        case .success(let p):
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Circle().fill(.green).frame(width: 6, height: 6)
                    Text(p.date, style: .time).font(.caption2).foregroundStyle(.green)
                }
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(p.flight).font(.title.bold())
                        Text(p.airline).font(.caption).opacity(0.75)
                        Text(p.name).font(.caption.italic()).opacity(0.75)
                    }
                    .lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 4)
                    if let img = p.photo {
                        Image(uiImage: img).resizable().scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .frame(maxWidth: 140, maxHeight: 70)
                    }
                }
                Spacer(minLength: 4)
                HStack(spacing: 22) {
                    stat(p.altitude.map { "\($0) m" } ?? "–", "ALT")
                    stat(p.speed.map { "\($0) km/h" } ?? "–", "VITESSE")
                    stat(p.distance, "DIST")
                }
            }
            .foregroundStyle(.white)
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: 170)
            .background(card ? Color(white: 0.28) : .clear, in: RoundedRectangle(cornerRadius: 22))
            .padding(card ? 0 : -14)
        }
    }
    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading) {
            Text(value).font(.subheadline.bold())
            Text(label).font(.system(size: 9)).tracking(1.5).opacity(0.55)
        }
    }
}
