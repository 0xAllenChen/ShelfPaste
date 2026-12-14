import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system = "system"
    case english = "en"
    case chineseSimplified = "zh-Hans"

    var id: String { rawValue }
}

enum ResolvedLanguage: String, Equatable {
    case english = "en"
    case chineseSimplified = "zh-Hans"

    var locale: Locale {
        switch self {
        case .english: return Locale(identifier: "en_US")
        case .chineseSimplified: return Locale(identifier: "zh_CN")
        }
    }
}

enum L10n {
    static let languageKey = "appLanguage"

    static func preference(defaults: UserDefaults = .standard) -> AppLanguage {
        guard let raw = defaults.string(forKey: languageKey),
              let value = AppLanguage(rawValue: raw) else { return .system }
        return value
    }

    static func resolve(_ preference: AppLanguage, preferredLanguages: [String] = Locale.preferredLanguages) -> ResolvedLanguage {
        switch preference {
        case .english: return .english
        case .chineseSimplified: return .chineseSimplified
        case .system:
            for code in preferredLanguages {
                let lower = code.lowercased()
                if lower == "zh" || lower.hasPrefix("zh-") || lower.hasPrefix("zh_") {
                    return .chineseSimplified
                }
                if lower == "en" || lower.hasPrefix("en-") || lower.hasPrefix("en_") {
                    return .english
                }
            }
            return .english
        }
    }

    static func current(defaults: UserDefaults = .standard, preferredLanguages: [String] = Locale.preferredLanguages) -> ResolvedLanguage {
        resolve(preference(defaults: defaults), preferredLanguages: preferredLanguages)
    }

    static func t(_ en: String, _ zh: String, _ lang: ResolvedLanguage = current()) -> String {
        lang == .chineseSimplified ? zh : en
    }

    // MARK: - Language Picker
    static func languageOption(_ option: AppLanguage, _ lang: ResolvedLanguage = current()) -> String {
        switch option {
        case .system: return t("System Default", "跟随系统", lang)
        case .english: return "English"
        case .chineseSimplified: return "简体中文"
        }
    }

    // MARK: - General / Window & Menu Chrome
    static func shelfTitle(_ lang: ResolvedLanguage = current()) -> String {
        t("ShelfPaste · Clipboard History", "ShelfPaste · 剪贴板历史", lang)
    }
    static func statusPaused(_ lang: ResolvedLanguage = current()) -> String {
        t("ShelfPaste · Paused", "ShelfPaste · 已暂停", lang)
    }
    static func quitApp(_ lang: ResolvedLanguage = current()) -> String {
        t("Quit ShelfPaste", "退出 ShelfPaste", lang)
    }
    static func editMenu(_ lang: ResolvedLanguage = current()) -> String {
        t("Edit", "编辑", lang)
    }
    static func undo(_ lang: ResolvedLanguage = current()) -> String { t("Undo", "撤销", lang) }
    static func cut(_ lang: ResolvedLanguage = current()) -> String { t("Cut", "剪切", lang) }
    static func copy(_ lang: ResolvedLanguage = current()) -> String { t("Copy", "拷贝", lang) }
    static func paste(_ lang: ResolvedLanguage = current()) -> String { t("Paste", "粘贴", lang) }
    static func selectAll(_ lang: ResolvedLanguage = current()) -> String { t("Select All", "全选", lang) }
    static func clipboardHistory(_ lang: ResolvedLanguage = current()) -> String {
        t("Clipboard History", "剪贴板历史", lang)
    }
    static func guideMenuItem(_ lang: ResolvedLanguage = current()) -> String {
        t("Quick Guide & Shortcuts…", "使用指南与快捷键…", lang)
    }
    static func settingsMenuItem(_ lang: ResolvedLanguage = current()) -> String {
        t("Settings…", "设置…", lang)
    }
    static func resumeRecording(_ lang: ResolvedLanguage = current()) -> String {
        t("Resume Recording", "恢复记录", lang)
    }
    static func pauseRecording(_ lang: ResolvedLanguage = current()) -> String {
        t("Pause Recording", "暂停记录", lang)
    }
    static func shortcutConflict(shelfFailed: Bool, stackFailed: Bool, _ lang: ResolvedLanguage = current()) -> String? {
        switch (shelfFailed, stackFailed) {
        case (false, false):
            return nil
        case (true, true):
            return t(
                "Clipboard and Paste Stack shortcuts are already in use. You can change them in Settings.",
                "剪贴板和堆栈快捷键已被占用。可在设置中更换组合键。",
                lang
            )
        case (true, false):
            return t(
                "Clipboard shortcut is already in use. You can change it in Settings.",
                "剪贴板快捷键已被占用。可在设置中更换组合键。",
                lang
            )
        case (false, true):
            return t(
                "Paste Stack shortcut is already in use. You can change it in Settings.",
                "堆栈快捷键已被占用。可在设置中更换组合键。",
                lang
            )
        }
    }

