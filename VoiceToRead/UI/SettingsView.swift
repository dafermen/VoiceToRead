import SwiftUI
import AVFoundation
import UIKit
import SwiftData

@MainActor
struct SettingsView: View {
    @Bindable var settings: AppSettings
    let coordinator: SessionCoordinator

    var body: some View {
        Form {
            Section("Compatibility") {
                Text("Requires iOS 18 or later. Speech recognition and translation also depend on this device and the selected languages.")
                Text("Download language resources while online before using the app offline. Readiness checks never start the microphone.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Home experience") {
                Picker("Home experience", selection: $settings.conversationHome) {
                    Text("Conversation first").tag(true)
                    Text("Previous home").tag(false)
                }.accessibilityIdentifier("homeExperiencePicker")
                    .disabled(coordinator.caption.state.active || coordinator.caption.state.busy)
                Text("You can return to the previous home without deleting your saved sessions.").font(.caption)
            }
            Section("English learning") {
                Toggle("Enable English learning", isOn: $settings.englishLearningEnabled)
                    .accessibilityIdentifier("englishLearningEnabledToggle")
                Text("Shows Training, guided lessons, My practices, Stories, Podcasts, and Verbs and sentences. Hiding them keeps your saved practices and preferences.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Accessibility and ease of use") {
                Toggle("Simple mode", isOn: $settings.simpleMode).disabled(coordinator.caption.state.active || coordinator.caption.state.busy).accessibilityIdentifier("simpleModeToggle")
                Toggle("Show button names", isOn: $settings.showButtonNames).accessibilityIdentifier("buttonNamesToggle")
                Text("Show or hide names on icon buttons in either mode. Language choices, navigation destinations and Save/Cancel keep their text.").font(.caption)
                Toggle("Vibrate when listening pauses", isOn: $settings.pauseHaptics)
                Toggle("Focused reading", isOn: $settings.focusedReading).accessibilityIdentifier("focusedReadingToggle")
                Text("Simple mode keeps essential actions visible. Focused reading shows one paragraph at a time and waits for you to continue.").font(.caption)
            }
            Section("App interface") {
                Picker("Menus and buttons", selection: $settings.interfaceLanguage) {
                    ForEach(InterfaceLanguage.allCases, id: \.self) { Text($0.pickerLabel).tag($0) }
                }.accessibilityIdentifier("interfaceLanguagePicker")
                Text("Changes the app's menus and messages. It does not change speech recognition, recordings or translations.")
                    .font(.caption)
            }
            Section("Playback voice") {
                NavigationLink("Playback voice") { PlaybackVoiceSettingsView(coordinator: coordinator) }
                    .disabled(coordinator.caption.state.active || coordinator.caption.state.busy || coordinator.caption.preparationPending)
                    .accessibilityIdentifier("playbackVoiceSettingsLink")
            }
            Section("Language colors") {
                NavigationLink("Language colors") { LanguageColorsView(settings: settings) }
                    .accessibilityIdentifier("languageColorsLink")
            }
            LanguagePairOptions(model: coordinator.caption, settings: settings)
            Section("Offline preparation") {
                NavigationLink("Check preparation") { OfflineReadinessView(coordinator: coordinator) }
                NavigationLink("Microphone Check") { MicrophoneCheckView() }
                    .disabled(coordinator.caption.state.active || coordinator.caption.state.busy)
            }
            CaptureOptionsView(model: coordinator.caption, settings: settings)
            Section("Listen") {
                Toggle("Show paragraph times", isOn: $settings.showListeningParagraphTimes)
                    .accessibilityIdentifier("listeningParagraphTimesToggle")
                Text("Time from the start of the session audio. Original and translation share the same time.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Personal vocabulary") {
                NavigationLink("Names & translation terms") { PersonalVocabularyView() }
            }
            Section("Captions") {
                CaptionSizeControl(size: $settings.captionSize)
                Toggle("Keep screen awake while listening", isOn: $settings.keepAwake)
                Picker("Appearance", selection: $settings.appearance) {
                    ForEach(AppAppearance.allCases, id: \.self) { appearance in
                        Text(LocalizedStringKey(appearance.rawValue.capitalized)).tag(appearance)
                    }
                }
            }
            ReaderPaperOptions(settings: settings)
            Section("Local sessions") {
                Text("While listening, a recovery draft saves final captions and optional audio on this device. After Stop, choose Save Session to keep it or Discard to delete it. Unfinished drafts appear separately in Sessions after reopening the app.")
                    .font(.caption)
                Text("Saved sessions are excluded from device backup. Export anything you need to keep.")
                    .font(.caption)
            }
            Section("Translation notice") {
                Text("VoiceToRead does not guarantee the accuracy of automatic translations or manual edits. Translations may contain errors, and user edits are not verified by the app. Check important information before relying on it.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Privacy") {
                NavigationLink("Privacy Policy") { PrivacyPolicyView() }
                Text("No accounts, analytics or tracking. Session audio is optional; pronunciation practice records temporary attempts only when you tap its microphone.")
            }
        }
        .navigationTitle(Text(verbatim: InterfaceLocalization.string("Settings", language: settings.interfaceLanguage)))

    }
}

@MainActor
struct OfflineReadinessView: View {
    let coordinator: SessionCoordinator
    @Environment(\.scenePhase) private var phase
    @State private var permission = MicrophonePermission.undetermined
    @State private var storage = StorageReadiness(availableBytes: nil)
    @State private var instructions = false
    @State private var demo = false
    @State private var translationJob: TranslationJob?
    @State private var translationMessage = "Not checked on this visit"
    @Environment(\.dismiss) private var dismiss

    private var ready: Bool {
        permission == .granted && coordinator.caption.readiness == .ready && storage.ready
    }

    var body: some View {
        Form {
            Section {
                Text("Prepare once, then start when you are ready. Permission requests happen only when you choose the corresponding button. Recording never starts here.")
                Button("See a short demonstration") { demo = true }
            }
            Section("Listening languages") {
                LabeledContent("Capture language", value: InterfaceLocalization.string(coordinator.settings.captureLanguage.name, language: coordinator.settings.interfaceLanguage))
                LabeledContent("Translation", value: InterfaceLocalization.string(coordinator.settings.translationLanguage.name, language: coordinator.settings.interfaceLanguage))
                Text("Change the capture language in Settings before starting.").font(.caption)
                ForEach(CaptureLanguage.allCases, id: \.self) { language in
                    LabeledContent(LocalizedStringKey(language.name)) {
                        Text(uiKey(PlaybackVoicePreference.voice(for: language) == nil ? "Voice unavailable" : "Voice available"))
                    }
                }
                Text("If a voice is unavailable, open device Settings → Accessibility → Spoken Content → Voices to download it. Test playback before your meeting.").font(.caption)
                NavigationLink("Microphone Check") { MicrophoneCheckView() }
            }
            Section("Required checks") {
                LabeledContent("Microphone") { Text(uiKey(permission == .granted ? "Ready" : "Permission needed")) }
                LabeledContent("Speech recognition") { Text(LocalizedStringKey(coordinator.caption.readiness.description)) }
                LabeledContent("Local storage") { Text(LocalizedStringKey(storage.description)) }
                LabeledContent("Offline transcription") { Text(uiKey(ready ? "Ready for offline test" : "Not ready")) }
                if permission == .undetermined {
                    Button("Allow Microphone") {
                        Task {
                            _ = await AVAudioApplication.requestRecordPermission()
                            refreshPermission()
                        }
                    }
                } else if permission == .denied {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                }
                if coordinator.caption.readiness == .authorizationRequired {
                    Button("Allow Speech Recognition") {
                        Task { await coordinator.caption.requestSpeechPermission() }
                    }
                    .disabled(coordinator.caption.state.active || coordinator.caption.state.busy)
                } else if coordinator.caption.readiness == .authorizationDenied {
                    Button("Open Speech Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                }
                if coordinator.caption.readiness == .missingAssets {
                    Button("Install Selected Language Model") {
                        Task { await coordinator.caption.installAssets() }
                    }
                    .disabled(coordinator.caption.state.active || coordinator.caption.state.busy)
                    Text("Model installation needs Internet and may require additional storage.")
                }
                Button("Refresh Checks") { Task { await refresh() } }
            }
            Section("Translation preparation") {
                Text(LocalizedStringKey(translationMessage))
                Text("Translation is optional. Captions and recordings work without it. Apple may ask to download the selected languages.").font(.caption)
                Button("Prepare translation") {
                    let source = [ReviewParagraph(id: UUID(), text: coordinator.settings.captureLanguage.greeting)]
                    translationJob = TranslationJob(plan: IncrementalTranslation(source: source, previous: nil, language: coordinator.settings.captureLanguage, targetLanguage: coordinator.settings.translationLanguage))
                    translationMessage = "Preparing translation…"
                }.disabled(translationJob != nil || coordinator.caption.state.active || coordinator.caption.state.busy)
                if translationJob != nil { ProgressView(); Button("Cancel") { translationJob = nil; translationMessage = "Not checked on this visit" } }
            }
            Section {
                Button("Test Offline Mode") { instructions = true }
                Text("Only a real offline test verifies your device. This screen does not detect Airplane Mode.")
                    .font(.caption)
            }
        }
        .navigationTitle("Offline Readiness")
        .toolbar(.visible, for: .navigationBar)
        .background {
            if let job = translationJob {
                TranslationRunner(job: job, progress: { _ in }) { result in
                    guard translationJob?.id == job.id else { return }
                    translationJob = nil
                    switch result {
                    case .success: translationMessage = "Translation test succeeded"
                    case .failure(let error): translationMessage = error.localizedDescription
                    }
                }.id(job.id)
            }
        }
        .sheet(isPresented: $demo) { AccessibilityDemoView() }
        .toolbar { DoneToolbar { coordinator.settings.preparationSeen = true; dismiss() } }
        .onDisappear { translationJob = nil }
        .task { await refresh() }
        .onChange(of: phase) { _, phase in
            if phase == .active { Task { await refresh() } }
        }
        .sheet(isPresented: $instructions) {
            NavigationStack {
                List {
                    Text("1. While online, allow microphone and speech access as requested. Resolve the readiness checks. If recognition is unavailable, prepare Dictation for the selected language in device Settings. Install a model here only if that option is offered.")
                    Text("2. Enable Airplane Mode in Control Center or Settings, and turn Wi-Fi off.")
                    Text("3. Return to Captions, tap Start Listening, and speak a full sentence in your selected language.")
                    Text("4. Verify live and final captions appear; tap Stop and check the saved session.")
                    Text("5. Repeat before attending a conference. If a check fails, prepare the device while online.")
                }
                .navigationTitle("Test Offline Mode")
               .toolbar { DoneToolbar { instructions = false } }
            }
        }
    }

    private func refreshPermission() {
        switch AVAudioApplication.shared.recordPermission {
        case .granted: permission = .granted
        case .denied: permission = .denied
        case .undetermined: permission = .undetermined
        @unknown default: permission = .unavailable
        }
    }

    private func refresh() async {
        refreshPermission()
        storage = StorageReadiness.check(at: coordinator.repository.storageURL)
        await coordinator.caption.checkReadiness()
    }
}


struct PersonalVocabularyView: View {
    @AppStorage(PersonalVocabulary.key) private var saved = ""
    @State private var draft = ""
    @State private var applied = false
    var body: some View {
        Form {
            Section {
                Text("One short name or term per line. Use English = español. Preferred translations apply only between English and Spanish.")
                Text("VoiceToRead\nmeeting = reunión\nOpenAI").font(.callout.monospaced()).foregroundStyle(.secondary)
                TextEditor(text: $draft).frame(minHeight: 200).autocorrectionDisabled()
                    .accessibilityLabel("Personal vocabulary").accessibilityIdentifier("vocabularyEditor")
                Text("\(PersonalVocabulary.terms(draft).count)/100 valid terms. Duplicate or empty terms and overlong entries are ignored.").font(.caption)
                Button(uiKey(applied ? "Saved" : "Save vocabulary")) {
                    saved = PersonalVocabulary.terms(draft).map { $0.source + " = " + $0.target }.joined(separator: "\n")
                    draft = saved; applied = true
                }.accessibilityIdentifier("saveVocabularyButton")
            } footer: {
                Text("Stored on this device. Recognition hints apply on the next recognition start. New translations use your preferred terms; saved translations stay unchanged until you replace them. Review grammar around translated terms.")
            }
        }
        .navigationTitle("Personal vocabulary")
        .onAppear { draft = saved }
        .onChange(of: draft) { _, _ in applied = draft == saved }
    }
}

/// The demonstration uses fixed text, never a microphone or stored user material.
struct AccessibilityDemoView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var step = 0
    private let steps = ["Tap the microphone when you are ready. Words will appear as the person speaks.",
                         "Pause stops listening temporarily. Resume continues only when you choose it.",
                         "Stop finishes the recording and starts translation. Save keeps it; Discard permanently removes this draft.",
                         "In Audio & subtitles, choose what to hear and what to read. Previous and Next select silently; Play starts the selected paragraph."]
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("Demonstration · no recording").font(.headline)
                    Text("Step \(step + 1) of \(steps.count)").font(.subheadline)
                    Text(LocalizedStringKey(steps[step])).font(.title2)
                    HStack {
                        Button("Previous") { step -= 1 }.disabled(step == 0)
                        Spacer()
                        Button("Next") { step += 1 }.disabled(step == steps.count - 1)
                    }.buttonStyle(.bordered).controlSize(.large)
                }.padding()
            }.navigationTitle("Quick guide")
               .toolbar { DoneToolbar { dismiss() } }
        }
    }
}

/// A response exists only in view memory; it never becomes a recording or a saved transcript.
@MainActor
struct WrittenResponseView: View {
    let coordinator: SessionCoordinator
    @Environment(\.scenePhase) private var phase
    @State private var text = ""
    @State private var language = CaptureLanguage.english
    @State private var speed = TranslationSpeechSpeed.normal
    @State private var speech = TranslationSpeechPlayer()
    @FocusState private var typing: Bool
    private var captureBusy: Bool { coordinator.caption.state.active || coordinator.caption.state.busy }
    var body: some View {
        Form {
            Section {
                Text("Write what you want to say. The voice reads exactly this text in the language you choose; it does not translate it.")
                LanguagePickerControl(title: "Voice language", selection: $language, showRole: true)
                    .disabled(speech.state != .idle)
                Picker("Reading speed", selection: $speed) {
                    ForEach(TranslationSpeechSpeed.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                }.disabled(speech.state != .idle)
                TextEditor(text: $text).frame(minHeight: 150).focused($typing)
                    .accessibilityLabel("Your response").accessibilityIdentifier("writtenResponseText")
                    .disabled(speech.state != .idle)
                Text("Your response is not saved. It is cleared when you leave this screen.").font(.caption)
            }
            Section {
                if captureBusy { Text("Pause or stop listening before speaking a response.").font(.headline) }
                Button(uiKey(speech.state == .speaking ? "Pause" : speech.state == .paused ? "Resume" : "Speak response"), systemImage: speech.state == .speaking ? "pause.fill" : "speaker.wave.2.fill") {
                    typing = false
                    if speech.state == .idle { speech.start([ReviewParagraph(id: UUID(), text: text)], language: language, speed: speed) }
                    else { speech.togglePause() }
                }.disabled(captureBusy || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .labelStyle(AccessibleControlLabelStyle()).accessibilityIdentifier("speakWrittenResponse").keyboardShortcut(.return, modifiers: .command)
                Button("Stop", systemImage: "stop.fill") { speech.stop() }.labelStyle(AccessibleControlLabelStyle()).disabled(speech.state == .idle)
                Button("Clear response", systemImage: "eraser") { speech.stop(); text = "" }.labelStyle(AccessibleControlLabelStyle())
                if let message = speech.message {
                    Text(LocalizedStringKey(message == "Translation interrupted. Tap Play to restart this paragraph." ? "Speech interrupted. Tap Speak response to start again." : message))
                }
                if speech.completedParagraphID != nil { Text("Response finished") }
            }
        }.navigationTitle("Write and speak")
            .toolbar(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done", systemImage: "keyboard.chevron.compact.down") { typing = false }
                }
            }
            .onAppear { language = coordinator.settings.captureLanguage; speech.observeInterruptions() }
            .onDisappear { speech.close(); text = "" }
            .onChange(of: phase) { _, phase in if phase != .active { speech.interrupt() } }
            .onChange(of: captureBusy) { _, busy in if busy { speech.stop() } }
    }
}

@MainActor
struct SimpleHomeView: View {
    let coordinator: SessionCoordinator
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("What would you like to do?").font(.title2.bold())
                SpeakTranslateEntry(coordinator: coordinator)
                NavigationLink(value: HomeDestination.listen) { Label("Listen now", systemImage: "mic") }
                    .accessibilityIdentifier("simpleListenNow")
                NavigationLink(value: HomeDestination.sessions) { Label("My sessions", systemImage: "clock") }
                    .accessibilityIdentifier("simpleSessions")
                if coordinator.settings.englishLearningEnabled {
                    NavigationLink(value: HomeDestination.englishTraining) { Label("Training", systemImage: "book.closed") }
                        .accessibilityIdentifier("simpleEnglishTraining")
                }
                NavigationLink(value: HomeDestination.response) { Label("Write and speak", systemImage: "keyboard") }
                    .accessibilityIdentifier("simpleWriteResponse")
                NavigationLink(value: HomeDestination.preparation) { Label("Prepare VoiceToRead", systemImage: "checkmark.shield") }
                    .accessibilityIdentifier("simplePreparation")
            }.buttonStyle(SimpleHomeActionStyle()).labelStyle(SimpleHomeLabelStyle()).font(.headline).padding()
        }.background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("VoiceToRead")
    }
}

