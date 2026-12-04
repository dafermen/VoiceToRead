import Foundation
import Observation
import SwiftUI
import UIKit

enum InterfaceLanguage: String, CaseIterable {
    case english = "en", spanish = "es"
    var name: String { self == .english ? "English" : "Español" }
    var locale: Locale { Locale(identifier: rawValue) }
    var pickerLabel: LocalizedStringKey { self == .english ? "English" : "Spanish · Español" }
}

enum AppAppearance: String, CaseIterable, Equatable, Hashable, Sendable {
    case system, light, dark
}

/// Persist a stable locale; unknown/older preferences retain English as the default.
enum CaptureLanguage: String, CaseIterable, Sendable, Codable {
    case english = "en-US", spanish = "es-ES", french = "fr-FR", korean = "ko-KR", japanese = "ja-JP", chinese = "zh-CN", german = "de-DE", dutch = "nl-NL", russian = "ru-RU", italian = "it-IT", hindi = "hi-IN"
    var name: String {
        switch self { case .english: "English"; case .spanish: "Español"; case .french: "Français"; case .korean: "한국어"; case .japanese: "日本語"; case .chinese: "简体中文"; case .german: "Deutsch"; case .dutch: "Nederlands"; case .russian: "Русский"; case .italian: "Italiano"; case .hindi: "हिन्दी" }
    }
    var pickerLabel: LocalizedStringKey {
        switch self { case .english: "English"; case .spanish: "Spanish · Español"; case .french: "French · Français"; case .korean: "Korean · 한국어"; case .japanese: "Japanese · 日本語"; case .chinese: "Mandarin · 简体中文"; case .german: "German · Deutsch"; case .dutch: "Dutch · Nederlands"; case .russian: "Russian · Русский"; case .italian: "Italian · Italiano"; case .hindi: "Hindi · हिन्दी" }
    }
    /// Participant-facing controls use the language of the person who presses them.
    var speakAction: String {
        switch self {
        case .english: "Speak English"
        case .spanish: "Hablar en español"
        case .french: "Parler français"
        case .korean: "한국어로 말하기"
        case .japanese: "日本語で話す"
        case .chinese: "说普通话"
        case .german: "Deutsch sprechen"
        case .dutch: "Nederlands spreken"
        case .russian: "Говорить по-русски"
        case .italian: "Parlare italiano"
        case .hindi: "हिन्दी में बोलें"
        }
    }
    var finishAction: String {
        switch self {
        case .english: "Finish and translate"
        case .spanish: "Terminar y traducir"
        case .french: "Terminer et traduire"
        case .korean: "말하기를 마치고 번역"
        case .japanese: "終了して翻訳"
        case .chinese: "结束并翻译"
        case .german: "Beenden und übersetzen"
        case .dutch: "Afronden en vertalen"
        case .russian: "Завершить и перевести"
        case .italian: "Termina e traduci"
        case .hindi: "समाप्त करें और अनुवाद करें"
        }
    }
    var code: String { self == .chinese ? "zh-Hans" : String(rawValue.prefix(2)) }
    /// Used only to interpret old English/Spanish data and provide a safe first choice.
    var defaultTarget: Self { self == .english ? .spanish : .english }
    var mode: TranscriptLanguage {
        switch self { case .english: .english; case .spanish: .spanish; case .french: .french; case .korean: .korean; case .japanese: .japanese; case .chinese: .chinese; case .german: .german; case .dutch: .dutch; case .russian: .russian; case .italian: .italian; case .hindi: .hindi }
    }
    var greeting: String {
        switch self { case .english: "Hello"; case .spanish: "Hola"; case .french: "Bonjour"; case .korean: "안녕하세요"; case .japanese: "こんにちは"; case .chinese: "你好"; case .german: "Hallo"; case .dutch: "Hallo"; case .russian: "Здравствуйте"; case .italian: "Ciao"; case .hindi: "नमस्ते" }
    }
}

