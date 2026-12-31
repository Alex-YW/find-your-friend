import SwiftUI
import Combine
import UIKit

@main
struct FindYourFriend: App {
    var body: some Scene {
        WindowGroup { RootView().preferredColorScheme(.light) }
    }
}

private enum InterfaceLanguage: String {
    case chinese = "zh-Hans"
    case english = "en"
}

private struct RootView: View {
    @AppStorage("interfaceLanguage") private var language: InterfaceLanguage = .chinese
    @StateObject private var session = LocationSession()
    @Environment(\.scenePhase) private var phase
    private let clock = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Group {
            if let resort = session.resort {
                if session.isTracking {
                    TrackingView(session: session, resort: resort)
                } else {
                    HomeView(session: session, language: $language)
                }
            } else {
                ContentUnavailableView("Map unavailable", systemImage: "map",
                    description: Text("The bundled Wanlong map could not be read."))
                    .overlay(alignment: .topLeading) {
                        LanguagePicker(language: $language).padding()
                    }
            }
        }
        .environment(\.locale, Locale(identifier: language.rawValue))
        .onChange(of: phase, initial: true) { _, phase in
            if phase != .inactive { session.setForeground(phase == .active) }
        }
        .onReceive(clock) { _ in session.tick() }
    }
}

extension View {
    func panel(radius: CGFloat = 20) -> some View {
        background(.white, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .shadow(color: .black.opacity(0.11), radius: 9, y: 4)
    }
}

private struct LanguagePicker: View {
    @Binding var language: InterfaceLanguage

    var body: some View {
        Picker("Language", selection: $language) {
            Text(verbatim: "中文").tag(InterfaceLanguage.chinese)
            Text(verbatim: "EN").tag(InterfaceLanguage.english)
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .frame(width: 112, height: 44)
    }
}

private struct HomeView: View {
    @ObservedObject var session: LocationSession
    @Binding var language: InterfaceLanguage
    @State private var choosing = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        GeometryReader { geo in
            let diameter = min(geo.size.width * 0.48, max(130, geo.size.height * 0.26), 218)
            let margin: CGFloat = geo.size.width < 375 ? 12 : 22
            let contentWidth = max(0, min(geo.size.width, 540) - 2 * margin)
            ScrollView {
                VStack(spacing: 24) {
                    HStack(spacing: 12) {
                        LanguagePicker(language: $language)
                        Button { choosing = true } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "mountain.2")
                                Text("Wanlong").font(.headline).lineLimit(1).minimumScaleFactor(0.75)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.down").font(.subheadline)
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .accessibilityHint("Search offline resorts")
                    }
                    .padding(10).panel()
                    Spacer(minLength: 10)
                    StartButton(diameter: diameter) { session.setTracking(true) }
                        .padding(.vertical, 18)
                    GPSSignalButton(gps: session.home, denied: session.denied, issue: session.issue)
                    if session.denied {
                        Button("Enable location in Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                    } else if session.issue != nil {
                        Button("Retry GPS") { session.refresh() }
                    }
                    Spacer(minLength: 10)
                }
                .padding(.top, 16).padding(.bottom, 30)
                .frame(width: contentWidth)
                .frame(minHeight: geo.size.height)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background { Contours().ignoresSafeArea() }
        .buttonStyle(.plain)
        .sheet(isPresented: $choosing) { ResortPicker().presentationDetents([.medium, .large]) }
    }
}

private struct GPSSignalButton: View {
    @ObservedObject var gps: HomeGPS
    let denied: Bool
    let issue: LocalizedStringKey?
    @State private var showingDetails = false

    var body: some View {
        let readings = gps.readings
        Button { showingDetails = true } label: {
            HStack(spacing: 9) {
                SignalBars(signal: readings.signal)
                if let fix = readings.fix {
                    ReadingNumber(Text(verbatim: String(format: "±%.0f m", fix.accuracy)))
                        .frame(minWidth: 46)
                    Divider().frame(height: 15)
                    UpdateAge(timestamp: fix.time)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 56)
                } else {
                    Text(denied ? "Location off" : issue ?? "Searching…")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.subheadline.weight(.medium)).monospacedDigit()
            .lineLimit(1).minimumScaleFactor(0.75)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .panel(radius: 22)
            .contentShape(Capsule())
        }
        .accessibilityHint("Show GPS details")
        .sheet(isPresented: $showingDetails) {
            GPSDetails(gps: gps)
                .presentationDetents([.height(270), .large])
                .presentationDragIndicator(.visible)
        }
    }
}

private struct SignalBars: View {
    let signal: HomeReadings.Signal
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var appearance: (color: Color, label: LocalizedStringKey) {
        switch signal {
        case .good: return (.green, "Good")
        case .fair: return (.orange, "Fair")
        case .poor: return (.red, "Poor")
        case .unavailable: return (.gray, "No current position")
        }
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(1...3, id: \.self) { index in
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(index <= signal.rawValue ? appearance.color : Color.gray.opacity(0.28))
                    .frame(width: 4, height: CGFloat(2 + 5 * index))
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: signal)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("GPS accuracy")
        .accessibilityValue(Text(appearance.label))
    }
}

private struct UpdateAge: View {
    let timestamp: Date

