package com.coolrun.core.domain

data class EnglishWord(
    val id: String,
    val word: String,
    val translation: String,
    val pronunciation: String,
    val partOfSpeech: String,
    val example: String,
    val exampleTranslation: String,
)

object EnglishSampleCatalog {
    val items: List<EnglishWord> = listOf(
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
        word("accomplish", "完成；实现", "əˈkʌmplɪʃ", "v.", "We accomplished the task on time.", "我们按时完成了任务。"),
    )

    private fun word(
        word: String,
        translation: String,
        pronunciation: String,
        partOfSpeech: String,
        example: String,
        exampleTranslation: String,
    ): EnglishWord = EnglishWord(
        id = "android-sample-$word",
        word = word,
        translation = translation,
        pronunciation = pronunciation,
        partOfSpeech = partOfSpeech,
        example = example,
        exampleTranslation = exampleTranslation,
    )
}