/// Stable palette IDs are saved instead of platform color objects. Every language owns
/// one color, regardless of whether it is currently the original or the translation.
enum LanguageColor: String, CaseIterable, Sendable {
    case blue, green, purple, orange
    var label: String { rawValue.capitalized }
    var accent: Color {
        switch self { case .blue: .blue; case .green: .green; case .purple: .purple; case .orange: .orange }
    }
    func background(_ scheme: ColorScheme, highContrast: Bool = false) -> Color {
        if highContrast { return scheme == .dark ? .black : .white }
        switch (self, scheme) {
        case (.blue, .dark): return Color(red: 0.08, green: 0.16, blue: 0.24)
        case (.green, .dark): return Color(red: 0.08, green: 0.20, blue: 0.15)
        case (.purple, .dark): return Color(red: 0.20, green: 0.12, blue: 0.26)
        case (.orange, .dark): return Color(red: 0.25, green: 0.15, blue: 0.07)
        case (.blue, _): return Color(red: 0.89, green: 0.95, blue: 1)
        case (.green, _): return Color(red: 0.90, green: 0.97, blue: 0.91)
        case (.purple, _): return Color(red: 0.95, green: 0.90, blue: 0.99)
        case (.orange, _): return Color(red: 1, green: 0.94, blue: 0.85)
        }
    }
}

/// Same pale surface as the language card, with a persistent language label.
/// Disabled controls retain the language color; accessibility still exposes disabled state.
struct LanguageButtonStyle: ButtonStyle {
    let color: LanguageColor
    let highContrast: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let strong = highContrast || contrast == .increased
        configuration.label.padding(.horizontal, 10).padding(.vertical, 8)
            .foregroundStyle(Color.primary)
            .background(color.background(scheme, highContrast: strong), in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(strong ? Color.primary : color.accent.opacity(enabled ? 0.8 : 0.4), lineWidth: strong ? 2 : 1)
                    .accessibilityHidden(true)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(configuration.isPressed ? 0.08 : 0))
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
    }
}

enum ReaderPaper: String, CaseIterable {
    case system, yellow, blue, green, purple
    var label: String {
        switch self { case .system: "System"; case .yellow: "Amarillo claro"; case .blue: "Azul claro"
        case .green: "Verde claro"; case .purple: "Morado claro" }
    }
    var color: Color {
        switch self {
        case .system: Color(uiColor: .systemBackground)
        case .yellow: Color(red: 1, green: 0.97, blue: 0.82)
        case .blue: Color(red: 0.87, green: 0.95, blue: 1)
        case .green: Color(red: 0.89, green: 0.97, blue: 0.87)
        case .purple: Color(red: 0.95, green: 0.89, blue: 0.99)
        }
    }
}

/// One base-size range for sliders, pinch gestures and VoiceOver actions.
/// Dynamic Type still scales this base size to respect the system preference.
enum CaptionTextSize {
    static let range: ClosedRange<Double> = 14...60
    static let defaultValue: Double = 28
    static func clamped(_ value: Double) -> Double {
        guard value.isFinite else { return defaultValue }
        return min(max(value, range.lowerBound), range.upperBound)
    }
}

/// Shared controls keep live captions and saved-session playback in sync.
struct CaptionSizeControl: View {
    @Binding var size: Double
    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text("Text size")
                Spacer()
                Text("\(Int(size)) points").monospacedDigit()
            }
            Slider(value: $size, in: CaptionTextSize.range, step: 2)
                .accessibilityLabel("Caption size")
                .accessibilityValue(Text("\(Int(size)) points"))
        }
    }
}

