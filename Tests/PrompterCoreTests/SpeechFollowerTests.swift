import Foundation
import PrompterCore

final class SpeechFollowerTests {
    func testSingleCharacterScriptIgnoresUnrelatedLongSpeech() {
        var follower = SpeechFollower(document: ScriptDocument("あ"))
        expectEqual(follower.consume("今日は別の話をしています"), 0)
        expectEqual(follower.consume("あ"), 1)
    }

    func testNoisyPrefixAndSkippedPhraseCanRecover() {
        let script = "本来の仕事の上に、エージェントの管理という、根本的に別の種類の仕事が加わったんです。次のボトルネックは人間の判断です。"
        let document = ScriptDocument(script, visualWidth: 78)
        var follower = SpeechFollower(document: document)
        follower.consume("トライの仕事の上にエージェントが管理と言う")
        let before = follower.position
        follower.consume("トライの仕事の上にエージェントが管理と言う 誤認識があっても 根本的に別の種類の仕事が加わったんです")
        expectGreater(follower.position, before)
        expectTrue(follower.position >= document.cues[1].end)
        follower.consume("トライの仕事の上にエージェントが管理と言う 誤認識があっても 根本的に別の種類の仕事が加わったんです 次のボトルネックは人間の判断です")
        expectEqual(follower.position, document.characters.count)
    }

    func testRecoveryCannotAdvanceReplayedRepeatedSentence() {
        let document = ScriptDocument("Welcome to the presentation. Welcome to the presentation. The final topic is independent learning.")
        var follower = SpeechFollower(document: document)
        follower.consume("Welcome to the presentation")
        let position = follower.position
        follower.consume("Some unrelated noise Welcome to the presentation")
        expectEqual(follower.position, position)
    }

    func testOversizedCorruptedHypothesisRecoversNearCurrentCue() {
        let document = ScriptDocument("Today we learn a new language together. Next we practice speaking clearly.")
        var follower = SpeechFollower(document: document)
        follower.consume(String(repeating: "noise", count: 140) + " Today we learn a new language together")
        expectEqual(follower.position, document.cues[0].end)
        follower.consume(String(repeating: "noise", count: 140) + " Today we learn a new language together Next we practice speaking clearly")
        expectEqual(follower.position, document.characters.count)
    }

    func testLayoutChangesKeepRecognitionContext() {
        let text = "We are building a better future together. Every person can learn a new language."
        var follower = SpeechFollower(document: ScriptDocument(text))
        follower.consume("We are building a better")
        follower.updateDocumentLayout(ScriptDocument(text, visualWidth: 16))
        follower.consume("We are building a better future together")
        expectEqual(follower.position, ScriptNormalization.characters("We are building a better future together").count)
    }

    func testLocalTimelineReplacesTentativeRanges() {
        var timeline = SpeechTimeline()
        expectEqual(timeline.replace(start: 0, end: 1, text: "Hello"), "Hello")
        expectEqual(timeline.replace(start: 0, end: 2, text: "Hello everyone"), "Hello everyone")
        expectEqual(timeline.replace(start: 2, end: 3, text: "Today"), "Hello everyone Today")
        expectEqual(timeline.replace(start: 2, end: 4, text: "Today we begin"), "Hello everyone Today we begin")
        expectEqual(timeline.replace(start: 0, end: 4, text: "Hello everyone Today we begin"), "Hello everyone Today we begin")
    }

    func testTentativeWrongEndingStillCreditsSpokenPrefix() {
        let cases = [
            ("Hello everyone. Today I want to share how I practice a new language.", "Hello everyone Today I want to share how I practice a new sandwich", "Hello everyone Today I want to share how I practice a new"),
            ("今日は、新しい言語を練習する方法についてお話しします。", "今日は新しい言語を練習する方法についてお花", "今日は新しい言語を練習する方法について"),
            ("오늘은 새로운 언어를 연습하는 방법을 이야기하겠습니다.", "오늘은 새로운 언어를 연습하는 방법을 이야기할께", "오늘은 새로운 언어를 연습하는 방법을"),
            ("今天我想和大家分享学习一门新语言的方法。", "今天我想和大家分享学习一门新语言的猫", "今天我想和大家分享学习一门新语言的")
        ]
        for (script, partial, spokenPrefix) in cases {
            let document = ScriptDocument(script)
            var follower = SpeechFollower(document: document)
            let position = follower.consume(partial)
            expectTrue(position >= ScriptNormalization.characters(spokenPrefix).count)
            expectLess(position, document.characters.count)
            expectEqual(follower.consume(partial), position)
            expectEqual(follower.consume(script), document.characters.count)
        }
    }