struct SimpleHomeLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            // Decorative symbols stay inside their reserved column even at accessibility text sizes.
            configuration.icon.font(.system(size: 24)).frame(width: 28)
            configuration.title.fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// One shared size and alignment for every simple-home action. Names are always visible.
struct SimpleHomeActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            configuration.label
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).accessibilityHidden(true)
        }.padding(.horizontal, 16).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: AppInterface.cornerRadius))
            .background(Color(uiColor: configuration.isPressed ? .tertiarySystemGroupedBackground : .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: AppInterface.cornerRadius))
    }
}

/// Changes presentation only: never reconfigure recognition or translation here.
struct LanguageColorsView: View {
    @Bindable var settings: AppSettings
    var body: some View {
        Form {
            Section {
                Text("Each language keeps its color in conversation buttons, bilingual captions and playback. This does not change the spoken language.")
                colorPicker(.spanish, selection: $settings.spanishColor)
                colorPicker(.english, selection: $settings.englishColor)
                colorPicker(.french, selection: $settings.frenchColor)
                colorPicker(.korean, selection: $settings.koreanColor)
                colorPicker(.japanese, selection: $settings.japaneseColor)
                colorPicker(.chinese, selection: $settings.chineseColor)
                colorPicker(.german, selection: $settings.germanColor)
                colorPicker(.dutch, selection: $settings.dutchColor)
                colorPicker(.russian, selection: $settings.russianColor)
                colorPicker(.italian, selection: $settings.italianColor)
                colorPicker(.hindi, selection: $settings.hindiColor)
            }
            Section("Preview") {
                PlaybackTextCard(text: "Hola", language: .spanish, translated: false,
                                 settings: settings, identifier: "spanishColorPreview")
                PlaybackTextCard(text: "Hello", language: .english, translated: true,
                                 settings: settings, identifier: "englishColorPreview")
                Text("Language names remain visible. High contrast takes priority over colored backgrounds. Reading paper changes the surrounding area, not these cards.").font(.caption)
                if settings.spanishColor == settings.englishColor {
                    Text("Both languages use the same color. Choose different colors if you want to distinguish them visually.").font(.caption)
                }
            }
            Section {
                Button("Restore default colors") { settings.restoreLanguageColors() }
                    .accessibilityIdentifier("restoreLanguageColors")
            }
        }.navigationTitle("Language colors").navigationBarTitleDisplayMode(.inline)
    }
    private func colorPicker(_ language: CaptureLanguage, selection: Binding<LanguageColor>) -> some View {
        Picker(selection: selection) {
            ForEach(LanguageColor.allCases, id: \.self) { color in
                Text(LocalizedStringKey(color.label)).tag(color)
            }
        } label: {
            HStack {
                Circle().fill(selection.wrappedValue.accent).frame(width: 12, height: 12).accessibilityHidden(true)
                Text(verbatim: language.name)
            }
        }
        .accessibilityValue(Text(LocalizedStringKey(selection.wrappedValue.label)))
        .accessibilityIdentifier(language == .spanish ? "spanishColorPicker" : language == .english ? "englishColorPicker" : language.code + "ColorPicker")
    }
}

