import SwiftUI
import SwiftData
import AVFoundation
#if canImport(Translation)
import Translation
#endif

/// La vista mantiene una sola tarea por intento. Cerrar o cancelar desmonta el runner;
/// el UUID del intento impide que una respuesta tardía guarde datos tras la cancelación.
@MainActor
struct SessionTranslationView: View {
    let session: ConferenceSession
    let repository: TranscriptRepository
    var searchQuery = ""
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var readerSettings
    @State private var source: [ReviewParagraph] = []
    @State private var snapshot: TranslationSnapshot?
    @State private var target: CaptureLanguage = .spanish
    @State private var mode: TranscriptLanguage = .spanish
    @State private var job: TranslationJob?
    @State private var progress = 0
    @State private var preparing = false
    @State private var exportTask: Task<Void, Never>?
    @State private var loaded = false
    @State private var audioDuration: Double?
    @State private var failure: String?
    @State private var editing = false
    @State private var playback: TranslationPlayback?
    @AppStorage("playbackLanguagePreference") private var savedLanguage = ""
    @State private var query = ""
    private var matchingParagraphs: [ReviewParagraph] {
        displayed.filter { paragraph in
            query.isEmpty || paragraph.text.localizedStandardContains(query) ||
                source.first(where: { $0.id == paragraph.id })?.text.localizedStandardContains(query) == true ||
                (current && snapshot?.translated.first(where: { $0.id == paragraph.id })?.text.localizedStandardContains(query) == true)
        }
    }
    @State private var previewKind = "txt"
    @State private var pendingExport: String?
    @State private var replacing = false
    @State private var exportMenu = false
    @State private var share: MediaShare?
    @State private var folder: URL?
    @State private var timings: [String: CaptionTiming] = [:]

