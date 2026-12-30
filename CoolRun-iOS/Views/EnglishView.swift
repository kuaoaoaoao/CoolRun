import AVFoundation
import CoolRunCore
import SwiftUI

@MainActor
final class IOSTTSSpeaker {
    static let shared = IOSTTSSpeaker()
    private let synthesizer = AVSpeechSynthesizer()

    func speak(_ text: String, accent: EnglishAccent, slow: Bool = false) {
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: accent.rawValue)
        utterance.rate = slow ? AVSpeechUtteranceDefaultSpeechRate * 0.65 : AVSpeechUtteranceDefaultSpeechRate
        synthesizer.speak(utterance)
    }
}

struct EnglishView: View {
    @EnvironmentObject private var settings: IOSSettings
    @ObservedObject private var progress = EnglishProgressStore.shared
    @State private var speaker = IOSTTSSpeaker.shared
    @State private var selectedStage: EnglishStage? = nil
    @State private var index = 0
    @State private var showTranslation = true
    @Environment(\.colorScheme) private var colorScheme

    private var items: [EnglishLearningItem] {
        EnglishSampleCatalog.items(for: selectedStage)
    }

    private var lang: AppLanguage { settings.language }
    private var item: EnglishLearningItem { items[min(index, max(items.count - 1, 0))] }
    private var itemProgress: EnglishItemProgress { progress.progress(for: item.id) }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                progressHeader
                stagePicker
                wordCard
                controlsCard
                itemListCard
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(lang.t("English", "英语学习", "英語学習", "영어 학습"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Toggle(isOn: $showTranslation) {
                    Image(systemName: showTranslation ? "eye" : "eye.slash")
                }
                .toggleStyle(.button)
            }
        }
        .onChange(of: selectedStage) { _, _ in
            index = 0
        }
        .onChange(of: index) { _, _ in
            progress.recordShown(item.id)
        }
        .onAppear {
            progress.recordShown(item.id)
        }
    }

    private var stagePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                stageChip(nil, title: lang.t("All", "全部", "すべて", "전체"))
                ForEach(EnglishSampleCatalog.availableStages) { stage in
                    stageChip(stage, title: stage.shortTitle)
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func stageChip(_ stage: EnglishStage?, title: String) -> some View {
        let isSelected = selectedStage == stage
        return Button {
            selectedStage = stage
        } label: {
            Text(title)
                .font(.caption.weight(isSelected ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .foregroundStyle(isSelected ? .white : .primary)
                .background(
                    isSelected ? IOSTheme.accent : Color(.secondarySystemGroupedBackground),
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }

    private var progressHeader: some View {
        let summary = progress.summary(dailyTarget: 10)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 24) {
                summaryMetric(lang.t("Today", "今日", "今日", "오늘"), "\(summary.learnedCount)/\(summary.dailyTarget)")
                summaryMetric(lang.t("Mastered", "已掌握", "習得済み", "숙달"), "\(summary.masteredCount)")
                summaryMetric(lang.t("Streak", "连续", "連続", "연속"), "\(summary.streak)")
            }
            ProgressView(value: min(Double(summary.learnedCount), Double(summary.dailyTarget)), total: Double(max(summary.dailyTarget, 1)))
                .tint(IOSTheme.accent)
        }
        .iosCard(colorScheme)
    }

    private func summaryMetric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title3.bold()).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var wordCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(index + 1)/\(items.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(item.stage.shortTitle)
                    .font(.caption2)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(IOSTheme.accent.opacity(0.12), in: Capsule())
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(item.title)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                if let pronunciation = item.pronunciation {
                    Text(pronunciation)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            if let partOfSpeech = item.partOfSpeech {
                Text(partOfSpeech)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if showTranslation {
                Text(item.translation)
                    .font(.title3)
                    .foregroundStyle(IOSTheme.accent)
                if let example = item.example {
                    Divider()
                    Text(example)
                        .font(.subheadline)
                    if let exampleTranslation = item.exampleTranslation {
                        Text(exampleTranslation)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .iosCard(colorScheme)
    }

    private var controlsCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    if index > 0 { index -= 1 }
                } label: {
                    Label(lang.t("Previous", "上一个", "前へ", "이전"), systemImage: "chevron.left")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(index == 0)

                Button {
                    speaker.speak(item.title, accent: .american)
                    progress.recordListened(item.id)
                } label: {
                    Label(lang.t("Speak", "朗读", "再生", "읽기"), systemImage: "speaker.wave.2.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    if index < items.count - 1 { index += 1 }
                } label: {
                    Label(lang.t("Next", "下一个", "次へ", "다음"), systemImage: "chevron.right")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(index == items.count - 1)
            }
            HStack(spacing: 12) {
                Button {
                    progress.toggleFavorite(item.id)
                } label: {
                    Label(
                        itemProgress.isFavorite ? lang.t("Favorited", "已收藏", "お気に入り", "즐겨찾기") : lang.t("Favorite", "收藏", "お気に入り", "즐겨찾기"),
                        systemImage: itemProgress.isFavorite ? "star.fill" : "star"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.orange)

                Menu {
                    ForEach(EnglishMasteryLevel.allCases, id: \.rawValue) { level in
                        Button {
                            progress.setMastery(level, for: item.id)
                        } label: {
                            if level == itemProgress.mastery {
                                Label(level.title, systemImage: "checkmark")
                            } else {
                                Text(level.title)
                            }
                        }
                    }
                } label: {
                    Label(
                        "\(lang.t("Mastery", "掌握度", "習熟度", "숙달도")): \(itemProgress.mastery.title)",
                        systemImage: "chart.bar.fill"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .iosCard(colorScheme)
    }

    private var itemListCard: some View {
        LazyVStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(lang.t("Word list", "单词列表", "単語リスト", "단어 목록"))
                    .font(.headline)
                Spacer()
                Text("\(items.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(items.prefix(80).enumerated()), id: \.element.id) { offset, entry in
                Button {
                    index = offset
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.title).font(.subheadline.weight(.medium))
                            if showTranslation {
                                Text(entry.translation).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        let mastery = progress.progress(for: entry.id).mastery
                        if mastery != .new {
                            Text(mastery.title)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        if offset == index {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(IOSTheme.accent)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if offset < min(items.count, 80) - 1 { Divider() }
            }
        }
        .iosCard(colorScheme)
    }
}

