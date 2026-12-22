import SwiftUI
import UniformTypeIdentifiers

@main struct ChiiRoam: App {
    @NSApplicationDelegateAdaptor(Host.self) var host
    var body: some Scene {
        MenuBarExtra("ChiiRoam", systemImage: "leaf.fill") {
            Dashboard(host: host)
        }.menuBarExtraStyle(.window)
    }
}

@MainActor final class Host: NSObject, NSApplicationDelegate, ObservableObject {
    @Published var state = Meadow()
    @Published var warning = ""
    @Published var visible = true
    @Published var checking = false
    @Published var updateMessage = ""

    func checkUpdates() {
        guard !checking, let version = Updates.current else { return }
        checking = true
        updateMessage = ""
        Task {
            updateMessage = await Task.detached { Updates.check(version) }.value
            checking = false
        }
    }

    @Published var selected = 0
    @Published var page = "home"
    @Published var hovered = ""
    @Published var logPage = 0
    @Published var cursor = 0
    @Published var index = 0
    var hour: Int?
    private var cache = [String: NSImage]()

    /// Characters that are both met and drawable.
    var usable: [String] { available.filter(state.met.contains) }
    func go(_ next: String) { page = next }
    func setTheme(_ theme: String) {
        state.theme = theme
        page = "home"
        sync()
    }
    func toggleRange() {
        state.wide = !state.roamsWide
        sync()
    }
    func feed() {
        state.feed()
        sync()
    }
    func buy(_ item: Meadow.Purchase) {
        guard state.canBuy(item) else { return }
        state.buy(item)
        celebrate()
    }
    func dress(_ key: String) {
        let bought = !state.owned.contains(key)
        guard state.dress(selected, key) else { return }
        if bought { celebrate() } else { sync() }
    }
    func toggleDesktop() {
        visible.toggle()
        if visible { desktop.panel.orderFrontRegardless() } else { desktop.panel.orderOut(nil) }
    }
    func welcome() {
        guard state.welcome(available) != nil else { return }
        use(Roster.resolve(slots.contains { !$0.isEmpty } ? slots : state.characters, available: usable))
        celebrate()
    }
    func restart() {
        let alert = NSAlert()
        alert.messageText = "치이카와 한 명과 처음부터 시작할까요?"
        alert.informativeText = "지금 기록은 백업 파일로 남겨 둡니다."
        alert.addButton(withTitle: "취소")
        alert.addButton(withTitle: "처음부터 시작")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertSecondButtonReturn { startOver() }
    }
    func startOver() {
        sync()
        let stamp = Date().formatted(.verbatim("\(year: .defaultDigits)\(month: .twoDigits)\(day: .twoDigits)-\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\(minute: .twoDigits)\(second: .twoDigits)",
                                               timeZone: .current, calendar: Calendar(identifier: .gregorian)))
        do { try FileManager.default.copyItem(at: file, to: folder.appendingPathComponent("state-backup-\(stamp).json")) }
        catch { return warning = "백업을 만들지 못해 그대로 두었어요." }
        let theme = state.theme
        if state.tracking { TokenTracker.shared.stopPolling() }
        state = Meadow()
        state.theme = theme
        state.migrate()
        (shownMeals, selected, page) = (0, 0, "home")
        use(Roster.resolve(nil, available: usable))
        celebrate()
    }

    // MARK: Pictures
    func label(_ key: String) -> String {
        let n = Roster.ids.firstIndex(of: key)!
        return available.contains(key) || n > 2 ? Roster.names[n] : Meadow.names[n]
    }
    private func cached(_ key: String, _ make: () -> NSImage) -> NSImage {
        if let image = cache[key] { return image }
        let image = make()
        cache[key] = image
        return image
    }
    /// Neutral frame of a companion, or a built-in spirit when the pack is missing.
    private func art(_ key: String) -> NSImage {
        cached("art-"+key) {
            if available.contains(key), let image = Sheet.neutral(skins.appendingPathComponent(key).appendingPathComponent("spritesheet.png")) { return image }
            return Art.frame(Roster.ids.firstIndex(of: key)! % 3, 0)
        }
    }
    func portrait(_ key: String, found: Bool) -> NSImage {
        found ? art(key) : cached("shadow-"+key) { Retouch.silhouette(art(key), 0xcbb893) }
    }
    func pixelPortrait(_ key: String, found: Bool) -> NSImage {
        cached("lcd-\(key)-\(found)") { Retouch.dots(art(key), silhouette: !found) }
    }
    private func pose(_ i: Int, _ asleep: Bool, _ still: Bool) -> (Int, NSImage) {
        guard let sheet = desktop.sheets[i] else { return (asleep ? 3 : 0, desktop.frames[i][asleep ? 3 : 0]) }
        let col = asleep ? 2 : still ? 0 : desktop.tick/3 % Sheet.lengths[0]
        return (col, sheet.rows[0][col])
    }
    func face(_ i: Int, asleep: Bool, still: Bool = false) -> NSImage {
        let (col, image) = pose(i, asleep, still), item = state.outfits[i]
        guard !item.isEmpty else { return image }
        return cached("face-\(slots[i])-\(i)-\(col)-\(item)") {
            Wear.dressed(image, .init(item: item, key: desktop.sheets[i] == nil ? String(i) : slots[i], row: 0, col: col, tick: 2))
        }
    }
    /// A costume on its own, for the closet.
    func costume(_ key: String, lcd: Bool = false) -> NSImage {
        cached("costume-\(key)-\(lcd)") { lcd ? Retouch.dots(Wear.hanger(key), silhouette: false) : Wear.hanger(key) }
    }
    func pixels(_ i: Int, asleep: Bool) -> NSImage {
        let col = pose(i, asleep, false).0
        return cached("pixels-\(slots[i])-\(i)-\(col)-\(state.outfits[i])") { Retouch.dots(face(i, asleep: asleep), silhouette: false) }
    }
    @Published var available = [String]()
    @Published var slots = ["", "", ""]

