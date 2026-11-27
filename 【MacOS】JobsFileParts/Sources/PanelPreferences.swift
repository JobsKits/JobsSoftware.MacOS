//
//  PanelPreferences.swift
//  JobsFileParts
//
//  Created by Jobs on 2026年11月24日，星期二.
//

import AppKit

struct PanelPreferences {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var theme: PanelTheme {
        get {
            return PanelTheme(rawValue: defaults.string(forKey: "theme") ?? "") ?? .system
        }
        nonmutating set {
            defaults.set(newValue.rawValue, forKey: "theme")
        }
    }

    var language: PanelLanguage {
        get {
            return PanelLanguage(rawValue: defaults.string(forKey: "language") ?? "") ?? .system
        }
        nonmutating set {
            defaults.set(newValue.rawValue, forKey: "language")
        }
    }

    var resolvedLanguage: PanelLanguage {
        let selection = language
        guard selection == .system else {
            return selection
        }

        let globalPreferences = defaults.persistentDomain(forName: UserDefaults.globalDomain)
        let candidates = globalPreferences?["AppleLanguages"] as? [String] ?? Locale.preferredLanguages
        return PanelLanguage.preferred(from: candidates)
    }

    func text(_ key: PanelText) -> String {
        return key.translation(in: resolvedLanguage)
    }
}

enum PanelTheme: String, CaseIterable {
    case system
    case light
    case dark

    var appearance: NSAppearance? {
        switch self {
        case .system:
            return nil
        case .light:
            return NSAppearance.make(panelThemeName: .aqua)
        case .dark:
            return NSAppearance.make(panelThemeName: .darkAqua)
        }
    }

    var textKey: PanelText {
        switch self {
        case .system:
            return .system
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }
}

private extension NSAppearance {
    static func make(panelThemeName name: Name) -> NSAppearance? {
        return NSAppearance(named: name)
    }
}

enum PanelLanguage: String, CaseIterable {
    case system
    case simplifiedChinese = "zh-Hans"
    case traditionalChinese = "zh-Hant"
    case tibetan = "bo"
    case english = "en"
    case japanese = "ja"
    case french = "fr"
    case spanish = "es"
    case german = "de"
    case russian = "ru"
    case korean = "ko"

    private var menuLabel: (flag: String, name: String) {
        switch self {
        case .system:
            return ("", "")
        case .simplifiedChinese:
            return ("🇨🇳", "简体中文")
        case .traditionalChinese:
            return ("🇨🇳", "繁體中文")
        case .tibetan:
            return ("🇨🇳", "བོད་ཡིག")
        case .english:
            return ("🇬🇧", "English")
        case .japanese:
            return ("🇯🇵", "日本語")
        case .french:
            return ("🇫🇷", "Français")
        case .spanish:
            return ("🇪🇸", "Español")
        case .german:
            return ("🇩🇪", "Deutsch")
        case .russian:
            return ("🇷🇺", "Русский")
        case .korean:
            return ("🇰🇷", "한국어")
        }
    }

    func menuTitle(in preferences: PanelPreferences) -> String {
        if self == .system {
            return preferences.text(.system)
        }
        return "\(menuLabel.flag)  \(menuLabel.name)"
    }

    func accessibilityTitle(in preferences: PanelPreferences) -> String {
        if self == .system {
            return preferences.text(.system)
        }
        return menuLabel.name
    }

    static func preferred(from identifiers: [String]) -> PanelLanguage {
        for identifier in identifiers {
            let parts = identifier.lowercased().replacingOccurrences(of: "_", with: "-").split(separator: "-")
            guard let base = parts.first else {
                continue
            }
            if base == "zh" {
                if parts.contains("hant") {
                    return .traditionalChinese
                }
                if parts.contains("hans") {
                    return .simplifiedChinese
                }
                return parts.contains(where: { ["tw", "hk", "mo"].contains($0) }) ? .traditionalChinese : .simplifiedChinese
            }
            if let language = PanelLanguage(rawValue: String(base)), language != .system {
                return language
            }
        }
        return .english
    }
}

enum PanelText: CaseIterable {
    case appTitle
    case split
    case merge
    case input
    case output
    case splitSize
    case start
    case log
    case idle
    case running
    case success
    case failure
    case choose
    case splitInputPlaceholder
    case mergeInputPlaceholder
    case splitOutputPlaceholder
    case mergeOutputPlaceholder
    case invalidInput
    case invalidOutput
    case invalidSize
    case invalidDrop
    case theme
    case language
    case light
    case dark
    case system
    case quitRunning
    case selectAll
    case delete
    case copy
    case cancel
    case quit

