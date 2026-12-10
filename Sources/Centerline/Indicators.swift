import SwiftUI
import PrompterCore

enum Palette {
    static let ink = Color(red: 0.11, green: 0.12, blue: 0.14)
    static let paper = Color(red: 0.965, green: 0.969, blue: 0.976)
    /// Clone blue, #0088FF.
    static let accent = Color(red: 0, green: 0.533, blue: 1)
    static let positive = Color(red: 0.25, green: 0.56, blue: 0.33)
    static let caution = Color(red: 0.86, green: 0.53, blue: 0.10)
}

/// One icon per speech state, shared by the editor and the overlay.
struct SpeechStateIcon: View {
    let phase: SpeechService.Phase
    var tint = Palette.accent
    var size: CGFloat = 13

    var body: some View {
        Group {
            switch phase {
            case .ready: Image(systemName: "mic").foregroundStyle(.secondary)
            case .preparing: ProgressView().controlSize(.small).scaleEffect(size / 16)
            case .listening:
                Image(systemName: "waveform").foregroundStyle(tint)
                    .symbolEffect(.variableColor.iterative, isActive: true)
            case .recovering:
                Image(systemName: "arrow.triangle.2.circlepath").foregroundStyle(Palette.caution)
                    .symbolEffect(.rotate, isActive: true)
            case .paused: Image(systemName: "pause.circle.fill").foregroundStyle(.secondary)
            case .finished: Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.positive)
            case .failed: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Palette.caution)
            }
        }
        .font(.system(size: size, weight: .semibold))
        .frame(width: size + 6, height: size + 6)
        .accessibilityLabel(phase.accessibilityLabel)
    }
}

extension SpeechService.Phase {
    var accessibilityLabel: String {
        switch self {
        case .ready: return String(localized: "Ready")
        case .preparing: return String(localized: "Preparing")
        case .listening: return String(localized: "Listening")
        case .recovering: return String(localized: "Reconnecting")
        case .paused: return String(localized: "Paused")
        case .finished: return String(localized: "Finished")
        case .failed: return String(localized: "Needs attention")
        }
    }
}

/// A character from the script's own writing system, e.g. 가 for Korean.
struct LanguageGlyph: View {
    let language: ScriptLanguage
    var size: CGFloat = 24

    var body: some View {
        Text(language.glyph)
            .font(.system(size: size * 0.55, weight: .bold))
            .foregroundStyle(Palette.accent)
            .frame(width: size, height: size)
            .background(Palette.accent.opacity(0.13), in: RoundedRectangle(cornerRadius: size * 0.27))
    }
}
