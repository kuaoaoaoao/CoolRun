import Foundation

/// 跨端内置示例词库（iOS / watchOS 离线使用）。
public enum EnglishSampleCatalog {
    public static let items: [EnglishLearningItem] = [
        word("apple", "苹果", "ˈæpəl", "n.", "An apple a day keeps the doctor away.", "一天一个苹果，医生远离我。"),
        word("abandon", "放弃", "əˈbændən", "v.", "They had to abandon the plan.", "他们不得不放弃这个计划。"),
        word("achieve", "实现；达到", "əˈtʃiːv", "v.", "She worked hard to achieve her goal.", "她努力工作以实现目标。"),
        word("benefit", "益处；受益", "ˈbenɪfɪt", "n./v.", "Regular exercise brings many benefits.", "规律运动带来很多益处。"),
        word("challenge", "挑战", "ˈtʃælɪndʒ", "n./v.", "Learning a language is a challenge.", "学习一门语言是一项挑战。"),
        word("consistent", "一致的；持续的", "kənˈsɪstənt", "adj.", "Consistent effort leads to progress.", "持续的努力带来进步。"),
        word("curious", "好奇的", "ˈkjʊəriəs", "adj.", "Children are naturally curious.", "孩子天生好奇。"),
        word("determine", "决定；确定", "dɪˈtɜːmɪn", "v.", "We need to determine the cause.", "我们需要确定原因。"),
        word("efficient", "高效的", "ɪˈfɪʃənt", "adj.", "This method is simple and efficient.", "这个方法简单高效。"),
        word("focus", "专注；焦点", "ˈfəʊkəs", "n./v.", "Turn off notifications to focus.", "关掉通知以便专注。"),
        word("generous", "慷慨的", "ˈdʒenərəs", "adj.", "He was generous with his time.", "他慷慨地付出时间。"),
        word("hesitate", "犹豫", "ˈhezɪteɪt", "v.", "Don't hesitate to ask questions.", "不要犹豫，尽管提问。"),
        word("improve", "改善；提高", "ɪmˈpruːv", "v.", "Practice will improve your pronunciation.", "练习会改善你的发音。"),
        word("journey", "旅程", "ˈdʒɜːni", "n.", "The journey took three hours.", "这段旅程花了三个小时。"),
        word("knowledge", "知识", "ˈnɒlɪdʒ", "n.", "Knowledge is power.", "知识就是力量。"),
        word("maintain", "维持；保持", "meɪnˈteɪn", "v.", "Try to maintain a steady pace.", "尽量保持稳定的节奏。"),
        word("negotiate", "谈判；协商", "nɪˈɡəʊʃieɪt", "v.", "They negotiated a better price.", "他们谈到了更好的价格。"),
        word("obvious", "明显的", "ˈɒbviəs", "adj.", "The answer seems obvious.", "答案似乎很明显。"),
        word("patient", "有耐心的", "ˈpeɪʃnt", "adj.", "Be patient with yourself.", "对自己有耐心。"),
        word("perspective", "视角；观点", "pəˈspektɪv", "n.", "Try to see it from her perspective.", "试着从她的角度看这件事。"),
        word("quality", "质量", "ˈkwɒləti", "n.", "Quality matters more than quantity.", "质量比数量更重要。"),
        word("recognize", "认出；认识到", "ˈrekəɡnaɪz", "v.", "I didn't recognize him at first.", "我一开始没认出他。"),
        word("resilient", "有韧性的", "rɪˈzɪliənt", "adj.", "She is resilient in difficult times.", "她在困难时期很有韧性。"),
        word("simplify", "简化", "ˈsɪmplɪfaɪ", "v.", "We should simplify the process.", "我们应该简化流程。"),
        word("tolerate", "容忍", "ˈtɒləreɪt", "v.", "I can't tolerate rude behavior.", "我无法容忍粗鲁的行为。"),
        word("unique", "独特的", "juːˈniːk", "adj.", "Every person has a unique story.", "每个人都有独特的故事。"),
        word("valuable", "有价值的", "ˈvæljuəbl", "adj.", "That was valuable advice.", "那是很有价值的建议。"),
        word("wonder", "想知道；奇迹", "ˈwʌndə", "v./n.", "I wonder what happened.", "我想知道发生了什么。"),
        word("yield", "产出；屈服", "jiːld", "v./n.", "The field yields a good harvest.", "这片田收成很好。"),
        word("accomplish", "完成；实现", "əˈkʌmplɪʃ", "v.", "We accomplished the task on time.", "我们按时完成了任务。")
    ]