    // MARK: - Clip Metadata & Time
    static func justNow(_ lang: ResolvedLanguage = current()) -> String { t("Just now", "刚刚", lang) }
    static func clipKind(_ kind: ClipKind, _ lang: ResolvedLanguage = current()) -> String {
        switch kind {
        case .text: return t("Text", "文本", lang)
        case .link: return t("Link", "链接", lang)
        case .image: return t("Image", "图像", lang)
        case .file: return t("File", "文件", lang)
        case .color: return t("Color", "颜色", lang)
        case .pdf: return "PDF"
        }
    }
    static func fileCount(_ count: Int, _ lang: ResolvedLanguage = current()) -> String {
        if lang == .chineseSimplified { return "\(count) 个文件" }
        return count == 1 ? "1 file" : "\(count) files"
    }
    static func characterCount(_ count: Int, _ lang: ResolvedLanguage = current()) -> String {
        if lang == .chineseSimplified { return "\(count) 个字符" }
        return count == 1 ? "1 character" : "\(count) characters"
    }
    static func pdfDocument(_ lang: ResolvedLanguage = current()) -> String {
        t("PDF Document", "PDF 文档", lang)
    }
    static func defaultBoardImportant(_ lang: ResolvedLanguage = current()) -> String {
        t("Important", "重要", lang)
    }
    static func defaultBoardFrequent(_ lang: ResolvedLanguage = current()) -> String {
        t("Frequent", "常用", lang)
    }

    // MARK: - Retention & Dates
    static func retentionOption(_ days: Int, _ lang: ResolvedLanguage = current()) -> String {
        if days == 0 { return t("Forever", "永久", lang) }
        if lang == .chineseSimplified { return "\(days) 天" }
        return days == 1 ? "1 day" : "\(days) days"
    }
    static func recentDays(_ days: Int, _ lang: ResolvedLanguage = current()) -> String {
        if lang == .chineseSimplified { return "最近 \(days) 天" }
        return days == 1 ? "Last 24 hours" : "Last \(days) days"
    }