    private var language: CaptureLanguage { CaptureLanguage(rawValue: session.language) ?? .english }
    private var current: Bool { loaded && snapshot?.language == language && snapshot?.target == target && snapshot?.isCurrent(source) == true }
    private var displayed: [ReviewParagraph] {
        mode == language.mode ? source : current ? snapshot?.paragraphs(mode: mode) ?? [] : []
    }
    private var cues: [SubtitleCue] {
        guard let snapshot, current else { return [] }
        let generated = TranslatedSubtitles.cues(snapshot: snapshot, timings: timings, mode: mode)
        guard let audioDuration else { return generated }
        return generated.compactMap { cue in
            guard cue.start < audioDuration else { return nil }
            return SubtitleCue(id: cue.id, paragraphID: cue.paragraphID, start: cue.start,
                end: min(cue.end, audioDuration), text: cue.text)
        }
    }
    private var canTranslate: Bool { TranslationJob.supported }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                LanguagePickerControl(title: "Translate to", selection: Binding(get: { target }, set: { selectTarget($0) }),
                    choices: CaptureLanguage.allCases.filter { $0 != language }, showRole: true)
                    .padding(.horizontal).disabled(!loaded || job != nil || preparing)
                    .accessibilityIdentifier("sessionTranslationTarget")
                Picker("Reading language", selection: Binding(get: { mode }, set: {
                    mode = $0; savedLanguage = PlaybackLanguagePreference(mode: $0, source: language).rawValue
                })) {
                    Text("Original").tag(language.mode)
                    Text("Translation").tag(target.mode)
                    Text("Both").tag(TranscriptLanguage.both)
                }.pickerStyle(.segmented).padding().accessibilityIdentifier("translationLanguagePicker")
                status.padding(.horizontal)

                ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        if matchingParagraphs.isEmpty && !query.isEmpty { Text("No matching paragraphs").padding() }
                        ForEach(Array(matchingParagraphs.enumerated()), id: \.element.id) { index, paragraph in
                            VStack(alignment: .leading, spacing: 4) {
                                if mode == .both, let original = source.first(where: { $0.id == paragraph.id }),
                                   let translated = snapshot?.translated.first(where: { $0.id == paragraph.id }) {
                                    PlaybackTextCard(text: original.text, language: language, translated: false, settings: readerSettings, identifier: "translatedOriginal-\(index)").id(paragraph.id.uuidString + "-original")
                                    PlaybackTextCard(text: translated.text, language: target, translated: true, settings: readerSettings, identifier: "translatedParagraph-\(index)").id(paragraph.id.uuidString + "-translation")
                                } else {
                                    PlaybackTextCard(text: paragraph.text, language: mode == language.mode ? language : target,
                                                     translated: mode != language.mode, settings: readerSettings, identifier: "translatedParagraph-\(index)").id(paragraph.id.uuidString + (mode == language.mode ? "-original" : "-translation"))
                                }
                            }
                            .id(paragraph.id)
                        }
                    }.padding()
                }
                Color.clear.frame(height: 0)
                .onChange(of: displayed) { _, values in
                    if !searchQuery.isEmpty, let match = values.first(where: { $0.text.localizedStandardContains(searchQuery) }) {
                        proxy.scrollTo(match.id, anchor: .top)
                    }
                }
                }
                Divider()
                controls.padding(.horizontal).frame(minHeight: 54)
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search original or translation")
            .navigationTitle("Text & translation").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                DoneToolbar { job = nil; dismiss() }
                ToolbarItem(placement: .topBarLeading) {
                    if current {
                        Button("Edit \(target.name)", systemImage: "pencil") { editing = true }
                            .disabled(job != nil || preparing).labelStyle(AccessibleControlLabelStyle()).accessibilityIdentifier("editSpanishButton")
                    }
                }
            }
            .background {
                if let job {
                    TranslationRunner(job: job, progress: { if self.job?.id == job.id { progress = $0 } }) { result in
                        guard self.job?.id == job.id else { return }
                        self.job = nil
                        do {
                            let generated = try result.get()
                            let updated = try job.plan.merging(generated)
                            try repository.saveTranslation(updated, for: session)
                            snapshot = updated; mode = target.mode
                        } catch is CancellationError { }
                        catch { failure = error.localizedDescription }
                    }.id(job.id)
                }
            }
            .task { load() }
            .sheet(isPresented: $editing) {
                if let snapshot {
                    TranscriptEditorView(originals: snapshot.generated, reviewed: snapshot.translated,
                                         translation: true) { edited in
                        var updated = snapshot
                        guard edited.map(\.id) == snapshot.generated.map(\.id) else { throw TranslationFailure.incomplete }
                        updated.edits = Dictionary(uniqueKeysWithValues: zip(snapshot.generated, edited).compactMap {
                            $0.text == $1.text ? nil : ($0.id.uuidString, $1.text)
                        })
                        try repository.saveTranslation(updated, for: session)
                        self.snapshot = updated
                    }
                }
            }
            .sheet(item: $playback, onDismiss: { load() }) { selection in
                SessionMediaView(session: session, repository: repository, paragraphs: displayed,
                    hasCorrections: true, initialParagraphID: selection.paragraphID, initialAudio: selection.audio, translatedCues: mode == language.mode ? nil : cues, translationLanguage: mode.rawValue)
            }
            .sheet(item: $share, onDismiss: cleanup) { item in MediaActivityView(urls: item.urls) }
            .sheet(isPresented: $exportMenu, onDismiss: {
                if let kind = pendingExport { pendingExport = nil; export(kind: kind) }
            }) { exportPreview }
            .confirmationDialog(uiKey("Translate again? This replaces the saved translation and its edits."),
                                isPresented: $replacing, titleVisibility: .visible) {
                Button("Replace translation", role: .destructive) { start(replaceAll: true) }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Translation", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
                Button("OK") { failure = nil }
            } message: { Text(LocalizedStringKey(failure ?? "")) }
            .onDisappear { job = nil; exportTask?.cancel(); if share == nil { cleanup() } }
        }
    }

    /// Only user selection changes the active destination. Loading a session must
    /// preserve the saved Original/Translation/Both preference.
    private func selectTarget(_ value: CaptureLanguage) {
        guard loaded, job == nil, !preparing, value != language else { return }
        do {
            try repository.activateTranslation(for: session, target: value)
            let selected = try repository.translation(for: session.id)?.decoded(target: value)
            target = value; snapshot = selected; mode = value.mode
        } catch { failure = error.localizedDescription }
    }

    @ViewBuilder private var status: some View {
        if preparing { ProgressView("Preparing file…") }
        if let job {
            HStack {
                ProgressView(value: Double(progress), total: Double(max(1, job.source.count)))
                Text("\(progress)/\(job.source.count)").font(.caption).monospacedDigit()
                Button("Cancel") { self.job = nil }
            }
            Text("Preparing languages or translating…").font(.caption).foregroundStyle(.secondary)
        } else if snapshot != nil && !current {
            Text("The source text changed. Update changed paragraphs to keep edits in unchanged paragraphs.")
                .font(.callout).foregroundStyle(.secondary).accessibilityIdentifier("translationOutdated")
        } else if !current {
            Text("Translate \(language.name) into \(target.name). The original text and audio are kept.")
                .font(.callout).foregroundStyle(.secondary)
        }
        if !canTranslate {
            Text("Creating translations requires iOS 18 or later and a compatible app build. Saved translations can still be read, edited and exported.")
                .font(.caption).foregroundStyle(.secondary)
        } else if !current && job == nil {
            Text("Apple may ask to download the selected languages first. Downloaded languages allow on-device translation without internet.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var controls: some View {
        HStack {
            Button(uiKey(current ? "Translate again" : snapshot == nil ? "Translate to \(target.name)" : "Update changed paragraphs"), systemImage: "character.bubble") {
                if current { replacing = true } else { start() }
            }.disabled(!canTranslate || !loaded || source.allSatisfy { $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } || job != nil || preparing)
                .labelStyle(AccessibleControlLabelStyle()).accessibilityIdentifier("translateSpanishButton")
            Spacer()
            if current {
                Button("Audio & subtitles", systemImage: "captions.bubble") { playback = TranslationPlayback(paragraphID: nil) }
                    .labelStyle(AccessibleControlLabelStyle()).frame(minWidth: 44, minHeight: 44)
                    .disabled(job != nil || preparing).accessibilityIdentifier("translatedMediaButton")
            }
            Button("Share", systemImage: "square.and.arrow.up") { exportMenu = true }
                .labelStyle(AccessibleControlLabelStyle()).frame(minWidth: 44, minHeight: 44)
                .disabled(!loaded || displayed.isEmpty || job != nil || preparing)
                .accessibilityIdentifier("shareTranslationButton")

        }.font(.subheadline)
    }

    private var exportPreview: some View {
        NavigationStack {
            Form {
                Section("Before sharing") {
                    LabeledContent("Language") { Text(LocalizedStringKey(mode.rawValue)) }
                    LabeledContent("Translation") { Text(uiKey(mode == language.mode ? "Original \(language.name)" : current ? "Up to date" : "Needs update")) }
                    Picker("Format", selection: $previewKind) {
                        Text("TXT").tag("txt")
                        Text("PDF").tag("pdf")
                        if !cues.isEmpty {
                            Text("SRT").tag("srt")
                            Text("VTT").tag("vtt")
                        }
                    }.pickerStyle(.segmented).accessibilityIdentifier("translationExportFormat")
                    if previewKind == "srt" || previewKind == "vtt" {
                        Text("Timing is approximate. Audio remains in \(language.name).").font(.caption)
                    }
                }
                Section("Preview (first 800 characters)") {
                    Text(String((previewKind == "srt" || previewKind == "vtt"
                        ? SubtitleExport.render(cues, format: previewKind == "srt" ? .srt : .vtt)
                        : TranscriptReview.text(displayed)).prefix(800))).textSelection(.enabled)
                }
                Button("Share file", systemImage: "square.and.arrow.up") {
                    pendingExport = previewKind; exportMenu = false
                }.accessibilityIdentifier("confirmTranslationShare")
                Button("Copy text") { UIPasteboard.general.string = TranscriptReview.text(displayed); exportMenu = false }
            }
            .navigationTitle("Review & share").navigationBarTitleDisplayMode(.inline)
            .toolbar { DoneToolbar { exportMenu = false } }
            .onAppear { if cues.isEmpty { previewKind = "txt" } }
        }
    }

    private func start(replaceAll: Bool = false) {
        guard canTranslate, job == nil else { return }
        progress = 0
        let plan = IncrementalTranslation(source: source, previous: replaceAll ? nil : snapshot, language: language, targetLanguage: target)
        if plan.pending.isEmpty {
            do {
                let updated = try plan.merging([])
                try repository.saveTranslation(updated, for: session); snapshot = updated
            } catch { failure = error.localizedDescription }
        } else { job = TranslationJob(plan: plan) }
    }
    private func load() {
        do {
            source = try repository.reviewedParagraphs(for: session)
            if !loaded { target = try repository.translationTarget(for: session) }
            snapshot = try repository.translation(for: session.id)?.decoded(target: target)
            timings = try repository.media(for: session.id)?.decodedTimings() ?? [:]
            let url = try repository.audioURL(for: session.id)
            audioDuration = nil
            if let url, FileManager.default.fileExists(atPath: url.path) {
                if let audio = try? AVAudioFile(forReading: url) {
                    audioDuration = Double(audio.length) / audio.processingFormat.sampleRate
                }
            }
            if !loaded {
                mode = PlaybackLanguagePreference(rawValue: savedLanguage)?.mode(source: language,
                    hasTranslation: snapshot?.isCurrent(source) == true, target: target) ?? target.mode
                query = searchQuery
            }
            loaded = true
        } catch { failure = "Could not load the saved text or translation. Reopen this session before trying again." }
    }
    private func cleanup() {
        if let folder { try? FileManager.default.removeItem(at: folder) }
        folder = nil
    }
    private func export(kind: String) {
        guard !preparing else { return }
        preparing = true
        // Congelar el contenido antes del await evita mezclar idiomas si cambia el selector.
        let text = kind == "srt" || kind == "vtt"
            ? SubtitleExport.render(cues, format: kind == "srt" ? .srt : .vtt)
            : TranscriptReview.text(displayed)
        let filename = TranscriptExport.filename(title: session.title) + "-" + (snapshot?.fileSuffix(mode: mode) ?? mode.fileSuffix) + "." + kind
        exportTask = Task { @MainActor in
            defer { preparing = false }
            do {
                cleanup()
                let directory = FileManager.default.temporaryDirectory.appendingPathComponent("VoiceToRead-Translation-" + UUID().uuidString)
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                    attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
                folder = directory
                let data: Data
                if kind == "pdf" {
                    let rendering = Task.detached(priority: .userInitiated) {
                        try TranscriptPDF.render(text: text, emphasizeTitle: false)
                    }
                    data = try await withTaskCancellationHandler(operation: { try await rendering.value },
                        onCancel: { rendering.cancel() })
                } else { data = Data(text.utf8) }
                try Task.checkCancellation()
                let url = directory.appendingPathComponent(filename)
                try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
                share = MediaShare(urls: [url])
            } catch is CancellationError { cleanup() }
            catch { cleanup(); failure = "Could not prepare this file. Your saved translation is unchanged." }
        }
    }

}

private struct TranslationPlayback: Identifiable {
    let id = UUID()
    let paragraphID: UUID?
    var audio: PlaybackAudio = .original
}

struct TranslationJob: Identifiable {
    let id = UUID()
    let plan: IncrementalTranslation
    static var supported: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ui-test-live-translation") { return true }
        #endif
        #if canImport(Translation)
        if #available(iOS 18, *) { return true }
        #endif
        return false
    }
    let vocabulary: [PersonalVocabulary.Term]
    // Snapshot preferences once: a job must not mix dictionaries if settings change mid-translation.
    init(plan: IncrementalTranslation) {
        self.plan = plan
        vocabulary = PersonalVocabulary.saved(for: plan.language, target: plan.target)
    }
    var source: [ReviewParagraph] { plan.pending }
}

