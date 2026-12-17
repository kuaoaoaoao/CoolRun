using System;
using System.Collections.Generic;
using Avalonia.Markup.Xaml;

namespace CoolRun.Core;

/// <summary>四语言辅助：与 macOS / iOS / watchOS 的文案口径保持一致。</summary>
public static class L
{
    public static string T(string zh, string en, string ja, string ko)
    {
        var language = CoolRun.Services.AppSettings.Shared.Language;
        return language switch
        {
            "en" => en,
            "ja" => ja,
            "ko" => ko,
            _ => zh,
        };
    }

    public static System.Globalization.CultureInfo Culture => CoolRun.Services.AppSettings.Shared.Language switch
    {
        "en" => new System.Globalization.CultureInfo("en-US"),
        "ja" => new System.Globalization.CultureInfo("ja-JP"),
        "ko" => new System.Globalization.CultureInfo("ko-KR"),
        _ => new System.Globalization.CultureInfo("zh-CN"),
    };

    /// <summary>按中文原文查表翻译；未收录时回退中文。</summary>
    public static string S(string zh)
    {
        if (CoolRun.Services.AppSettings.Shared.Language == "zh") return zh;
        if (!Translations.TryGetValue(zh, out var entry)) return zh;
        return CoolRun.Services.AppSettings.Shared.Language switch
        {
            "en" => entry.En,
            "ja" => entry.Ja,
            "ko" => entry.Ko,
            _ => zh,
        };
    }

