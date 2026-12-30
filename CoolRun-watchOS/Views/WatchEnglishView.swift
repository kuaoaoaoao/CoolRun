import AVFoundation
import CoolRunCore
import SwiftUI

@MainActor
final class WatchTTSSpeaker {
    static let shared = WatchTTSSpeaker()
    private let synthesizer = AVSpeechSynthesizer()

    func speak(_ text: String) {
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: EnglishAccent.american.rawValue)
        synthesizer.speak(utterance)
    }
}

struct WatchEnglishView: View {
    @EnvironmentObject private var settings: WatchSettings
    @ObservedObject private var progress = EnglishProgressStore.shared
    @State private var index = 0
    @State private var showTranslation = false
    private var lang: AppLanguage { settings.language }
    private let items = EnglishSampleCatalog.items

    private var currentItem: EnglishLearningItem? {
        guard !items.isEmpty else { return nil }
        return items[min(max(index, 0), items.count - 1)]
    }

    var body: some View {
        ScrollView {
            if let item = currentItem {
                let itemProgress = progress.progress(for: item.id)
                VStack(spacing: 8) {
                    Text("\(index + 1)/\(items.count)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(item.title)
                        .font(.title2.bold())
                    if let pronunciation = item.pronunciation {
                        Text(pronunciation)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        showTranslation.toggle()
                    } label: {
                        if showTranslation {
                            Text(item.translation).font(.headline)
                        } else {
                            Label(lang.t("Show meaning", "显示释义", "意味を表示", "뜻 보기"), systemImage: "eye")
                        }
                    }
                    .buttonStyle(.bordered)
                    HStack {
                        Button {
                            if index > 0 { index -= 1 }
                        } label: {
                            Image(systemName: "chevron.left")
                        }
                        .disabled(index == 0)
                        Button {
                            WatchTTSSpeaker.shared.speak(item.title)
                            progress.recordListened(item.id)
                        } label: {
                            Image(systemName: "speaker.wave.2.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        Button {
                            if index < items.count - 1 { index += 1 }
                        } label: {
                            Image(systemName: "chevron.right")
                        }
                        .disabled(index >= items.count - 1)
                    }
                    HStack {
                        Button {
                            progress.setMastery(.learning, for: item.id)
                        } label: {
                            Label(lang.t("Learning", "学习中", "学習中", "학습 중"), systemImage: "book")
                        }
                        Button {
                            progress.setMastery(.mastered, for: item.id)
                        } label: {
                            Label(lang.t("Mastered", "已掌握", "習得", "숙달"), systemImage: "checkmark")
                        }
                    }
                    .buttonStyle(.bordered)
                    Text(itemProgress.mastery.title)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(lang.t("English", "英语", "英語", "영어"))
        .onAppear {
            if let item = currentItem { progress.recordShown(item.id) }
        }
        .onChange(of: index) { _, _ in
            showTranslation = false
            if let item = currentItem { progress.recordShown(item.id) }
        }
    }
}
