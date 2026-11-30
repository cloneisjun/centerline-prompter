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
        let tests: [(String, () -> Void)] = [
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
            ("Simplified Chinese preference migration", suite.testTraditionalLanguagePreferenceMigratesToSimplified),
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