    func testTentativeSuffixCannotSkipARepeatedSentence() {
        let document = ScriptDocument("Hello everyone. Hello everyone. Thank you for listening.")
        var follower = SpeechFollower(document: document)
        let partial = "Hello everyone toaster"
        expectEqual(follower.consume(partial), document.cues[0].end)
        for _ in 0..<5 { expectEqual(follower.consume(partial), document.cues[0].end) }
        expectEqual(follower.consume("Hello everyone Hello everyone"), document.cues[1].end)
    }

    func testShortSharedPrefixIsNotEnoughToAcceptUnrelatedSpeech() {
        let document = ScriptDocument("Today we discuss the future of education.")
        var follower = SpeechFollower(document: document)
        for unrelated in ["Today I ate a sandwich", "Today the weather is nice", "Today we went shopping"] {
            expectEqual(follower.consume(unrelated), 0)
        }
    }

    func testFourLanguagesFollowCumulativeSpeech() {
        let cases: [(String, [String])] = [
            ("안녕하세요. 오늘은 새로운 이야기를 시작합니다.", ["안녕하세요", "안녕하세요 오늘은", "안녕하세요 오늘은 새로운 이야기를 시작합니다"]),
            ("こんにちは。今日は新しい物語をお話しします。", ["こんにちは", "こんにちは今日は", "こんにちは今日は新しい物語をお話しします"]),
            ("Hello everyone. Today we begin a new story.", ["hello everyone", "hello everyone today we", "hello everyone today we begin a new story"]),
            ("大家好。今天我们开始一个新的故事。", ["大家好", "大家好今天我们", "大家好今天我们开始一个新的故事"])
        ]
        for (script, hypotheses) in cases {
            let document = ScriptDocument(script)
            var follower = SpeechFollower(document: document)
            var previous = 0
            for hypothesis in hypotheses {
                let position = follower.consume(hypothesis)
                expectGreater(position, previous, script)
                previous = position
            }
            expectEqual(follower.position, document.characters.count, script)
        }
    }

    func testTraditionalAndSimplifiedChineseAlign() {
        let document = ScriptDocument("歡迎大家。這是我們的學習時間。")
        var follower = SpeechFollower(document: document)
        follower.consume("欢迎大家这是我们的学习时间")
        expectEqual(follower.position, document.characters.count)
    }

    func testNormalizationPreservesJapaneseVoicingAndKoreanSyllables() {
        expectNotEqual(ScriptNormalization.characters("か"), ScriptNormalization.characters("が"))
        expectEqual(ScriptNormalization.characters("안 녕 하 세 요!"), Array("안녕하세요"))
        expectEqual(ScriptNormalization.characters("Ｈｅｌｌｏ，WORLD!"), Array("helloworld"))
    }

    func testSilenceAndUnrelatedSpeechDoNotAdvance() {
        var follower = SpeechFollower(document: ScriptDocument("Today we discuss the future of education."))
        for text in ["", "um", "the weather is really nice outside", "testing the microphone"] {
            expectEqual(follower.consume(text), 0)
        }
    }

    func testRepeatedCallbacksCannotSkipRepeatedSentences() {
        let document = ScriptDocument("Hello everyone. Hello everyone. This is the end.")
        var follower = SpeechFollower(document: document)
        follower.consume("hello everyone")
        expectEqual(follower.position, document.cues[0].end)
        for _ in 0..<10 { follower.consume("hello everyone") }
        expectEqual(follower.position, document.cues[0].end)
        follower.consume("hello everyone hello everyone")
        expectEqual(follower.position, document.cues[1].end)
    }

