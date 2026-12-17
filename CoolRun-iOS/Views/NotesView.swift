import CoolRunCore
import SwiftUI

private struct NoteEditorContext: Identifiable {
    let id: UUID
    let note: NoteRecord?

    init(note: NoteRecord?) {
        self.note = note
        self.id = note?.id ?? UUID()
    }
}

struct NotesView: View {
    @EnvironmentObject private var settings: IOSSettings
    @State private var store = NotesStore.shared
    @State private var query = ""
    @State private var selectedFilter: NoteGroupFilter = .all
    @State private var editorContext: NoteEditorContext?
    @State private var showsNewGroup = false
    @State private var newGroupName = ""
    @Environment(\.colorScheme) private var colorScheme

    private var lang: AppLanguage { settings.language }
    private var visibleNotes: [NoteRecord] {
        store.filteredNotes(group: selectedFilter, query: query)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                groupStrip
                if visibleNotes.isEmpty {
                    ContentUnavailableView(
                        lang.t("No notes", "还没有备忘录", "メモはありません", "메모가 없습니다"),
                        systemImage: "note.text",
                        description: Text(lang.t("Tap + to create one", "点击右上角 + 新建", "右上の + で作成", "오른쪽 위 +로 새로 만들기"))
                    )
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(visibleNotes) { note in
                                noteCard(note)
                                    .onTapGesture { editorContext = NoteEditorContext(note: note) }
                                    .contextMenu {
                                        Button {
                                            store.togglePin(id: note.id)
                                            WatchSyncBridge.shared.sendSnapshot()
                                        } label: {
                                            Label(note.isPinned ? lang.t("Unpin", "取消固定", "固定解除", "고정 해제") : lang.t("Pin", "固定", "固定", "고정"), systemImage: note.isPinned ? "pin.slash" : "pin")
                                        }
                                        Button(role: .destructive) {
                                            store.deleteNote(id: note.id)
                                            WatchSyncBridge.shared.sendSnapshot()
                                        } label: {
                                            Label(lang.t("Delete", "删除", "削除", "삭제"), systemImage: "trash")
                                        }
                                    }
                            }
                        }
                        .padding()
                    }
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(lang.t("Notes", "备忘录", "メモ", "메모"))
            .searchable(text: $query, prompt: Text(lang.t("Search notes", "搜索备忘录", "メモを検索", "메모 검색")))
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        newGroupName = ""
                        showsNewGroup = true
                    } label: {
                        Image(systemName: "folder.badge.plus")
                    }
                    Button {
                        editorContext = NoteEditorContext(note: nil)
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                }
            }
            .sheet(item: $editorContext) { context in
                NoteEditorView(store: store, note: context.note, initialGroupID: selectedGroupID, lang: lang)
            }
            .alert(lang.t("New group", "新建分组", "新しいグループ", "새 그룹"), isPresented: $showsNewGroup) {
                TextField(lang.t("Group name", "分组名称", "グループ名", "그룹 이름"), text: $newGroupName)
                Button(lang.t("Cancel", "取消", "キャンセル", "취소"), role: .cancel) {}
                Button(lang.t("Save", "保存", "保存", "저장")) {
                    if let group = store.addGroup(name: newGroupName) {
                        selectedFilter = .group(group.id)
                    }
                }
            }
        }
    }

    private var selectedGroupID: UUID? {
        if case .group(let id) = selectedFilter { return id }
        return nil
    }

    private var groupStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(.all, title: lang.t("All", "全部", "すべて", "전체"))
                filterChip(.ungrouped, title: lang.t("Ungrouped", "未分组", "未分類", "미분류"))
                ForEach(store.groups) { group in
                    filterChip(.group(group.id), title: group.name)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
        }
        .background(Color(.systemGroupedBackground))
    }

    private func filterChip(_ filter: NoteGroupFilter, title: String) -> some View {
        let selected = filter == selectedFilter
        return Button {
            selectedFilter = filter
        } label: {
            Text(title)
                .font(.caption.weight(selected ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(selected ? IOSTheme.accent : Color(.secondarySystemGroupedBackground), in: Capsule())
                .foregroundStyle(selected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }

    private func noteCard(_ note: NoteRecord) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                if note.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption2)
                        .foregroundStyle(IOSTheme.gold)
                }
                Text(note.title.isEmpty ? lang.t("Untitled", "未命名", "無題", "제목 없음") : note.title)
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                if let groupName = store.groupName(for: note.groupID) {
                    Text(groupName)
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(IOSTheme.accent.opacity(0.12), in: Capsule())
                }
            }
            if !note.body.isEmpty {
                Text(note.body)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
            Text(note.updatedAt.formatted(date: .abbreviated, time: .shortened))
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .iosCard(colorScheme)
    }
}

private struct NoteEditorView: View {
    let store: NotesStore
    let note: NoteRecord?
    let lang: AppLanguage
    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var bodyText: String
    @State private var groupID: UUID?

    init(store: NotesStore, note: NoteRecord?, initialGroupID: UUID?, lang: AppLanguage) {
        self.store = store
        self.note = note
        self.lang = lang
        _title = State(initialValue: note?.title ?? "")
        _bodyText = State(initialValue: note?.body ?? "")
        _groupID = State(initialValue: note?.groupID ?? initialGroupID)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField(lang.t("Title", "标题", "タイトル", "제목"), text: $title)
                Section(lang.t("Content", "正文", "本文", "본문")) {
                    TextEditor(text: $bodyText)
                        .frame(minHeight: 220)
                }
                Section(lang.t("Group", "分组", "グループ", "그룹")) {
                    Picker(lang.t("Group", "分组", "グループ", "그룹"), selection: $groupID) {
                        Text(lang.t("Ungrouped", "未分组", "未分類", "미분류")).tag(UUID?.none)
                        ForEach(store.groups) { group in
                            Text(group.name).tag(UUID?.some(group.id))
                        }
                    }
                }
            }
            .navigationTitle(note == nil ? lang.t("New note", "新建备忘", "新規メモ", "새 메모") : lang.t("Edit note", "编辑备忘", "メモを編集", "메모 편집"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang.t("Cancel", "取消", "キャンセル", "취소")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang.t("Save", "保存", "保存", "저장")) {
                        store.saveNote(id: note?.id, title: title, body: bodyText, groupID: groupID)
                        WatchSyncBridge.shared.sendSnapshot()
                        dismiss()
                    }
                }
            }
        }
    }
}