    @Published var importing = false

    func choose(_ key: String) {
        guard usable.contains(key), slots[selected] != key else { return }
        state.diary = state.diary.map(desktop.display)
        use(Roster.choose(slots, index: selected, key: key))
    }

    func use(_ next: [String]) {
        cache = [:]
        desktop.load(folder: skins, slots: next)
        slots = next
        state.characters = next
        sync()
    }

    func importPack() {
        guard !importing else { return }
        let panel = NSOpenPanel()
        panel.message = "내려받은 캐릭터 팩 ZIP이나 압축이 풀린 폴더를 골라 주세요."
        panel.prompt = "가져오기"
        panel.allowedContentTypes = [.zip]
        panel.canChooseDirectories = true
        panel.directoryURL = .downloadsDirectory
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] response in
            guard response == .OK, let source = panel.url else { return }
            MainActor.assumeIsolated { self?.install(source) }
        }
    }

    private func install(_ source: URL) {
        importing = true
        let skins = skins
        Task {
            let result = await Task.detached { Result { try Pack.install(from: source, into: skins) } }.value
            importing = false
            let alert = NSAlert()
            switch result {
            case .success:
                available = Sheet.available(in: skins)
                use(Roster.resolve(slots.contains { !$0.isEmpty } ? slots : state.characters, available: usable))
                celebrate()
                alert.messageText = "\(desktop.names[0])가 놀러 왔어요!"
                alert.informativeText = "다른 동료는 발자국을 모아 찾아보세요."
            case .failure(let error):
                alert.alertStyle = .warning
                alert.messageText = "캐릭터 팩을 가져오지 못했어요."
                alert.informativeText = error.localizedDescription
            }
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }

    func tend(_ action: Meadow.Action) {
        guard state.tend(selected, action) else { return }
        desktop.react(selected, action)
        sync()
    }
    let desktop = Desktop()
    let folder = URL.applicationSupportDirectory.appendingPathComponent("ChiiRoam")
    var file: URL { folder.appendingPathComponent("state.json") }
    var skins: URL { folder.appendingPathComponent("Sprites") }
    var canSave = true
    var last = ProcessInfo.processInfo.systemUptime

    var shownMeals = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            try FileManager.default.createDirectory(at: skins, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: file.path) {
                state = try JSONDecoder().decode(Meadow.self, from: Data(contentsOf: file))
                guard state.pets.count == 3, state.pets.allSatisfy({ $0.valid }), (1...3).contains(state.friends), (0...3).contains(state.rank),
                      (0...100).contains(state.belly), (0...5_000_000).contains(state.rice),
                      state.totals.allSatisfy({ $0 >= 0 }), (0..<600).contains(state.progress) else {
                    state = Meadow()
                    throw CocoaError(.fileReadCorruptFile)
                }
            }
        } catch {
            warning = "저장 파일을 열지 못해 저장을 중단했어요."
            canSave = false
        }
        state.migrate()
        Fonts.load()
        shownMeals = state.eaten
        available = Sheet.available(in: skins)
        slots = Roster.resolve(state.characters, available: usable)
        desktop.setup(folder: skins, slots: slots)
        sync()
        TokenTracker.shared.onResult = { [weak self] scan in
            guard let self else { return }
            state.apply(scan)
            sync()
        }
        if state.tracking { TokenTracker.shared.startPolling() }
        Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.step() }
        }
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) { desktop.resize() }
    func applicationWillTerminate(_ notification: Notification) { sync() }

    func step() {
        desktop.tick += 1
        if visible { desktop.redraw() }
        guard desktop.tick % 10 == 0 else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let jobs = state.jobs
        state.advance(seconds: now-last)
        desktop.pets = state.pets
        desktop.hunt = state.huntLeft
        last = now
        if jobs != state.jobs {
            desktop.finishHunt()
            celebrate()
        }
        else if shownMeals != state.eaten || desktop.tick % 300 == 0 { sync() }
    }

    func sync() {
        if shownMeals != state.eaten {
            desktop.mealUntil = desktop.tick + 36
            desktop.cheer = desktop.tick + 10
            shownMeals = state.eaten
        }
        desktop.hungry = state.belly < 30
        desktop.turn = state.jobs/4
        desktop.wear = state.outfits
        desktop.prize = state.prize
        desktop.hunt = state.huntLeft
        desktop.pets = state.pets
        desktop.count = state.friends
        desktop.cottage = state.house
        desktop.wide = state.roamsWide
        guard canSave else { return }
        do {
            try JSONEncoder().encode(state).write(to: file, options: .atomic)
            warning = ""
        } catch { warning = "진행 기록을 저장하지 못했어요." }
    }

    func celebrate() {
        desktop.cheer = desktop.tick + (desktop.foe?.won == nil ? 17 : 34)
        sync()
    }

    func track(_ enabled: Bool) {
        state.tracking = enabled
        state.totals = []
        if enabled { TokenTracker.shared.startPolling() }
        else { TokenTracker.shared.stopPolling() }
        sync()
    }
}