    private static readonly Dictionary<string, (string En, string Ja, string Ko)> Translations = new()
    {
        ["还没有记录。复制点什么就会出现在这里。"] = ("No history yet. Copy something and it will show up here.", "履歴はまだありません。コピーするとここに表示されます。", "아직 기록이 없습니다. 복사하면 여기에 표시됩니다."),
        ["清理未固定媒体"] = ("Clear unpinned media", "未固定メディアを削除", "고정되지 않은 미디어 정리"),
        ["图片"] = ("Image", "画像", "이미지"),
        ["文件"] = ("Files", "ファイル", "파일"),
        ["链接"] = ("Link", "リンク", "링크"),
        ["命令"] = ("Command", "コマンド", "명령"),
        ["长文"] = ("Long text", "長文", "긴 글"),
        ["文本"] = ("Text", "テキスト", "텍스트"),
        ["刚刚"] = ("Just now", "たった今", "방금"),
        ["金价"] = ("Gold", "金価格", "금 시세"),
        ["日历"] = ("Calendar", "カレンダー", "캘린더"),
        ["英语学习"] = ("English", "英語学習", "영어 학습"),
        ["系统"] = ("System", "システム", "시스템"),
        ["内存"] = ("Memory", "メモリ", "메모리"),
        ["磁盘"] = ("Disk", "ディスク", "디스크"),
        ["网络"] = ("Network", "ネットワーク", "네트워크"),
        ["开机时长"] = ("Uptime", "起動時間", "가동 시간"),
        ["技术指标"] = ("Technical indicators", "テクニカル指標", "기술적 지표"),
        ["多平台金价"] = ("Multi-source prices", "マルチソース金価格", "멀티소스 금 시세"),
        ["备忘录"] = ("Notes", "メモ", "메모"),
        ["剪贴板"] = ("Clipboard", "クリップボード", "클립보드"),
        ["系统监控"] = ("Monitor", "システム", "시스템"),
        ["金价分析"] = ("Gold", "金価格", "금 시세"),
        ["今天"] = ("Today", "今日", "오늘"),
        ["还没有笔记。点「新建」写第一条。"] = ("No notes yet. Tap New to write the first one.", "メモはまだありません。「新規」で最初のメモを書きます。", "아직 메모가 없습니다. 새로 만들기를 눌러 첫 메모를 작성하세요."),
        ["＋ 新建"] = ("+ New", "＋ 新規", "＋ 새로 만들기"),
        ["搜索标题或正文…"] = ("Search title or body…", "タイトルや本文を検索…", "제목 또는 본문 검색…"),
        ["‹ 返回"] = ("‹ Back", "‹ 戻る", "‹ 뒤로"),
        ["置顶"] = ("Pin", "固定", "고정"),
        ["已置顶"] = ("Pinned", "固定済み", "고정됨"),
        ["删除"] = ("Delete", "削除", "삭제"),
        ["标题"] = ("Title", "タイトル", "제목"),
        ["保存"] = ("Save", "保存", "저장"),
        ["新笔记"] = ("New note", "新規メモ", "새 메모"),
        ["（无标题）"] = ("(Untitled)", "（無題）", "(제목 없음)"),
        ["全部"] = ("All", "すべて", "전체"),
        ["未分组"] = ("Ungrouped", "未分類", "미분류"),
        ["＋分组"] = ("+ Group", "＋グループ", "＋그룹"),
        ["没有匹配的内容。"] = ("No matching items.", "一致する内容がありません。", "일치하는 항목이 없습니다."),
        ["搜索剪贴板历史"] = ("Search clipboard history", "クリップボード履歴を検索", "클립보드 기록 검색"),
        ["清空"] = ("Clear", "クリア", "지우기"),
        ["设置"] = ("Settings", "設定", "설정"),
        ["通用"] = ("General", "一般", "일반"),
        ["开机自动启动"] = ("Launch at login", "ログイン時に起動", "로그인 시 자동 시작"),
        ["点击面板外部时自动收起"] = ("Hide panel when clicking outside", "パネル外をクリックで自動的に隠す", "패널 바깥 클릭 시 자동 숨김"),
        ["语言"] = ("Language", "言語", "언어"),
        ["跟随系统"] = ("Follow system", "システムに従う", "시스템 설정 따르기"),
        ["中文"] = ("Chinese", "中国語", "중국어"),
        ["English"] = ("English", "English", "English"),
        ["日本語"] = ("日本語", "日本語", "日本語"),
        ["한국어"] = ("한국어", "한국어", "한국어"),
        ["刷新间隔"] = ("Refresh intervals", "更新間隔", "새로고침 간격"),
        ["托盘与剪贴板"] = ("Tray & clipboard", "トレイとクリップボード", "트레이 및 클립보드"),
        ["托盘悬停显示实时金价"] = ("Show live gold price in tray tooltip", "トレイのヒントにリアルタイム金価格を表示", "트레이 도움말에 실시간 금 시세 표시"),
        ["记录剪贴板历史"] = ("Record clipboard history", "クリップボード履歴を記録", "클립보드 기록 저장"),
        ["历史上限"] = ("History limit", "履歴の上限", "기록 상한"),
        ["媒体保留"] = ("Media retention", "メディア保持期間", "미디어 보관 기간"),
        ["1 天"] = ("1 day", "1 日", "1일"),
        ["7 天"] = ("7 days", "7 日", "7일"),
        ["30 天"] = ("30 days", "30 日", "30일"),
        ["90 天"] = ("90 days", "90 日", "90일"),
        ["永不清理"] = ("Never", "自動削除しない", "자동 삭제 안 함"),
        ["剪贴板只存在本机，不上传。置顶的条目不参与淘汰；未固定的图片/文件到期自动清理。"] = ("Clipboard stays on this device and is never uploaded. Pinned items are never evicted; unpinned images/files expire automatically.", "クリップボードはこの端末にのみ保存され、アップロードされません。固定項目は削除されず、未固定の画像/ファイルは期限後に自動削除されます。", "클립보드는 이 기기에만 저장되며 업로드되지 않습니다. 고정 항목은 삭제되지 않고, 고정되지 않은 이미지/파일은 만료 후 자동 삭제됩니다."),
        ["面板收起时不采样，切到哪个模块才刷哪个。"] = ("Sampling pauses while the panel is hidden; only the active module refreshes.", "パネルを閉じている間はサンプリングせず、表示中のモジュールだけ更新します。", "패널이 숨겨진 동안에는 샘플링하지 않고, 현재 모듈만 새로고침합니다."),
        ["显示的模块"] = ("Visible modules", "表示するモジュール", "표시할 모듈"),
        ["至少保留一个模块。改动下次打开面板生效。"] = ("Keep at least one module. Changes take effect next time the panel opens.", "少なくとも 1 つのモジュールを残してください。変更は次回パネルを開いたときに反映されます。", "모듈을 하나 이상 유지하세요. 변경 사항은 다음에 패널을 열 때 적용됩니다."),
        ["关于"] = ("About", "このアプリについて", "정보"),
        ["关于与更新"] = ("About & updates", "このアプリと更新", "정보 및 업데이트"),
        ["更新源：填一个返回 {\"version\",\"url\"} 的 JSON 地址。留空就不检查更新。"] = ("Update feed: a JSON URL returning {\"version\",\"url\"}. Leave empty to disable update checks.", "更新フィード：{\"version\",\"url\"} を返す JSON URL。空欄なら更新確認を行いません。", "업데이트 피드: {\"version\",\"url\"}을 반환하는 JSON URL입니다. 비워두면 업데이트를 확인하지 않습니다."),
        ["检查更新"] = ("Check for updates", "更新を確認", "업데이트 확인"),
        ["关闭"] = ("Close", "閉じる", "닫기"),
        ["接入协议"] = ("Protocol", "プロトコル", "프로토콜"),
        ["接口地址"] = ("Base URL", "ベース URL", "기본 URL"),
        ["模型"] = ("Model", "モデル", "모델"),
        ["Windows 用 DPAPI 加密保存，Linux 为权限 0600 的本地文件；不写入 settings.json。"] = ("Encrypted with Windows DPAPI; on Linux stored as a 0600 local file. Never written to settings.json.", "Windows は DPAPI で暗号化、Linux は権限 0600 のローカルファイルに保存します。settings.json には書き込みません。", "Windows는 DPAPI로 암호화하고 Linux는 권한 0600 로컬 파일로 저장합니다. settings.json에는 기록하지 않습니다."),
        ["显示 / 隐藏"] = ("Show / Hide", "表示 / 非表示", "표시 / 숨기기"),
        ["设置…"] = ("Settings…", "設定…", "설정…"),
        ["退出 CoolRun"] = ("Quit CoolRun", "CoolRun を終了", "CoolRun 종료"),
        ["夜深了"] = ("Good night", "こんばんは", "좋은 밤 되세요"),
        ["早上好"] = ("Good morning", "おはようございます", "좋은 아침이에요"),
        ["中午好"] = ("Good noon", "こんにちは", "점심시간이에요"),
        ["下午好"] = ("Good afternoon", "こんにちは", "좋은 오후예요"),
        ["晚上好"] = ("Good evening", "こんばんは", "좋은 저녁이에요"),
        ["星期一"] = ("Monday", "月曜日", "월요일"),
        ["星期二"] = ("Tuesday", "火曜日", "화요일"),
        ["星期三"] = ("Wednesday", "水曜日", "수요일"),
        ["星期四"] = ("Thursday", "木曜日", "목요일"),
        ["星期五"] = ("Friday", "金曜日", "금요일"),
        ["星期六"] = ("Saturday", "土曜日", "토요일"),
        ["星期日"] = ("Sunday", "日曜日", "일요일"),
        ["还没有笔记。"] = ("No notes yet.", "メモはまだありません。", "아직 메모가 없습니다."),
        ["复制点什么就会出现在这里。"] = ("Copy something and it will show up here.", "コピーするとここに表示されます。", "복사하면 여기에 표시됩니다."),
        ["仅 Windows 支持"] = ("Windows only", "Windows のみ対応", "Windows 전용"),
        ["当前在非 Windows 系统上预览：CPU / 内存走跨平台兜底，温度仅 Windows 可用。"] = ("Previewing on non-Windows: CPU/memory use cross-platform fallbacks; temperature is Windows only.", "Windows 以外でプレビュー中：CPU/メモリはクロスプラットフォームのフォールバック、温度は Windows のみです。", "Windows가 아닌 시스템에서 미리보기 중: CPU/메모리는 크로스 플랫폼 대체값을 사용하고 온도는 Windows에서만 사용할 수 있습니다."),
        ["布林上轨"] = ("Bollinger upper", "ボリンジャー上限", "볼린저 상단"),
        ["布林下轨"] = ("Bollinger lower", "ボリンジャー下限", "볼린저 하단"),
        ["支撑位"] = ("Support", "支持線", "지지선"),
        ["压力位"] = ("Resistance", "抵抗線", "저항선"),
        ["技术指标加载失败"] = ("Failed to load technical indicators", "テクニカル指標の読み込みに失敗しました", "기술적 지표를 불러오지 못했습니다"),
        ["暂无多平台报价"] = ("No multi-source quotes yet", "マルチソース価格はまだありません", "멀티소스 시세 없음"),
        ["RSI 超买区"] = ("RSI overbought", "RSI 買われすぎ", "RSI 과매수"),
        ["RSI 超卖区"] = ("RSI oversold", "RSI 売られすぎ", "RSI 과매도"),
        ["RSI 中性"] = ("RSI neutral", "RSI 中立", "RSI 중립"),
        ["MACD 多头动能"] = ("MACD bullish momentum", "MACD 強気モメンタム", "MACD 상승 모멘텀"),
        ["MACD 空头动能"] = ("MACD bearish momentum", "MACD 弱気モメンタム", "MACD 하락 모멘텀"),
        ["数据不足"] = ("Not enough data", "データ不足", "데이터 부족"),
        ["检查中…"] = ("Checking…", "確認中…", "확인 중…"),
        ["先填更新源地址。"] = ("Enter an update feed URL first.", "先に更新フィード URL を入力してください。", "먼저 업데이트 피드 URL을 입력하세요."),
        ["检查失败："] = ("Check failed: ", "確認失敗：", "확인 실패: "),
        ["更新失败："] = ("Update failed: ", "更新失敗：", "업데이트 실패: "),
        ["安装"] = ("Install", "インストール", "설치"),
        ["下载中"] = ("Downloading", "ダウンロード中", "다운로드 중"),
        ["安装程序已就绪，CoolRun 即将退出并更新…"] = ("Installer is ready. CoolRun will quit and update…", "インストーラーの準備ができました。CoolRun を終了して更新します…", "설치 프로그램이 준비되었습니다. CoolRun을 종료하고 업데이트합니다…"),
        ["当前"] = ("Current", "現在", "현재"),
        ["数据目录："] = ("Data directory: ", "データディレクトリ：", "데이터 폴더: "),
        ["还没有倒数日。"] = ("No countdowns yet.", "カウントダウンはまだありません。", "아직 디데이가 없습니다."),
        ["还没有生日。"] = ("No birthdays yet.", "誕生日はまだありません。", "아직 생일이 없습니다."),
        ["添加"] = ("Add", "追加", "추가"),
        ["名称"] = ("Name", "名前", "이름"),
        ["倒数日"] = ("Countdowns", "カウントダウン", "디데이"),
        ["生日（农历）"] = ("Birthdays (lunar)", "誕生日（旧暦）", "생일(음력)"),
        ["上一个"] = ("Previous", "前へ", "이전"),
        ["下一个"] = ("Next", "次へ", "다음"),
        ["朗读"] = ("Speak", "再生", "읽기"),
        ["收藏"] = ("Favorite", "お気に入り", "즐겨찾기"),
        ["已收藏"] = ("Favorited", "お気に入り済み", "즐겨찾기됨"),
        ["学习中"] = ("Learning", "学習中", "학습 중"),
        ["已掌握"] = ("Mastered", "習得", "숙달"),
        ["新词"] = ("New", "新規", "새 단어"),
        ["陌生"] = ("Unfamiliar", "苦手", "낯섦"),
        ["AI 助手"] = ("AI Assistant", "AI アシスタント", "AI 도우미"),
        ["发送"] = ("Send", "送信", "보내기"),
        ["输入问题…"] = ("Type a question…", "質問を入力…", "질문 입력…"),
        ["诊断"] = ("Diagnostics", "診断", "진단"),
        ["运行检查"] = ("Run checks", "チェック実行", "검사 실행"),
        ["在设置里配置模型接入后，就可以在这里对话。"] = ("Configure a model provider in Settings to start chatting.", "設定でモデルを設定すると、ここで会話できます。", "설정에서 모델 제공자를 구성하면 여기서 대화할 수 있습니다."),
        ["思考中…"] = ("Thinking…", "考え中…", "생각 중…"),
        ["检查网络分层、磁盘占用与 Claude 环境变量（不会显示密钥内容）。"] = ("Checks network layers, disk usage and Claude environment variables (secrets are never shown).", "ネットワーク、ディスク使用量、Claude 環境変数を確認します（秘密情報は表示しません）。", "네트워크, 디스크 사용량, Claude 환경 변수를 점검합니다(비밀 값은 표시하지 않음)."),
        ["点击「运行检查」开始。"] = ("Click \"Run checks\" to start.", "「チェック実行」を押して開始します。", "\"검사 실행\"을 눌러 시작하세요."),
        ["刷新"] = ("Refresh", "更新", "새로고침"),
        ["暂无金价"] = ("No price yet", "価格なし", "시세 없음"),
        ["历史数据不足"] = ("Not enough history", "履歴が足りません", "기록 부족"),
        ["公历"] = ("Solar", "新暦", "양력"),
        ["农历"] = ("Lunar", "旧暦", "음력"),
        ["姓名"] = ("Name", "名前", "이름"),
        ["新建分组"] = ("New group", "新しいグループ", "새 그룹"),
        ["分组名称"] = ("Group name", "グループ名", "그룹 이름"),
        ["例如：工作"] = ("e.g. Work", "例：仕事", "예: 업무"),
        ["取消"] = ("Cancel", "キャンセル", "취소"),
        ["确定"] = ("OK", "OK", "확인"),
        ["隐藏释义"] = ("Hide meaning", "意味を隠す", "뜻 숨기기"),
        ["显示释义"] = ("Show meaning", "意味を表示", "뜻 보기"),
    };
}

/// <summary>XAML 标记扩展：{core:Loc Key=金价}，加载时按当前语言取文案。</summary>
public sealed class LocExtension : MarkupExtension
{
    public string Key { get; set; } = "";

    public LocExtension() { }

    public LocExtension(string key)
    {
        Key = key;
    }

    public override object ProvideValue(IServiceProvider serviceProvider) => L.S(Key);
}