@MainActor
struct TranslationRunner: View {
    let job: TranslationJob
    let progress: (Int) -> Void
    let finish: (Result<[ReviewParagraph], Error>) -> Void
    var body: some View {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ui-test-live-translation") {
            Color.clear.task {
                do {
                    let delay = ProcessInfo.processInfo.arguments.contains("--ui-test-slow-live-translation") ? 3000 : 400
                    try await Task.sleep(for: .milliseconds(delay))
                    finish(.success(job.source.map { ReviewParagraph(id: $0.id,
                        text: job.plan.target == .spanish ? "Traducción de prueba. Leemos los dos idiomas juntos." : job.plan.target == .english ? "Test translation. We read both languages together." : job.plan.target.greeting) }))
                } catch { finish(.failure(error)) }
            }
        } else { productionRunner }
        #else
        productionRunner
        #endif
    }
    // A diferencia de body, una propiedad auxiliar no hereda el ViewBuilder del protocolo View.
    @ViewBuilder private var productionRunner: some View {
        #if canImport(Translation)
        if #available(iOS 18.0, *) {
            AppleTranslationRunner(job: job, progress: progress, finish: finish)
        } else { Color.clear.task { finish(.failure(TranslationFailure.unsupported)) } }
        #else
        Color.clear.task { finish(.failure(TranslationFailure.unsupported)) }
        #endif
    }
}