    fileprivate func translation(in language: PanelLanguage) -> String {
        let values = translations
        switch language {
        case .simplifiedChinese:
            return values.zhHans
        case .traditionalChinese:
            return values.zhHant
        case .tibetan:
            return values.bo
        case .system, .english:
            return values.en
        case .japanese:
            return values.ja
        case .french:
            return values.fr
        case .spanish:
            return values.es
        case .german:
            return values.de
        case .russian:
            return values.ru
        case .korean:
            return values.ko
        }
    }

    private typealias Translation = (
        zhHans: String, zhHant: String, bo: String, en: String, ja: String,
        fr: String, es: String, de: String, ru: String, ko: String
    )

    private var translations: Translation {
        switch self {
        case .appTitle:
            return (
                "文件拆分与合并", "檔案分割與合併", "ཡིག་ཆ་ཁ་ཕྲལ་དང་མཉམ་སྦྱོར།", "File Split & Merge", "ファイル分割・結合",
                "Découper et assembler", "Dividir y unir archivos", "Dateien teilen und verbinden", "Разделение и объединение файлов", "파일 분할 및 병합"
            )
        case .split:
            return (
                "文件拆分", "檔案分割", "ཡིག་ཆ་ཁ་ཕྲལ།", "Split files", "ファイル分割",
                "Découper", "Dividir archivos", "Dateien teilen", "Разделить файлы", "파일 분할"
            )
        case .merge:
            return (
                "文件合并", "檔案合併", "ཡིག་ཆ་མཉམ་སྦྱོར།", "Merge files", "ファイル結合",
                "Assembler", "Unir archivos", "Dateien verbinden", "Объединить файлы", "파일 병합"
            )
        case .input:
            return (
                "输入路径", "輸入路徑", "ནང་འཇུག་ལམ།", "Input path", "入力パス",
                "Chemin source", "Ruta de origen", "Quellpfad", "Исходный путь", "입력 경로"
            )
        case .output:
            return (
                "输出目录", "輸出資料夾", "ཕྱིར་འདོན་སྣོད།", "Output folder", "出力フォルダ",
                "Dossier de sortie", "Carpeta de destino", "Zielordner", "Папка сохранения", "출력 폴더"
            )
        case .splitSize:
            return (
                "每卷大小上限", "每卷大小上限", "ཆ་ཤས་རེའི་ཆེ་ཚད་མཐོ་ཤོས།", "Maximum part size", "各パートの上限",
                "Taille maximale d’une partie", "Tamaño máximo por parte", "Maximale Teilgröße", "Макс. размер части", "분할 크기 제한"
            )
        case .start:
            return (
                "开始", "開始", "འགོ་འཛུགས།", "Start", "開始",
                "Démarrer", "Iniciar", "Starten", "Запустить", "시작"
            )
        case .log:
            return (
                "运行日志", "執行記錄", "ལས་འཁོར་ཟིན་ཐོ།", "Activity log", "実行ログ",
                "Journal d’activité", "Registro de actividad", "Aktivitätsprotokoll", "Журнал выполнения", "실행 로그"
            )
        case .idle:
            return (
                "等待开始", "等待開始", "འགོ་འཛུགས་རྒྱུར་སྒུག་བཞིན།", "Ready", "開始待ち",
                "Prêt", "Listo", "Bereit", "Готово к запуску", "시작 대기 중"
            )
        case .running:
            return (
                "运行中", "執行中", "ལས་ཀ་བྱེད་བཞིན།", "Running", "実行中",
                "En cours", "En curso", "Läuft", "Выполняется", "실행 중"
            )
        case .success:
            return (
                "已完成", "已完成", "ལས་ཀ་ཚར་སོང་།", "Completed", "完了",
                "Terminé", "Completado", "Abgeschlossen", "Завершено", "완료"
            )
        case .failure:
            return (
                "运行失败", "執行失敗", "ལས་ཀ་མ་འགྲུབ།", "Failed", "失敗",
                "Échec", "Error", "Fehlgeschlagen", "Ошибка", "실패"
            )
        case .choose:
            return (
                "选择…", "選擇…", "གདམ་གསེས…", "Choose…", "選択…",
                "Choisir…", "Elegir…", "Auswählen…", "Выбрать…", "선택…"
            )
        case .splitInputPlaceholder:
            return (
                "输入路径，或拖入文件或文件夹", "輸入路徑，或拖入檔案或資料夾", "ལམ་འཇུག་གམ་ཡིག་ཆ་དང་སྣོད་འདྲུད།", "Enter a path or drop a file or folder", "パスを入力するか、ファイルやフォルダをドロップ",
                "Saisissez un chemin ou déposez un fichier ou dossier", "Escribe una ruta o arrastra un archivo o carpeta", "Pfad eingeben oder Datei bzw. Ordner ablegen", "Введите путь или перетащите файл либо папку", "경로를 입력하거나 파일 또는 폴더를 드롭하세요"
            )
        case .mergeInputPlaceholder:
            return (
                "输入路径，或拖入分卷或文件夹", "輸入路徑，或拖入分卷或資料夾", "ལམ་འཇུག་གམ་ཆ་ཤས་དང་སྣོད་འདྲུད།", "Enter a path or drop a part or folder", "パスを入力するか、分割ファイルやフォルダをドロップ",
                "Saisissez un chemin ou déposez une partie ou un dossier", "Escribe una ruta o arrastra una parte o carpeta", "Pfad eingeben oder Teil bzw. Ordner ablegen", "Введите путь или перетащите часть либо папку", "경로를 입력하거나 분할 파일 또는 폴더를 드롭하세요"
            )
        case .splitOutputPlaceholder:
            return (
                "留空时在源文件旁创建分卷", "留空時在原始檔案旁建立分卷", "སྟོང་པ་བཞག་ན་ཆ་ཤས་མ་ཡིག་གི་འགྲམ་དུ་འཇོག", "Defaults to each source file’s folder", "空欄の場合は元ファイルと同じフォルダ",
                "Par défaut, dossier du fichier source", "Por defecto, la carpeta del archivo original", "Standardmäßig im Ordner der Quelldatei", "По умолчанию рядом с исходным файлом", "기본값은 원본 파일이 있는 폴더입니다"
            )
        case .mergeOutputPlaceholder:
            return (
                "留空时输出到分卷文件夹的上一级", "留空時輸出至分卷資料夾的上層", "སྟོང་པ་བཞག་ན་ཆ་ཤས་སྣོད་ཀྱི་ཕ་སྣོད་དུ་འཇོག", "Defaults to the parts folder’s parent", "空欄の場合は分割フォルダの親フォルダ",
                "Par défaut, dossier parent des parties", "Por defecto, la carpeta superior a la de las partes", "Standardmäßig im übergeordneten Ordner der Teile", "По умолчанию в родительской папке частей", "기본값은 분할 파일 폴더의 상위 폴더입니다"
            )
        case .invalidInput:
            return (
                "请输入或选择有效的文件或文件夹。", "請輸入或選擇有效的檔案或資料夾。", "ནུས་ལྡན་གྱི་ཡིག་ཆའམ་སྣོད་འཇུག་གམ་འདེམས།", "Enter or choose an existing file or folder.", "有効なファイルまたはフォルダを入力するか選択してください。",
                "Saisissez ou choisissez un fichier ou dossier existant.", "Escribe o selecciona un archivo o carpeta existente.", "Eine vorhandene Datei oder einen vorhandenen Ordner auswählen.", "Укажите существующий файл или папку.", "유효한 파일 또는 폴더를 입력하거나 선택하세요."
            )
        case .invalidOutput:
            return (
                "请选择有效的输出文件夹，或留空使用默认目录。", "請選擇有效的輸出資料夾，或留空使用預設資料夾。", "ནུས་ལྡན་གྱི་ཕྱིར་འདོན་སྣོད་འདེམས་སམ་སྟོང་པ་འཇོག", "Choose an existing output folder or leave it blank.", "有効な出力フォルダを選ぶか、空欄のままにしてください。",
                "Choisissez un dossier de sortie existant ou laissez le champ vide.", "Elige una carpeta de destino existente o deja el campo vacío.", "Einen vorhandenen Zielordner auswählen oder das Feld leer lassen.", "Укажите существующую папку сохранения или оставьте поле пустым.", "유효한 출력 폴더를 선택하거나 비워 두세요."
            )
        case .invalidSize:
            return (
                "请输入有效的正整数作为分卷大小上限。", "請輸入有效的正整數作為分卷大小上限。", "ཆ་ཤས་ཆེ་ཚད་མཐོ་ཤོས་ལ་གྲངས་ཧྲིལ་དགོས།", "Enter a positive whole number for the maximum part size.", "上限サイズには正の整数を入力してください。",
                "Indiquez un entier positif pour la taille maximale d’une partie.", "Introduce un número entero positivo para el tamaño máximo por parte.", "Eine positive Ganzzahl als maximale Teilgröße eingeben.", "Укажите целое положительное число для максимального размера части.", "분할 크기 제한에 양의 정수를 입력하세요."
            )
        case .invalidDrop:
            return (
                "请拖入一个符合该字段要求的文件或文件夹。", "請拖入一個符合此欄位要求的檔案或資料夾。", "ས་ཁོངས་འདིར་འཚམ་པའི་ཡིག་ཆའམ་སྣོད་འདྲུད།", "Drop one file or folder that matches this field.", "この欄に対応するファイルまたはフォルダを1つドロップしてください。",
                "Déposez un seul fichier ou dossier adapté à ce champ.", "Arrastra un solo archivo o carpeta que corresponda a este campo.", "Genau eine für dieses Feld geeignete Datei bzw. einen Ordner ablegen.", "Перетащите один файл или одну папку, подходящие для этого поля.", "이 입력란에 맞는 파일이나 폴더를 하나만 드롭하세요."
            )
        case .theme:
            return (
                "主题", "主題", "མདོག་སྒྲིག", "Theme", "テーマ",
                "Thème", "Tema", "Design", "Тема", "테마"
            )
        case .language:
            return (
                "语言", "語言", "སྐད་ཡིག", "Language", "言語",
                "Langue", "Idioma", "Sprache", "Язык", "언어"
            )
        case .light:
            return (
                "白天", "白天", "ཉིན་མོ།", "Light", "ライト",
                "Clair", "Claro", "Hell", "Светлая", "라이트"
            )
        case .dark:
            return (
                "黑夜", "黑夜", "མཚན་མོ།", "Dark", "ダーク",
                "Sombre", "Oscuro", "Dunkel", "Тёмная", "다크"
            )
        case .system:
            return (
                "跟随系统", "跟隨系統", "མ་ལག་ལྟར།", "Follow system", "システム設定に従う",
                "Réglages système", "Seguir el sistema", "Systemeinstellung", "Как в системе", "시스템 설정 따르기"
            )
        case .quitRunning:
            return (
                "仍有任务在运行，请等待完成后再退出。", "仍有工作正在執行，請等到完成後再結束。", "ལས་ཀ་འགའ་ཞིག་བྱེད་བཞིན་པས། ཚར་རྗེས་ཕྱིར་ཐོན།", "A task is still running. Wait for it to finish before quitting.", "実行中の処理があります。完了してから終了してください。",
                "Une tâche est en cours. Attendez sa fin avant de quitter.", "Hay una tarea en curso. Espera a que termine antes de salir.", "Eine Aufgabe läuft noch. Vor dem Beenden auf ihren Abschluss warten.", "Задача ещё выполняется. Дождитесь её завершения перед выходом.", "실행 중인 작업이 있습니다. 작업이 완료된 후 종료하세요."
            )
        case .selectAll:
            return (
                "全选", "全選", "ཚང་མ་འདེམས།", "Select All", "すべてを選択",
                "Tout sélectionner", "Seleccionar todo", "Alles auswählen", "Выбрать всё", "모두 선택"
            )
        case .delete:
            return (
                "删除", "刪除", "སུབ།", "Delete", "削除",
                "Supprimer", "Eliminar", "Löschen", "Удалить", "삭제"
            )
        case .copy:
            return (
                "复制", "複製", "འདྲ་བཤུ།", "Copy", "コピー",
                "Copier", "Copiar", "Kopieren", "Копировать", "복사"
            )
        case .cancel:
            return (
                "取消", "取消", "མཚམས་འཇོག", "Cancel", "キャンセル",
                "Annuler", "Cancelar", "Abbrechen", "Отменить", "취소"
            )
        case .quit:
            return (
                "退出", "結束", "ཕྱིར་ཐོན།", "Quit", "終了",
                "Quitter", "Salir", "Beenden", "Выйти", "종료"
            )
        }
    }
}