    func testPartialRecognitionDoesNotCompleteUnspokenTail() {
        let document = ScriptDocument("Welcome to our presentation today. Next sentence.")
        var follower = SpeechFollower(document: document)
        follower.consume("Welcome to our presentation")
        expectLess(follower.position, document.cues[0].end)
        expectEqual(document.cueIndex(at: follower.position), 0)
    }

    func testMinorRecognitionErrorsAreTolerated() {
        let document = ScriptDocument("Welcome to our presentation about the future.")
        var follower = SpeechFollower(document: document)
        follower.consume("welcome to the presentation about the future")
        expectEqual(follower.position, document.characters.count)
    }

    func testRevisedPartialNeverMovesBackward() {
        var follower = SpeechFollower(document: ScriptDocument("We are building a better future together."))
        follower.consume("we are building a better")
        let position = follower.position
        follower.consume("we are building")
        expectEqual(follower.position, position)
        follower.consume("we are building a better future together")
        expectEqual(follower.position, follower.document.characters.count)
    }

    func testNewRecognitionTaskContinuesAtCurrentPosition() {
        let document = ScriptDocument("첫 번째 문장을 읽습니다. 이제 두 번째 문장을 읽습니다.")
        var follower = SpeechFollower(document: document)
        follower.consume("첫 번째 문장을 읽습니다")
        follower.beginUtterance()
        follower.consume("이제 두 번째 문장을 읽습니다")
        expectEqual(follower.position, document.characters.count)
    }

    func testManualSeekReanchorsRecognition() {
        let document = ScriptDocument("First sentence. Second sentence. Third sentence.")
        var follower = SpeechFollower(document: document)
        follower.seek(to: document.cues[2].start)
        follower.consume("third sentence")
        expectEqual(follower.position, document.characters.count)
        follower.seek(to: 0)
        follower.consume("first sentence")
        expectEqual(follower.position, document.cues[0].end)
    }

    func testShortCuesCanAdvanceWithoutReadingNextCue() {
        let document = ScriptDocument("네. 다음 문장입니다.")
        var follower = SpeechFollower(document: document)
        follower.consume("네")
        expectEqual(follower.position, document.cues[0].end)
    }

    func testLongSessionUsesStableCheckpoints() {
        let sentences = (1...70).map { "This is sentence number \($0) about a different subject." }
        let document = ScriptDocument(sentences.joined(separator: " "))
        var follower = SpeechFollower(document: document)
        var heard = ""
        for sentence in sentences {
            heard += " " + sentence
            follower.consume(heard)
        }
        expectEqual(follower.position, document.characters.count)
    }

    func testPunctuationOnlyAndEmptyDocuments() {
        for script in ["", " \n ", "。！？ ..."] {
            let document = ScriptDocument(script)
            expectTrue(document.cues.isEmpty)
            var follower = SpeechFollower(document: document)
            expectEqual(follower.consume("hello"), 0)
        }
    }

    func testCueSplittingRetainsAllSpokenContent() {
        let script = String(repeating: "日本語の長い文章を確認します", count: 15) + "。\n" + String(repeating: "Long English sentence with multiple words ", count: 12)
        let document = ScriptDocument(script)
        expectGreater(document.cues.count, 10)
        expectEqual(document.characters, ScriptNormalization.characters(script))
        expectTrue(document.cues.allSatisfy { $0.end > $0.start && $0.text.count <= 78 })
    }

    func testDisplayHighlightDoesNotLoseText() {
        let cue = ScriptDocument("안녕하세요, 여러분!").cues[0]
        let split = cue.split(at: 5)
        expectEqual(split.read, "안녕하세요")
        expectEqual(split.read + split.unread, cue.text)
    }

    func testNumbersWithDecimalAreNotSplitAsSentences() {
        let document = ScriptDocument("The value is 3.14 today.")
        expectEqual(document.cues.count, 1)
    }