#if canImport(Translation)
@available(iOS 18.0, *)
@MainActor
private struct AppleTranslationRunner: View {
    let job: TranslationJob
    let progress: (Int) -> Void
    let finish: (Result<[ReviewParagraph], Error>) -> Void
    var body: some View {
        Color.clear.translationTask(source: Locale.Language(identifier: job.plan.language.code), target: Locale.Language(identifier: job.plan.target.code)) { @MainActor translator in
            do {
                let availability = await LanguageAvailability().status(
                    from: Locale.Language(identifier: job.plan.language.code),
                    to: Locale.Language(identifier: job.plan.target.code))
                guard availability != .unsupported else { throw TranslationFailure.unsupportedPair }
                try await translator.prepareTranslation()
                var translated: [ReviewParagraph] = []
                // Procesar párrafos completos conserva contexto y permite cancelar entre solicitudes.
                for paragraph in job.source {
                    try Task.checkCancellation()
                    let text: String
                    if paragraph.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { text = "" }
                    else { text = try await PersonalVocabulary.translate(paragraph.text, terms: job.vocabulary) {
                        try await translator.translate($0).targetText
                    } }
                    translated.append(ReviewParagraph(id: paragraph.id, text: text))
                    progress(translated.count)
                }
                try Task.checkCancellation()
                finish(.success(translated))
            } catch { finish(.failure(error)) }
        }
    }
}
#endif


