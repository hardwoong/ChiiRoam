import SwiftUI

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

    @Published var diary = false
    @Published var selected = 0
    @Published var available = [String]()
    @Published var slots = ["", "", ""]

    func choose(_ key: String) {
        guard available.contains(key), slots[selected] != key else { return }
        let next = Roster.choose(slots, index: selected, key: key)
        state.diary = state.diary.map(desktop.display)
        desktop.load(folder: skins, slots: next)
        slots = next
        state.characters = next
        sync()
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
        shownMeals = state.eaten
        available = Sheet.available(in: skins)
        slots = Roster.resolve(state.characters, available: available)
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
        if visible { desktop.needsDisplay = true }
        guard desktop.tick % 10 == 0 else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let jobs = state.jobs
        state.advance(seconds: now-last)
        desktop.pets = state.pets
        last = now
        if jobs != state.jobs { celebrate() }
        else if shownMeals != state.eaten || desktop.tick % 300 == 0 { sync() }
    }

    func sync() {
        if shownMeals != state.eaten {
            desktop.mealUntil = desktop.tick + 36
            desktop.cheer = desktop.tick + 10
            shownMeals = state.eaten
        }
        desktop.hungry = state.belly < 30
        desktop.pets = state.pets
        desktop.count = state.friends
        desktop.cottage = state.house
        guard canSave else { return }
        do {
            try JSONEncoder().encode(state).write(to: file, options: .atomic)
            warning = ""
        } catch { warning = "진행 기록을 저장하지 못했어요." }
    }

    func celebrate() {
        desktop.cheer = desktop.tick + 17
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

struct Dashboard: View {
    @ObservedObject var host: Host
    var s: Meadow { host.state }
    var friend: Care { s.pets[host.selected] }

    var carePanel: some View {
        VStack(spacing: 7) {
            HStack {
                Text(friend.feeling(s.belly)).bold()
                Spacer()
                Label("애정 \(friend.love)", systemImage: "heart.fill").foregroundStyle(.pink)
            }
            HStack(spacing: 12) {
                Gauge(value: friend.clean, in: 0...100) { Text("청결 \(Int(friend.clean))%") }.tint(.cyan)
                Gauge(value: friend.energy, in: 0...100) { Text("기운 \(Int(friend.energy))%") }.tint(.mint)
            }.font(.caption)
            HStack {
                Button("씻기기") { host.tend(.wash) }.disabled(friend.sleeping || friend.clean > 99)
                Button("쓰다듬기") { host.tend(.pat) }.disabled(friend.sleeping)
                Button(friend.sleeping ? "깨우기" : "재우기") { host.tend(.nap) }
            }
        }
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }.frame(height: 510)
        }
    }

    var content: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(host.desktop.sheets.contains(where: { $0 != nil }) ? "먼작귀 일지" : "작은 숲 일지").font(.title2.bold())
                Spacer()
                Label("\(s.coins)잎", systemImage: "leaf.fill").foregroundStyle(.green).bold()
            }
            HStack(spacing: 18) {
                ForEach(0..<3, id: \.self) { i in
                    Button { host.selected = i } label: {
                        VStack {
                            Image(nsImage: host.desktop.frames[i][s.pets[i].sleeping ? 3 : 0])
                                .interpolation(.high).resizable().scaledToFit().frame(width: 56, height: 60)
                            Text(host.desktop.names[i]).font(.caption.bold())
                        }.frame(maxWidth: .infinity).padding(.vertical, 4)
                            .background(host.selected == i ? Color.green.opacity(0.2) : .clear,
                                        in: RoundedRectangle(cornerRadius: 12))
                    }.buttonStyle(.plain).disabled(i >= s.friends).opacity(i < s.friends ? 1 : 0.3)
                }
            }.padding(6).background(.green.opacity(0.11), in: RoundedRectangle(cornerRadius: 16))
            if !host.available.isEmpty {
                Picker("캐릭터 변경", selection: Binding(
                    get: { host.slots[host.selected] }, set: host.choose
                )) {
                    if host.slots[host.selected].isEmpty {
                        Text(host.desktop.names[host.selected]).tag("")
                    }
                    ForEach(host.available, id: \.self) { key in
                        Text(Roster.names[Roster.ids.firstIndex(of: key)!]).tag(key)
                    }
                }.pickerStyle(.menu)
            }
            carePanel
            Divider()
            HStack {
                Text("공동 포만감 \(Int(s.belly))%").bold()
                Spacer()
                Button(s.rice >= 1_000_000 ? "🍙 밥 주기" : "간식 주기") {
                    host.state.feed()
                    host.sync()
                }.disabled(s.belly > 99 || s.allSleeping)
            }
            ProgressView(value: s.belly, total: 100).tint(.orange)
            Text("🍙 \(s.rice / 1_000_000) / 5개 저장 · 다음 한 끼 \(s.rice == 5_000_000 ? 100 : (s.rice % 1_000_000)/10_000)%")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Text(s.jobs % 4 == 3 ? "숲 토벌" : "풀 뽑기").bold()
                Spacer()
                Text("\(600-Int(s.progress))초 남음 · 완료 \(s.jobs)회").monospacedDigit()
            }
            ProgressView(value: s.progress, total: 600).tint(.green)
            if s.friends < 3 {
                Button("\(host.desktop.names[s.friends]) 초대 · \(5*s.friends)잎") {
                    host.state.buy(.invite); host.celebrate()
                }.disabled(s.coins < 5*s.friends)
            }
            if s.rank < 3 {
                Button("풀 뽑기 \(3-s.rank)급 시험 · 일 \((s.rank+1)*3)회 + 10잎") {
                    host.state.buy(.exam); host.celebrate()
                }.disabled(s.jobs < (s.rank+1)*3 || s.coins < 10)
            } else { Text("풀 뽑기 1급 · 매번 3잎 추가") }
            if !s.house {
                Button("오두막 짓기 · 25잎") { host.state.buy(.cottage); host.celebrate() }
                    .disabled(s.coins < 25)
            }
            Divider()
            DisclosureGroup("산책 기록", isExpanded: $host.diary) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(s.diary.enumerated()), id: \.offset) { Text(host.desktop.display($0.element)).font(.caption) }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.frame(height: 100)
            }
            Toggle("AI 토큰으로 자동 밥 주기", isOn: Binding(get: { s.tracking }, set: host.track))
            Text("100만 토큰당 주먹밥 1개. 포만감이 80% 이하면 함께 먹어요.")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Text(Updates.current.map { "v" + $0 } ?? "개발용").foregroundStyle(.secondary)
                Spacer()
                Button(host.checking ? "확인 중…" : "업데이트 확인", action: host.checkUpdates)
                    .disabled(host.checking || Updates.current == nil)
                Link("릴리스 목록", destination: Updates.releases)
            }.font(.caption)
            if !host.updateMessage.isEmpty {
                Text(host.updateMessage).font(.caption).fixedSize(horizontal: false, vertical: true)
            }
            if !host.warning.isEmpty { Text(host.warning).foregroundStyle(.red) }
            HStack {
                Button(host.visible ? "숨기기" : "보이기") {
                    host.visible.toggle()
                    if host.visible { host.desktop.panel.orderFrontRegardless() }
                    else { host.desktop.panel.orderOut(nil) }
                }
                Button("그림 폴더") { NSWorkspace.shared.open(host.skins) }
                Spacer()
                Button("종료") { NSApp.terminate(nil) }
            }
        }.padding(20).frame(width: 340)
    }
}