/// Menus and speech use independent settings. Lock the pair once a draft starts,
/// so its original text, translated text and voice cannot silently change languages.
@MainActor
struct LanguagePairOptions: View {
    @Bindable var model: CaptionViewModel
    @Bindable var settings: AppSettings
    var compact = false
    var homeLayout = false
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        Group {
            if homeLayout {
                CommunicationLanguagePair(symbol: "arrow.right") {
                    LanguagePickerControl(title: "Spoken language", selection: $settings.captureLanguage, showRole: true, stackedRole: true)
                        .accessibilityIdentifier("captureLanguagePicker")
                } right: {
                    LanguagePickerControl(title: "Translate to", selection: $settings.translationLanguage,
                        choices: CaptureLanguage.allCases.filter { $0 != settings.captureLanguage }, showRole: true, stackedRole: true)
                        .accessibilityIdentifier("translationTargetPicker")
                }
            } else if compact {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        compactSourceMenu
                        Image(systemName: "arrow.right").accessibilityHidden(true)
                        compactTargetMenu
                    }
                    VStack(alignment: .leading) { compactSourceMenu; compactTargetMenu }
                }.font(.subheadline).frame(minHeight: 44)
            } else {
                Section("Voice and translation languages") {
                    sourcePicker
                    targetPicker
                    Text("Choose the spoken language and the translation language. These settings do not change menus. Your session keeps its language pair once listening starts.")
                        .font(.caption)
                }
            }
        }.disabled(!model.canChooseCaptureOptions)
            .onChange(of: settings.captureLanguage) { _, value in
                guard model.canChooseCaptureOptions else { return }
                model.configureLanguage(value)
                Task { await model.checkReadiness() }
            }
    }
    private var compactSourceMenu: some View { sourceControl(showRole: false) }
    private var compactTargetMenu: some View { targetControl(showRole: false) }
    private var sourcePicker: some View { sourceControl(showRole: true) }
    private var targetPicker: some View { targetControl(showRole: true) }
    private func sourceControl(showRole: Bool) -> some View {
        LanguagePickerControl(title: "Spoken language", selection: $settings.captureLanguage, showRole: showRole)
            .accessibilityIdentifier("captureLanguagePicker")
    }
    private func targetControl(showRole: Bool) -> some View {
        LanguagePickerControl(title: "Translate to", selection: $settings.translationLanguage,
            choices: CaptureLanguage.allCases.filter { $0 != settings.captureLanguage }, showRole: showRole)
            .accessibilityIdentifier("translationTargetPicker")
    }
}

