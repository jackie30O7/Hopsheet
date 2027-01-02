// 自動測試：bash Tests/run.sh
// 只測不需要畫面、權限的部分（設定、我的最愛、快捷鍵、文字切段）。
// 使用獨立的設定網域，不會動到你正在用的 Hopsheet 設定。

import Cocoa
import Carbon

var failures = 0
func check(_ label: String, _ ok: Bool) {
    print(ok ? "  OK   \(label)" : "  FAIL \(label)")
    if !ok { failures += 1 }
}

let work = URL(fileURLWithPath: CommandLine.arguments[1])
let fm = FileManager.default

MainActor.assumeIsolated {
    print("我的最愛：自訂名稱")
    let a = work.appendingPathComponent("專案資料夾 A").path
    let b = work.appendingPathComponent("B").path
    for p in [a, b] { try! fm.createDirectory(atPath: p, withIntermediateDirectories: true) }
    Store.favorites = [a, b]
    Store.setCustomName("短名稱", for: a)
    check("有自訂名稱就顯示它", Store.displayName(for: a) == "短名稱")
    check("沒有自訂名稱就用資料夾名稱", Store.displayName(for: b) == "B")
    Store.setCustomName("  ", for: b)
    check("空白名稱不會存", Store.customName(for: b) == nil)

    print("我的最愛：改名後跟著走")
    let renamed = work.appendingPathComponent("專案資料夾 A（改名）").path
    Store.appStartFolders = ["test.one": a, "test.two": b]
    try! fm.moveItem(atPath: a, toPath: renamed)
    check("找到新位置", Store.repairFavorites() && Store.favorites.first == renamed)
    check("起始資料夾跟著改，其他的不變", Store.appStartFolders == ["test.one": renamed, "test.two": b])
    Store.appStartFolders = [:]
    check("自訂名稱跟著搬過去", Store.displayName(for: renamed) == "短名稱")
    let trashed = work.appendingPathComponent(".Trash/B").path
    try! fm.createDirectory(atPath: work.appendingPathComponent(".Trash").path, withIntermediateDirectories: true)
    try! fm.moveItem(atPath: b, toPath: trashed)
    _ = Store.repairFavorites()
    check("丟進垃圾桶的不算", !Store.favorites.contains(trashed))
    try! fm.moveItem(atPath: trashed, toPath: b)

    print("我的最愛：匯出／匯入")
    Store.favorites = [renamed, b]
    Store.setCustomName("短名稱", for: renamed)
    let file = work.appendingPathComponent("fav.json")
    try! FavoritesFile.export(to: file)
    // 模擬另一台使用者名稱不同的 Mac
    var json = try! String(contentsOf: file, encoding: .utf8)
    json = json.replacingOccurrences(of: NSHomeDirectory(), with: "/Users/someone-else")
    json = json.replacingOccurrences(of: "\"favorites\" : [", with: "\"favorites\" : [ { \"path\" : \"/Users/someone-else/不存在的資料夾\" },")
    try! json.write(to: file, atomically: true, encoding: .utf8)
    Store.favorites = []
    let first = try! FavoritesFile.importFavorites(from: file)
    check("家目錄換成這台 Mac 的", first.added == 2)
    check("找不到的資料夾有算到", first.missing == 1)
    check("自訂名稱還在", Store.displayName(for: renamed) == "短名稱")
    let again = try! FavoritesFile.importFavorites(from: file)
    check("再匯入一次不會重複", again.added == 0 && Store.favorites.count == 2)
    let kept = (Store.favorites, Store.folderAliases, Store.appStartFolders)
    try! #"{"app":"Hopsheet","version":1,"home":"/x","favorites":[{"path":"../.."},{"path":"."}],"aliases":{"..":["up"]},"settings":{"appStartFolders":{"a.b":"../.."}}}"#
        .write(to: file, atomically: true, encoding: .utf8)
    let relative = try! FavoritesFile.importFavorites(from: file, includeSettings: true)
    check("不是完整路徑的資料夾不會匯入", relative.added == 0 && Store.favorites == kept.0
          && Store.folderAliases == kept.1 && Store.appStartFolders == kept.2)
    // 檔案裡沒寫快捷鍵就是停用，測完恢復成預設
    for key in UserDefaults.standard.dictionaryRepresentation().keys where key.lowercased().hasSuffix("shortcut") {
        UserDefaults.standard.removeObject(forKey: key)
    }
    try? "not json".write(to: file, atomically: true, encoding: .utf8)
    check("壞掉的檔案會丟出錯誤", (try? FavoritesFile.importFavorites(from: file)) == nil)

    print("最近使用：移除")
    Store.history = [b, renamed]
    Store.removeFromRecent(b)
    check("移除後不在最近使用", !Folders.recent().contains(b) && Folders.recent().contains(renamed))
    Store.hiddenRecent = []
    check("按「重新出現」後會回來", Folders.recent().contains(b))
    Store.removeFromRecent(b)
    Store.addHistory(b)
    check("再跳過去就會回來", Folders.recent().first == b && !Store.hiddenRecent.contains(b))

    print("Finder 視窗")
    func finder(_ lines: String...) -> FinderScript.Output {
        FinderScript.Output(text: ([String(lines.count)] + lines).joined(separator: "\n"), errorNumber: 0, errorMessage: nil)
    }
    let recents = "ERR:Can’t get target of Finder window 1.", folderA = "file:///tmp/A%20B/", folderC = "file:///tmp/C/"
    check("只有「最近項目」的視窗：沒有資料夾，也不是錯誤", Folders.parseFinderWindows(finder(recents)) == ([], nil))
    check("略過沒有資料夾的視窗、去掉重複的", Folders.parseFinderWindows(finder(recents, folderA, folderA, folderC)).0 == ["/tmp/A B", "/tmp/C"])
    check("最前面的視窗沒有資料夾時，不拿後面的來用", Folders.frontFolder(in: finder(recents, folderA)) == nil)
    check("最前面的視窗有資料夾就用它", Folders.frontFolder(in: finder(folderA, recents)) == "/tmp/A B")
    check("搜尋結果不算資料夾", Folders.frontFolder(in: finder("file:///tmp/x.savedSearch")) == nil)
    check("沒有權限時照樣說明", Folders.parseFinderWindows(.init(text: nil, errorNumber: -1743, errorMessage: nil)).1 != nil)

    print("最近使用：記住存檔的資料夾")
    check("預設開啟", Store.learnSavedFolders)
    let docs = NSHomeDirectory() + "/Documents"
    check("一般資料夾會記", Folders.folderToLearn(fromDocument: docs + "/報告.txt") == docs)
    check("暫存資料夾不記", Folders.folderToLearn(fromDocument: "/private/var/folders/xx/T/a.txt") == nil)
    check("快取資料夾不記", Folders.folderToLearn(fromDocument: NSHomeDirectory() + "/Library/Caches/a.txt") == nil)
    check("不存在的資料夾不記", Folders.folderToLearn(fromDocument: "/沒有這個資料夾/a.txt") == nil)

    print("子資料夾")
    let parent = work.appendingPathComponent("上層").path
    for name in ["b 2", "a", "b 10", ".隱藏", "Some.app/Contents"] {
        try! fm.createDirectory(atPath: parent + "/" + name, withIntermediateDirectories: true)
    }
    fm.createFile(atPath: parent + "/檔案.txt", contents: Data())
    try! fm.createDirectory(atPath: parent + "/a/更深", withIntermediateDirectories: true)
    let names = SubfolderMenu.subfolders(of: parent).map { ($0 as NSString).lastPathComponent }
    check("只列資料夾、像 Finder 一樣排序", names == ["a", "b 2", "b 10"])
    check("看得出有沒有下一層", SubfolderMenu.hasSubfolders(parent + "/a") && !SubfolderMenu.hasSubfolders(parent + "/b 2"))

    print("每個 App 的起始資料夾")
    check("預設沒有", Store.appStartFolders.isEmpty)
    Store.setStartFolder(b, for: "com.example.app")
    check("設定後存得起來", Store.appStartFolders["com.example.app"] == b)
    Store.setStartFolder(nil, for: "com.example.app")
    check("可以取消", Store.appStartFolders.isEmpty)
    check("找不到的 App 用 bundle ID 當名稱", Store.appName(for: "com.example.none") == "com.example.none")

    print("快捷鍵")
    check("預設是 ⌃⌥F", Store.shortcut == .default && Shortcut.default.label == "⌃⌥F")
    UserDefaults.standard.set(4, forKey: "hotKey")
    UserDefaults.standard.removeObject(forKey: "shortcut")
    check("舊設定 ⌃⌥Space 會轉過來", Store.shortcut?.label == "⌃⌥Space")
    UserDefaults.standard.set(0, forKey: "hotKey")
    check("舊設定「關閉」會轉過來", Store.shortcut == nil)
    let custom = Shortcut(keyCode: kVK_ANSI_K, modifiers: cmdKey | shiftKey, character: "k")
    Store.shortcut = custom
    check("自訂快捷鍵存得起來", Store.shortcut == custom)
    check("顯示 ⇧⌘K", custom.label == "⇧⌘K")
    Store.shortcut = nil
    check("可以關閉", Store.shortcut == nil)
    check("F5 的名稱", Shortcut(keyCode: kVK_F5, modifiers: 0, character: nil).label == "F5")
    let zhuyin = Shortcut(keyCode: kVK_ANSI_T, modifiers: optionKey | cmdKey, character: "ㄔ")
    check("3.0.0 錄成注音符號的會顯示成英文字母", zhuyin.label == "⌥⌘T" && zhuyin.currentKeyCode == kVK_ANSI_T)
    check("查得到按鍵在英文配置上的字", Keys.character(for: kVK_ANSI_T) == "t")

    check("第二組快捷鍵預設關閉", Store.finderShortcut == nil)
    Store.finderShortcut = custom
    check("第二組快捷鍵存得起來", Store.finderShortcut == custom)
    Store.finderShortcut = nil
    check("第二組快捷鍵可以關閉", Store.finderShortcut == nil)

    check("⌘L 算是常用組合", Shortcut(keyCode: kVK_ANSI_L, modifiers: cmdKey, character: "l").isCommonAppShortcut)
    check("⌘⇧T 也算", Shortcut(keyCode: kVK_ANSI_T, modifiers: cmdKey | shiftKey, character: "t").isCommonAppShortcut)
    check("⌃⌥F 不算", !Shortcut.default.isCommonAppShortcut)
    check("⌥⌘T 不算", !Shortcut(keyCode: kVK_ANSI_T, modifiers: cmdKey | optionKey, character: "t").isCommonAppShortcut)
    check("⌘F5 不算", !Shortcut(keyCode: kVK_F5, modifiers: cmdKey, character: nil).isCommonAppShortcut)

    print("文字切段（跳轉時輸入路徑用）")
    let path = "/Users/me/文件/👨‍👩‍👧 家庭照片/2026"
    let pieces = Keys.chunks(path)
    check("接起來和原本一樣", pieces.joined() == path)
    check("每段最多 16 個 UTF-16 單位", pieces.allSatisfy { $0.utf16.count <= 16 })
}

