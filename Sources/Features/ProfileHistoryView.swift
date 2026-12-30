import SwiftUI

struct ProfileHistoryView: View {
    let session: FINDRSessionController

    @Environment(\.dismiss) private var dismiss
    @State private var selectedKind: FINDRProfileHistoryKind = .certifications
    @State private var records: [FINDRProfileHistoryRecord] = []
    @State private var nextCursor: String?
    @State private var total = 0
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var isEditorPresented = false
    @State private var editingRecord: FINDRProfileHistoryRecord?
    @State private var pendingDelete: FINDRProfileHistoryRecord?

    var body: some View {
        VStack(spacing: 0) {
            FINDRBackNavigationHeader(title: "프로필 상세 이력", onBack: { dismiss() })
            ScrollView {
                VStack(alignment: .leading, spacing: FINDRSpacing.large) {
                    kindPicker
                    HStack {
                        Text("총 \(total)개")
                            .font(FINDRFont.bodySmall)
                            .foregroundStyle(FINDRColor.secondaryText)
                        Spacer()
                        Button("추가") {
                            editingRecord = nil
                            isEditorPresented = true
                        }
                        .font(FINDRFont.bodyMedium)
                        .foregroundStyle(FINDRColor.brand)
                    }

                    if records.isEmpty && !isLoading {
                        FINDREmptyState(
                            icon: FINDRAssetName.profile,
                            title: "등록된 이력이 없어요",
                            message: "추가 버튼으로 이력을 등록해 주세요.",
                            actionTitle: "이력 추가",
                            action: { isEditorPresented = true }
                        )
                    } else {
                        LazyVStack(spacing: FINDRSpacing.small) {
                            ForEach(records) { record in
                                recordRow(record)
                            }
                        }
                    }

                    if nextCursor != nil {
                        Button(isLoading ? "불러오는 중..." : "더 불러오기") {
                            Task { await loadNextPage() }
                        }
                        .disabled(isLoading)
                        .font(FINDRFont.bodyMedium)
                        .foregroundStyle(FINDRColor.brand)
                        .frame(maxWidth: .infinity)
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(FINDRFont.bodySmall)
                            .foregroundStyle(FINDRColor.danger)
                    }
                }
                .padding(FINDRSpacing.screen)
            }
            .background(FINDRColor.canvas)
        }
        .task { await reload() }
        .onChange(of: selectedKind) { _, _ in Task { await reload() } }
        .sheet(isPresented: $isEditorPresented) {
            ProfileHistoryEditor(kind: selectedKind, record: editingRecord) { name, acquiredAt in
                try await save(name: name, acquiredAt: acquiredAt)
            }
        }
        .confirmationDialog("이력을 삭제할까요?", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        ), titleVisibility: .visible) {
            Button("삭제", role: .destructive) {
                guard let pendingDelete else { return }
                Task { await delete(pendingDelete) }
            }
            Button("취소", role: .cancel) { pendingDelete = nil }
        }
    }

    private var kindPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: FINDRSpacing.small) {
                ForEach(FINDRProfileHistoryKind.allCases) { kind in
                    Button(kind.title) { selectedKind = kind }
                        .font(FINDRFont.bodyMedium)
                        .foregroundStyle(selectedKind == kind ? .white : FINDRColor.primaryText)
                        .padding(.horizontal, FINDRSpacing.large)
                        .frame(height: 38)
                        .background(selectedKind == kind ? FINDRColor.brandButton : FINDRColor.surface, in: Capsule())
                }
            }
        }
    }

    private func recordRow(_ record: FINDRProfileHistoryRecord) -> some View {
        HStack(spacing: FINDRSpacing.medium) {
            VStack(alignment: .leading, spacing: 4) {
                Text(record.name)
                    .font(FINDRFont.bodyLargeBold)
                    .foregroundStyle(FINDRColor.primaryText)
                if let acquiredAt = record.acquiredAt {
                    Text(acquiredAt)
                        .font(FINDRFont.bodySmall)
                        .foregroundStyle(FINDRColor.secondaryText)
                }
            }
            Spacer()
            if selectedKind == .experiences {
                Button("수정") {
                    editingRecord = record
                    isEditorPresented = true
                }
                .font(FINDRFont.bodySmall)
                .foregroundStyle(FINDRColor.brand)
            }
            Button("삭제", role: .destructive) { pendingDelete = record }
                .font(FINDRFont.bodySmall)
                .foregroundStyle(FINDRColor.danger)
        }
        .padding(FINDRSpacing.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FINDRColor.surface, in: RoundedRectangle(cornerRadius: FINDRRadius.medium))
    }

    private func reload() async {
        records = []
        nextCursor = nil
        total = 0
        errorMessage = nil
        await loadNextPage()
    }

    private func loadNextPage() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let page = try await FINDRProfileHistoryClient(session: session)
                .list(kind: selectedKind, cursor: nextCursor)
            records.append(contentsOf: page.items)
            nextCursor = page.nextCursor
            total = page.total
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func save(name: String, acquiredAt: String?) async throws {
        let client = FINDRProfileHistoryClient(session: session)
        if let editingRecord {
            try await client.updateExperience(
                id: editingRecord.id,
                name: name,
                acquiredAt: acquiredAt,
                metadata: editingRecord.metadata ?? [:]
            )
        } else {
            try await client.create(kind: selectedKind, name: name, acquiredAt: acquiredAt)
        }
        await reload()
    }

    private func delete(_ record: FINDRProfileHistoryRecord) async {
        do {
            try await FINDRProfileHistoryClient(session: session).delete(kind: selectedKind, id: record.id)
            pendingDelete = nil
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct ProfileHistoryEditor: View {
    let kind: FINDRProfileHistoryKind
    let record: FINDRProfileHistoryRecord?
    let onSave: (String, String?) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var acquiredAt: String
    @State private var errorMessage: String?
    @State private var isSaving = false

    init(kind: FINDRProfileHistoryKind, record: FINDRProfileHistoryRecord?, onSave: @escaping (String, String?) async throws -> Void) {
        self.kind = kind
        self.record = record
        self.onSave = onSave
        _name = State(initialValue: record?.name ?? "")
        _acquiredAt = State(initialValue: record?.acquiredAt ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("이름", text: $name)
                    .textInputAutocapitalization(.never)
                TextField("취득일 (YYYY-MM-DD, 선택)", text: $acquiredAt)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.numbersAndPunctuation)
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(FINDRColor.danger)
                }
            }
            .navigationTitle(record.map { _ in "경험 수정" } ?? "\(kind.title) 추가")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isSaving ? "저장 중..." : "저장") { Task { await save() } }
                        .disabled(isSaving || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func save() async {
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            try await onSave(name.trimmingCharacters(in: .whitespacesAndNewlines), acquiredAt.isEmpty ? nil : acquiredAt)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
