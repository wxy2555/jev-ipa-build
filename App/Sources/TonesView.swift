import SwiftUI
import UniformTypeIdentifiers

/// 话术页：3 个槽位选语气 + 自定义话术。与 macOS 版悬浮窗下拉同语义。
struct TonesView: View {
    @EnvironmentObject private var store: ConfigStore
    @State private var showAdd = false
    @State private var showImport = false
    @State private var showImportResult = false
    @State private var importMessage = ""

    var body: some View {
        NavigationStack {
            List {
                slotsSection
                customSection
                previewSection
            }
            .navigationTitle(jevLocalized(store.language, zh: "话术", en: "Tones"))
            .sheet(isPresented: $showAdd) { AddToneView() }
            .fileImporter(isPresented: $showImport, allowedContentTypes: [.json], onCompletion: importTones)
            .alert(jevLocalized(store.language, zh: "导入话术", en: "Import tones"), isPresented: $showImportResult) {
                Button(jevLocalized(store.language, zh: "好", en: "OK"), role: .cancel) {}
            } message: {
                Text(importMessage)
            }
        }
    }

    private var slotOptions: [String] {
        [NONE_LABEL] + store.toneCatalog.keys.sorted { lhs, rhs in
            toneOrder(lhs) < toneOrder(rhs)
        }
    }

    /// 内置话术按 styles.py 的顺序展示，自定义排后面
    private func toneOrder(_ name: String) -> Int {
        BUILTIN_TONE_ORDER.firstIndex(of: name) ?? (BUILTIN_TONE_ORDER.count + 1)
    }

    private var slotsSection: some View {
        Section {
            ForEach(0..<MAX_SLOTS, id: \.self) { i in
                Picker(jevLocalized(store.language, zh: "槽位 \(i + 1)", en: "Slot \(i + 1)"), selection: slotBinding(i)) {
                    ForEach(slotOptions, id: \.self) { Text(localizedToneName($0, language: store.language)).tag($0) }
                }
            }
        } header: {
            Text(jevLocalized(store.language, zh: "槽位（每个话术每次出 2 条）", en: "Slots (2 suggestions per tone)"))
        } footer: {
            Text(jevLocalized(store.language, zh: "「\(NONE_LABEL)」= 该槽关闭。键盘上候选按槽位顺序展示，最多 \(MAX_SLOTS) 槽 × 2 条。", en: "\"Off\" disables a slot. Suggestions follow slot order, up to \(MAX_SLOTS) slots × 2."))
        }
    }

    private func slotBinding(_ i: Int) -> Binding<String> {
        Binding(
            get: { store.config.slots.indices.contains(i) ? store.config.slots[i] : NONE_LABEL },
            set: { newValue in
                while store.config.slots.count < MAX_SLOTS { store.config.slots.append(NONE_LABEL) }
                store.config.slots = Array(store.config.slots.prefix(MAX_SLOTS))  // 丢掉超额的历史槽位
                store.config.slots[i] = newValue
            }
        )
    }

    private var customSection: some View {
        Section {
            ForEach(store.config.customTones.keys.sorted(), id: \.self) { name in
                VStack(alignment: .leading, spacing: 4) {
                    Text(localizedToneName(name, language: store.language)).font(.subheadline.weight(.medium))
                    Text(store.config.customTones[name] ?? "")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .onDelete { offsets in
                let keys = store.config.customTones.keys.sorted()
                for idx in offsets where keys.indices.contains(idx) {
                    store.config.customTones[keys[idx]] = nil
                }
            }
            Button {
                showAdd = true
            } label: {
                Label(jevLocalized(store.language, zh: "添加自定义话术", en: "Add custom tone"), systemImage: "plus")
            }
            Button {
                showImport = true
            } label: {
                Label(jevLocalized(store.language, zh: "导入话术", en: "Import tones"), systemImage: "square.and.arrow.down")
            }
            .accessibilityIdentifier("importTonesButton")
        } header: {
            Text(jevLocalized(store.language, zh: "自定义话术", en: "Custom tones"))
        } footer: {
            Text(jevLocalized(store.language, zh: "说明写清「什么语气 + 别变成什么」最管用（同 macOS 版 JEV_TONES 的建议）。同名覆盖内置。", en: "Describe the tone and what to avoid. A custom tone with the same name overrides a built-in one."))
        }
    }

    private func importTones(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let hasAccess = url.startAccessingSecurityScopedResource()
            defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }

            let data = try Data(contentsOf: url, options: .mappedIfSafe)
            let incoming = try JSONDecoder().decode(ImportedTones.self, from: data).validated()
            store.reloadIfChanged()
            let catalog = store.toneCatalog
            let additions = incoming.filter { catalog[$0.key] == nil }
            if !additions.isEmpty {
                store.config.customTones.merge(additions) { existing, _ in existing }
            }
            let kept = incoming.count - additions.count
            importMessage = jevLocalized(store.language,
                zh: "已导入 \(additions.count) 条话术。已保留 \(kept) 条同名话术。",
                en: "Imported \(additions.count) tones and kept \(kept) existing tones with matching names.")
        } catch {
            importMessage = jevLocalized(store.language,
                zh: "无法读取这份话术文件。请选择有效的 Jev 话术 JSON。",
                en: "Could not read this file. Choose a valid Jev tones JSON file.")
        }
        showImportResult = true
    }

    private var previewSection: some View {
        Section(jevLocalized(store.language, zh: "内置话术预览", en: "Built-in tone preview")) {
            ForEach(Array(BUILTIN_TONES.keys.enumerated()), id: \.offset) { _, name in
                VStack(alignment: .leading, spacing: 4) {
                    Text(localizedToneName(name, language: store.language)).font(.subheadline.weight(.medium))
                    Text(store.language == .english ? toneEnglishDescription(name) : (BUILTIN_TONES[name] ?? ""))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct ImportedTones: Decodable {
    let customTones: [String: String]

    private enum ValidationError: Error { case invalidTone }

    func validated() throws -> [String: String] {
        var result: [String: String] = [:]
        for (name, description) in customTones {
            let key = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let text = description.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty, key != NONE_LABEL, !text.isEmpty, result[key] == nil else {
                throw ValidationError.invalidTone
            }
            result[key] = text
        }
        guard !result.isEmpty else { throw ValidationError.invalidTone }
        return result
    }
}

private struct AddToneView: View {
    @EnvironmentObject private var store: ConfigStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var desc = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField(jevLocalized(store.language, zh: "名字（下拉里显示的）", en: "Name (shown in pickers)"), text: $name)
                TextField(jevLocalized(store.language, zh: "说明（什么语气 + 别变成什么）", en: "Description (tone + what to avoid)"), text: $desc, axis: .vertical)
                    .lineLimit(3...6)
            }
            .navigationTitle(jevLocalized(store.language, zh: "自定义话术", en: "Custom tone"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(jevLocalized(store.language, zh: "取消", en: "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(jevLocalized(store.language, zh: "保存", en: "Save")) {
                        let n = name.trimmingCharacters(in: .whitespaces)
                        let d = desc.trimmingCharacters(in: .whitespaces)
                        guard !n.isEmpty, !d.isEmpty, n != NONE_LABEL else { return }
                        store.config.customTones[n] = d
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty ||
                              desc.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