// 更新：版本比較
check("4.10.0 比 4.9.2 新", Updater.isNewer("4.10.0", than: "4.9.2"))
check("4.3.1 不比 4.3.1 新", !Updater.isNewer("4.3.1", than: "4.3.1"))
check("4.3 和 4.3.0 一樣", !Updater.isNewer("4.3", than: "4.3.0"))
check("4.3.0 不比 4.3.1 新", !Updater.isNewer("4.3.0", than: "4.3.1"))

// 搜尋資料夾
check("搜尋不分大小寫", FolderSearchController.matches("/x/Projects", name: "Projects", query: "proj"))
check("搜尋比對路徑", FolderSearchController.matches("/Users/a/Work/2026", name: "2026", query: "work"))
check("搜尋忽略全形", FolderSearchController.matches("/x/ABC", name: "ABC", query: "ＡＢ"))
check("搜尋中文", FolderSearchController.matches("/x/家庭照片", name: "家庭照片", query: "照片"))
check("不相符就不列出", !FolderSearchController.matches("/x/Music", name: "Music", query: "photo"))
check("空白查詢列出全部", FolderSearchController.matches("/x/Music", name: "Music", query: "  "))
check("隱藏資料夾不列出", FolderSearchController.isNoise("/Users/a/.cache/stuff"))
check("App 裡面不列出", FolderSearchController.isNoise("/Applications/Safari.app/Contents"))
check("資源庫不列出", FolderSearchController.isNoise(NSHomeDirectory() + "/Library/Caches"))
check("一般資料夾會列出", !FolderSearchController.isNoise(NSHomeDirectory() + "/Documents/Work"))
check("雲端硬碟資料夾會列出", !FolderSearchController.isNoise(NSHomeDirectory() + "/Library/CloudStorage/Example-Drive/Work"))
check("iCloud 雲碟資料夾會列出", !FolderSearchController.isNoise(NSHomeDirectory() + "/Library/Mobile Documents/com~apple~CloudDocs/Work"))
check("Go 套件快取不列出", FolderSearchController.isNoise(NSHomeDirectory() + "/go/pkg/mod/github.com/x"))
check("node_modules 不列出", FolderSearchController.isNoise(NSHomeDirectory() + "/Code/app/node_modules/react"))

// 搜尋結果分組：我的最愛 → 有別名 → 常用 → 其他
check("我的最愛排第一組", FolderSearchController.group(isFavorite: true, hasAlias: true, used: true) == 0)
check("有別名排第二組", FolderSearchController.group(isFavorite: false, hasAlias: true, used: true) == 1)
check("常用排第三組", FolderSearchController.group(isFavorite: false, hasAlias: false, used: true) == 2)
check("其他排最後", FolderSearchController.group(isFavorite: false, hasAlias: false, used: false) == 3)
do {
    let before = Store.useCounts["/tmp/hopsheet-count-test"] ?? 0
    Store.addHistory("/tmp/hopsheet-count-test"); Store.addHistory("/tmp/hopsheet-count-test")
    check("跳轉次數會累計", Store.useCounts["/tmp/hopsheet-count-test"] == before + 2)
}

// 多關鍵字、路徑寫法、縮寫
let fs = FolderSearchController.self
check("多個關鍵字都要符合", fs.matches("/Users/me/Work/2026 Reports", name: "2026 Reports", query: "work rep"))
check("關鍵字順序不拘", fs.matches("/Users/me/Work/2026 Reports", name: "2026 Reports", query: "rep work"))
check("有一個關鍵字不符合就不列", !fs.matches("/Users/me/Work/2026 Reports", name: "2026 Reports", query: "work photo"))
check("路徑寫法 doc/rep", fs.matches("/Users/me/Documents/2026/Reports", name: "Reports", query: "doc/rep"))
check("路徑寫法順序要對", !fs.matches("/Users/me/Reports/2026/Documents", name: "Documents", query: "doc/rep"))
check("路徑寫法最後一段要是資料夾本身", !fs.matches("/Users/me/Documents/Reports/Old", name: "Old", query: "doc/rep"))
check("縮寫 dcm 找到 Documents", fs.matches("/Users/me/Documents", name: "Documents", query: "dcm"))
check("縮寫第一個字要相同", !fs.matches("/Users/me/Documents", name: "Documents", query: "cms"))
check("縮寫排在一般比對後面", fs.score("/x/Documents", name: "Documents", aliases: [], query: "dcm") == 5)

// Spotlight 條件：一個、多個關鍵字和特殊字元都不能讓 Spotlight 丟例外（4.7.0 只輸入一個字就當掉）
for terms in [["d"], ["Doc"], ["Desk", "Doc"], ["a", "b", "c"], ["it's", "\"q\"", "*", "報告"]] {
    let mq = NSMetadataQuery()
    mq.predicate = FolderSearchController.spotlightPredicate(terms: terms)
    mq.searchScopes = [NSMetadataQueryUserHomeScope]
    check("Spotlight 條件可用：\(terms)", mq.predicate != nil)
}

// 鑽進資料夾：列出子資料夾，不含檔案、隱藏資料夾和 App 這類套件，依名稱排序
do {
    let dir = NSTemporaryDirectory() + "hopsheet-browse-\(UUID().uuidString)"
    let fm = FileManager.default
    for sub in ["b 2", "a 10", "a 9", ".hidden", "Tool.app/Contents"] { try? fm.createDirectory(atPath: dir + "/" + sub, withIntermediateDirectories: true) }
    fm.createFile(atPath: dir + "/file.txt", contents: Data())
    let names = FolderSearchController.subfolders(of: dir).map { ($0 as NSString).lastPathComponent }
    check("子資料夾依名稱排序、不含檔案／隱藏／套件", names == ["a 9", "a 10", "b 2"])
    check("讀不到的資料夾回傳空的", FolderSearchController.subfolders(of: dir + "/nope").isEmpty)
    try? fm.removeItem(atPath: dir)
}

