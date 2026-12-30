import SwiftUI

private extension Activity {
    var display: (title: LocalizedStringKey, icon: String, color: Color) {
        switch self {
        case .unknown: return ("Unknown", "questionmark.circle", .gray)
        case .stationary: return ("Stationary", "pause.fill", .orange)
        case .lift(let name):
            if let name { return ("Riding lift · \(name)", "cablecar.fill", .blue) }
            return ("Riding lift", "cablecar.fill", .blue)
        case .skiing(let piste):
            let title: LocalizedStringKey
            switch piste {
            case .onPiste(let name):
                if let name { title = "Skiing · On-piste · \(name)" }
                else { title = "Skiing · On-piste" }
            case .offPiste: title = "Skiing · Off-piste"
            case .uncertain: title = "Skiing · Piste uncertain"
            }
            return (title, "figure.skiing.downhill", .green)
        }
    }
}

struct TrackingView: View {
    @ObservedObject var session: LocationSession
    let resort: Resort
    @State private var confirming = false
    @State private var recenter = 0
    @State private var showKey = false
    private var fix: Fix? { session.tracker.latest }

    var body: some View {
        let status = session.tracker.activity.display
        ZStack {
            TrailMap(resort: resort, fix: fix, color: status.color, recenter: recenter)
                .ignoresSafeArea()
            VStack(spacing: 10) {
                HStack {
                    Button { showKey = true } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "location.north.fill").rotationEffect(.degrees(-120))
                            Text("N")
                            Image(systemName: "info.circle")
                        }
                        .font(.subheadline.bold()).padding(.horizontal, 13).frame(height: 44).panel(radius: 24)
                    }
                    .accessibilityLabel("Map orientation, trail legend and credits")
                    Spacer()
                    Button { confirming = true } label: { control("xmark") }
                        .accessibilityLabel("Exit tracking")
                }
                Spacer()
                HStack(alignment: .bottom) {
                    Text("© OpenStreetMap contributors · OpenSkiMap · OpenSkiStats")
                        .font(.caption2).padding(5).background(.white.opacity(0.9), in: Capsule())
                    Spacer()
                    Button { recenter += 1 } label: { control("location.fill") }
                        .accessibilityLabel("Toggle resort overview and location follow")
                }
                VStack(alignment: .leading, spacing: 11) {
                    HStack {
                        Image(systemName: status.icon).foregroundStyle(status.color)
                            .frame(width: 38, height: 38)
                            .background(status.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 11))
                        Text(session.denied ? "Location off" :
                                (fix == nil ? session.issue ?? "Finding GPS…" : status.title))
                            .font(.title3.bold()).lineLimit(2).minimumScaleFactor(0.8)
                    }
                    Divider()
                    HStack {
                        metric("Speed", fix?.speedText ?? "—", "km/h")
                        Divider().frame(height: 43)
                        metric("Elevation", fix?.elevationText ?? "—", "m").padding(.leading, 10)
                    }
                    Divider()
                    Label {
                        if let fix {
                            Text(verbatim: "\(fix.latitudeText)   \(fix.longitudeText)")
                        } else {
                            Text("No current position")
                        }
                    } icon: { Image(systemName: "mappin") }
                    .font(.subheadline).monospacedDigit().minimumScaleFactor(0.75)
                }
                .padding(17).panel()
            }
            .padding(.horizontal, 17).padding(.vertical, 8)
            .buttonStyle(.plain)
        }
        .alert("End tracking?", isPresented: $confirming) {
            Button("End tracking", role: .destructive) { session.setTracking(false) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Return to the home screen. Your route is not saved.")
        }
        .sheet(isPresented: $showKey) { MapKey().presentationDetents([.medium, .large]) }
    }

    private func control(_ icon: String) -> some View {
        Image(systemName: icon).font(.title3.weight(.medium))
            .frame(width: 50, height: 50).panel(radius: 25)
    }

    private func metric(_ title: LocalizedStringKey, _ value: String, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.title.bold()).monospacedDigit()
                Text(unit).font(.subheadline)
            }.lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct MapKey: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section("Trails") {
                    Label("Novice or easy", systemImage: "minus").foregroundStyle(.green)
                    Label("Intermediate", systemImage: "minus").foregroundStyle(.blue)
                    Label("Advanced", systemImage: "minus").foregroundStyle(.red)
                    Label("Unrated", systemImage: "minus").foregroundStyle(.gray)
                    Label("Lift · dashed line", systemImage: "cablecar.fill")
                }
                Section("Wanlong · 万龙") {
                    Text("On-piste and off-piste are estimates based on distance to mapped runs. The map has no surveyed trail edges and may omit runs.")
                    Text("Southeast is up. Tap the location arrow to switch between following your position and the full map.")
                    Text("Prototype map. Positions and grades are estimates. Follow resort signs for open runs and difficulty.")
                    Link("© OpenStreetMap contributors", destination: URL(string: "https://www.openstreetmap.org/copyright")!)
                    Link("OpenSkiMap", destination: URL(string: "https://openskimap.org")!)
                    Link("OpenSkiStats", destination: URL(string: "https://github.com/dhimmel/openskistats")!)
                    Link("Map data · ODbL 1.0", destination: URL(string: "https://opendatacommons.org/licenses/odbl/1-0/")!)
                }
            }
            .navigationTitle("Map key").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