    var body: some View {
        // Only the elapsed time needs a once-per-second redraw.
        TimelineView(.periodic(from: timestamp, by: 1)) { context in
            ReadingNumber(label(for: ReadingAge(since: timestamp, at: context.date)))
        }
    }

    private func label(for age: ReadingAge) -> Text {
        switch age {
        case .seconds(let count): return Text("\(count)s ago")
        case .minutes(let count): return Text("\(count) min ago")
        case .hours(let count): return Text("\(count) h ago")
        }
    }
}

private struct GPSDetails: View {
    @ObservedObject var gps: HomeGPS
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let readings = gps.readings
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    row("Longitude", readings.fix?.longitudeText ?? "—")
                    Divider()
                    row("Latitude", readings.fix?.latitudeText ?? "—")
                    Divider()
                    row("Altitude", readings.elevation.map { String(format: "%.0f m", $0) } ?? "—")
                }
                .padding(.horizontal, 18).padding(.vertical, 4).panel()
                .padding(.horizontal, 20).padding(.top, 12)
                Group {
                    if readings.fix == nil {
                        Text("No current position")
                    } else if readings.locationStale {
                        Text("GPS delayed")
                    } else if readings.elevationStale {
                        Text("Altitude delayed")
                    }
                }
                .font(.caption).foregroundStyle(.secondary).padding(.top, 8)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("GPS details").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    private func row(_ label: LocalizedStringKey, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            ReadingNumber(Text(verbatim: value))
                .fontWeight(.medium).monospacedDigit()
        }
        .font(.subheadline)
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
    }
}

private struct ReadingNumber: View {
    let text: Text
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ text: Text) { self.text = text }

    var body: some View {
        text
            .contentTransition(.numericText())
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: text)
    }
}

private struct StartButton: View {
    let diameter: CGFloat
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Button(action: action) {
            if reduceMotion {
                face
            } else {
                face.phaseAnimator([false, true]) { content, expanded in
                    content.scaleEffect(expanded ? 1.035 : 1)
                } animation: { _ in
                    .easeInOut(duration: 2.2)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var face: some View {
        VStack(spacing: 8) {
            Image(systemName: "play.fill")
                .font(.system(size: diameter * 0.21))
                .accessibilityHidden(true)
            Text("Start").font(.title.bold())
        }
        .foregroundStyle(.white)
        .frame(width: diameter, height: diameter)
        .background { glass }
        .contentShape(Circle())
        .shadow(color: .black.opacity(0.2), radius: 14, y: 7)
        .background {
            ForEach([12.0, 22.0], id: \.self) { inset in
                Circle().stroke(Color.gray.opacity(0.24), lineWidth: 0.8).padding(-inset)
            }
        }
    }

    @ViewBuilder private var glass: some View {
        if reduceTransparency {
            Circle().fill(Color(white: 0.14))
        } else {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                Circle().fill(.clear)
                    .glassEffect(.regular.tint(.black.opacity(0.82)).interactive(), in: Circle())
            } else {
                shadedGlass
            }
            #else
            shadedGlass
            #endif
        }
    }

    private var shadedGlass: some View {
        Circle().fill(.ultraThinMaterial)
            .overlay {
                Circle().fill(LinearGradient(
                    colors: [Color(white: 0.28), Color(white: 0.08), Color(white: 0.16)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )).opacity(0.94)
            }
            .overlay {
                Circle().strokeBorder(LinearGradient(
                    colors: [.white.opacity(0.88), .clear, .white.opacity(0.42)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ), lineWidth: 1.5)
            }
    }
}

private struct ResortPicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                if query.isEmpty || "Wanlong 万龙滑雪场 崇礼 Chongli".localizedCaseInsensitiveContains(query) {
                    Button { dismiss() } label: {
                        HStack {
                            Label("Wanlong · 万龙", systemImage: "mountain.2")
                            Spacer()
                            Image(systemName: "checkmark")
                        }
                    }.tint(.primary)
                } else {
                    ContentUnavailableView("No matching resorts", systemImage: "magnifyingglass")
                }
            }
            .navigationTitle("Offline resorts").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "Resort or region")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