    /// 优先从主 App 或 CoolRunCore 资源中加载完整分级词库，缺失时回退到内置 30 个示例词。
    public static let catalogItems: [EnglishLearningItem] = loadBundledCatalog()

    public static func items(for stage: EnglishStage?) -> [EnglishLearningItem] {
        guard let stage else { return catalogItems }
        let filtered = catalogItems.filter { $0.stage == stage }
        return filtered.isEmpty ? catalogItems : filtered
    }

    public static var availableStages: [EnglishStage] {
        let present = Set(catalogItems.map(\.stage))
        return EnglishStage.allCases.filter { present.contains($0) }
    }

    private struct BundledBook: Decodable {
        let stage: EnglishStage
        let items: [BundledWord]
    }

    private struct BundledWord: Decodable {
        let word: String
        let translation: String
        let pronunciation: String?
        let part: String?
        let example: String?
        let exampleTranslation: String?
    }

    private static let resourceNames = [
        "EnglishVocabularyStarterSupplement",
        "EnglishVocabularySupplement",
        "EnglishVocabularyLevelSupplement",
        "EnglishVocabularyBulkSupplement",
        "EnglishVocabularyDailyExpansion",
        "EnglishVocabularyCet6Expansion",
        "EnglishVocabularyIeltsExpansion",
        "EnglishVocabularyToeflExpansion",
        "EnglishVocabularyDailyMegaExpansion",
        "EnglishVocabularySchoolMegaExpansion",
        "EnglishVocabularyAdvancedMegaExpansion",
        "EnglishVocabularyExamMegaExpansion",
        "EnglishVocabularyThousandExpansion",
    ]

    private static func loadBundledCatalog() -> [EnglishLearningItem] {
        var result: [EnglishLearningItem] = []
        var seen: Set<String> = []
        let decoder = JSONDecoder()

        for bundle in [Bundle.main, Bundle.module] {
            for name in resourceNames {
                guard let url = bundle.url(forResource: name, withExtension: "json"),
                      let data = try? Data(contentsOf: url),
                      let books = try? decoder.decode([BundledBook].self, from: data) else {
                    continue
                }
                for book in books {
                    for entry in book.items {
                        let title = entry.word.trimmingCharacters(in: .whitespacesAndNewlines)
                        let translation = entry.translation.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !title.isEmpty, !translation.isEmpty else { continue }
                        let key = "\(book.stage.rawValue):\(title.lowercased())"
                        guard seen.insert(key).inserted else { continue }
                        let difficulty: EnglishDifficulty = switch book.stage {
                        case .daily, .primarySchool: .beginner
                        case .middleSchool, .highSchool: .elementary
                        case .cet4, .cet6, .ielts, .toefl: .intermediate
                        }
                        result.append(EnglishLearningItem(
                            id: "core-\(book.stage.rawValue)-\(title.lowercased())",
                            category: .words,
                            difficulty: difficulty,
                            stage: book.stage,
                            title: title,
                            pronunciation: entry.pronunciation?.trimmingCharacters(in: .whitespacesAndNewlines),
                            partOfSpeech: entry.part?.trimmingCharacters(in: .whitespacesAndNewlines),
                            translation: translation,
                            example: entry.example?.trimmingCharacters(in: .whitespacesAndNewlines),
                            exampleTranslation: entry.exampleTranslation?.trimmingCharacters(in: .whitespacesAndNewlines)
                        ))
                    }
                }
            }
        }
        return result.isEmpty ? items : result
    }

    private static func word(
        _ title: String,
        _ translation: String,
        _ pronunciation: String,
        _ partOfSpeech: String,
        _ example: String,
        _ exampleTranslation: String
    ) -> EnglishLearningItem {
        EnglishLearningItem(
            id: "ios-sample-\(title)",
            category: .words,
            difficulty: .intermediate,
            stage: .daily,
            title: title,
            pronunciation: pronunciation,
            partOfSpeech: partOfSpeech,
            translation: translation,
            example: example,
            exampleTranslation: exampleTranslation
        )
    }
}