/// Stored display preference; capture and translation state are independent.
enum LiveBilingualLayout: String, CaseIterable, Identifiable {
    case interleaved, columns
    var id: Self { self }
    var title: String { self == .columns ? "Columns" : "Interleaved" }
}

/// One paired row, one scroll view. Both cards share a width and the taller card's height.
/// Measuring without a height limit keeps long paragraphs and accessibility text complete.
private struct LiveBilingualColumnsLayout: Layout {
    var spacing: CGFloat = 12

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let width = max(0, proposal.width.flatMap { $0.isFinite ? $0 : nil }
            ?? ((subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0) * 2 + spacing))
        let column = max(0, (width - spacing) / 2)
        let height = subviews.map { $0.sizeThatFits(ProposedViewSize(width: column, height: nil)).height }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let column = max(0, (bounds.width - spacing) / 2)
        for (index, view) in subviews.enumerated() {
            view.place(at: CGPoint(x: bounds.minX + CGFloat(index) * (column + spacing), y: bounds.minY),
                       anchor: .topLeading, proposal: ProposedViewSize(width: column, height: bounds.height))
        }
    }
}

/// Presentation bridge for the fullscreen control row. No capture/translation action is exposed.
struct LiveReaderFollowControl: Equatable {
    let id: UUID
    let following: Binding<Bool>
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}

struct LiveReaderFollowControlKey: PreferenceKey {
    static var defaultValue: LiveReaderFollowControl? = nil
    static func reduce(value: inout LiveReaderFollowControl?, nextValue: () -> LiveReaderFollowControl?) {
        if let next = nextValue() { value = next }
    }
}

