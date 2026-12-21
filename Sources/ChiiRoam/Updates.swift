import Foundation

enum Updates {
    static let releases = URL(string: "https://github.com/hardwoong/ChiiRoam/releases")!
    static let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    static let unavailable = "공개된 버전이나 접근 권한을 확인할 수 없어요. 릴리스 목록을 확인해 주세요."

    static func components(_ version: String) -> [Int]? {
        let pieces = version.components(separatedBy: ".")
        let values = pieces.compactMap(Int.init)
        guard values.count == 3, values.allSatisfy({ (0...9999).contains($0) }),
              values.map(String.init).joined(separator: ".") == version else { return nil }
        return values
    }

    static func compare(_ current: String, _ tag: String) -> String {
        guard tag.hasPrefix("v"), let installed = components(current),
              let latest = components(String(tag.dropFirst())) else { return unavailable }
        if installed == latest { return "최신 버전이에요." }
        return installed.lexicographicallyPrecedes(latest) ? "새 버전 \(tag)이 있어요." : "설치된 버전이 더 최신이에요."
    }

    static func check(_ current: String) -> String {
        let paths = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"]
        guard let gh = paths.first(where: FileManager.default.isExecutableFile) else {
            return "GitHub CLI가 없어요. 릴리스 목록에서 버전을 확인해 주세요."
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: gh)
        process.arguments = ["api", "--hostname", "github.com", "repos/hardwoong/ChiiRoam/releases/latest", "--jq", ".tag_name"]
        var env = ProcessInfo.processInfo.environment
        env["GH_PROMPT_DISABLED"] = "1"
        env["GH_NO_UPDATE_NOTIFIER"] = "1"
        process.environment = env
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return unavailable }
        let deadline = ProcessInfo.processInfo.systemUptime + 12
        while process.isRunning {
            if ProcessInfo.processInfo.systemUptime > deadline {
                process.terminate()
                return unavailable
            }
            Thread.sleep(forTimeInterval: 0.1)
        }
        guard process.terminationStatus == 0 else { return unavailable }
        let tag = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        return compare(current, tag.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
