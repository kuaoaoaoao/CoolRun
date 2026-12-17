import CoolRunCore
import SwiftUI

struct WatchNotesView: View {
    @EnvironmentObject private var settings: WatchSettings
    @StateObject private var session = WatchSessionManager.shared
    @State private var quickNote = ""
    private var lang: AppLanguage { settings.language }

    var body: some View {
        NavigationStack {
            List {
                Section(lang.t("Quick note", "快速记录", "クイックメモ", "빠른 메모")) {
                    HStack {
                        TextField(lang.t("Dictate or type…", "听写或输入…", "音声入力…", "받아쓰기…"), text: $quickNote)
                        Button {
                            session.saveQuickNote(quickNote)
                            quickNote = ""
                        } label: {
                            Image(systemName: "plus.circle.fill")
                        }
                        .disabled(quickNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                Section(lang.t("Notes", "备忘录", "メモ", "메모")) {
                    if session.snapshot.notes.isEmpty {
                        Text(lang.t("No notes yet", "还没有备忘录", "メモはまだありません", "아직 메모가 없습니다"))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(session.snapshot.notes) { note in
                            NavigationLink {
                                ScrollView {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(note.title).font(.headline)
                                        Text(note.body).font(.body)
                                        Text(note.updatedAt.formatted(date: .abbreviated, time: .shortened))
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .navigationTitle(note.title)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(note.title.isEmpty ? lang.t("Untitled", "未命名", "無題", "제목 없음") : note.title)
                                        .font(.headline)
                                        .lineLimit(1)
                                    Text(note.body)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(lang.t("Notes", "备忘录", "メモ", "메모"))
        }
    }
}