    func testNarrowOverlayReflowsWithoutLosingContent() {
        let script = "화면 폭을 좁혀도 현재 읽는 위치와 대본의 내용이 유지되어야 합니다. 日本語でも同じように表示します。"
        let wide = ScriptDocument(script)
        let narrow = ScriptDocument(script, visualWidth: 16)
        expectGreater(narrow.cues.count, wide.cues.count)
        expectEqual(narrow.characters, wide.characters)
        expectTrue(narrow.cues.allSatisfy { $0.text.count <= 16 })
    }

    func testLaterMatchingSentenceDoesNotCauseLargeJump() {
        let document = ScriptDocument("We must begin with the opening remarks. " + String(repeating: "This important section needs to be read. ", count: 8) + "Thank you for watching.")
        var follower = SpeechFollower(document: document)
        follower.consume("thank you for watching")
        expectEqual(follower.position, 0)
    }

    func testSampleScriptsLoadAndFollowInAllLanguageVariants() {
        expectEqual(ScriptLanguage.allCases.count, 5)
        for language in ScriptLanguage.allCases {
            expectGreater(language.sample.count, 80, language.rawValue)
            let document = ScriptDocument(language.sample, language: language)
            expectGreater(document.cues.count, 5, language.rawValue)
            var follower = SpeechFollower(document: document)
            var heard = ""
            for cue in document.cues {
                heard += " " + cue.text
                follower.consume(heard)
                expectEqual(follower.position, cue.end, language.rawValue)
            }
        }
    }

    func testPinyinIncludesTonesAndContextualPronunciation() {
        expectTrue(ChineseReading.isAvailable)
        expectEqual(ChineseReading.pinyin(for: "你好，世界。"), "nǐ hǎo， shì jiè。")
        expectEqual(ChineseReading.pinyin(for: "重庆的银行行长喜欢音乐。"), "chóng qìng de yín háng háng zhǎng xǐ huan yīn yuè。")
        expectEqual(ChineseReading.pinyin(for: "休息"), "xiū xi")
    }

    func testPinyinIsDisplayOnlyAndSimplifiesChinese() {
        let text = "歡迎大家。這是我們的學習時間。"
        let document = ScriptDocument(text, language: .chinese)
        expectTrue(document.cues.allSatisfy { $0.reading?.isEmpty == false })
        expectTrue(document.cues[0].text.contains("欢迎"))
        expectEqual(document.characters, ScriptNormalization.characters(text))
        var follower = SpeechFollower(document: document)
        follower.consume("欢迎大家这是我们的学习时间")
        expectEqual(follower.position, document.characters.count)
    }

    func testNarrowCuesKeepWholeSentencePinyinContext() {
        let text = "今天重庆的银行行长喜欢音乐。"
        let narrow = ScriptDocument(text, visualWidth: 12, language: .chinese)
        expectTrue(narrow.cues.contains { $0.text.contains("银行") })
        expectTrue(narrow.cues.contains { $0.reading?.contains("yín háng") == true })
        let wide = ScriptDocument(text, language: .chinese)
        expectEqual(narrow.characters, wide.characters)
    }

    func testPinyinHandlesMixedTextAndEmoji() {
        expectEqual(ChineseReading.pinyin(for: "你好，Mac 2026。"), "nǐ hǎo， Mac 2026。")
        expectEqual(ChineseReading.pinyin(for: "你好👋🏽，世界。"), "nǐ hǎo 👋🏽， shì jiè。")
        expectEqual(ChineseReading.pinyin(for: "Hello world"), nil)
        expectTrue(ScriptDocument(ScriptLanguage.japanese.sample, language: .japanese).cues.allSatisfy { $0.reading == nil })
    }

    func testZhuyinTonesAndMixedText() {
        expectEqual(ChineseReading.reading(for: "你好，世界。", style: .zhuyin), "ㄋㄧˇ ㄏㄠˇ， ㄕˋ ㄐㄧㄝˋ。")
        expectEqual(ChineseReading.reading(for: "媽媽的女兒。", style: .zhuyin), "ㄇㄚ ˙ㄇㄚ ˙ㄉㄜ ㄋㄩˇ ㄦˊ。")
        expectEqual(ChineseReading.reading(for: "你好，Clone Mac 2026 👋🏽。", style: .zhuyin), "ㄋㄧˇ ㄏㄠˇ， Clone Mac 2026 👋🏽。")
        expectEqual(ChineseReading.reading(for: "Hello world", style: .zhuyin), nil)
        expectEqual(ChineseReading.reading(for: "綠月知。", style: .zhuyin), "ㄌㄩˋ ㄩㄝˋ ㄓ。")
    }