/// A single blue language selector for capture, conversation, saved translation and spoken replies.
/// The selected language is essential information and is never hidden with button names.
struct LanguagePickerControl: View {
    let title: LocalizedStringKey
    @Binding var selection: CaptureLanguage
    var choices = CaptureLanguage.allCases
    var showRole = false
    var stackedRole = false
    @Environment(\.verticalSizeClass) private var verticalSize
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        (typeSize.isAccessibilitySize || stackedRole ? AnyLayout(VStackLayout(alignment: stackedRole ? .center : .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))) {
            if showRole && !(stackedRole && verticalSize == .compact && !typeSize.isAccessibilitySize) { Text(title).font(stackedRole ? .caption : .body); if !typeSize.isAccessibilitySize && !stackedRole { Spacer(minLength: 8) } }
            Menu {
                Picker(title, selection: $selection) {
                    ForEach(choices, id: \.self) { Text($0.pickerLabel).tag($0) }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(selection.pickerLabel).fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(stackedRole ? .center : .leading)
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold)).accessibilityHidden(true)
                }.font(.body).padding(.horizontal, 10).frame(minHeight: 44)
                    .frame(maxWidth: stackedRole ? .infinity : nil)
                    .foregroundStyle(Color.accentColor)
                    .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: AppInterface.cornerRadius))
                    .contentShape(RoundedRectangle(cornerRadius: AppInterface.cornerRadius))
            }.buttonStyle(.plain).accessibilityLabel(title).accessibilityValue(Text(selection.pickerLabel))
                .alignmentGuide(.languagePickerCenter) { $0[VerticalAlignment.center] }
        }
    }
}