@MainActor
@Observable
final class AppSettings {
    @ObservationIgnored private let defaults: UserDefaults
    var captionSize: Double { didSet { defaults.set(captionSize, forKey: "captionSize") } }
    var lineSpacing: Double { didSet { defaults.set(lineSpacing, forKey: "lineSpacing") } }
    var boldCaptions: Bool { didSet { defaults.set(boldCaptions, forKey: "boldCaptions") } }
    var highContrast: Bool { didSet { defaults.set(highContrast, forKey: "highContrast") } }
    var keepAwake: Bool { didSet { defaults.set(keepAwake, forKey: "keepAwake") } }
    // Remember choices; audio defaults on only for a fresh installation, never auto-starts.
    var saveAudio: Bool { didSet { defaults.set(saveAudio, forKey: "saveAudio") } }
    /// Opt-in: processing may suppress distant speakers and loudspeaker playback.
    var reduceBackgroundNoise: Bool { didSet { defaults.set(reduceBackgroundNoise, forKey: "reduceBackgroundNoise") } }
    var continueInBackground: Bool { didSet { defaults.set(continueInBackground, forKey: "continueInBackground") } }
    var appearance: AppAppearance { didSet { defaults.set(appearance.rawValue, forKey: "appearance") } }
    var interfaceLanguage: InterfaceLanguage { didSet { defaults.set(interfaceLanguage.rawValue, forKey: "interfaceLanguage") } }
    var captureLanguage: CaptureLanguage {
        didSet {
            defaults.set(captureLanguage.rawValue, forKey: "captureLanguage")
            if translationLanguage == captureLanguage { translationLanguage = captureLanguage.defaultTarget }
        }
    }
    var translationLanguage: CaptureLanguage { didSet { defaults.set(translationLanguage.rawValue, forKey: "translationLanguage") } }
    var readerPaper: ReaderPaper { didSet { defaults.set(readerPaper.rawValue, forKey: "readerPaper") } }
    var ruledPaper: Bool { didSet { defaults.set(ruledPaper, forKey: "ruledPaper") } }
    var conversationHome: Bool { didSet { defaults.set(conversationHome, forKey: "conversationHome") } }
    var englishLearningEnabled: Bool { didSet { defaults.set(englishLearningEnabled, forKey: "englishLearningEnabled") } }
    var simpleMode: Bool { didSet { defaults.set(simpleMode, forKey: "simpleMode") } }
    var showListeningParagraphTimes: Bool { didSet { defaults.set(showListeningParagraphTimes, forKey: "showListeningParagraphTimes") } }
    var showButtonNames: Bool { didSet { defaults.set(showButtonNames, forKey: "showButtonNames") } }
    var pauseHaptics: Bool { didSet { defaults.set(pauseHaptics, forKey: "pauseHaptics") } }
    var focusedReading: Bool { didSet { defaults.set(focusedReading, forKey: "focusedReading") } }
    var preparationSeen: Bool { didSet { defaults.set(preparationSeen, forKey: "preparationSeen") } }
    var englishColor: LanguageColor { didSet { defaults.set(englishColor.rawValue, forKey: "englishLanguageColor") } }
    var spanishColor: LanguageColor { didSet { defaults.set(spanishColor.rawValue, forKey: "spanishLanguageColor") } }
    var frenchColor: LanguageColor { didSet { defaults.set(frenchColor.rawValue, forKey: "frenchLanguageColor") } }
    var koreanColor: LanguageColor { didSet { defaults.set(koreanColor.rawValue, forKey: "koreanLanguageColor") } }
    var japaneseColor: LanguageColor { didSet { defaults.set(japaneseColor.rawValue, forKey: "japaneseLanguageColor") } }
    var chineseColor: LanguageColor { didSet { defaults.set(chineseColor.rawValue, forKey: "chineseLanguageColor") } }
    var germanColor: LanguageColor { didSet { defaults.set(germanColor.rawValue, forKey: "germanLanguageColor") } }
    var dutchColor: LanguageColor { didSet { defaults.set(dutchColor.rawValue, forKey: "dutchLanguageColor") } }
    var russianColor: LanguageColor { didSet { defaults.set(russianColor.rawValue, forKey: "russianLanguageColor") } }
    var italianColor: LanguageColor { didSet { defaults.set(italianColor.rawValue, forKey: "italianLanguageColor") } }
    var hindiColor: LanguageColor { didSet { defaults.set(hindiColor.rawValue, forKey: "hindiLanguageColor") } }
    func color(for language: CaptureLanguage) -> LanguageColor {
        switch language { case .english: englishColor; case .spanish: spanishColor; case .french: frenchColor; case .korean: koreanColor; case .japanese: japaneseColor; case .chinese: chineseColor; case .german: germanColor; case .dutch: dutchColor; case .russian: russianColor; case .italian: italianColor; case .hindi: hindiColor }
    }
    func restoreLanguageColors() { englishColor = .blue; spanishColor = .green; frenchColor = .purple; koreanColor = .orange; japaneseColor = .purple; chineseColor = .orange; germanColor = .purple; dutchColor = .orange; russianColor = .green; italianColor = .green; hindiColor = .orange }
    var transcriptionLanguage: String { captureLanguage.rawValue }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        germanColor = LanguageColor(rawValue: defaults.string(forKey: "germanLanguageColor") ?? "") ?? .purple
        dutchColor = LanguageColor(rawValue: defaults.string(forKey: "dutchLanguageColor") ?? "") ?? .orange
        russianColor = LanguageColor(rawValue: defaults.string(forKey: "russianLanguageColor") ?? "") ?? .green
        italianColor = LanguageColor(rawValue: defaults.string(forKey: "italianLanguageColor") ?? "") ?? .green
        hindiColor = LanguageColor(rawValue: defaults.string(forKey: "hindiLanguageColor") ?? "") ?? .orange

