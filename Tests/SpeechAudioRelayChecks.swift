import AVFoundation
import Foundation

@main
struct SpeechAudioRelayChecks {
    static func main() {
        let format = AVAudioFormat(standardFormatWithSampleRate: 1000, channels: 2)!
        func buffer(_ value: Float) -> AVAudioPCMBuffer {
            let result = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 100)!
            result.frameLength = 100
            for channel in 0..<2 { for index in 0..<100 { result.floatChannelData![channel][index] = value + Float(channel) } }
            return result
        }
        var heard: [Float] = []
        let collect: (AVAudioPCMBuffer) -> Void = { audio in
            precondition(audio.floatChannelData![1][99] == audio.floatChannelData![0][0] + 1)
            heard.append(audio.floatChannelData![0][0])
        }
        let relay = SpeechAudioRelay(maximumDuration: 0.35)
        relay.append(buffer(0))
        relay.connect(collect)
        relay.append(buffer(1))
        relay.hold()
        let reused = buffer(2)
        relay.append(reused)
        for channel in 0..<2 { for index in 0..<100 { reused.floatChannelData![channel][index] = 99 } }
        relay.hold()
        relay.append(buffer(3))
        relay.connect(collect)
        relay.append(buffer(4))
        precondition(heard == [1, 2, 3, 4], "Handoff must preserve order and own its audio buffers")
        relay.hold()
        relay.append(buffer(5))
        relay.clear()
        relay.append(buffer(6))
        relay.connect(collect)
        relay.append(buffer(7))
        precondition(heard == [1, 2, 3, 4, 7], "Pause and manual seek must discard queued audio")
        relay.hold()
        for value in 8...15 { relay.append(buffer(Float(value))) }
        relay.connect(collect)
        precondition(heard.suffix(3) == [13, 14, 15], "Buffering must remain bounded during an outage")
        print("PASS audio handoff ordering, copied stereo samples, repeated hold, pause/reset discard, bounded backlog")
    }
}