/// Panel experimental: captura y traducción tienen ciclos independientes. Un fallo de traducción
/// se muestra aquí sin detener el micrófono. Se procesa como máximo un lote de cuatro párrafos.
@MainActor
struct LiveSpanishView: View {
    @Environment(\.scenePhase) private var phase
    let paragraphs: [ReviewParagraph]
    let fontSize: Double
    var language: CaptureLanguage = .english
    var target: CaptureLanguage = .spanish
    var display: LiveCaptionDisplay = .translation
    var layout: LiveBilingualLayout = .interleaved
    var provisionalText = ""
    var lineSpacing: Double = 4
    var bold = false
    var ruled = false
    var highContrast = false
    var englishColor: LanguageColor = .blue
    var spanishColor: LanguageColor = .green
    var frenchColor: LanguageColor = .purple
    var koreanColor: LanguageColor = .orange
    var japaneseColor: LanguageColor = .purple
    var chineseColor: LanguageColor = .orange
    var germanColor: LanguageColor = .purple
    var dutchColor: LanguageColor = .orange
    var russianColor: LanguageColor = .green
    var italianColor: LanguageColor = .green
    var hindiColor: LanguageColor = .orange
    var compact = false
    var tighterSpacing = false
    var bottomContentInset: CGFloat = 0
    var emptyHint: LocalizedStringKey? = "Tap Start Recording to begin."
    var paragraphStartTimes: [UUID: Double] = [:]
    var provisionalStartTime: Double? = nil
    private func color(for language: CaptureLanguage) -> LanguageColor {
        switch language { case .english: englishColor; case .spanish: spanishColor; case .french: frenchColor; case .korean: koreanColor; case .japanese: japaneseColor; case .chinese: chineseColor; case .german: germanColor; case .dutch: dutchColor; case .russian: russianColor; case .italian: italianColor; case .hindi: hindiColor }
    }
    @State private var buffer = LiveTranslationBuffer()
    @State private var job: TranslationJob?
    @State private var failure: String?
    @State private var follow = true
    @State private var followControlID = UUID()
    var body: some View {
        VStack(spacing: 4) {
            if !compact && (!buffer.source.isEmpty || !provisionalText.isEmpty) {
            HStack {
                Text(display == .both ? "\(language.name) → \(target.name)" : "\(target.name)").font(.caption)
                Spacer()

            }.padding(.horizontal)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: tighterSpacing ? 8 : 12) {
                        if buffer.source.isEmpty && provisionalText.isEmpty, let emptyHint {
                            CommunicationEmptyHint(title: emptyHint)
                        }
                        ForEach(buffer.source) { paragraph in
                            paragraphPair(paragraph).id(paragraph.id)
                        }
                        if display == .both && !provisionalText.isEmpty {
                            if usesColumns {
                                columns(original: provisionalText, translated: nil, provisional: true, id: "provisional", start: provisionalStartTime)
                            } else {
                                VStack(alignment: .leading, spacing: 8) {
                                    ListeningParagraphHeader(title: Text("Original \(language.name)"), start: provisionalStartTime,
                                        identifier: "listeningProvisionalTime")
                                    Text("Live · may change").font(.caption).foregroundStyle(.secondary)
                                    readerText(provisionalText)
                                        .accessibilityIdentifier("liveBilingualProvisional")
                                }.modifier(LiveLanguageCard(color: color(for: language), highContrast: highContrast))
                            }
                        }
                        Color.clear.frame(height: 1 + bottomContentInset).id("translationBottom")
                    }.padding(.horizontal, 16).padding(.vertical, tighterSpacing ? 12 : 16)
                }
                .accessibilityIdentifier("liveTranslationReader")
                .accessibilityValue(Text(uiKey(follow ? "Following live captions" : "Reading earlier captions")))
                .preference(key: LiveReaderFollowControlKey.self, value:
                    compact && !follow && (!buffer.source.isEmpty || !provisionalText.isEmpty)
                    ? LiveReaderFollowControl(id: followControlID, following: $follow) : nil)
                .accessibilityAction(named: "Read earlier captions") { follow = false }
                .overlay(alignment: .bottomTrailing) {
                    if !follow && !compact {
                        ReturnToLiveButton { follow = true }
                            .accessibilityIdentifier("liveTranslationFollowButton").padding(12)
                    }
                }
                .simultaneousGesture(DragGesture(minimumDistance: 10).onChanged { value in
                    if value.translation.height > 10 { follow = false }
                })
                .onChange(of: buffer.translated) { _, _ in scrollIfFollowing(proxy) }
                .onChange(of: paragraphs) { _, _ in scrollIfFollowing(proxy) }
                .onChange(of: provisionalText) { _, _ in scrollIfFollowing(proxy) }
                .onChange(of: display) { _, _ in scrollIfFollowing(proxy) }
                .onChange(of: layout) { _, _ in scrollIfFollowing(proxy) }
                .onChange(of: bottomContentInset) { _, _ in scrollIfFollowing(proxy) }
                .onChange(of: paragraphStartTimes) { _, _ in scrollIfFollowing(proxy) }
                .onChange(of: provisionalStartTime) { _, _ in scrollIfFollowing(proxy) }
                .onChange(of: tighterSpacing) { _, _ in scrollIfFollowing(proxy) }
                .onChange(of: follow) { _, _ in scrollIfFollowing(proxy) }
            }
            if let failure {
                Text(LocalizedStringKey(failure)).font(.caption).padding(.horizontal)
                if !compact { Button("Retry translation") { self.failure = nil; schedule() } }
            } else if !compact {
                Text(uiKey(job == nil ? "After stopping, choose Save Session to keep the original. Live translation preview is not saved." : "Translating confirmed text…"))
                    .font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16).padding(.vertical, 8)
            }
        }
        .background {
            if let job {
                TranslationRunner(job: job, progress: { _ in }) { result in
                    guard self.job?.id == job.id else { return }
                    self.job = nil
                    do { try buffer.accept(result.get(), for: job.source); schedule() }
                    catch is CancellationError { }
                    catch { failure = error.localizedDescription }
                }.id(job.id)
            }
        }
        .onAppear { buffer.synchronize(paragraphs); schedule() }
        .onChange(of: paragraphs) { _, values in
            buffer.synchronize(values)
            if values.isEmpty { job = nil; failure = nil }
            schedule()
        }
        .onChange(of: phase) { _, state in
            if state == .active { schedule() } else { job = nil }
        }
        .onDisappear { job = nil }
    }
    // El UUID enlaza ambos textos. Cambiar la presentación no reinicia la cola ni el micrófono.
    private var usesColumns: Bool { display == .both && layout == .columns }

    @ViewBuilder private func paragraphPair(_ paragraph: ReviewParagraph) -> some View {
        if usesColumns {
            columns(original: paragraph.text, translated: buffer.translated[paragraph.id], provisional: false, id: paragraph.id.uuidString, start: paragraphStartTimes[paragraph.id])
        } else {
            interleavedParagraphPair(paragraph)
        }
    }

    private func columns(original: String, translated: String?, provisional: Bool, id: String, start: Double?) -> some View {
        LiveBilingualColumnsLayout {
            VStack(alignment: .leading, spacing: 8) {
                ListeningParagraphHeader(title: Text("Original \(language.name)"), start: start,
                    identifier: provisional ? "listeningProvisionalTime" : "listeningOriginalTime-" + id)
                if provisional { Text("Live · may change").font(.caption).foregroundStyle(.secondary) }
                readerText(original)
                    .accessibilityIdentifier(provisional ? "liveBilingualProvisional" : "liveOriginal-" + id)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .modifier(LiveLanguageCard(color: color(for: language), highContrast: highContrast))
            .accessibilityIdentifier("liveOriginalCard-" + id)
            VStack(alignment: .leading, spacing: 8) {
                ListeningParagraphHeader(title: Text("Translation \(target.name)"), start: start,
                    identifier: "listeningTranslationTime-" + id)
                if let translated {
                    readerText(translated).accessibilityIdentifier("liveTranslated-" + id)
                } else {
                    Text("Waiting for translation…").font(.caption).foregroundStyle(.secondary)
                        .accessibilityIdentifier("liveTranslationPending-" + id)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .modifier(LiveLanguageCard(color: color(for: target), highContrast: highContrast))
            .accessibilityIdentifier("liveTranslationCard-" + id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("liveColumnPair-" + id)
        .transaction { $0.animation = nil }
    }

    private func interleavedParagraphPair(_ paragraph: ReviewParagraph) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if display == .both {
                VStack(alignment: .leading, spacing: 8) {
                    ListeningParagraphHeader(title: Text("Original \(language.name)"), start: paragraphStartTimes[paragraph.id],
                        identifier: "listeningOriginalTime-" + paragraph.id.uuidString)
                    readerText(paragraph.text)
                        .accessibilityIdentifier("liveOriginal-" + paragraph.id.uuidString)
                }.modifier(LiveLanguageCard(color: color(for: language), highContrast: highContrast))
            }
            // Keep the destination card stable while its text arrives. Translation-only
            // never inserts an original-language fallback that would immediately disappear.
            VStack(alignment: .leading, spacing: 8) {
                if display == .both || paragraphStartTimes[paragraph.id] != nil {
                    ListeningParagraphHeader(title: display == .both ? Text("Translation \(target.name)") : nil,
                        start: paragraphStartTimes[paragraph.id], identifier: "listeningTranslationTime-" + paragraph.id.uuidString)
                }
                if let translated = buffer.translated[paragraph.id] {
                    readerText(translated)
                        .accessibilityIdentifier("liveTranslated-" + paragraph.id.uuidString)
                } else {
                    Text("Waiting for translation…").font(.caption).foregroundStyle(.secondary)
                        .accessibilityIdentifier("liveTranslationPending-" + paragraph.id.uuidString)
                }
            }.modifier(LiveLanguageCard(color: color(for: target), highContrast: highContrast))
                .accessibilityIdentifier("liveTranslationCard-" + paragraph.id.uuidString)
        }.frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .contain)
    }
    private func readerText(_ text: String) -> some View {
        ReaderParagraph(text: text, points: fontSize, spacing: lineSpacing, bold: bold, ruled: ruled)
    }
    private func scrollIfFollowing(_ proxy: ScrollViewProxy) {
        if follow { proxy.scrollTo("translationBottom", anchor: .bottom) }
    }
    private func schedule() {
        guard phase == .active, job == nil, failure == nil, !buffer.pending.isEmpty else { return }
        job = TranslationJob(plan: IncrementalTranslation(source: buffer.pending, previous: nil, language: language, targetLanguage: target))
    }
}

/// The language palette is shared with conversation buttons and saved-session cards.
/// Paper remains the reader background; it does not override language identity.
/// Labels and high contrast remain usable without color perception.
struct LiveLanguageCard: ViewModifier {
    let color: LanguageColor
    let highContrast: Bool
    var enabled = true
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    private var strongContrast: Bool { highContrast || contrast == .increased }
    private var accent: Color { color.accent }
    private var fill: Color { color.background(scheme, highContrast: strongContrast) }

    @ViewBuilder func body(content: Content) -> some View {
        if enabled {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .foregroundStyle(Color.primary)
                .background {
                    RoundedRectangle(cornerRadius: AppInterface.cornerRadius, style: .continuous)
                        .fill(fill)
                        .shadow(color: .black.opacity(strongContrast ? 0 : 0.12), radius: 3, x: 0, y: 2)
                        .overlay {
                            RoundedRectangle(cornerRadius: AppInterface.cornerRadius, style: .continuous)
                                .strokeBorder(strongContrast ? Color.primary : accent.opacity(0.4), lineWidth: strongContrast ? 2 : 1)
                        }
                        .accessibilityHidden(true)
                }
        } else {
            content
        }
    }
}

/// Check before opening the microphone. A supported pair may still need Apple's consent/download sheet.
@MainActor
struct TranslationCompatibilityNotice: View {
    let source: CaptureLanguage
    let target: CaptureLanguage
    @Binding var available: Bool
    @State private var message: String?
    var body: some View {
        Group {
            if let message {
                Label(LocalizedStringKey(message), systemImage: "info.circle")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("translationCompatibilityNotice")
            }
        }
        .task(id: source.rawValue + target.rawValue) {
            message = nil
            available = false
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--ui-test-live-translation") {
                available = true
                return
            }
            #endif
            #if canImport(Translation)
            let status = await LanguageAvailability().status(
                from: Locale.Language(identifier: source.code), to: Locale.Language(identifier: target.code))
            guard !Task.isCancelled else { return }
            switch status {
            case .installed: available = true
            case .supported:
                available = true
                message = "These translation languages need a download. Connect to the Internet and accept Apple's download prompt when translating."
            case .unsupported:
                message = "This language pair is not supported on this device. Choose another translation language."
            @unknown default:
                message = "Translation availability could not be checked. Try selecting the languages again."
            }
            #else
            message = "This app build does not include the translation engine. Install the latest version from TestFlight or the App Store."
            #endif
        }
    }
}
