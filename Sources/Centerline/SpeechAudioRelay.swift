import AVFoundation
import Foundation

/// Keeps microphone buffers ordered while recognition tasks hand off.
final class SpeechAudioRelay: @unchecked Sendable {
    private let lock = NSLock()
    private var consumer: ((AVAudioPCMBuffer) -> Void)?
    private var buffering = false
    private var pending: [AVAudioPCMBuffer] = []
    private var duration: Double = 0
    private let maximumDuration: Double

    init(maximumDuration: Double = 4) { self.maximumDuration = maximumDuration }

    func connect(_ consumer: @escaping (AVAudioPCMBuffer) -> Void) {
        lock.lock(); defer { lock.unlock() }
        self.consumer = consumer
        pending.forEach(consumer)
        pending.removeAll(keepingCapacity: true)
        duration = 0
        buffering = false
    }

    func hold() {
        lock.lock(); defer { lock.unlock() }
        consumer = nil
        buffering = true
    }

    func clear() {
        lock.lock(); defer { lock.unlock() }
        consumer = nil
        buffering = false
        pending.removeAll(keepingCapacity: true)
        duration = 0
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.lock(); defer { lock.unlock() }
        if let consumer { consumer(buffer); return }
        guard buffering, buffer.frameLength > 0,
              let copy = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: buffer.frameLength) else { return }
        copy.frameLength = buffer.frameLength
        let source = UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList)
        let destination = UnsafeMutableAudioBufferListPointer(copy.mutableAudioBufferList)
        for index in source.indices {
            guard let from = source[index].mData, let to = destination[index].mData else { continue }
            memcpy(to, from, Int(source[index].mDataByteSize))
        }
        pending.append(copy)
        duration += Double(copy.frameLength) / copy.format.sampleRate
        while duration > maximumDuration, !pending.isEmpty {
            let first = pending.removeFirst()
            duration -= Double(first.frameLength) / first.format.sampleRate
        }
    }
}