// Spotlight 關鍵字的特殊字元與長度（' 會讓 Spotlight 查詢直接失敗；單一個字會比對到幾萬個資料夾）
check("撇號換成任一字", FolderSearchController.spotlightSafe("bob's") == "bob?s")
check("萬用字元也換掉", FolderSearchController.spotlightSafe("a*b?c\\d") == "a?b?c?d")
check("少於 2 個字不送 Spotlight", FolderSearchController.spotlightTerms("a e") == [])
check("只有萬用字元的不送 Spotlight", FolderSearchController.spotlightTerms("** ??") == [])
check("取路徑最後一段", FolderSearchController.spotlightTerms("doc/rep work") == ["rep", "work"])
do {
    let started = { (terms: [String]) -> Bool in
        let mq = NSMetadataQuery()
        mq.predicate = FolderSearchController.spotlightPredicate(terms: terms)
        mq.searchScopes = [NSMetadataQueryUserHomeScope]
        defer { mq.stop() }
        return mq.start()
    }
    check("有撇號的查詢能開始", started(["bob's"]))
    check("有撇號的多個關鍵字能開始", started(["it's", "ab"]))
}

// 選單裡不按 ⌘ 的快捷鍵在其他鍵盤配置下也要按得到（注音的 1 是「ㄅ」、俄文的 F 是「а」、法文 AZERTY 的 1 是「&」）
for (layout, fake) in [("注音", [kVK_ANSI_F: "ㄑ", kVK_ANSI_1: "ㄅ", kVK_ANSI_2: "ㄉ"]),
                       ("俄文", [kVK_ANSI_F: "а", kVK_ANSI_1: "1", kVK_ANSI_2: "2"]),
                       ("法文 AZERTY", [kVK_ANSI_F: "f", kVK_ANSI_1: "&", kVK_ANSI_2: "é"]),
                       ("阿拉伯文", [kVK_ANSI_F: "ب", kVK_ANSI_1: "١", kVK_ANSI_2: "٢"])] {
    let menu = NSMenu()
    for (title, key, mask) in [("search", "f", NSEvent.ModifierFlags()), ("one", "1", []), ("oneFinder", "1", .option), ("two", "2", []), ("quit", "q", .command)] {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: key); item.keyEquivalentModifierMask = mask; menu.addItem(item)
    }
    MainActor.assumeIsolated { Keys.addLayoutEquivalents(to: menu, typed: { fake[$0] }) }
    let twins = menu.items.filter(\.isHidden)
    let expected = [("search", fake[kVK_ANSI_F]!), ("one", fake[kVK_ANSI_1]!), ("oneFinder", fake[kVK_ANSI_1]!), ("two", fake[kVK_ANSI_2]!)]
        .filter { pair in pair.1 != (pair.0 == "search" ? "f" : pair.0.hasPrefix("one") ? "1" : "2") }
    check("\(layout)：替打出不同字的按鍵加分身", twins.map(\.title) == expected.map(\.0) && twins.map(\.keyEquivalent) == expected.map(\.1))
    check("\(layout)：分身的快捷鍵在隱藏時也有效", twins.allSatisfy { $0.allowsKeyEquivalentWhenHidden })
    check("\(layout)：⌥ 的項目保留 ⌥、⌘ 的項目不加分身", twins.first { $0.title == "oneFinder" }.map { $0.keyEquivalentModifierMask == .option } ?? (layout == "俄文") && !twins.contains { $0.title == "quit" })
}

// 版本更新紀錄：從雙語 CHANGELOG 取出一種語言
do {
    let text = (try? String(contentsOfFile: "CHANGELOG.md", encoding: .utf8)) ?? ""
    let en = DocWindow.changelogSection(text, chinese: false)
    let zh = DocWindow.changelogSection(text, chinese: true)
    check("更新紀錄：英文部分從版本開始、沒有中文", en.hasPrefix("## ") && en.range(of: "修正") == nil && en.contains("Fixed"))
    check("更新紀錄：中文部分從版本開始、有中文", zh.hasPrefix("## ") && zh.contains("修正") && !zh.contains("# 更新紀錄"))
    let enVersions = en.components(separatedBy: "\n").filter { $0.hasPrefix("## ") }
    let zhVersions = zh.components(separatedBy: "\n").filter { $0.hasPrefix("## ") }
    check("更新紀錄：兩種語言的版本一樣多", enVersions == zhVersions && enVersions.count > 10)
}
// 使用說明：每種語言都有，而且段落數一樣
do {
    let langs = (try? FileManager.default.contentsOfDirectory(atPath: "Resources")) ?? []
    let count = { (lang: String) -> Int in
        ((try? String(contentsOfFile: "Resources/\(lang)/Help.md", encoding: .utf8)) ?? "")
            .components(separatedBy: "\n").filter { $0.hasPrefix("## ") || $0.hasPrefix("- ") }.count
    }
    let expected = count("en.lproj")
    let wrong = langs.filter { $0.hasSuffix(".lproj") && count($0) != expected }
    check("使用說明：20 種語言都有且段落、項目數相同（不符：\(wrong.joined(separator: ", "))）", expected > 10 && wrong.isEmpty && langs.count == 20)
    let rendered = MainActor.assumeIsolated { DocWindow.render("# T\n## S\n- **b** `c` [l](https://x.y)").string }
    check("使用說明：標記會被拿掉", rendered == "T\nS\n•\tb c l\n")
}

check("說明連結：相對路徑指向 GitHub", DocWindow.link("docs/manual/README.md")?.absoluteString == "https://github.com/jackie30O7/Hopsheet/blob/main/docs/manual/README.md")
check("說明連結：完整網址不變、#錨點不當連結", DocWindow.link("https://a.b/c")?.absoluteString == "https://a.b/c" && DocWindow.link("#x") == nil)

// 法文 AZERTY：上排數字鍵不按 Shift 打出 &é"…，只有數字鍵盤打得出 1。不能把「1」對到數字鍵盤
MainActor.assumeIsolated {
    let azerty: [UInt16: String] = [18: "&", 19: "é", 83: "1", 84: "2", 3: "f"]
    check("AZERTY：上排打不出 1 時不選數字鍵盤", Keys.findCode(for: "1", table: azerty) == nil)
    check("AZERTY：一般字母照樣找得到", Keys.findCode(for: "f", table: azerty) == 3)
    check("美式：上排 1 優先於數字鍵盤", Keys.findCode(for: "1", table: [18: "1", 83: "1"]) == 18)
    check("數字鍵盤按鍵判斷", Keys.isKeypad(83) && Keys.isKeypad(92) && !Keys.isKeypad(18) && !Keys.isKeypad(25))
    let numpad = Shortcut(keyCode: 83, modifiers: controlKey | optionKey, character: "1")
    check("錄在數字鍵盤上的快捷鍵留在數字鍵盤", numpad.currentKeyCode == 83)
}

// Finder 很忙時不能卡住：用一段要跑 2 秒的 AppleScript 模擬
MainActor.assumeIsolated {
    var lateArrived = false
    let start = Date()
    let quick = FinderScript.run("delay 2\nreturn \"done\"", waitAtMost: 0.3, late: { output in
        lateArrived = output.text == "done"
    })
    let waited = Date().timeIntervalSince(start)
    check("Finder 很忙：最多等 0.3 秒就放棄（實際 \(String(format: "%.2f", waited)) 秒）", quick == nil && waited < 0.8)
    RunLoop.main.run(until: Date().addingTimeInterval(2.5))
    check("Finder 很忙：晚到的結果之後還是會送回來", lateArrived)
    let fast = FinderScript.run("return \"hi\"", waitAtMost: 2)
    check("Finder 正常：等得到結果", fast?.text == "hi")
}
// 網路磁碟：/Volumes 底下的路徑在背景檢查，主執行緒不用等
MainActor.assumeIsolated {
    let gone = "/Volumes/Hopsheet-Test-Missing-\(UUID().uuidString)/Work"
    check("網路磁碟：第一次先當作存在，不在主執行緒等", PathCheck.isFolder(gone))
    RunLoop.main.run(until: Date().addingTimeInterval(1))
    check("網路磁碟：背景檢查完後知道它不存在", !PathCheck.isFolder(gone))
    check("本機路徑照常直接檢查", PathCheck.isFolder(NSHomeDirectory()) && !PathCheck.isFolder(NSHomeDirectory() + "/不存在-\(UUID().uuidString)"))
}

