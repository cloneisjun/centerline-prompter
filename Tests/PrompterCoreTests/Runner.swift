import Foundation
import PrompterCore

private var failures: [String] = []
private func check(_ condition: Bool, _ detail: String, file: StaticString, line: UInt) {
    if !condition { failures.append("\(file):\(line): \(detail)") }
}
func expectEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    check(actual == expected, "\(message) expected \(expected), got \(actual)", file: file, line: line)
}
func expectNotEqual<T: Equatable>(_ a: T, _ b: T, file: StaticString = #filePath, line: UInt = #line) {
    check(a != b, "Values must differ", file: file, line: line)
}
func expectGreater<T: Comparable>(_ a: T, _ b: T, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    check(a > b, "\(message) expected \(a) > \(b)", file: file, line: line)
}
func expectLess<T: Comparable>(_ a: T, _ b: T, file: StaticString = #filePath, line: UInt = #line) {
    check(a < b, "Expected \(a) < \(b)", file: file, line: line)
}
func expectTrue(_ condition: Bool, file: StaticString = #filePath, line: UInt = #line) {
    check(condition, "Expected true", file: file, line: line)
}

@main
struct CoreChecks {
    static func main() {
        let suite = SpeechFollowerTests()
        let detection = LanguageDetectionTests()
        let tests: [(String, () -> Void)] = [
            ("Samples detect their own language", detection.testBundledSamplesDetectTheirOwnLanguage),
            ("Short and mixed scripts follow the dominant language", detection.testShortAndMixedScriptsFollowTheDominantLanguage),
            ("Scripts without letters keep the current language", detection.testScriptsWithoutLettersKeepTheCurrentChoice),
            ("Single-character scripts ignore unrelated long speech", suite.testSingleCharacterScriptIgnoresUnrelatedLongSpeech),
            ("Recover after noisy Japanese words and omissions", suite.testNoisyPrefixAndSkippedPhraseCanRecover),
            ("Recovery rejects replayed repeated sentences", suite.testRecoveryCannotAdvanceReplayedRepeatedSentence),
            ("Long corrupted hypotheses recover near current position", suite.testOversizedCorruptedHypothesisRecoversNearCurrentCue),
            ("Layout changes preserve recognition context", suite.testLayoutChangesKeepRecognitionContext),
            ("Local transcription ranges replace without duplication", suite.testLocalTimelineReplacesTentativeRanges),
            ("Tentative ASR endings do not stall the spoken prefix", suite.testTentativeWrongEndingStillCreditsSpokenPrefix),
            ("Tentative suffix cannot skip repeated sentences", suite.testTentativeSuffixCannotSkipARepeatedSentence),
            ("Short shared prefixes do not accept unrelated speech", suite.testShortSharedPrefixIsNotEnoughToAcceptUnrelatedSpeech),
            ("Four languages", suite.testFourLanguagesFollowCumulativeSpeech),
            ("Traditional Chinese", suite.testTraditionalAndSimplifiedChineseAlign),
            ("Unicode normalization", suite.testNormalizationPreservesJapaneseVoicingAndKoreanSyllables),
            ("Silence and unrelated speech", suite.testSilenceAndUnrelatedSpeechDoNotAdvance),
            ("Repeated hypotheses", suite.testRepeatedCallbacksCannotSkipRepeatedSentences),
            ("Unspoken sentence endings", suite.testPartialRecognitionDoesNotCompleteUnspokenTail),
            ("Recognition errors", suite.testMinorRecognitionErrorsAreTolerated),
            ("Partial revisions", suite.testRevisedPartialNeverMovesBackward),
            ("Recognition task rollover", suite.testNewRecognitionTaskContinuesAtCurrentPosition),
            ("Manual seek", suite.testManualSeekReanchorsRecognition),
            ("Short cues", suite.testShortCuesCanAdvanceWithoutReadingNextCue),
            ("Long sessions", suite.testLongSessionUsesStableCheckpoints),
            ("Empty scripts", suite.testPunctuationOnlyAndEmptyDocuments),
            ("Cue segmentation", suite.testCueSplittingRetainsAllSpokenContent),
            ("Read highlighting", suite.testDisplayHighlightDoesNotLoseText),
            ("Decimal numbers", suite.testNumbersWithDecimalAreNotSplitAsSentences),
            ("Narrow overlay reflow", suite.testNarrowOverlayReflowsWithoutLosingContent),
            ("Bounded forward search", suite.testLaterMatchingSentenceDoesNotCauseLargeJump),
            ("Bundled samples in four languages", suite.testSampleScriptsLoadAndFollowInAllFourLanguages),
            ("Pinyin tones and polyphones", suite.testPinyinIncludesTonesAndContextualPronunciation),
            ("Pinyin does not affect speech tracking", suite.testPinyinIsDisplayOnlyAndSimplifiesChinese),
            ("Pinyin context survives reflow", suite.testNarrowCuesKeepWholeSentencePinyinContext),
            ("Mixed text and emoji in pinyin", suite.testPinyinHandlesMixedTextAndEmoji),
            ("Zhuyin tones, neutral dots, and mixed text", suite.testZhuyinTonesAndMixedText),
            ("Original Traditional text and speech matching", suite.testTraditionalTextAndSpeechTrackingWithBothGuides),
            ("Zhuyin context and Unicode alignment during reflow", suite.testZhuyinContextAndGraphemeAlignmentAcrossReflow),
            ("Chinese presentation switches preserve speech context", suite.testChangingChinesePresentationKeepsSpeechContext),
            ("Simplified Chinese preference migration", suite.testTraditionalLanguagePreferenceMigratesToSimplified),
            ("Reading motion waits until halfway, then follows speech", {
                expectEqual(ReadingMotion.advance(position: 10, start: 10, end: 30), 0)
                expectEqual(ReadingMotion.advance(position: 20, start: 10, end: 30), 0)
                expectEqual(ReadingMotion.advance(position: 25, start: 10, end: 30), 0.5)
                expectEqual(ReadingMotion.advance(position: 30, start: 10, end: 30), 1)
                expectEqual(ReadingMotion.advance(position: 40, start: 10, end: 30), 1)
            }),
            ("Scroll destination cannot reverse during recognition", {
                var scroll = ReadingScroller()
                scroll.reset(to: 25)
                scroll.follow(100)
                scroll.follow(75)
                expectEqual(scroll.target, 100)
                scroll.reset(to: 0)
                expectEqual(scroll.offset, 0)
                expectEqual(scroll.target, 0)
            }),
            ("Rapid recognition updates preserve monotonic bounded frames", {
                var scroll = ReadingScroller()
                for frame in 0..<600 {
                    if frame % 5 == 0 { scroll.follow(Double(frame) * 1.7) }
                    let previous = scroll.offset
                    scroll.step(seconds: 1 / 60)
                    expectTrue(scroll.offset >= previous)
                    expectTrue(scroll.offset <= scroll.target)
                    expectTrue(scroll.offset - previous <= 8.000001)
                }
            }),
            ("Disabled Dictation requires settings, not reconnecting", {
                let error = NSError(domain: "kLSRErrorDomain", code: 201,
                                    userInfo: [NSLocalizedDescriptionKey: "Siri and Dictation are disabled"])
                expectEqual(SpeechFailure.requiringUserAction(error), .dictationDisabled)
            }),
            ("Wrapped Dictation failure preserves recovery action", {
                let underlying = NSError(domain: "kLSRErrorDomain", code: 201)
                let error = NSError(domain: "kAFAssistantErrorDomain", code: 1101,
                                    userInfo: [NSUnderlyingErrorKey: underlying])
                expectEqual(SpeechFailure.requiringUserAction(error), .dictationDisabled)
            }),
            ("Unrelated failures retain reconnect behavior", {
                for error in [NSError(domain: NSURLErrorDomain, code: 201),
                              NSError(domain: "kLSRErrorDomain", code: 203),
                              NSError(domain: "kAFAssistantErrorDomain", code: 1101)] {
                    expectEqual(SpeechFailure.requiringUserAction(error), nil)
                }
            }),
            ("Each required action opens its own settings pane", {
                expectNotEqual(SpeechFailure.dictationDisabled.settingsURL, SpeechFailure.microphoneDenied.settingsURL)
                expectTrue(SpeechFailure.microphoneDenied.settingsURL.absoluteString.contains("Privacy_Microphone"))
            })
        ]
        for (name, run) in tests {
            let before = failures.count
            run()
            print("\(failures.count == before ? "PASS" : "FAIL") \(name)")
        }
        failures.forEach { print($0) }
        print("\(tests.count) checks; \(failures.count) failed assertions")
        if !failures.isEmpty { exit(1) }
    }
}