    func testTraditionalTextAndSpeechTrackingWithBothGuides() {
        let text = "歡迎大家。這是我們的學習時間。"
        for style in ChineseReadingStyle.allCases {
            let document = ScriptDocument(text, language: .chinese, preserveChineseCharacters: true, chineseReadingStyle: style)
            expectEqual(document.cues.map(\.text).joined(), text)
            expectEqual(document.characters, ScriptDocument(text, language: .chinese).characters)
            var follower = SpeechFollower(document: document)
            follower.consume("欢迎大家这是我们的学习时间")
            expectEqual(follower.position, document.characters.count)
            for cue in document.cues {
                for position in cue.start...cue.end {
                    let split = cue.split(at: position)
                    expectEqual(split.read + split.unread, cue.text)
                }
            }
        }
    }

    func testZhuyinContextAndGraphemeAlignmentAcrossReflow() {
        let text = "今天重慶的銀行行長喜歡音樂，Clone 👋🏽 café。"
        let wide = ScriptDocument(text, language: .chinese, preserveChineseCharacters: true, chineseReadingStyle: .zhuyin)
        for width in [4, 12, 24, 78] {
            let narrow = ScriptDocument(text, visualWidth: width, language: .chinese, preserveChineseCharacters: true, chineseReadingStyle: .zhuyin)
            expectEqual(narrow.characters, wide.characters)
            let readings = narrow.cues.flatMap { $0.readingSyllables ?? [] }.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            expectEqual(readings, wide.cues.flatMap { $0.readingSyllables ?? [] }.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
            for cue in narrow.cues { expectEqual(cue.readingSyllables?.count, cue.text.count) }
        }
        expectTrue(wide.cues[0].reading?.contains("ㄧㄣˊ ㄏㄤˊ ㄏㄤˊ ㄓㄤˇ") == true)
        expectTrue(wide.cues[0].reading?.contains("ㄧㄣ ㄩㄝˋ") == true)
    }

    func testChangingChinesePresentationKeepsSpeechContext() {
        let text = "歡迎大家。這是我們的學習時間。"
        var follower = SpeechFollower(document: ScriptDocument(text, language: .chinese))
        follower.consume("欢迎大家")
        let position = follower.position
        follower.updateDocumentLayout(ScriptDocument(text, visualWidth: 12, language: .chinese,
                                                     preserveChineseCharacters: true, chineseReadingStyle: .zhuyin))
        expectEqual(follower.position, position)
        follower.consume("欢迎大家这是我们的学习时间")
        expectEqual(follower.position, follower.document.characters.count)
        let japanese = ScriptDocument("今日は良い天気です。", language: .japanese,
                                      preserveChineseCharacters: true, chineseReadingStyle: .zhuyin)
        expectTrue(japanese.cues.allSatisfy { $0.reading == nil })
    }

    func testChineseLanguagePreferencesRestoreTheirVariant() {
        expectEqual(ScriptLanguage.restoring("zh-TW"), .chineseTraditional)
        expectEqual(ScriptLanguage.restoring("zh-CN"), .chinese)
        expectEqual(ScriptLanguage.restoring("en-US"), .english)
        expectEqual(ScriptLanguage.restoring(nil), .english)
        let traditional = ScriptDocument("歡迎大家。這是我們的學習時間。", language: .chineseTraditional)
        expectTrue(traditional.cues[1].text.contains("學習"))
        expectTrue(traditional.cues[0].reading?.contains("ㄏㄨㄢ") == true)
        var follower = SpeechFollower(document: traditional)
        follower.consume("欢迎大家这是我们的学习时间")
        expectEqual(follower.position, traditional.characters.count)
    }
}
