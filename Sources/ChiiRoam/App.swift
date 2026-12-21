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
    @Published var diary = false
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
                guard (1...3).contains(state.friends), (0...3).contains(state.rank),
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
        desktop.setup(folder: skins)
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
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("작은 숲 일지").font(.title2.bold())
                Spacer()
                Label("\(s.coins)잎", systemImage: "leaf.fill").foregroundStyle(.green).bold()
            }
            HStack(spacing: 18) {
                ForEach(0..<3, id: \.self) { i in
                    VStack {
                        Image(nsImage: host.desktop.frames[i][0]).interpolation(.none).resizable()
                            .frame(width: 56,height: 56)
                        Text(Meadow.names[i]).font(.caption.bold())
                    }.opacity(i < s.friends ? 1 : 0.3).frame(maxWidth: .infinity)
                }
            }.padding(12).background(.green.opacity(0.11), in: RoundedRectangle(cornerRadius: 16))
            HStack {
                Text("포만감 \(Int(s.belly))% · \(s.mood)").bold()
                Spacer()
                Button(s.rice >= 1_000_000 ? "🍙 밥 주기" : "간식 주기") {
                    host.state.feed()
                    host.sync()
                }.disabled(s.belly > 99)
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
                Button("\(Meadow.names[s.friends]) 초대 · \(5*s.friends)잎") {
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
                        ForEach(Array(s.diary.enumerated()), id: \.offset) { Text($0.element).font(.caption) }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.frame(height: 100)
            }
            Toggle("AI 토큰으로 자동 밥 주기", isOn: Binding(get: { s.tracking }, set: host.track))
            Text("100만 토큰당 주먹밥 1개. 포만감이 80% 이하면 함께 먹어요.")
                .font(.caption).foregroundStyle(.secondary)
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
