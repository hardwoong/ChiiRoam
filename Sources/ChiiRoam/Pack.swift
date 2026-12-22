import Foundation
import ImageIO

// Imports character sheets the user downloaded. No artwork ships with the app.
enum Pack {
    static let page = URL(string: "https://github.com/heelee912/chiikawa-dots-pets/releases/latest")!
    static let limit = 20_000_000

    struct Failure: LocalizedError {
        let errorDescription: String?
    }

    static func valid(_ url: URL) -> Bool {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              CGImageSourceGetType(src) as String? == "public.png",
              let info = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] else { return false }
        return info[kCGImagePropertyPixelWidth] as? Int == 1536 &&
               info[kCGImagePropertyPixelHeight] as? Int == 2288
    }

    /// Accepts the ZIP or an already extracted folder, since Safari unpacks ZIPs by itself.
    static func install(from source: URL, into skins: URL) throws -> [String] {
        let files = FileManager.default
        var isFolder: ObjCBool = false
        guard files.fileExists(atPath: source.path, isDirectory: &isFolder) else {
            throw Failure(errorDescription: "선택한 파일을 찾을 수 없어요.")
        }
        var root = source
        let temp = files.temporaryDirectory.appendingPathComponent("ChiiRoam-\(UUID().uuidString)")
        defer { try? files.removeItem(at: temp) }
        if !isFolder.boolValue {
            try files.createDirectory(at: temp, withIntermediateDirectories: true)
            try unzip(source, to: temp)
            root = temp
        }
        let found = sheets(in: root)
        guard !found.isEmpty else {
            throw Failure(errorDescription: "캐릭터 그림을 찾지 못했어요. chiikawa-dots-pets-all.zip 파일이나 압축을 푼 폴더를 골라 주세요.")
        }
        for (key, url) in found {
            let folder = skins.appendingPathComponent(key)
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data(contentsOf: url).write(to: folder.appendingPathComponent("spritesheet.png"), options: .atomic)
        }
        return Roster.ids.filter { found[$0] != nil }
    }

    private static func unzip(_ archive: URL, to folder: URL) throws {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        task.arguments = ["-qq", "-o", archive.path, "*spritesheet.png", "-d", folder.path]
        task.standardInput = FileHandle.nullDevice
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        try task.run()
        task.waitUntilExit()
        // 1 is a warning, 11 means that no sheet matched and is reported by the caller.
        guard [0, 1, 11].contains(task.terminationStatus) else {
            throw Failure(errorDescription: "ZIP 파일을 열지 못했어요. 다시 내려받아 주세요.")
        }
    }

    private static func sheets(in root: URL) -> [String: URL] {
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]
        var urls = [root.appendingPathComponent("spritesheet.png")]
        if let walk = FileManager.default.enumerator(at: root, includingPropertiesForKeys: keys,
                                                     options: [.skipsHiddenFiles, .skipsPackageDescendants]) {
            for case let url as URL in walk {
                if walk.level >= 3 { walk.skipDescendants() }
                if url.lastPathComponent == "spritesheet.png" { urls.append(url) }
            }
        }
        var found = [String: URL]()
        for url in urls {
            let key = url.deletingLastPathComponent().lastPathComponent
            guard Roster.ids.contains(key), found[key] == nil,
                  let info = try? url.resourceValues(forKeys: Set(keys)),
                  info.isRegularFile == true, (info.fileSize ?? .max) <= limit, valid(url) else { continue }
            found[key] = url
        }
        return found
    }
}