private extension VerticalAlignment {
    enum LanguagePickerCenter: AlignmentID {
        static func defaultValue(in dimensions: ViewDimensions) -> CGFloat { dimensions[VerticalAlignment.center] }
    }
    static let languagePickerCenter = VerticalAlignment(LanguagePickerCenter.self)
}

/// Both Home modes keep the same language columns, margins and status slot.
/// Accessibility sizes stack rather than truncate roles or language names.
struct CommunicationLanguagePair<Left: View, Right: View>: View {
    let symbol: String
    var swapAction: (() -> Void)? = nil
    @ViewBuilder let left: () -> Left
    @ViewBuilder let right: () -> Right
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        if size.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 12) {
                left()
                if swapAction != nil { directionControl.frame(maxWidth: .infinity, alignment: .trailing) }
                right()
            }
        } else {
            HStack(alignment: .languagePickerCenter, spacing: 12) {
                left().frame(maxWidth: .infinity, alignment: .center)
                directionControl
                right().frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }
    @ViewBuilder private var directionControl: some View {
        if let swapAction {
            Button(action: swapAction) {
                Image(systemName: symbol).frame(width: 44, height: 44).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("Swap languages")
                .accessibilityIdentifier("swapLanguagesButton")
        } else {
            Image(systemName: symbol).frame(width: 24, height: 44).accessibilityHidden(true)
        }
    }
}

struct CommunicationHeader<Languages: View, Status: View>: View {
    @ViewBuilder let languages: () -> Languages
    @ViewBuilder let status: () -> Status
    @Environment(\.verticalSizeClass) private var verticalSize
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        Group {
            if verticalSize == .compact && !typeSize.isAccessibilitySize {
                HStack(spacing: 16) {
                    languages()
                    status().frame(maxWidth: 220, alignment: .leading)
                }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    languages()
                    status().frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                }
            }
        }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 8)
        Divider()
    }
}

