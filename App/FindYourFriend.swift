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

    private var fix: Fix? { session.tracker.latest }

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
                    Button { session.setTracking(true) } label: {
                        VStack(spacing: 8) {
                            Image(systemName: "play.fill").font(.system(size: diameter * 0.21))
                            Text("Start").font(.title.bold())
                        }
                        .foregroundStyle(.white)
                        .frame(width: diameter, height: diameter)
                        .background(Color(white: 0.14), in: Circle())
                        .overlay {
                            ForEach([12.0, 22.0], id: \.self) { inset in
                                Circle().stroke(Color.gray.opacity(0.24), lineWidth: 0.8).padding(-inset)
                            }
                        }
                        .shadow(color: .black.opacity(0.15), radius: 12, y: 6)
                    }
                    .padding(.vertical, 18)
                    Spacer(minLength: 10)
                    VStack(spacing: 0) {
                        HStack {
                            Image(systemName: "location").frame(width: 22)
                            Text("GPS accuracy")
                            Spacer()
                            if let fix {
                                Image(systemName: "circle.fill").font(.caption2)
                                    .foregroundStyle(fix.accuracy <= 10 ? Color.green : Color.orange)
                                Text(LocalizedStringKey(fix.quality))
                                Text(verbatim: "±\(Int(fix.accuracy.rounded())) m")
                            } else {
                                Text(session.denied ? "Off" : session.issue ?? "Searching…")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 14)
                        Divider()
                        row("Latitude", "scope", fix?.latitudeText ?? "—")
                        Divider()
                        row("Longitude", "scope", fix?.longitudeText ?? "—")
                        Divider()
                        row("Elevation", "mountain.2", fix.map { "\($0.elevationText) m" } ?? "—")
                    }
                    .font(.subheadline).monospacedDigit()
                    .padding(.horizontal, 16).padding(.vertical, 4).panel()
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

    private func row(_ title: LocalizedStringKey, _ symbol: String, _ value: String) -> some View {
        HStack {
            Image(systemName: symbol).frame(width: 22)
            Text(title)
            Spacer()
            Text(value).fontWeight(.medium)
        }
        .padding(.vertical, 13)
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