        japaneseColor = LanguageColor(rawValue: defaults.string(forKey: "japaneseLanguageColor") ?? "") ?? .purple
        chineseColor = LanguageColor(rawValue: defaults.string(forKey: "chineseLanguageColor") ?? "") ?? .orange
        frenchColor = LanguageColor(rawValue: defaults.string(forKey: "frenchLanguageColor") ?? "") ?? .purple
        koreanColor = LanguageColor(rawValue: defaults.string(forKey: "koreanLanguageColor") ?? "") ?? .orange
        englishColor = LanguageColor(rawValue: defaults.string(forKey: "englishLanguageColor") ?? "") ?? .blue
        spanishColor = LanguageColor(rawValue: defaults.string(forKey: "spanishLanguageColor") ?? "") ?? .green
        conversationHome = defaults.object(forKey: "conversationHome") as? Bool ?? true
        englishLearningEnabled = defaults.bool(forKey: "englishLearningEnabled")
        simpleMode = defaults.bool(forKey: "simpleMode")
        showListeningParagraphTimes = defaults.bool(forKey: "showListeningParagraphTimes")
        showButtonNames = defaults.object(forKey: "showButtonNames") as? Bool ?? true
        pauseHaptics = defaults.object(forKey: "pauseHaptics") as? Bool ?? true
        focusedReading = defaults.bool(forKey: "focusedReading")
        preparationSeen = defaults.bool(forKey: "preparationSeen")
        interfaceLanguage = InterfaceLanguage(rawValue: defaults.string(forKey: "interfaceLanguage") ?? "") ?? .english
        let initialCapture = CaptureLanguage(rawValue: defaults.string(forKey: "captureLanguage") ?? "") ?? .english
        captureLanguage = initialCapture
        let savedTarget = CaptureLanguage(rawValue: defaults.string(forKey: "translationLanguage") ?? "")
        translationLanguage = savedTarget != initialCapture ? (savedTarget ?? initialCapture.defaultTarget) : initialCapture.defaultTarget
        readerPaper = ReaderPaper(rawValue: defaults.string(forKey: "readerPaper") ?? "") ?? .system
        ruledPaper = defaults.bool(forKey: "ruledPaper")
        let storedSize = defaults.object(forKey: "captionSize") as? Double ?? CaptionTextSize.defaultValue
        captionSize = CaptionTextSize.clamped(storedSize)
        let storedSpacing = defaults.object(forKey: "lineSpacing") as? Double ?? 4
        lineSpacing = min(max(storedSpacing.isFinite ? storedSpacing : 4, 0), 16)
        boldCaptions = defaults.bool(forKey: "boldCaptions")
        highContrast = defaults.bool(forKey: "highContrast")
        keepAwake = defaults.object(forKey: "keepAwake") as? Bool ?? true
        saveAudio = defaults.object(forKey: "saveAudio") as? Bool ?? true
        reduceBackgroundNoise = defaults.bool(forKey: "reduceBackgroundNoise")
        continueInBackground = defaults.bool(forKey: "continueInBackground")
        appearance = AppAppearance(rawValue: defaults.string(forKey: "appearance") ?? "") ?? .system
    }

    /// Call before opening/creating the persistent store. Preserve legacy installations
    /// whose old default was false but which never wrote an explicit preference.
    static func registerAudioDefault(existingInstallation: Bool, defaults: UserDefaults = .standard) {
        if defaults.object(forKey: "saveAudio") == nil {
            defaults.set(!existingInstallation, forKey: "saveAudio")
        }
    }

    var colorScheme: ColorScheme? {
        switch appearance {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}


/// The background provides only paper color. Rules belong to each text layout.
struct ReaderSurface: View {
    let settings: AppSettings
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Group {
            if settings.highContrast { scheme == .dark ? Color.black : Color.white }
            else { settings.readerPaper.color }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct ReaderPaperOptions: View {
    @Bindable var settings: AppSettings
    var body: some View {
        Section("Fondo de lectura") {
            Picker("Color del fondo", selection: $settings.readerPaper) {
                ForEach(ReaderPaper.allCases, id: \.self) { Text(LocalizedStringKey($0.label)).tag($0) }
            }.accessibilityIdentifier("readerPaperPicker")
            Toggle("Renglones de cuaderno", isOn: $settings.ruledPaper)
                .accessibilityIdentifier("ruledPaperToggle")
            Text("Background color applies to the reading area in Converse and Listen. Language cards keep their own colors.")
                .font(.caption).foregroundStyle(.secondary)
            Text("Los colores claros usan texto oscuro. Alto contraste tiene prioridad y oculta los renglones.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}


/// Presentation tokens only. Actions, enabled rules, navigation and storage stay with callers.
enum AppInterface {
    static let controlSize: CGFloat = 48
    static let symbolSize: CGFloat = 21
    static let cornerRadius: CGFloat = 12
    static let controlSpacing: CGFloat = 6
}

/// Fixed geometry prevents state changes from resizing a play/stop or create/record control.
struct AppControlSymbol: View {
    enum Surface: Equatable { case neutral, prominent, stop }
    let symbol: String
    var surface: Surface = .neutral
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(AppSettings.self) private var settings
    var body: some View {
        let strong = settings.highContrast || contrast == .increased
        Image(systemName: symbol)
            .font(.system(size: AppInterface.symbolSize, weight: .semibold))
            .foregroundStyle(surface == .prominent || surface == .stop ? Color.white : (strong ? Color.primary : Color.accentColor))
            .frame(width: AppInterface.controlSize, height: AppInterface.controlSize)
            .background {
                switch surface {
                case .prominent: Circle().fill(Color.blue)
                case .stop: Circle().fill(Color.red)
                case .neutral: Circle().fill(Color.secondary.opacity(0.12))
                }
            }
            .overlay {
                if strong {
                    Circle().strokeBorder(Color.primary.opacity(strong ? 1 : 0.18), lineWidth: strong ? 2 : 1)
                }
            }
            .contentTransition(.identity)
            .fixedSize().accessibilityHidden(true)
    }
}

/// Fullscreen controls share geometry; the existing button keeps its action and accessible name.
struct AppFloatingControlStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        AppFloatingControlBody(configuration: configuration)
    }
}

/// Read main-actor settings in View.body, not the nonisolated ButtonStyle callback.
private struct AppFloatingControlBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(AppSettings.self) private var settings
    var body: some View {
        configuration.label.labelStyle(.iconOnly)
            .font(.system(size: AppInterface.symbolSize, weight: .semibold))
            .frame(width: AppInterface.controlSize, height: AppInterface.controlSize)
            .foregroundStyle(Color.accentColor)
            .background(.regularMaterial, in: Circle())
            .overlay(Circle().strokeBorder(Color.primary.opacity(settings.highContrast || contrast == .increased ? 1 : 0.18), lineWidth: 1))
            .contentShape(Circle())
            .opacity(!enabled ? 0.45 : configuration.isPressed ? 0.8 : 1)
    }
}

/// Visible names are optional; accessible names remain present even in the compact interface.
struct NamedCircleControl: View {
    let title: String
    let symbol: String
    let prominent: Bool
    let names: Bool
    var body: some View {
        VStack(spacing: AppInterface.controlSpacing) {
            AppControlSymbol(symbol: symbol, surface: prominent ? .prominent : .neutral)
            if names { Text(LocalizedStringKey(title)).font(.caption).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("visibleControlName") }
        }.accessibilityElement(children: .ignore).accessibilityLabel(LocalizedStringKey(title))
    }
}
struct AccessibleControlLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        PreferenceControlLabel(configuration: configuration)
    }
}

/// View.body reads observable settings on the main actor; LabelStyle.makeBody itself is not isolated.
private struct PreferenceControlLabel: View {
    @Environment(AppSettings.self) private var settings
    let configuration: LabelStyleConfiguration
    var body: some View {
        if settings.showButtonNames {
            VStack(spacing: 4) {
                configuration.icon.font(.system(size: AppInterface.symbolSize, weight: .semibold))
                configuration.title.font(.caption).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("visibleControlName")
            }
        } else {
            // Native iconOnly retains the original Label title for assistive technologies.
            Label { configuration.title } icon: { configuration.icon }.labelStyle(.iconOnly)
                .font(.system(size: AppInterface.symbolSize, weight: .semibold))
        }
    }
}

/// At accessibility text sizes, allow the whole screen to scroll instead of compressing controls.
struct AccessibilityScrollingContent<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var size
    @ViewBuilder let content: () -> Content
    var body: some View {
        if size.isAccessibilitySize { ScrollView { content() } }
        else { content() }
    }
}

/// Preserve inline labels when names are on; icon-only labels keep their accessible title.
struct InlinePreferenceLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        InlinePreferenceLabel(configuration: configuration)
    }
}
private struct InlinePreferenceLabel: View {
    @Environment(AppSettings.self) private var settings
    let configuration: LabelStyleConfiguration
    var body: some View {
        if settings.showButtonNames {
            Label { configuration.title.accessibilityIdentifier("visibleControlName") } icon: { configuration.icon }
                .labelStyle(.titleAndIcon)
        } else {
            Label { configuration.title } icon: { configuration.icon }.labelStyle(.iconOnly)
        }
    }
}

/// All options entrances use the same symbol size, touch target and optional visible name.
struct AppOptionsLabel: View {
    let title: LocalizedStringKey
    var body: some View {
        Label(title, systemImage: "ellipsis.circle")
            .labelStyle(AccessibleControlLabelStyle())
            .frame(minWidth: AppInterface.controlSize, minHeight: AppInterface.controlSize)
    }
}


struct ReaderFullScreenToggle: View {
    @Binding var active: Bool
    let identifier: String
    var body: some View {
        Button(uiKey(active ? "Exit full screen" : "Full screen"),
               systemImage: active ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right") {
            active.toggle()
        }.buttonStyle(AppFloatingControlStyle()).accessibilityIdentifier(identifier)
    }
}