/// Home instructions share placement and typography without affecting capture state.
struct CommunicationEmptyHint: View {
    let title: LocalizedStringKey
    var body: some View {
        Text(title).font(.body).foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 100, alignment: .leading)
    }
}

/// Presentation only: capture actions, identifiers and enabled rules stay with their buttons.
struct HomeCaptureButtonStyle: ButtonStyle {
    let active: Bool
    let color: LanguageColor
    let highContrast: Bool
    var stop = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    func makeBody(configuration: Configuration) -> some View {
        if !active {
            configuration.label
        } else {
            let strong = highContrast || contrast == .increased
            let stopInk: Color = enabled ? (scheme == .dark ? Color(red: 1, green: 0.65, blue: 0.65) : Color(red: 0.65, green: 0.05, blue: 0.08)) : .secondary
            let ink: Color = stop ? stopInk : .primary
            let fill = stop ? Color(uiColor: .secondarySystemBackground) : color.background(scheme, highContrast: strong)
            let border: Color = stop ? stopInk : (strong ? .primary : color.accent.opacity(enabled ? 0.8 : 0.4))
            configuration.label.padding(.horizontal, 10).padding(.vertical, 8)
                .foregroundStyle(ink)
                .background(fill, in: RoundedRectangle(cornerRadius: AppInterface.cornerRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: AppInterface.cornerRadius).strokeBorder(border, lineWidth: strong ? 2 : 1)
                        .accessibilityHidden(true)
                }
                .opacity(configuration.isPressed ? 0.8 : 1)
        }
    }
}

