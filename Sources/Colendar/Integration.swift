import Foundation

enum Integration {
    static func connect() -> String {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let candidates = ["/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex",
                          "/Applications/Codex.app/Contents/Resources/codex",
                          home.appendingPathComponent(".local/bin/codex").path,
                          "/opt/homebrew/bin/codex","/usr/local/bin/codex"]
        guard let cli = candidates.first(where:fm.isExecutableFile(atPath:)),
              let exe = Bundle.main.executableURL else { return "未找到本机 Codex" }
        do {
            func command(_ arguments: [String]) throws -> (Int32,Data) {
                let process = Process(), output = Pipe()
                process.executableURL = URL(fileURLWithPath:cli)
                process.arguments = arguments
                process.standardOutput = output
                process.standardError = FileHandle.nullDevice
                try process.run()
                let bytes = output.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                return (process.terminationStatus,bytes)
            }
            let existing = try command(["mcp","get","colendar","--json"])
            if existing.0 == 0 {
                guard let record = try JSONSerialization.jsonObject(with:existing.1) as? Bridge.Object,
                      let transport = record["transport"] as? Bridge.Object,
                      transport["command"] as? String == exe.path else { return "Codex 已有其他 Colendar 注册" }
            } else {
                guard try command(["mcp","add","colendar","--",exe.path,"--mcp"]).0 == 0 else { return "Codex 注册失败" }
            }
            let source = Bundle.main.resourceURL!.appendingPathComponent("colendar/SKILL.md")
            let folder = home.appendingPathComponent(".agents/skills/colendar")
            let target = folder.appendingPathComponent("SKILL.md")
            try fm.createDirectory(at:folder,withIntermediateDirectories:true)
            let bytes = try Data(contentsOf:source)
            if !fm.fileExists(atPath:target.path) { try bytes.write(to:target,options:.withoutOverwriting) }
            return "Codex 已连接"
        } catch { return "Codex 接入失败 · " + error.localizedDescription }
    }
}