// 旁白（VoiceOver）
MainActor.assumeIsolated {
    let home = NSHomeDirectory()
    let row = RowView(path: home)
    var pressed = ""
    row.onClick = { pressed = $0 }
    check("旁白：側邊欄的列是按鈕，有名稱和路徑", row.isAccessibilityElement() && row.accessibilityRole() == .button
          && row.accessibilityLabel() == Store.displayName(for: home) && row.accessibilityHelp() == "~")
    check("旁白：沒有選單時不假裝有", !row.accessibilityPerformShowMenu() && row.accessibilityCustomActions() == nil)
    let accepted = row.accessibilityPerformPress()
    RunLoop.main.run(until: Date().addingTimeInterval(0.1))
    check("旁白：按下去等於點一下", accepted && pressed == home)
    let spoken = FolderSearchController.spokenInfo(isFavorite: true, aliases: ["wk", "work"], source: L("Recent"))
    check("旁白：搜尋結果不唸符號", spoken == "\(L("Favorites")), \(L("Aliases")): wk, work, \(L("Recent"))")
    check("旁白：我的最愛不重複唸", FolderSearchController.spokenInfo(isFavorite: true, aliases: [], source: L("Favorites")) == L("Favorites"))
}

// 資料夾別名
check("別名用逗號、頓號分開", Store.parseAliases("wk, 工作、 proj ; ") == ["wk", "工作", "proj"])
check("別名去掉重複（不分大小寫）", Store.parseAliases("WK, wk, Wk") == ["WK"])
check("空白別名", Store.parseAliases("  ,  ").isEmpty)
check("搜尋比對別名", FolderSearchController.matches("/x/2026 Q3", name: "2026 Q3", aliases: ["report"], query: "rep"))
check("別名完全相同排最前", FolderSearchController.score("/x/a", name: "a", aliases: ["wk"], query: "WK") == 0)
check("別名開頭相同排第二", FolderSearchController.score("/x/a", name: "a", aliases: ["work"], query: "wo") == 1)
check("名稱開頭相同排在別名後", FolderSearchController.score("/x/work", name: "work", aliases: [], query: "wo") == 2)
do {
    let dir = NSTemporaryDirectory() + "hopsheet-alias-\(UUID().uuidString)"
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    Store.setAliases(["測試別名"], for: dir)
    let file = URL(fileURLWithPath: NSTemporaryDirectory() + "hopsheet-alias-\(UUID().uuidString).json")
    try! FavoritesFile.export(to: file)
    Store.setAliases([], for: dir)
    _ = try! FavoritesFile.importFavorites(from: file)
    check("匯出再匯入後別名還在", Store.aliases(for: dir) == ["測試別名"])
    Store.setAliases([], for: dir)
    try? FileManager.default.removeItem(atPath: dir)
    try? FileManager.default.removeItem(at: file)
}

// 匯出／匯入全部設定
MainActor.assumeIsolated {
    print("全部設定：匯出／匯入")
    let dir = NSHomeDirectory() + "/Library/Caches/hopsheet-settings-\(UUID().uuidString)"
    try! FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    let file = URL(fileURLWithPath: dir + "/settings.json")
    let custom = Shortcut(keyCode: 40, modifiers: Shortcut.default.modifiers, character: "k")
    Store.resetSettings()
    Store.shortcut = custom
    Store.finderShortcut = nil
    Store.sidebarPosition = 2; Store.sidebarWidth = 300; Store.jumpSpeed = 2; Store.showRecentSection = false
    Store.language = "ja"; Store.sidebarHiddenApps = ["com.example.app"]
    Store.appStartFolders = ["com.example.app": dir, "com.example.gone": NSHomeDirectory() + "/不存在-xyz"]
    Store.addHistory(dir)
    try! FavoritesFile.export(to: file, includeSettings: true)
    var json = try! String(contentsOf: file, encoding: .utf8)
    check("匯出檔不含最近使用和使用次數", !json.contains("history") && !json.contains("useCounts") && !json.contains("hiddenRecent"))
    json = json.replacingOccurrences(of: NSHomeDirectory(), with: "/Users/someone-else")
    try! json.write(to: file, atomically: true, encoding: .utf8)
    Store.resetSettings()
    Store.finderShortcut = custom
    Store.appStartFolders = ["com.example.mine": dir]
    _ = try! FavoritesFile.importFavorites(from: file)
    check("只匯入我的最愛時不動設定", Store.sidebarPosition == 0 && Store.language.isEmpty)
    let result = try! FavoritesFile.importFavorites(from: file, includeSettings: true)
    check("設定都帶過來了", Store.shortcut == custom && Store.sidebarPosition == 2 && Store.sidebarWidth == 300
          && Store.jumpSpeed == 2 && !Store.showRecentSection && Store.language == "ja" && Store.sidebarHiddenApps == ["com.example.app"])
    check("停用的快捷鍵匯入後也是停用", Store.finderShortcut == nil)
    check("起始資料夾：換家目錄、和原有的合併、找不到的有算到", Store.appStartFolders == ["com.example.app": dir, "com.example.mine": dir] && result.missing >= 1)
    // 搜尋視窗的大小：實際建立視窗、匯出、改大小、匯入，再看新視窗
    let name = "HopsheetSearchWindow"
    func makeWindow() -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 560, height: 380), styleMask: [.titled, .resizable], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.setFrameUsingName(name)
        return window
    }
    let before = makeWindow()
    before.setFrame(NSRect(x: 120, y: 120, width: 700, height: 500), display: false)
    before.saveFrame(usingName: name)
    try! FavoritesFile.export(to: file, includeSettings: true)
    before.setFrame(NSRect(x: 50, y: 60, width: 450, height: 300), display: false)
    before.saveFrame(usingName: name)
    check("改過大小", makeWindow().frame.size == NSSize(width: 450, height: 300))
    _ = try! FavoritesFile.importFavorites(from: file, includeSettings: true)
    check("匯入後搜尋視窗變回原本的大小和位置", makeWindow().frame == NSRect(x: 120, y: 120, width: 700, height: 500))
    check("壞掉的視窗大小不採用", !Store.isValidWindowFrame("0 0 5 5 0 0 1470 923") && !Store.isValidWindowFrame("a b c") && !Store.isValidWindowFrame("0 0 nan 500 0 0 1470 923"))
    UserDefaults.standard.removeObject(forKey: "NSWindow Frame " + name)
    // 被改過或壞掉的值
    json = json.replacingOccurrences(of: "\"sidebarWidth\" : 300", with: "\"sidebarWidth\" : 99999")
        .replacingOccurrences(of: "\"jumpSpeed\" : 2", with: "\"jumpSpeed\" : 77")
        .replacingOccurrences(of: "\"language\" : \"ja\"", with: "\"language\" : \"../../x\"")
        .replacingOccurrences(of: "\"modifiers\" : \(custom.modifiers)", with: "\"modifiers\" : 0")
    try! json.write(to: file, atomically: true, encoding: .utf8)
    Store.resetSettings()
    _ = try! FavoritesFile.importFavorites(from: file, includeSettings: true)
    check("超出範圍的值不採用", Store.sidebarWidth == 360 && Store.jumpSpeed == 1 && Store.language.isEmpty)
    check("沒有修飾鍵的快捷鍵不採用", Store.shortcut == .default)
    Store.resetSettings()
    try? FileManager.default.removeItem(atPath: dir)
}

