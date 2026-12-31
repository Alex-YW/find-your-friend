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
                    ReadingsTags(gps: session.home, denied: session.denied, issue: session.issue,
                                 width: contentWidth)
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

private struct ReadingsTags: View {
    @ObservedObject var gps: HomeGPS
    let denied: Bool
    let issue: LocalizedStringKey?
    let width: CGFloat
    @Environment(\.locale) private var locale

    var body: some View {
        let readings = gps.readings
        let fix = readings.fix
        // Reserve half the row for coordinates and keep both side tags steady as digits change.
        let gap: CGFloat = 6
        let sideWidth = max(0, width / 4 - gap)
        VStack(spacing: 10) {
            HStack(spacing: gap) {
                tag("GPS accuracy", "location.fill",
                    fix.map { String(format: "±%.0f m", $0.accuracy) } ?? "—")
                    .frame(width: sideWidth)
                    .accessibilityHint(Text(LocalizedStringKey(fix?.quality ?? "")))
                tag("Coordinates", "scope",
                    fix.map { String(format: "%.5f, %.5f", $0.latitude, $0.longitude) } ?? "—")
                tag("Elevation", "mountain.2.fill",
                    readings.elevation.map { String(format: "%.0f m", $0) } ?? "—")
                    .frame(width: sideWidth)
            }
            HStack(spacing: 5) {
                if let fix {
                    Text("Last updated")
                    ReadingNumber(value: fix.time.formatted(
                        Date.FormatStyle(date: .omitted, time: .standard, locale: locale)
                    ))
                    if readings.locationStale {
                        Text("· GPS delayed")
                    } else if readings.elevationStale {
                        Text("· Elevation delayed")
                    }
                } else {
                    Text(denied ? "Location off" : issue ?? "Searching…")
                }
            }
            .font(.caption).foregroundStyle(.secondary)
            .lineLimit(1).minimumScaleFactor(0.75)
            .accessibilityElement(children: .combine)
        }
        .monospacedDigit()
    }

    private func tag(_ title: LocalizedStringKey, _ symbol: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .foregroundStyle(.secondary)
                .frame(width: 14)
                .accessibilityLabel(Text(title))
            ReadingNumber(value: value)
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
        }
        .font(.caption.weight(.medium))
        .padding(.horizontal, 6)
        .frame(minHeight: 36)
        .background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 5, y: 2)
        .accessibilityElement(children: .combine)
    }
}

private struct ReadingNumber: View {
    let value: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(verbatim: value)
            .contentTransition(.numericText())
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: value)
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
