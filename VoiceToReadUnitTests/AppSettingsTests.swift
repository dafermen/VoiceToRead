import XCTest
import UIKit
import CoreText
import SwiftUI
@testable import VoiceToRead

@MainActor
final class AppSettingsTests: XCTestCase {
    func testParticipantActionsUseTheirLanguageWithoutChangingStoredIdentifiers() {
        XCTAssertEqual(CaptureLanguage.spanish.rawValue, "es-ES")
        XCTAssertEqual(CaptureLanguage.chinese.code, "zh-Hans")
        XCTAssertEqual(CaptureLanguage.spanish.speakAction, "Hablar en español")
        XCTAssertEqual(CaptureLanguage.spanish.finishAction, "Terminar y traducir")
        XCTAssertEqual(CaptureLanguage.english.speakAction, "Speak English")
        XCTAssertEqual(CaptureLanguage.french.speakAction, "Parler français")
        for language in CaptureLanguage.allCases {
            XCTAssertFalse(language.speakAction.isEmpty)
            XCTAssertFalse(language.finishAction.isEmpty)
        }
    }

    func testJapaneseAndSimplifiedChineseSettingsSurviveReopening() {
        let name = UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = AppSettings(defaults: defaults)
        settings.captureLanguage = .japanese
        settings.translationLanguage = .chinese
        settings.japaneseColor = .green
        settings.chineseColor = .blue
        let reopened = AppSettings(defaults: defaults)
        XCTAssertEqual(reopened.captureLanguage, .japanese)
        XCTAssertEqual(reopened.translationLanguage, .chinese)
        XCTAssertEqual(reopened.color(for: .japanese), .green)
        XCTAssertEqual(reopened.color(for: .chinese), .blue)
        XCTAssertEqual(reopened.interfaceLanguage, settings.interfaceLanguage)
    }


    func testConversationHomeDefaultsAndReversiblePreferencePreserveCaptureSettings() {
        let name = UUID().uuidString; let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = AppSettings(defaults: defaults)
        XCTAssertTrue(settings.conversationHome)
        XCTAssertTrue(settings.showButtonNames)
        settings.captureLanguage = .korean
        settings.showButtonNames = false
        settings.conversationHome = false
        let restored = AppSettings(defaults: defaults)
        XCTAssertFalse(restored.conversationHome)
        XCTAssertFalse(restored.showButtonNames)
        XCTAssertEqual(restored.captureLanguage, .korean)
        restored.conversationHome = true
        XCTAssertTrue(AppSettings(defaults: defaults).conversationHome)
        XCTAssertEqual(restored.captureLanguage, .korean)
    }

    func testFourLanguagesPersistSeparateFromInterfaceAndPreventSamePair() {
        let name = UUID().uuidString; let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = AppSettings(defaults: defaults)
        XCTAssertEqual(settings.captureLanguage, .english)
        XCTAssertEqual(settings.translationLanguage, .spanish)
        settings.captureLanguage = .french; settings.translationLanguage = .korean
        settings.frenchColor = .orange
        let restored = AppSettings(defaults: defaults)
        XCTAssertEqual(restored.captureLanguage, .french)
        XCTAssertEqual(restored.translationLanguage, .korean)
        XCTAssertEqual(restored.interfaceLanguage, .english)
        XCTAssertEqual(restored.color(for: .french), .orange)
        restored.captureLanguage = .korean
        XCTAssertNotEqual(restored.captureLanguage, restored.translationLanguage)
        defaults.set("ko-KR", forKey: "translationLanguage")
        let repaired = AppSettings(defaults: defaults)
        XCTAssertNotEqual(repaired.captureLanguage, repaired.translationLanguage)
    }