MainActor.assumeIsolated {
    print("選單後面的快捷鍵")
    @MainActor func item(_ shortcut: Shortcut?) -> NSMenuItem {
        let item = NSMenuItem(title: "x", action: nil, keyEquivalent: "")
        Shortcut.show(shortcut, on: item)
        return item
    }
    // 標籤前後有看不見的方向字元（由右到左的語言用），比對時去掉
    @MainActor func text(_ shortcut: Shortcut?) -> String? {
        item(shortcut).badge?.stringValue?.trimmingCharacters(in: CharacterSet(charactersIn: "\u{2066}\u{2069}"))
    }
    check("由右到左的語言裡快捷鍵維持由左到右", item(.default).badge?.stringValue == leftToRight("⌃⌥F"))
    check("⌃⌥F", text(.default) == "⌃⌥F")
    check("沒設定時顯示「無」", text(nil) == L("None"))
    check("F5", text(Shortcut(keyCode: 96, modifiers: 0, character: nil)) == "F5")
    check("只是標示，不影響按住 ⌥ 的替代項目", item(.default).keyEquivalent.isEmpty)
    let parsed = FinderTabs.parse("12 file:///tmp/a%20b/\n13 \n14 file:///\n")
    check("Finder 標籤頁清單", parsed.map(\.id) == [12, 13, 14] && parsed.map(\.path) == ["/tmp/a b", nil, "/"])
    check("路徑裡的引號", FinderTabs.escaped("/a\"b\\c") == "/a\\\"b\\\\c")
    let savedFavorites = Store.favorites, savedHistory = Store.history, savedFinder = Store.includeFinderRecent
    Store.favorites = ["/tmp", "/usr"]
    Store.history = ["/bin", "/Library"]
    Store.includeFinderRecent = false
    check("快捷鍵連續編號：兩個我的最愛是 1、2，最近使用從 3 開始",
          (1...4).map { FolderShortcuts.folder(slot: $0, shown: nil) } == ["/tmp", "/usr", "/bin", "/Library"])
    Store.favorites = []
    check("沒有我的最愛時，最近使用從 1 開始", FolderShortcuts.folder(slot: 1, shown: nil) == "/bin")
    check("側邊欄開著時照畫面上的順序", FolderShortcuts.folder(slot: 2, shown: ["/a", "/b"]) == "/b"
          && FolderShortcuts.folder(slot: 3, shown: ["/a", "/b"]) == nil)
    // 工具列小 App：複製出來的那份要拿掉「從網路下載」的標記，來源和旁邊的檔案不動
    let box = FileManager.default.temporaryDirectory.appendingPathComponent("hopsheet-quarantine-\(UUID().uuidString)")
    let helper = box.appendingPathComponent("Copy.app"), inner = helper.appendingPathComponent("Contents/file")
    let beside = box.appendingPathComponent("other")
    try? FileManager.default.createDirectory(at: inner.deletingLastPathComponent(), withIntermediateDirectories: true)
    for file in [inner, beside] { try? Data().write(to: file) }
    for file in [helper, inner, beside] { setxattr(file.path, "com.apple.quarantine", "0081;0;x;", 9, 0, 0) }
    @MainActor func marked(_ url: URL) -> Bool { getxattr(url.path, "com.apple.quarantine", nil, 0, 0, 0) >= 0 }
    let before = marked(helper) && marked(inner)
    FinderToolbar.removeQuarantine(from: helper)
    check("工具列小 App 拿掉下載標記，其他檔案不動", before && !marked(helper) && !marked(inner) && marked(beside))
    try? FileManager.default.removeItem(at: box)
    let screens = [NSRect(x: 0, y: 0, width: 1000, height: 800), NSRect(x: 0, y: 800, width: 1000, height: 800)]
    check("對話框跨兩個螢幕時用佔最多的那個",
          SidebarController.screenIndex(for: NSRect(x: 100, y: 790, width: 500, height: 400), in: screens) == 1
          && SidebarController.screenIndex(for: NSRect(x: 100, y: 100, width: 500, height: 400), in: screens) == 0
          && SidebarController.screenIndex(for: NSRect(x: 5000, y: 0, width: 10, height: 10), in: screens) == nil)
    let savedCounts = Store.useCounts
    Store.useCounts = Dictionary(uniqueKeysWithValues: (1...300).map { ("/n\($0)", $0 == 1 ? 400 : 2) })
    for i in 1...20 { Store.addHistory("/new\(i)") }
    check("常用次數不會因為連續的新資料夾一直減半", Store.useCounts["/n1"] == 200 && Store.useCounts["/new20"] == 1)
    Store.useCounts = savedCounts
    check("選單編號：側邊欄沒開時連續編號，第十一個沒有",
          FolderShortcuts.numbers(for: (1...11).map(String.init), shown: nil) == (1...10).map { $0 } + [nil])
    check("選單編號：側邊欄開著時和它一樣，隱藏的區域不編",
          FolderShortcuts.numbers(for: ["/fav", "/a", "/b", "/a"], shown: ["/a", "/b", "/a"]) == [nil, 1, 2, 3])
    Store.favorites = savedFavorites; Store.history = savedHistory; Store.includeFinderRecent = savedFinder
    check("快捷鍵的樣子是 ⌘1–⌘9、⌘0 和 ⌃⌥1–⌃⌥0", FolderShortcuts.slots.allSatisfy {
        text(FolderShortcuts.shortcut(slot: $0, inDialog: true)) == "⌘\($0 % 10)"
        && text(FolderShortcuts.shortcut(slot: $0, inDialog: false)) == "⌃⌥\($0 % 10)"
    })
    var answers: [String] = []
    PathCheck.ifFolder("/tmp", then: { answers.append("yes") }, otherwise: { answers.append("no") })
    PathCheck.ifFolder("/tmp/hopsheet-missing", then: { answers.append("yes") }, otherwise: { answers.append("no") })
    check("資料夾不在時會通知", answers == ["yes", "no"])
    check("Finder 和 Hopsheet 自己不算有對話框", !DialogFinder.hasDialog(nil) && !DialogFinder.hasDialog(.current)
          && !DialogFinder.hasDialog(NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first))
    let savedSearch = Store.searchShortcut
    Store.searchShortcut = FolderShortcuts.shortcut(slot: 2, inDialog: true)
    check("自己設定的快捷鍵優先", !FolderShortcuts.isFree(slot: 2, inDialog: true)
          && FolderShortcuts.isFree(slot: 2, inDialog: false) && FolderShortcuts.isFree(slot: 3, inDialog: true))
    check("側邊欄的快捷鍵提示", FolderShortcuts.dialogLabel(slot: 2) == nil && FolderShortcuts.dialogLabel(slot: 3) == "⌘3"
          && FolderShortcuts.dialogLabel(slot: 10) == "⌘0" && FolderShortcuts.dialogLabel(slot: 11) == nil)
    Store.folderShortcuts = false
    check("關閉後側邊欄不顯示", FolderShortcuts.dialogLabel(slot: 3) == nil)
    Store.folderShortcuts = true
    Store.searchShortcut = savedSearch
}