    // MARK: - Dialogs & Editors
    static func save(_ lang: ResolvedLanguage = current()) -> String { t("Save", "保存", lang) }
    static func cancel(_ lang: ResolvedLanguage = current()) -> String { t("Cancel", "取消", lang) }
    static func delete(_ lang: ResolvedLanguage = current()) -> String { t("Delete", "删除", lang) }
    static func change(_ lang: ResolvedLanguage = current()) -> String { t("Change", "更改", lang) }
    static func ok(_ lang: ResolvedLanguage = current()) -> String { t("OK", "好", lang) }
    static func boardColorNames(_ lang: ResolvedLanguage = current()) -> [String] {
        lang == .chineseSimplified
            ? ["红色", "橙色", "黄色", "绿色", "青色", "蓝色", "紫色", "粉色"]
            : ["Red", "Orange", "Yellow", "Green", "Teal", "Blue", "Purple", "Pink"]
    }
    static func newPinboard(_ lang: ResolvedLanguage = current()) -> String { t("New Pinboard", "新建收藏板", lang) }
    static func editPinboard(_ lang: ResolvedLanguage = current()) -> String { t("Edit Pinboard", "编辑收藏板", lang) }
    static func deleteBoardTitle(_ name: String, _ lang: ResolvedLanguage = current()) -> String {
        t("Delete “\(name)”?", "删除“\(name)”？", lang)
    }
    static func deleteBoardMessage(_ lang: ResolvedLanguage = current()) -> String {
        t("Items still in Clipboard History or other pinboards will be kept.", "仍在剪贴板历史或其他收藏板中的项目会保留。", lang)
    }
    static func renameItem(_ lang: ResolvedLanguage = current()) -> String { t("Rename Item", "重命名项目", lang) }
    static func newTextClip(_ lang: ResolvedLanguage = current()) -> String { t("New Text Clip", "新建文本项目", lang) }
    static func editText(_ lang: ResolvedLanguage = current()) -> String { t("Edit Text", "编辑文本", lang) }
    static func editImage(_ lang: ResolvedLanguage = current()) -> String { t("Edit Image", "编辑图像", lang) }
    static func rotateLeft(_ lang: ResolvedLanguage = current()) -> String { t("Rotate Left", "向左旋转", lang) }
    static func extractText(_ lang: ResolvedLanguage = current()) -> String { t("Extract Text", "提取文本", lang) }
    static func ocrPendingNotice(_ lang: ResolvedLanguage = current()) -> String {
        t("No text recognized yet. Try again once recognition completes.", "尚无可提取的文字，识别完成后可再试。", lang)
    }
    static func extractedText(_ lang: ResolvedLanguage = current()) -> String { t("Extracted Text", "提取的文本", lang) }
    static func linkPreview(_ lang: ResolvedLanguage = current()) -> String { t("Link Preview", "链接预览", lang) }
    static func previewFilename(_ lang: ResolvedLanguage = current()) -> String { t("Preview", "预览", lang) }
    static func quickLook(_ lang: ResolvedLanguage = current()) -> String { t("Quick Look", "快速查看", lang) }

    // MARK: - Settings
    static func settingsTitle(_ lang: ResolvedLanguage = current()) -> String {
        t("ShelfPaste Settings", "ShelfPaste 设置", lang)
    }
    static func shortenRetentionTitle(_ days: Int, _ lang: ResolvedLanguage = current()) -> String {
        t("Shorten history retention to \(retentionOption(days, lang))?", "将历史记录缩短至 \(days) 天？", lang)
    }
    static func shortenRetentionMessage(_ lang: ResolvedLanguage = current()) -> String {
        t("Older history items will be removed. Items pinned to pinboards will be kept.", "超期历史将被清理，收藏板中的项目会保留。", lang)
    }

    // MARK: - Shortcuts
    static func spaceKey(_ lang: ResolvedLanguage = current()) -> String { t("Space", "空格", lang) }
    static func recordShortcutLabel(_ lang: ResolvedLanguage = current()) -> String { t("Record shortcut", "录制快捷键", lang) }
    static func pressShortcutPrompt(_ lang: ResolvedLanguage = current()) -> String { t("Press shortcut…", "请按组合键…", lang) }

    // MARK: - Paste Stack
    static func pasteStack(_ lang: ResolvedLanguage = current()) -> String { t("Paste Stack", "粘贴堆栈", lang) }
    static func cmdVOccupiedNotice(_ lang: ResolvedLanguage = current()) -> String {
        t("⌘V is already in use. Double-click a stack item to paste.", "⌘V 已被占用。可双击堆栈项目粘贴。", lang)
    }
    static func droppedItem(_ lang: ResolvedLanguage = current()) -> String { t("Dropped Item", "拖入的项目", lang) }
}