    func testLanguageColorsPersistRestoreAndDoNotChangeLanguages() {
        let name = UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = AppSettings(defaults: defaults)
        XCTAssertEqual(settings.color(for: .english), .blue)
        XCTAssertEqual(settings.color(for: .spanish), .green)
        settings.captureLanguage = .spanish; settings.interfaceLanguage = .english
        settings.englishColor = .orange; settings.spanishColor = .purple
        let restored = AppSettings(defaults: defaults)
        XCTAssertEqual(restored.color(for: .english), .orange)
        XCTAssertEqual(restored.color(for: .spanish), .purple)
        XCTAssertEqual(restored.captureLanguage, .spanish)
        XCTAssertEqual(restored.interfaceLanguage, .english)
        restored.restoreLanguageColors()
        XCTAssertEqual(AppSettings(defaults: defaults).englishColor, .blue)
        XCTAssertEqual(AppSettings(defaults: defaults).spanishColor, .green)
        XCTAssertEqual(restored.captureLanguage, .spanish)
        defaults.set("obsolete-color", forKey: "englishLanguageColor")
        defaults.set("obsolete-color", forKey: "spanishLanguageColor")
        XCTAssertEqual(AppSettings(defaults: defaults).englishColor, .blue)
        XCTAssertEqual(AppSettings(defaults: defaults).spanishColor, .green)
    }