// 全部設定有沒有漏：把每一項都設成非預設值，匯出、清空、匯入，再逐項比對儲存的內容
MainActor.assumeIsolated {
    print("全部設定：逐項比對")
    // 會匯出的項目
    let exported: Set<String> = [
        "language", "shortcut", "finderShortcut", "searchShortcut", "showSidebar", "sidebarPosition", "sidebarWidth",
        "showFinderSection", "showRecentSection", "showFavoritesSection", "recentLimit", "includeFinderRecent",
        "jumpSpeed", "clickFinderToJump", "learnSavedFolders", "restoreClipboard", "sidebarHiddenApps", "folderShortcuts", "openInTabs", "recentPerApp", "collapsedSections",
        "appStartFolders", "updateAutoCheck", "favorites", "favoriteNames", "folderAliases",
    ]
    // 刻意不匯出的項目
    let excluded: Set<String> = [
        "history", "hiddenRecent", "useCounts", "appHistory",                       // 個人的使用紀錄
        "favoriteBookmarks",                                          // 只在這台 Mac 有效，匯入時重新建立
        "updateLastCheck", "lastRunVersion", "setupShown", "migratedFromFolderJump", "finderToolbarAutoAdded",   // 內部狀態
        "hotKey", "AppleLanguages", "AppleTextDirection",                                   // 舊版格式；由 language 產生
        "NSToolbar Configuration Browser", "NSWindow Frame ",         // Finder 的工具列；視窗大小在下面另外測
    ]
    // 掃描原始碼裡的每一個儲存項目：以後新增設定忘了決定要不要匯出，這裡會失敗
    var found = Set<String>()
    let pattern = try! NSRegularExpression(pattern: #"(?:forKey: |bool\(|int\(|Key = )"([^"]+)""#)
    for file in try! FileManager.default.contentsOfDirectory(atPath: "Sources") where file.hasSuffix(".swift") {
        let code = try! String(contentsOfFile: "Sources/" + file, encoding: .utf8)
        for match in pattern.matches(in: code, range: NSRange(code.startIndex..., in: code)) {
            found.insert(String(code[Range(match.range(at: 1), in: code)!]))
        }
    }
    let unknown = found.subtracting(exported).subtracting(excluded)
    check("原始碼裡的每個儲存項目都決定了要不要匯出（共 \(found.count) 個）\(unknown.isEmpty ? "" : " 沒分類：\(unknown.sorted())")", unknown.isEmpty && found.count > 25)

    let base = NSHomeDirectory() + "/Library/Caches/hopsheet-full-\(UUID().uuidString)"
    let one = base + "/one", two = base + "/two", three = base + "/three"
    for dir in [one, two, three] { try! FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true) }
    let domain = { UserDefaults.standard.persistentDomain(forName: ProcessInfo.processInfo.processName) ?? [:] }
    let clear = { for key in domain().keys { UserDefaults.standard.removeObject(forKey: key) } }
    clear()
    check("自動檢查更新預設關閉", !Updater.autoCheck)
    let mods = Shortcut.default.modifiers
    Store.language = "fr"
    Store.shortcut = Shortcut(keyCode: 40, modifiers: mods, character: "k")
    Store.finderShortcut = Shortcut(keyCode: 37, modifiers: mods, character: "l")
    Store.searchShortcut = Shortcut(keyCode: 49, modifiers: mods, character: nil)
    Store.showSidebar = false; Store.sidebarPosition = 1; Store.sidebarWidth = 321
    Store.showFinderSection = false; Store.showRecentSection = false; Store.showFavoritesSection = false
    Store.recentLimit = 13; Store.includeFinderRecent = false; Store.recentPerApp = true; Store.collapsedSections = [.recent, .finder]; Store.jumpSpeed = 0
    Store.clickFinderToJump = true; Store.learnSavedFolders = false; Store.restoreClipboard = false
    Store.updateAutoCheck = true; Store.folderShortcuts = false; Store.openInTabs = false
    Store.sidebarHiddenApps = ["com.example.a", "com.example.b"]
    Store.appStartFolders = ["com.example.a": one]
    Store.favorites = [two, one]
    Store.setCustomName("第二", for: two)
    Store.setAliases(["2nd", "第二個"], for: two)
    Store.windowFrames = Dictionary(uniqueKeysWithValues: Store.windowFrameNames.enumerated().map { ($1, "1\($0) 20 500 400 0 0 1470 923 ") })
    let keys = exported.union(Store.windowFrameNames.map { "NSWindow Frame " + $0 })
    let before = domain()
    check("每一項都真的設了值", keys.allSatisfy { before[$0] != nil })
    let file = URL(fileURLWithPath: base + "/all.json")
    try! FavoritesFile.export(to: file, includeSettings: true)

    func compare(_ title: String) {
        let after = domain()
        let different = keys.filter { !((before[$0] as? NSObject)?.isEqual(after[$0]) ?? false) }.sorted()
        check(title + (different.isEmpty ? "（\(keys.count) 項）" : " 不同：\(different)"), different.isEmpty)
    }
    clear()
    _ = try! FavoritesFile.importFavorites(from: file, includeSettings: true)
    compare("全新的 Mac：匯入後每一項都和匯出時一樣")

    // 同一台 Mac：全部改掉再匯入
    Store.resetSettings()
    Store.favorites = [one, two]
    Store.setCustomName("改過的名字", for: two)
    _ = try! FavoritesFile.importFavorites(from: file, includeSettings: true)
    compare("同一台 Mac：改掉後匯入，每一項都變回來")

    Store.favorites = [three, one, two]
    _ = try! FavoritesFile.importFavorites(from: file, includeSettings: true)
    check("這台自己加的我的最愛會留著，排在後面", Store.favorites == [two, one, three])
    // 匯出時沒有自訂名稱的，之後取的名稱要清掉
    Store.setCustomName("後來取的", for: one)
    _ = try! FavoritesFile.importFavorites(from: file, includeSettings: true)
    check("匯出時沒有自訂名稱的，匯入後也沒有", Store.customName(for: one) == nil && Store.customName(for: two) == "第二")
    // 用「匯入全部設定」選到只有我的最愛的檔案：不改名稱和順序
    let onlyFavorites = URL(fileURLWithPath: base + "/fav.json")
    try! FavoritesFile.export(to: onlyFavorites)
    Store.favorites = [three, one, two]
    Store.setCustomName("新名字", for: two)
    _ = try! FavoritesFile.importFavorites(from: onlyFavorites, includeSettings: true)
    check("檔案裡只有我的最愛時，不改名稱和順序", Store.favorites == [three, one, two] && Store.customName(for: two) == "新名字")
    // 同一個資料夾寫了兩次、快捷鍵的值壞掉、沒有視窗大小
    var json = try! JSONSerialization.jsonObject(with: Data(contentsOf: file)) as! [String: Any]
    json["favorites"] = [["path": one], ["path": two], ["path": one]]
    var settings = json["settings"] as! [String: Any]
    settings["shortcut"] = ["keyCode": 3, "modifiers": -1]
    settings["finderShortcut"] = ["keyCode": 122, "modifiers": 4294971392]
    settings["windowFrames"] = [String: String]()
    json["settings"] = settings
    let odd = URL(fileURLWithPath: base + "/odd.json")
    try! JSONSerialization.data(withJSONObject: json).write(to: odd)
    let goodShortcut = Store.shortcut, goodFinder = Store.finderShortcut
    _ = try! FavoritesFile.importFavorites(from: odd, includeSettings: true)
    check("重複的我的最愛只留一個", Store.favorites == [one, two, three])
    check("壞掉的快捷鍵不採用", goodShortcut != nil && Store.shortcut == goodShortcut && Store.finderShortcut == goodFinder)
    check("匯出時沒調整過的視窗，匯入後回到預設大小", Store.windowFrames.isEmpty)
    check("本機資料夾不算網路磁碟", !Folders.isOnNetworkVolume(one) && !Folders.isOnNetworkVolume("/") && !Folders.isOnNetworkVolume("/Volumes/not-mounted/x"))
    Store.setCustomName("本機的名字", for: two)
    _ = try! FavoritesFile.importFavorites(from: file)
    check("只匯入我的最愛時，不改已經有的名稱", Store.displayName(for: two) == "本機的名字")
    Store.resetSettings()
    check("重設會清掉所有設定，只留我的最愛和別名", exported.subtracting(["favorites", "favoriteNames", "folderAliases"]).allSatisfy { domain()[$0] == nil }
          && Store.windowFrames.isEmpty && !Store.favorites.isEmpty)
    clear()
    try? FileManager.default.removeItem(atPath: base)
}

MainActor.assumeIsolated {
    func pane() -> NSView {
        let view = NSView()
        view.widthAnchor.constraint(equalToConstant: 300).isActive = true
        view.heightAnchor.constraint(equalToConstant: 600).isActive = true
        return view
    }
    let fits = pane(), tall = pane()
    check("螢幕夠高時視窗內容不變", ScreenFit.wrap(fits, maxHeight: 600) === fits)
    let scroll = ScreenFit.wrap(tall, maxHeight: 400) as? NSScrollView
    scroll?.setFrameSize(NSSize(width: 340, height: 400)); scroll?.layoutSubtreeIfNeeded()
    check("螢幕放不下時可以捲到底部", scroll?.documentView?.frame.height == 600 && scroll?.documentVisibleRect.minY == 0)
}

MainActor.assumeIsolated {
    let folder = NSTemporaryDirectory(), before = Store.history
    Store.useCounts = [folder: Int.max, "/": -5]
    Store.addHistory(folder)
    check("使用次數損壞成極大的數字也不會當掉", Store.useCounts[folder] == 1_000_000 && Store.useCounts["/"] == 0)
    Store.useCounts = [:]; Store.history = before
}

MainActor.assumeIsolated {
    let fm = FileManager.default, base = NSTemporaryDirectory() + "hopsheet-sub-\(UUID().uuidString)"
    for dir in ["files", "hidden/.x", "package/A.app", "real/inner"] {
        try! fm.createDirectory(atPath: base + "/" + dir, withIntermediateDirectories: true)
    }
    fm.createFile(atPath: base + "/files/a.txt", contents: nil)
    try! fm.createSymbolicLink(atPath: base + "/link", withDestinationPath: base + "/real")
    check("有沒有子資料夾的判斷，和列出來的內容一致", ["files", "hidden", "package", "real", "link", "missing"].allSatisfy {
        SubfolderMenu.hasSubfolders(base + "/" + $0) == !SubfolderMenu.subfolders(of: base + "/" + $0).isEmpty
    } && SubfolderMenu.hasSubfolders(base + "/real") && !SubfolderMenu.hasSubfolders(base + "/files"))
    try? fm.removeItem(atPath: base)
}

MainActor.assumeIsolated {
    var lateValue: Int?
    let start = Date()
    let fast = SubfolderMenu.readInBackground(waitAtMost: 2) { 1 } late: { lateValue = $0 }
    let slow = SubfolderMenu.readInBackground(waitAtMost: 0.05) { Thread.sleep(forTimeInterval: 0.6); return 2 } late: { lateValue = $0 }
    check("讀得快就直接有結果，讀得慢不會卡住", fast == 1 && slow == nil && Date().timeIntervalSince(start) < 0.5)
    RunLoop.main.run(until: Date() + 1)
    check("讀得慢的結果之後會補上，讀得快的不會重複通知", lateValue == 2)
}

