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
                    Spacer(minLength: 10)
                    ReadingsPanel(gps: session.home, denied: session.denied, issue: session.issue)
                    if session.denied {
                        Button("Enable location in Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                    } else if session.issue != nil {
                        Button("Retry GPS") { session.refresh() }
                    }
                }
                .padding(.horizontal, 22).padding(.top, 16).padding(.bottom, 30)
                .frame(maxWidth: 540, minHeight: geo.size.height)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background { Contours().ignoresSafeArea() }
        .buttonStyle(.plain)
        .sheet(isPresented: $choosing) { ResortPicker().presentationDetents([.medium, .large]) }
    }
}

private struct ReadingsPanel: View {
    @ObservedObject var gps: HomeGPS
    let denied: Bool
    let issue: LocalizedStringKey?

    var body: some View {
        let readings = gps.readings
        let fix = readings.fix
        VStack(spacing: 0) {
            row("GPS accuracy", "location") {
                if let fix {
                    if readings.locationStale { lastKnown }
                    ReadingNumber(value: String(format: "±%.0f", fix.accuracy))
                        .accessibilityValue(Text(LocalizedStringKey(fix.quality)))
                    Text(verbatim: "m")
                } else {
                    Text(denied ? "Off" : issue ?? "Searching…")
                        .foregroundStyle(.secondary)
                }
            }
            Divider()
            row("Coordinates", "scope") {
                if let fix {
                    HStack(spacing: 10) {
                        ReadingNumber(value: fix.latitudeText)
                        ReadingNumber(value: fix.longitudeText)
                    }
                    .font(.footnote.weight(.medium))
                } else {
                    Text(verbatim: "—")
                }
            }
            Divider()
            row("Elevation", "mountain.2") {
                if readings.elevationStale && !readings.locationStale { lastKnown }
                ReadingNumber(value: readings.elevation?.formatted(.number.precision(.fractionLength(0))) ?? "—")
                Text(verbatim: "m")
            }
        }
        .font(.subheadline).monospacedDigit()
        .padding(.horizontal, 16).padding(.vertical, 4).panel()
    }

    private var lastKnown: some View {
        Text("Last known").font(.caption).foregroundStyle(.secondary)
    }

    private func row<Values: View>(_ title: LocalizedStringKey, _ symbol: String,
                                   @ViewBuilder values: () -> Values) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).frame(width: 20)
            Text(title).layoutPriority(1)
            Spacer(minLength: 0)
            HStack(spacing: 4, content: values).fontWeight(.medium)
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .padding(.vertical, 14)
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