/// Presentation state only; switching display mode never changes the active audio model.
struct CommunicationFullScreenKey: PreferenceKey {
    static var defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

struct HomeReadingMenu: View {
    @Bindable var settings: AppSettings
    var body: some View {
        Section("Text size") { CaptionSizeControl(size: $settings.captionSize) }
        Section("Reading style") {
            Toggle("Bold text", isOn: $settings.boldCaptions)
            Toggle("High contrast", isOn: $settings.highContrast)
            Slider(value: $settings.lineSpacing, in: 0...16, step: 2) { Text("Line spacing") }
                .accessibilityLabel("Line spacing")
                .accessibilityValue("\(Int(settings.lineSpacing)) points")
        }
        ReaderPaperOptions(settings: settings)
        Section("Language colors") {
            NavigationLink("Language colors") { LanguageColorsView(settings: settings) }
        }
    }
}


@MainActor
struct PlaybackVoiceSettingsView: View {
    let coordinator: SessionCoordinator
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var phase
    @State private var language: CaptureLanguage = .spanish
    @State private var selectedID = ""
    @State private var voices: [PlaybackVoiceChoice] = []
    @State private var systemDefault: String?
    @State private var sample = TranslationSpeechPlayer()
    private var captureBusy: Bool {
        coordinator.caption.state.active || coordinator.caption.state.busy || coordinator.caption.preparationPending
    }
    private var available: [PlaybackVoiceChoice] { PlaybackVoicePreference.choices(for: language, in: voices) }
    private var currentVoice: PlaybackVoiceChoice? {
        let id = PlaybackVoicePreference.identifier(for: language, voices: voices, saved: selectedID, systemDefault: systemDefault)
        return available.first { $0.id == id }
    }
    var body: some View {
        Form {
            Section("Playback language") {
                Picker("Playback language", selection: $language) {
                    ForEach(CaptureLanguage.allCases, id: \.self) { Text($0.pickerLabel).tag($0) }
                }.accessibilityIdentifier("playbackVoiceLanguage")
            }
            Section("Voice") {
                Picker("Voice", selection: Binding(get: { selectedID }, set: { id in
                    sample.stop(); selectedID = id; PlaybackVoicePreference.save(id, for: language)
                })) {
                    Text("Automatic").tag("")
                    ForEach(available) { voice in Text(verbatim: label(voice)).tag(voice.id) }
                    if !selectedID.isEmpty && !available.contains(where: { $0.id == selectedID }) {
                        Text("Saved voice unavailable · automatic fallback").tag(selectedID)
                    }
                }.accessibilityIdentifier("playbackVoicePicker")
                if let voice = currentVoice {
                    Text("Current voice: \(label(voice))").font(.caption).accessibilityIdentifier("currentPlaybackVoice")
                } else { Text("No voice is available for this language.").font(.caption) }
                Text("Automatic Spanish playback prioritizes a male voice from Mexico when available. A voice you choose manually takes priority.")
                    .font(.caption).foregroundStyle(.secondary)
                Text("This changes synthesized playback only. Recognition, translations and saved recordings stay unchanged.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Button(uiKey(sample.state == .idle ? "Listen to sample" : "Stop sample"),
                       systemImage: sample.state == .idle ? "speaker.wave.2" : "stop.circle") {
                    if sample.state != .idle { sample.stop() }
                    else { sample.start([ReviewParagraph(id: UUID(), text: PlaybackVoicePreference.sample(for: language))], language: language, speed: .normal) }
                }.buttonStyle(.borderedProminent).labelStyle(InlinePreferenceLabelStyle())
                    .disabled(currentVoice == nil).accessibilityIdentifier("playbackVoiceSample")
                if let message = sample.message { Text(LocalizedStringKey(message)).foregroundStyle(.secondary) }
                Button("Refresh voices", systemImage: "arrow.clockwise") { refresh() }
                    .labelStyle(InlinePreferenceLabelStyle()).accessibilityIdentifier("refreshPlaybackVoices")
                Text("Only voices available to this app on this device are listed. To add voices, check device Settings → Accessibility → Spoken Content → Voices, then return and refresh. Names may vary by iOS version.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .disabled(captureBusy)
        .navigationTitle("Playback voice").navigationBarTitleDisplayMode(.inline)
        .onAppear { sample.observeInterruptions(); refresh() }
        .onChange(of: language) { _, _ in refresh() }
        .onChange(of: captureBusy) { _, busy in if busy { sample.stop() } }
        .onChange(of: phase) { _, value in
            if value == .background { sample.close() }
            else if value == .active { sample.observeInterruptions(); refresh() }
        }
        .onDisappear { sample.close() }
    }
    private func refresh() {
        sample.stop()
        voices = PlaybackVoicePreference.catalog()
        systemDefault = AVSpeechSynthesisVoice(language: language.rawValue)?.identifier
        selectedID = PlaybackVoicePreference.saved(for: language)
    }
    private func label(_ voice: PlaybackVoiceChoice) -> String {
        let region = locale.localizedString(forIdentifier: voice.locale) ?? voice.locale
        let gender = InterfaceLocalization.string(voice.gender.rawValue, language: coordinator.settings.interfaceLanguage)
        let quality = InterfaceLocalization.string(voice.quality >= 3 ? "Premium voice" : voice.quality == 2 ? "Enhanced voice" : "Standard voice", language: coordinator.settings.interfaceLanguage)
        return "\(voice.name) · \(region) · \(gender) · \(quality)"
    }
}

// Presentation only: the visible Home reader owns its existing full-screen state.
struct HomeFullScreenControl: Equatable {
    let id: UUID
    let isFullScreen: Bool
    let identifier: String
    let selection: Binding<Bool>
    var enabled = true
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id && lhs.isFullScreen == rhs.isFullScreen && lhs.identifier == rhs.identifier && lhs.enabled == rhs.enabled
    }
}

struct HomeFullScreenControlKey: PreferenceKey {
    static var defaultValue: HomeFullScreenControl? = nil
    static func reduce(value: inout HomeFullScreenControl?, nextValue: () -> HomeFullScreenControl?) {
        if let next = nextValue() { value = next }
    }
}

struct HomeFullScreenSource: ViewModifier {
    @Binding var selection: Bool
    let hosted: Bool
    let identifier: String
    var enabled = true
    @State private var visible = false
    @State private var id = UUID()
    func body(content: Content) -> some View {
        content
            .preference(key: HomeFullScreenControlKey.self, value: hosted && visible
                ? HomeFullScreenControl(id: id, isFullScreen: selection, identifier: identifier, selection: $selection, enabled: enabled) : nil)
            .onAppear { visible = true }
            .onDisappear { visible = false }
    }
}

/// Shared symbol-only primary action. The accessible name always describes the current action.
struct HomeCircleAction: View {
    let title: LocalizedStringKey
    let symbol: String
    var stopping = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            AppControlSymbol(symbol: symbol, surface: stopping ? .stop : .prominent)
                .contentShape(Circle())
        }
        .buttonStyle(HomeCirclePressStyle())
        .frame(width: AppInterface.controlSize, height: AppInterface.controlSize).fixedSize()
        .transaction { $0.animation = nil; $0.disablesAnimations = true }
        .accessibilityLabel(Text(title))
    }
}

/// Press feedback changes opacity only; the hit target, circle and symbol never scale.
private struct HomeCirclePressStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(!enabled ? 0.45 : configuration.isPressed ? 0.8 : 1)
    }
}

/// Custom circular actions already draw their own background; avoid a second glass circle on iOS 26.
struct HomeCircleToolbarItem<Content: View>: ToolbarContent {
    @ViewBuilder let content: () -> Content
    @ToolbarContentBuilder var body: some ToolbarContent {
        if #available(iOS 26.0, *) {
            ToolbarItem(placement: .topBarTrailing) { content() }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarTrailing) { content() }
        }
    }
}


/// Entry lives beside Home/Settings, exactly like Listen. Fullscreen exit owns its own
/// safe-area row, outside the reading and transport viewports; neither is overlaid.
struct ReaderFullScreenPresentation: ViewModifier {
    @Binding var active: Bool
    let identifier: String
    var exitIdentifier: String? = nil
    var enabled = true
    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            // Always keep content in this slot; toggling changes its available height only.
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
            if active {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    ReaderFullScreenToggle(active: $active, identifier: exitIdentifier ?? identifier)
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Color(uiColor: .systemBackground))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(identifier + "Footer")
            }
        }
        .modifier(HomeFullScreenSource(selection: $active, hosted: true, identifier: identifier, enabled: enabled))
    }
}