do {
    let slow = SlowRead<String>(patience: 0.05) { path in
        if path.contains("asleep") { Thread.sleep(forTimeInterval: 0.5) }
        return "讀到 " + path
    }
    check("讀得快的磁碟直接有結果", slow.value(for: "/Volumes/awake/a") == "讀到 /Volumes/awake/a")
    let start = Date()
    let missing = (1...10).allSatisfy { slow.value(for: "/Volumes/asleep/\($0)") == nil }
    check("睡著的硬碟有 10 個資料夾也只等一次", missing && Date().timeIntervalSince(start) < 0.3)
    check("不影響其他磁碟", slow.value(for: "/Volumes/awake/b") == "讀到 /Volumes/awake/b")
    Thread.sleep(forTimeInterval: 0.8)
    check("硬碟醒來後會補上結果", slow.value(for: "/Volumes/asleep/1") == "讀到 /Volumes/asleep/1")
}

do {
    let t = Date()
    func copy(_ v: String, _ after: Double, _ pid: pid_t) -> SingleInstance.Copy { .init(version: v, launched: t + after, pid: pid) }
    let copies = [copy("4.9.0", 0, 5), copy("4.10.0", 1, 4), copy("4.10.0", 2, 3), copy("4.10.0", 2, 2)]
    var consistent = true
    for a in copies { for b in copies where a.pid != b.pid {
        if SingleInstance.shouldYield(a, to: b) == SingleInstance.shouldYield(b, to: a) { consistent = false }
    } }
    check("同時開兩份時，一定剛好留下一份", consistent)
    check("留下較新的；一樣新就留先打開的", SingleInstance.shouldYield(copies[0], to: copies[1]) && SingleInstance.shouldYield(copies[2], to: copies[1]))
}

MainActor.assumeIsolated {
    check("App 有回應就照常詢問", AX.note(.success, from: 1) && AX.note(.noValue, from: 1) && AX.shouldAsk(1))
    check("App 沒有回應時先不再問，也不影響其他 App", !AX.note(.cannotComplete, from: 1) && !AX.shouldAsk(1) && AX.shouldAsk(2))
    Thread.sleep(forTimeInterval: 1.05)
    check("過一秒再問", AX.shouldAsk(1))
}

do {
    let body = "Fixes:\r\n- One, see [a file](https://example.com/x).\r\n\r\n---\r\n\r\n修正：\r\n- 第一項"
    check("更新說明：中文介面只顯示中文", Updater.readableNotes(body, chinese: true) == "修正：\n• 第一項")
    check("更新說明：其他語言只顯示英文，連結只留文字", Updater.readableNotes(body, chinese: false) == "Fixes:\n• One, see a file.")
    check("更新說明：只有一種語言時照樣顯示", Updater.readableNotes("Only English", chinese: true) == "Only English")
    check("更新說明：沒有內容", Updater.readableNotes("", chinese: true).isEmpty)
    check("更新說明：太長時在整行截斷", Updater.readableNotes("- 12345\n- 67890\n- abcde", chinese: false, limit: 18) == "• 12345\n• 67890\n…")
}

do {
    var t = StartFolderTracker()
    check("起始資料夾：新的對話框跳一次", t.isNewDialog(pid: 1, open: true, now: 0) && !t.isNewDialog(pid: 1, open: true, now: 1))
    check("起始資料夾：切到另一個有對話框的 App 再切回來，不重跳",
          t.isNewDialog(pid: 2, open: true, now: 2) && !t.isNewDialog(pid: 1, open: true, now: 9))
    _ = t.isNewDialog(pid: 1, open: false, now: 10)
    _ = t.isNewDialog(pid: 1, open: false, now: 11)
    check("起始資料夾：對話框只是暫時被蓋住，不重跳", !t.isNewDialog(pid: 1, open: true, now: 11.2))
    _ = t.isNewDialog(pid: 1, open: false, now: 20)
    _ = t.isNewDialog(pid: 1, open: false, now: 21.6)
    check("起始資料夾：關掉後的下一個對話框再跳", t.isNewDialog(pid: 1, open: true, now: 22))
}

do {
    check("由右到左的句子：快捷鍵固定由左到右",
          Localization.isolateShortcuts("a ⌃⌥F b ⌘1–⌘9 ⌘, c") == "a \u{2066}⌃⌥F\u{2069} b \u{2066}⌘1–⌘9\u{2069} \u{2066}⌘\u{2069}, c")
    check("沒有快捷鍵的句子不變", Localization.isolateShortcuts("Finder → 1–9") == "Finder → 1–9")
    check("哪些語言由右到左", Localization.isRightToLeft("ar") && Localization.isRightToLeft("fa") && !Localization.isRightToLeft("zh-Hant"))
}

do {
    let font = NSFont.menuFont(ofSize: 0), long = "Start " + String(repeating: "資料夾 folder ", count: 40) + "End"
    let short = menuText(long)
    check("選單：太長的名稱從中間截短，頭尾都留著", short.hasPrefix("Start") && short.hasSuffix("End") && short.contains("…")
          && (short as NSString).size(withAttributes: [.font: font]).width <= 320)
    check("選單：一般長度的名稱不變", menuText("Documents") == "Documents" && menuText("") == "")
}

MainActor.assumeIsolated {
    let screen = NSRect(x: 0, y: 0, width: 1470, height: 900)
    func at(_ x: CGFloat, _ w: CGFloat, _ position: Int) -> (NSRect, NSRect) {
        let dialog = NSRect(x: x, y: 300, width: w, height: 450)
        return (dialog, SidebarController.frame(nextTo: dialog, in: screen, width: 230, gap: 8, position: position))
    }
    check("側邊欄：放得下時照設定的那一邊", at(335, 800, 0).1.minX == 1143 && at(335, 800, 1).1.minX == 1143 && at(335, 800, 2).1.minX == 97)
    check("側邊欄：那一邊放不下就換邊，不蓋住視窗",
          (0...2).allSatisfy { let (d, s) = at(660, 800, $0); return !d.intersects(s) }
          && (0...2).allSatisfy { let (d, s) = at(10, 800, $0); return !d.intersects(s) })
    check("側邊欄：兩邊都放不下時，不蓋住下面的按鈕、也不超出螢幕", (0...2).allSatisfy {
        let (d, s) = at(135, 1200, $0)
        return s.minY >= d.minY + 60 && s.maxY == d.maxY && screen.contains(s)
    })
}

do {
    let l = ["a", "b", "c"]
    check("排序：往下、往上、移到最後", Store.reordered(l, moving: "a", toGap: 2) == ["b", "a", "c"]
          && Store.reordered(l, moving: "c", toGap: 0) == ["c", "a", "b"] && Store.reordered(l, moving: "a", toGap: 3) == ["b", "c", "a"])
    check("排序：放回原處或不在清單裡就不變", Store.reordered(l, moving: "b", toGap: 1) == l && Store.reordered(l, moving: "b", toGap: 2) == l
          && Store.reordered(l, moving: "x", toGap: 0) == l && Store.reordered(l, moving: "a", toGap: 99) == ["b", "c", "a"])
    check("排序：游標過一半才算下一格", SidebarController.gap(at: 5, centers: [12, 36]) == 0 && SidebarController.gap(at: 13, centers: [12, 36]) == 1
          && SidebarController.gap(at: 99, centers: [12, 36]) == 2)

    let parent = work.appendingPathComponent("新增資料夾測試").path
    try! fm.createDirectory(atPath: parent, withIntermediateDirectories: true)
    let made = try! NewFolder.create(named: "  2026/報告 ", in: parent)
    var isDir: ObjCBool = false
    check("新增資料夾：去掉頭尾空白，/ 照 Finder 的方式處理",
          made == parent + "/2026:報告" && fm.fileExists(atPath: made!, isDirectory: &isDir) && isDir.boolValue)
    check("新增資料夾：空白、. 和 .. 不建立",
          ["", "   ", ".", ".."].allSatisfy { (try? NewFolder.create(named: $0, in: parent)) == .some(nil) })
    try! Data("x".utf8).write(to: URL(fileURLWithPath: parent + "/已有"))
    check("新增資料夾：同名時報錯，不動原本的檔案",
          (try? NewFolder.create(named: "已有", in: parent)) == nil && fm.contents(atPath: parent + "/已有") == Data("x".utf8))
    check("新增資料夾：上層不見了就報錯", (try? NewFolder.create(named: "a", in: parent + "/沒有這個")) == nil)
}

do {
    let l = ["a", "b", "c"]
    check("拖進來：放在指定的位置", Store.inserting(["x", "y"], into: l, atGap: 1) == ["a", "x", "y", "b", "c"]
          && Store.inserting(["x"], into: l, atGap: 3) == ["a", "b", "c", "x"] && Store.inserting(["x"], into: [], atGap: 5) == ["x"])
    check("拖進來：已經有的只移動、不重複", Store.inserting(["c", "x", "c"], into: l, atGap: 0) == ["c", "x", "a", "b"]
          && Store.inserting(["a"], into: l, atGap: 2) == ["b", "a", "c"] && Store.inserting(["b"], into: l, atGap: 1) == l)
}