    func testLanguagePaletteContrastWithBlackOrWhiteText() {
        func luminance(_ color: Color) -> Double {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            XCTAssertTrue(UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a))
            func linear(_ c: CGFloat) -> Double { c <= 0.04045 ? Double(c) / 12.92 : pow((Double(c) + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
        }
        for color in LanguageColor.allCases {
            XCTAssertGreaterThan((luminance(color.background(.light)) + 0.05) / 0.05, 7)
            XCTAssertGreaterThan(1.05 / (luminance(color.background(.dark)) + 0.05), 7)
            XCTAssertEqual(luminance(color.background(.light, highContrast: true)), 1, accuracy: 0.001)
            XCTAssertEqual(luminance(color.background(.dark, highContrast: true)), 0, accuracy: 0.001)
        }
    }

    func testAccessiblePreferencesPersistWithoutChangingCaptureLanguage() {
        let name = UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = AppSettings(defaults: defaults)
        XCTAssertFalse(settings.simpleMode); XCTAssertTrue(settings.showButtonNames)
        settings.simpleMode = true; settings.showButtonNames = true
        settings.focusedReading = true; settings.pauseHaptics = false; settings.preparationSeen = true
        let restored = AppSettings(defaults: defaults)
        XCTAssertTrue(restored.simpleMode && restored.showButtonNames && restored.focusedReading && restored.preparationSeen)
        XCTAssertFalse(restored.pauseHaptics)
        XCTAssertEqual(restored.captureLanguage, .english)
    }

    func testExpandedCaptionSizePersistsAndPreservesExistingChoices() {
        let name = UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertEqual(AppSettings(defaults: defaults).captionSize, 28)
        for size in [14.0, 16, 28, 44, 60] {
            let settings = AppSettings(defaults: defaults)
            settings.captionSize = size
            XCTAssertEqual(AppSettings(defaults: defaults).captionSize, size)
        }
        defaults.set(-5, forKey: "captionSize")
        XCTAssertEqual(AppSettings(defaults: defaults).captionSize, 14)
        XCTAssertEqual(CaptionTextSize.clamped(.nan), 28)
        XCTAssertEqual(CaptionTextSize.clamped(.infinity), 28)
    }

    func testPreferencesPersistAndInvalidValuesUseSafeDefaults() {
        let name = "VoiceToReadTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(200, forKey: "captionSize")
        defaults.set("invalid", forKey: "appearance")
        let settings = AppSettings(defaults: defaults)
        XCTAssertTrue(settings.saveAudio)
        XCTAssertFalse(settings.continueInBackground)
        XCTAssertEqual(settings.captionSize, 60)
        XCTAssertEqual(settings.appearance, .system)
        settings.lineSpacing = 12
        settings.boldCaptions = true
        settings.highContrast = true
        settings.saveAudio = true
        settings.continueInBackground = true
        settings.keepAwake = false
        let reloaded = AppSettings(defaults: defaults)
        XCTAssertEqual(reloaded.lineSpacing, 12)
        XCTAssertTrue(reloaded.boldCaptions)
        XCTAssertTrue(reloaded.highContrast)
        XCTAssertTrue(reloaded.saveAudio)
        XCTAssertTrue(reloaded.continueInBackground)
        XCTAssertFalse(reloaded.keepAwake)
    }

    func testCaptureLanguageAndPaperPersistWithEnglishDefault() {
        let name = UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = AppSettings(defaults: defaults)
        XCTAssertEqual(settings.captureLanguage, .english)
        XCTAssertEqual(settings.readerPaper, .system)
        XCTAssertFalse(settings.ruledPaper)
        settings.captureLanguage = .spanish; settings.readerPaper = .purple; settings.ruledPaper = true
        let restored = AppSettings(defaults: defaults)
        XCTAssertEqual(restored.captureLanguage, .spanish)
        XCTAssertEqual(restored.transcriptionLanguage, "es-ES")
        XCTAssertEqual(restored.readerPaper, .purple); XCTAssertTrue(restored.ruledPaper)
        defaults.set("unknown", forKey: "captureLanguage"); defaults.set("unknown", forKey: "readerPaper")
        XCTAssertEqual(AppSettings(defaults: defaults).captureLanguage, .english)
        XCTAssertEqual(AppSettings(defaults: defaults).readerPaper, .system)
    }

    func testAudioDefaultMigrationPreservesExistingChoices() {
        let name = UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        AppSettings.registerAudioDefault(existingInstallation: true, defaults: defaults)
        XCTAssertFalse(AppSettings(defaults: defaults).saveAudio)
        AppSettings.registerAudioDefault(existingInstallation: false, defaults: defaults)
        XCTAssertFalse(AppSettings(defaults: defaults).saveAudio)
        defaults.removeObject(forKey: "saveAudio")
        AppSettings.registerAudioDefault(existingInstallation: false, defaults: defaults)
        XCTAssertTrue(AppSettings(defaults: defaults).saveAudio)
        AppSettings.registerAudioDefault(existingInstallation: true, defaults: defaults)
        XCTAssertTrue(AppSettings(defaults: defaults).saveAudio)
    }

    func testInterfaceLanguagePersistsIndependentlyOfSpokenLanguage() {
        let name = UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = AppSettings(defaults: defaults)
        XCTAssertEqual(settings.interfaceLanguage, .english)
        settings.interfaceLanguage = .spanish
        XCTAssertEqual(settings.captureLanguage, .english)
        settings.captureLanguage = .spanish
        settings.interfaceLanguage = .english
        let restored = AppSettings(defaults: defaults)
        XCTAssertEqual(restored.interfaceLanguage, .english)
        XCTAssertEqual(restored.captureLanguage, .spanish)
        defaults.set("unknown", forKey: "interfaceLanguage")
        XCTAssertEqual(AppSettings(defaults: defaults).interfaceLanguage, .english)
        XCTAssertEqual(InterfaceLocalization.string("Save Session", language: .spanish), "Guardar sesión")
        XCTAssertEqual(InterfaceLocalization.string("Practicar idioma", language: .english), "Language practice")
    }

    func testNotebookRulesReflowBelowGlyphsWithoutOverlappingNextLine() {
        let view = NotebookTextView()
        let text = "Reading gyp. Pause and resume without moving the rules. A longer paragraph wraps on narrow screens.\nNext paragraph with descenders: gyjpq."
        for size: CGFloat in [20, 28, 44, 70] {
            for spacing: Double in [0, 4, 16] {
                view.configure(text: text, points: size, spacing: spacing, bold: true, dark: false)
                var heights: [CGFloat] = []
                for width: CGFloat in [280, 700, 280] {
                    let measured = view.measuredSize(width: width)
                    heights.append(measured.height)
                    let layout = view.layoutManager as! NotebookLayoutManager
                    let range = layout.glyphRange(for: view.textContainer)
                    let rules = layout.rules(for: range)
                    var glyphBounds: [CGRect] = []
                    // Check actual ink bounds independently from the rule's UIFont metrics.
                    let font = CTFontCreateWithName(UIFont.systemFont(ofSize: size, weight: .semibold).fontName as CFString, size, nil)
                    layout.enumerateLineFragments(forGlyphRange: range) { fragment, _, _, glyphs, _ in
                        var ink = CGRect.null
                        for index in glyphs.location..<NSMaxRange(glyphs) {
                            var glyph = layout.glyph(at: index)
                            var box = CGRect.zero
                            CTFontGetBoundingRectsForGlyphs(font, .horizontal, &glyph, &box, 1)
                            if box.isEmpty { continue }
                            let baseline = fragment.minY + layout.location(forGlyphAt: index).y
                            ink = ink.union(CGRect(x: 0, y: baseline - box.maxY, width: 1, height: box.height))
                        }
                        glyphBounds.append(ink)
                    }
                    XCTAssertEqual(rules.count, glyphBounds.count)
                    XCTAssertGreaterThan(rules.count, 1)
                    for index in rules.indices {
                        XCTAssertGreaterThan(rules[index].minY, glyphBounds[index].maxY)
                        XCTAssertLessThan(rules[index].maxY, measured.height)
                        XCTAssertEqual(rules[index].width, width)
                        if index + 1 < rules.count {
                            XCTAssertLessThanOrEqual(rules[index].maxY, glyphBounds[index + 1].minY)
                        }
                    }
                }
                XCTAssertGreaterThan(heights[0], heights[1])
                XCTAssertEqual(heights[0], heights[2], "Restoring portrait must restore the same line positions")
            }
        }
    }

    func testNoiseReductionIsOptInAndPersistsIndependently() {
        let name = UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = AppSettings(defaults: defaults)
        XCTAssertFalse(settings.reduceBackgroundNoise)
        settings.reduceBackgroundNoise = true
        let restored = AppSettings(defaults: defaults)
        XCTAssertTrue(restored.reduceBackgroundNoise)
        XCTAssertTrue(restored.saveAudio)
        XCTAssertEqual(restored.captureLanguage, .english)
        restored.reduceBackgroundNoise = false
        XCTAssertFalse(AppSettings(defaults: defaults).reduceBackgroundNoise)
    }

    func testUnknownOrLowCapacityIsNotReportedReady() {
        XCTAssertFalse(StorageReadiness(availableBytes: nil).ready)
        XCTAssertFalse(StorageReadiness(availableBytes: 1).ready)
        XCTAssertTrue(StorageReadiness(availableBytes: StorageReadiness.minimumBytes).ready)
    }
}


extension AppSettingsTests {
    private func voice(_ id: String, _ locale: String, _ gender: PlaybackVoiceChoice.Gender, quality: Int = 1) -> PlaybackVoiceChoice {
        PlaybackVoiceChoice(id: id, name: id, locale: locale, gender: gender, quality: quality)
    }
    func testAutomaticSpanishPrioritizesMexicanMaleAndThenQuality() {
        let voices = [voice("Spain", "es-ES", .female, quality: 3), voice("MexicoWoman", "es-MX", .female, quality: 3),
                      voice("MexicoMan", "es-MX", .male), voice("MexicoManEnhanced", "es-MX", .male, quality: 2),
                      voice("USMan", "es-US", .male, quality: 3)]
        XCTAssertEqual(PlaybackVoicePreference.identifier(for: .spanish, voices: voices, saved: "", systemDefault: "Spain"), "MexicoManEnhanced")
        XCTAssertEqual(PlaybackVoicePreference.identifier(for: .spanish, voices: Array(voices.reversed()), saved: "", systemDefault: "Spain"), "MexicoManEnhanced")
        XCTAssertEqual(PlaybackVoicePreference.identifier(for: .spanish, voices: voices, saved: "Spain", systemDefault: "Spain"), "Spain", "An explicit choice must override the automatic preference")
    }
    func testVoiceFallbackNeverUsesAnotherLanguageAndKeepsOtherSystemDefaults() {
        let voices = [voice("Spain", "es-ES", .female), voice("Mexico", "es_MX", .male),
                      voice("EnglishUS", "en-US", .male, quality: 3), voice("EnglishUK", "en-GB", .female)]
        XCTAssertEqual(PlaybackVoicePreference.identifier(for: .spanish, voices: voices, saved: "EnglishUS", systemDefault: "Spain"), "Mexico")
        XCTAssertEqual(PlaybackVoicePreference.identifier(for: .spanish, voices: voices, saved: "Removed", systemDefault: "Spain"), "Mexico")
        XCTAssertEqual(PlaybackVoicePreference.identifier(for: .english, voices: voices, saved: "", systemDefault: "EnglishUK"), "EnglishUK")
        XCTAssertEqual(PlaybackVoicePreference.identifier(for: .english, voices: voices, saved: "EnglishUS", systemDefault: "EnglishUK"), "EnglishUS")
        XCTAssertNil(PlaybackVoicePreference.identifier(for: .french, voices: voices, saved: "EnglishUS", systemDefault: "EnglishUS"))
        XCTAssertNil(PlaybackVoicePreference.identifier(for: .spanish, voices: [], saved: "Mexico", systemDefault: nil))
    }
    func testVoiceChoicesStayWithinSupportedLanguageAndMandarinExcludesCantonese() {
        let voices = [voice("CN", "zh-CN", .female), voice("TW", "zh-TW", .male), voice("HK", "zh-HK", .female),
                      voice("Yue", "yue-HK", .male), voice("JP", "ja-JP", .female), voice("FR", "fr-CA", .male)]
        XCTAssertEqual(Set(PlaybackVoicePreference.choices(for: .chinese, in: voices).map(\.id)), Set(["CN", "TW"]))
        XCTAssertEqual(PlaybackVoicePreference.choices(for: .japanese, in: voices).map(\.id), ["JP"])
        XCTAssertEqual(PlaybackVoicePreference.choices(for: .french, in: voices).map(\.id), ["FR"])
    }
    func testVoicePreferencePersistsPerLanguageWithoutChangingCaptureOrTranslation() {
        let name = UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = AppSettings(defaults: defaults)
        settings.captureLanguage = .spanish; settings.translationLanguage = .japanese
        let before = defaults.dictionaryRepresentation()
        PlaybackVoicePreference.save("chosen-mexican-voice", for: .spanish, defaults: defaults)
        PlaybackVoicePreference.save("chosen-french-voice", for: .french, defaults: defaults)
        XCTAssertEqual(PlaybackVoicePreference.saved(for: .spanish, defaults: UserDefaults(suiteName: name)!), "chosen-mexican-voice")
        XCTAssertEqual(PlaybackVoicePreference.saved(for: .french, defaults: defaults), "chosen-french-voice")
        let reopened = AppSettings(defaults: defaults)
        XCTAssertEqual(reopened.captureLanguage, .spanish); XCTAssertEqual(reopened.translationLanguage, .japanese)
        for (key, value) in before {
            XCTAssertEqual(defaults.object(forKey: key) as? NSObject, value as? NSObject, "Voice selection changed unrelated preference: \(key)")
        }
        _ = PlaybackVoicePreference.identifier(for: .spanish, voices: [], saved: PlaybackVoicePreference.saved(for: .spanish, defaults: defaults), systemDefault: nil)
        XCTAssertEqual(PlaybackVoicePreference.saved(for: .spanish, defaults: defaults), "chosen-mexican-voice", "A removed voice must not erase the saved choice")
        PlaybackVoicePreference.save("", for: .spanish, defaults: defaults)
        XCTAssertNil(defaults.object(forKey: PlaybackVoicePreference.key(.spanish)))
        XCTAssertEqual(PlaybackVoicePreference.saved(for: .french, defaults: defaults), "chosen-french-voice")
    }
}


extension AppSettingsTests {
    func testListeningParagraphTimePreferenceDefaultsOffAndPersistsIndependently() {
        let name = UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = AppSettings(defaults: defaults)
        XCTAssertFalse(settings.showListeningParagraphTimes)
        let source = settings.captureLanguage; let target = settings.translationLanguage
        let size = settings.captionSize; let audio = settings.saveAudio
        settings.showListeningParagraphTimes = true
        let reopened = AppSettings(defaults: defaults)
        XCTAssertTrue(reopened.showListeningParagraphTimes)
        XCTAssertEqual(reopened.captureLanguage, source)
        XCTAssertEqual(reopened.translationLanguage, target)
        XCTAssertEqual(reopened.captionSize, size)
        XCTAssertEqual(reopened.saveAudio, audio)
        reopened.showListeningParagraphTimes = false
        XCTAssertFalse(AppSettings(defaults: defaults).showListeningParagraphTimes)
    }
}


extension AppSettingsTests {
    func testGermanDutchRussianPersistAndRestoreTheirOwnColors() throws {
        let suite = "AdditionalAppleLanguages-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let languages: [CaptureLanguage] = [.german, .dutch, .russian]
        XCTAssertEqual(languages.map(\.rawValue), ["de-DE", "nl-NL", "ru-RU"])
        XCTAssertEqual(languages.map(\.code), ["de", "nl", "ru"])
        XCTAssertEqual(languages.map { $0.mode.fileSuffix }, ["de", "nl", "ru"])
        let settings = AppSettings(defaults: defaults)
        settings.interfaceLanguage = .spanish
        settings.germanColor = .green; settings.dutchColor = .blue; settings.russianColor = .orange
        for language in languages {
            settings.captureLanguage = language
            settings.translationLanguage = .english
            let reopened = AppSettings(defaults: defaults)
            XCTAssertEqual(reopened.captureLanguage, language)
            XCTAssertEqual(reopened.translationLanguage, .english)
            XCTAssertEqual(reopened.interfaceLanguage, .spanish)
            XCTAssertEqual(try JSONDecoder().decode(CaptureLanguage.self, from: JSONEncoder().encode(language)), language)
            XCTAssertFalse(language.greeting.isEmpty)
            XCTAssertFalse(PlaybackVoicePreference.sample(for: language).isEmpty)
            settings.translationLanguage = language
            settings.captureLanguage = language
            XCTAssertEqual(settings.translationLanguage, .english, "The target must differ from the new source")
        }
        let reopened = AppSettings(defaults: defaults)
        XCTAssertEqual(reopened.color(for: .german), .green)
        XCTAssertEqual(reopened.color(for: .dutch), .blue)
        XCTAssertEqual(reopened.color(for: .russian), .orange)
        reopened.restoreLanguageColors()
        let restored = AppSettings(defaults: defaults)
        XCTAssertEqual(restored.color(for: .german), .purple)
        XCTAssertEqual(restored.color(for: .dutch), .orange)
        XCTAssertEqual(restored.color(for: .russian), .green)
        XCTAssertEqual(restored.interfaceLanguage, .spanish)
    }

    func testNewAppleLanguageVoicesStayWithinTheirLanguage() {
        let voices = [voice("DE", "de-DE", .female), voice("AT", "de_AT", .male),
                      voice("NL", "nl-NL", .female), voice("BE", "nl_BE", .male),
                      voice("RU", "ru-RU", .female), voice("EN", "en-US", .male)]
        XCTAssertEqual(Set(PlaybackVoicePreference.choices(for: .german, in: voices).map(\.id)), Set(["DE", "AT"]))
        XCTAssertEqual(Set(PlaybackVoicePreference.choices(for: .dutch, in: voices).map(\.id)), Set(["NL", "BE"]))
        XCTAssertEqual(PlaybackVoicePreference.choices(for: .russian, in: voices).map(\.id), ["RU"])
        for language in [CaptureLanguage.german, .dutch, .russian] {
            let candidates = PlaybackVoicePreference.choices(for: language, in: voices)
            let expected = candidates.last!.id
            XCTAssertEqual(PlaybackVoicePreference.identifier(for: language, voices: voices, saved: expected, systemDefault: "EN"), expected)
            XCTAssertTrue(candidates.contains { $0.id == PlaybackVoicePreference.identifier(for: language, voices: voices, saved: "EN", systemDefault: "EN") })
            XCTAssertNil(PlaybackVoicePreference.identifier(for: language, voices: [voice("EN", "en-US", .male)], saved: "EN", systemDefault: "EN"))
        }
    }
}


extension AppSettingsTests {
    func testEnglishLearningIsHiddenForNewAndExistingPreferencesUntilEnabled() throws {
        let suite = "OptionalEnglishLearning-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertFalse(AppSettings(defaults: defaults).englishLearningEnabled)
        defaults.set("es-ES", forKey: "captureLanguage")
        defaults.set("de-DE", forKey: "translationLanguage")
        defaults.set(true, forKey: "showButtonNames")
        let existing = AppSettings(defaults: defaults)
        XCTAssertFalse(existing.englishLearningEnabled)
        XCTAssertEqual(existing.captureLanguage, .spanish)
        XCTAssertEqual(existing.translationLanguage, .german)
        XCTAssertTrue(existing.showButtonNames)
    }

    func testLearningVisibilityPersistsIndependentlyAndNeverClearsSavedPreferences() throws {
        let suite = "LearningVisibilityPersistence-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let marks = VerbLibraryMarks(favorites: ["become"], completed: ["be"])
        defaults.set(marks.data, forKey: "verbMarksSentinel")
        defaults.set(CaptureLanguage.russian.rawValue, forKey: "guidedLessonSupportLocale")
        let settings = AppSettings(defaults: defaults)
        settings.captureLanguage = .spanish; settings.translationLanguage = .german
        settings.interfaceLanguage = .spanish
        settings.englishLearningEnabled = true
        let enabled = AppSettings(defaults: defaults)
        XCTAssertTrue(enabled.englishLearningEnabled)
        enabled.englishLearningEnabled = false
        let hidden = AppSettings(defaults: defaults)
        XCTAssertFalse(hidden.englishLearningEnabled)
        XCTAssertEqual(hidden.captureLanguage, .spanish)
        XCTAssertEqual(hidden.translationLanguage, .german)
        XCTAssertEqual(hidden.interfaceLanguage, .spanish)
        XCTAssertEqual(defaults.data(forKey: "verbMarksSentinel"), marks.data)
        XCTAssertEqual(defaults.string(forKey: "guidedLessonSupportLocale"), CaptureLanguage.russian.rawValue)
        hidden.englishLearningEnabled = true
        XCTAssertTrue(AppSettings(defaults: defaults).englishLearningEnabled)
    }
}


extension AppSettingsTests {
    func testItalianProfilePersistsWithoutChangingInterfaceOrLearningVisibility() throws {
        let suite = "ItalianProfile-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AppSettings(defaults: defaults)
        settings.interfaceLanguage = .spanish
        settings.captureLanguage = .italian
        settings.translationLanguage = .english
        settings.italianColor = .purple
        let reopened = AppSettings(defaults: defaults)
        XCTAssertEqual(reopened.captureLanguage, .italian)
        XCTAssertEqual(reopened.translationLanguage, .english)
        XCTAssertEqual(reopened.interfaceLanguage, .spanish)
        XCTAssertFalse(reopened.englishLearningEnabled)
        XCTAssertEqual(reopened.color(for: .italian), .purple)
        XCTAssertEqual(CaptureLanguage.italian.code, "it")
        XCTAssertEqual(CaptureLanguage.italian.mode.fileSuffix, "it")
        XCTAssertEqual(CaptureLanguage.italian.greeting, "Ciao")
        XCTAssertEqual(try JSONDecoder().decode(CaptureLanguage.self,
            from: JSONEncoder().encode(CaptureLanguage.italian)), .italian)
        reopened.restoreLanguageColors()
        XCTAssertEqual(AppSettings(defaults: defaults).italianColor, .green)
        XCTAssertEqual(reopened.captureLanguage, .italian)
    }

    func testItalianVoicesAcceptItalianVariantsAndRejectOtherLanguages() {
        let voices = [voice("IT", "it-IT", .female), voice("CH", "it_CH", .male),
                      voice("EN", "en-US", .female), voice("ES", "es-ES", .male)]
        XCTAssertEqual(Set(PlaybackVoicePreference.choices(for: .italian, in: voices).map(\.id)),
                       Set(["IT", "CH"]))
        XCTAssertEqual(PlaybackVoicePreference.identifier(for: .italian, voices: voices,
            saved: "CH", systemDefault: "EN"), "CH")
        XCTAssertNil(PlaybackVoicePreference.identifier(for: .italian,
            voices: [voice("EN", "en-US", .female)], saved: "EN", systemDefault: "EN"))
        XCTAssertFalse(PlaybackVoicePreference.sample(for: .italian).isEmpty)
    }
}


extension AppSettingsTests {
    func testHindiProfileAndItsColorsPersistWithoutEnablingEnglishLearning() throws {
        let suite = "HindiProfile-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AppSettings(defaults: defaults)
        settings.interfaceLanguage = .spanish
        settings.captureLanguage = .hindi
        settings.translationLanguage = .italian
        settings.hindiColor = .blue
        let reopened = AppSettings(defaults: defaults)
        XCTAssertEqual(reopened.captureLanguage, .hindi)
        XCTAssertEqual(reopened.translationLanguage, .italian)
        XCTAssertEqual(reopened.interfaceLanguage, .spanish)
        XCTAssertFalse(reopened.englishLearningEnabled)
        XCTAssertEqual(reopened.color(for: .hindi), .blue)
        XCTAssertEqual(CaptureLanguage.hindi.rawValue, "hi-IN")
        XCTAssertEqual(CaptureLanguage.hindi.code, "hi")
        XCTAssertEqual(CaptureLanguage.hindi.mode.fileSuffix, "hi")
        XCTAssertEqual(CaptureLanguage.hindi.speakAction, "हिन्दी में बोलें")
        XCTAssertEqual(try JSONDecoder().decode(CaptureLanguage.self,
            from: JSONEncoder().encode(CaptureLanguage.hindi)), .hindi)
        reopened.captureLanguage = .italian
        XCTAssertEqual(reopened.translationLanguage, .english)
        reopened.restoreLanguageColors()
        XCTAssertEqual(AppSettings(defaults: defaults).hindiColor, .orange)
        XCTAssertEqual(reopened.interfaceLanguage, .spanish)
    }

    func testHindiVoiceSelectionDoesNotMistakeEnglishFromIndiaForHindi() {
        let voices = [voice("HI", "hi_IN", .female), voice("EN-IN", "en-IN", .male),
                      voice("IT", "it-IT", .female)]
        XCTAssertEqual(PlaybackVoicePreference.choices(for: .hindi, in: voices).map(\.id), ["HI"])
        XCTAssertEqual(PlaybackVoicePreference.identifier(for: .hindi, voices: voices,
            saved: "EN-IN", systemDefault: "EN-IN"), "HI")
        XCTAssertNil(PlaybackVoicePreference.identifier(for: .hindi,
            voices: [voice("EN-IN", "en-IN", .male)], saved: "EN-IN", systemDefault: "EN-IN"))
        XCTAssertFalse(PlaybackVoicePreference.sample(for: .hindi).isEmpty)
    }
}