MainActor.assumeIsolated {
    let kept = (Store.history, Store.useCounts, Store.includeFinderRecent, Store.hiddenRecent, Store.recentLimit)
    Store.clearHistory(); Store.includeFinderRecent = false; Store.hiddenRecent = []; Store.recentLimit = 8
    let dirs = (0..<4).map { work.appendingPathComponent("app-\($0)").path }
    for d in dirs { try! fm.createDirectory(atPath: d, withIntermediateDirectories: true) }
    Store.addHistory(dirs[0], app: "test.draw"); Store.addHistory(dirs[1], app: "test.draw")
    Store.addHistory(dirs[2], app: "test.write"); Store.addHistory(dirs[3])
    check("每個 App 的最近使用：預設關閉，順序照舊", !Store.recentPerApp && Folders.recent(for: "test.draw") == [dirs[3], dirs[2], dirs[1], dirs[0]])
    Store.recentPerApp = true
    check("打開後先列目前 App 用過的，其他的接在後面、不重複", Folders.recent(for: "test.draw") == [dirs[1], dirs[0], dirs[3], dirs[2]]
          && Folders.recent(for: "test.write").first == dirs[2] && Folders.recent(for: "test.new") == Folders.recent(for: nil))
    Store.hiddenRecent = [dirs[1]]
    check("從最近使用移除的，不會因為這樣又出現", !Folders.recent(for: "test.draw").contains(dirs[1]))
    for i in 0..<60 { Store.addHistory(dirs[i % 4], app: "test.many\(i)") }
    for i in 0..<30 { Store.addHistory("/x\(i)", app: "test.many59") }
    check("紀錄有上限：太久沒用的 App 和資料夾會清掉", Store.recentFolders(of: "test.draw").isEmpty && Store.recentFolders(of: "test.many59").count == 10
          && Store.recentFolders(of: "test.many59").first == "/x29")
    UserDefaults.standard.set([["a"], 3, ["test.ok", "/tmp"]] as [Any], forKey: "appHistory")
    check("紀錄損壞時略過壞的部分", Store.recentFolders(of: "a").isEmpty && Store.recentFolders(of: "test.ok") == ["/tmp"])
    Store.clearHistory()
    check("清除最近使用紀錄時一起清掉", Store.recentFolders(of: "test.ok").isEmpty && Store.history.isEmpty)
    (Store.history, Store.useCounts, Store.includeFinderRecent, Store.hiddenRecent, Store.recentLimit) = kept
    Store.recentPerApp = false
    let gone = RowView(path: "/沒有這個資料夾", shortcut: "⌘1", isMissing: true)
    let drive = "/Volumes/hopsheet-沒有這顆硬碟/a"
    _ = PathCheck.isFolder(drive)   // 第一次先當作在，背景檢查完才知道不在
    var found = true
    for _ in 0..<50 where found { RunLoop.main.run(until: Date() + 0.05); found = PathCheck.exists(drive) }
    PathCheck.volumesChanged()
    check("硬碟接上或拔掉後，馬上重新檢查，不用上次的結果", !found && PathCheck.exists(drive))
    var missingDrive = true
    for _ in 0..<50 where missingDrive { RunLoop.main.run(until: Date() + 0.05); missingDrive = PathCheck.exists(drive) }
    PathCheck.markPresent(drive)
    check("外接硬碟上剛建立的資料夾，馬上就算存在", !missingDrive && PathCheck.exists(drive))
    PathCheck.volumesChanged()

    // 拖曳：還在同一列裡放開都算點，移出那一列才算拖曳
    let holder = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [], backing: .buffered, defer: true)
    let dragRow = RowView(path: "/Applications"); dragRow.translatesAutoresizingMaskIntoConstraints = true
    dragRow.frame = NSRect(x: 0, y: 40, width: 200, height: 24); holder.contentView!.addSubview(dragRow)
    var clicks = 0, drags = 0, ends = 0
    dragRow.onClick = { _ in clicks += 1 }
    dragRow.onDrag = { _, _, ended in if ended { ends += 1 } else { drags += 1 } }
    func send(_ type: NSEvent.EventType, _ y: CGFloat) {
        let e = NSEvent.mouseEvent(with: type, location: NSPoint(x: 50, y: y), modifierFlags: [], timestamp: 0, windowNumber: holder.windowNumber,
                                   context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        switch type { case .leftMouseDown: dragRow.mouseDown(with: e); case .leftMouseUp: dragRow.mouseUp(with: e); default: dragRow.mouseDragged(with: e) }
    }
    send(.leftMouseDown, 43); send(.leftMouseDragged, 61); send(.leftMouseUp, 61)
    check("在同一列裡晃動還是算點", clicks == 1 && drags == 0 && ends == 0)
    send(.leftMouseDown, 50); send(.leftMouseDragged, 90); send(.leftMouseDragged, 50); send(.leftMouseUp, 50)
    check("拖出去再拖回來放開，不算點", clicks == 1 && drags == 2 && ends == 1)
    check("找不到的我的最愛會標示出來", gone.toolTip?.contains(L("Folder not found")) == true && gone.accessibilityHelp()?.contains(L("Folder not found")) == true)
}

MainActor.assumeIsolated {
    Store.collapsedSections = [.recent]
    check("收合的區塊會記住，也可以再展開", Store.collapsedSections == [.recent])
    UserDefaults.standard.set(["finder", "沒有這一區"], forKey: "collapsedSections")
    check("收合的區塊：不認得的略過", Store.collapsedSections == [.finder])
    Store.collapsedSections = []
    var toggled = 0
    let open = SectionHeader(title: "Recent", collapsedCount: nil) { toggled += 1 }, shut = SectionHeader(title: "Recent", collapsedCount: 3) {}
    check("旁白：標題唸得出展開或收合，也可以按", open.accessibilityRole() == .disclosureTriangle && open.accessibilityValue() as? Int == 1
          && shut.accessibilityValue() as? Int == 0 && open.accessibilityPerformPress())
    RunLoop.main.run(until: Date() + 0.05)
    check("按標題會切換", toggled == 1)
}

MainActor.assumeIsolated {
    // 同一個 pid 之後給了別的程式：不可以沿用之前的判斷
    let pid = ProcessInfo.processInfo.processIdentifier
    check("存檔視窗的程序：一般 App 不算", !DialogFinder.isPanelService(pid: pid, owner: "TextEdit"))
    check("pid 換成存檔視窗的程序時認得出來", DialogFinder.isPanelService(pid: pid, owner: "Open and Save Panel Service"))
    check("pid 再換回一般 App 時不會認錯", !DialogFinder.isPanelService(pid: pid, owner: "TextEdit"))

    // 跳出詢問視窗時，設定視窗先收起來，之後放回去
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.alphaValue = 0
    window.orderBack(nil)
    let parked = WindowParking.park()
    check("詢問視窗出現時，開著的視窗先收起來", parked.contains(window) && !window.isVisible)
    WindowParking.putBack(parked, behind: nil)
    check("之後放回去", window.isVisible)
    window.orderOut(nil)
}

// 跳轉時找不到對話框
check("對話框關了：只限對話框的跳轉就取消，不跳出 Finder", Jumper.withoutVisibleDialog(canType: false, dialogOnly: true) == .cancel)
check("沒有對話框時選資料夾，照常在 Finder 打開", Jumper.withoutVisibleDialog(canType: false, dialogOnly: false) == .openInFinder)
check("看不到但確定有對話框（Firefox）：用貼上的做法", Jumper.withoutVisibleDialog(canType: true, dialogOnly: true) == .paste
      && Jumper.withoutVisibleDialog(canType: true, dialogOnly: false) == .paste)

// 鑽進資料夾後的篩選
do {
    let kids = [(path: "/x/da-old-cat", name: "da-old-cat"), (path: "/x/dacat", name: "dacat"), (path: "/x/my dacat", name: "my dacat")]
    check("資料夾內搜尋：比對越準越前面", FolderSearchController.filter(kids, aliases: [:], query: "dacat") == ["/x/dacat", "/x/my dacat", "/x/da-old-cat"])
    check("資料夾內搜尋：別名完全相同排最前", FolderSearchController.filter(kids, aliases: ["/x/my dacat": ["dacat"]], query: "dacat").first == "/x/my dacat")
    check("資料夾內沒有輸入時照名稱順序", FolderSearchController.filter(kids, aliases: ["/x/my dacat": ["m"]], query: "") == kids.map(\.path))
}

print(failures == 0 ? "\n全部通過" : "\n\(failures) 項失敗")
exit(failures == 0 ? 0 : 1)
