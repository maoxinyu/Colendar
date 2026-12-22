import AppKit
import CoreFoundation

// The GUI owns EventKit authorization for every client, including Codex subprocesses.
enum LocalService {
    private static let rendezvous = FileManager.default.urls(for:.applicationSupportDirectory, in:.userDomainMask)[0]
        .appendingPathComponent("Colendar/local-endpoint")
    private static func remote() -> CFMessagePort? {
        guard let name = try? String(contentsOf:rendezvous,encoding:.utf8) else { return nil }
        return CFMessagePortCreateRemote(nil,name as CFString)
    }
    private static var server: CFMessagePort?
    private static let queue = DispatchQueue(label:"app.colendar.calendar-requests")

    static func listen() {
        let portName = "app.colendar.mac." + UUID().uuidString
        server = CFMessagePortCreateLocal(nil, portName as CFString, { _,_,message,_ in
            guard let message, let payload = try? JSONSerialization.jsonObject(with: message as Data) as? Bridge.Object,
                  let name = payload["name"] as? String else { return nil }
            let arguments = payload["arguments"] as? Bridge.Object ?? [:]
            let done = DispatchSemaphore(value:0)
            var reply: Bridge.Object = [:]
            Task.detached {
                do { reply["text"] = try await Bridge.call(name,args:arguments,data:CalendarData()) }
                catch { reply["error"] = error.localizedDescription }
                done.signal()
            }
            done.wait()
            guard let bytes = try? JSONSerialization.data(withJSONObject:reply) else { return nil }
            return Unmanaged.passRetained(bytes as CFData)
        }, nil, nil)
        guard let server else { return }
        CFMessagePortSetDispatchQueue(server,queue)
        do {
            try FileManager.default.createDirectory(at:rendezvous.deletingLastPathComponent(),withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
            try Data(portName.utf8).write(to:rendezvous,options:.atomic)
            try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:rendezvous.path)
        } catch { NSLog("Colendar local endpoint: %@",error.localizedDescription) }
    }

    static func request(_ name: String, arguments: Bridge.Object) throws -> String {
        var port = remote()
        if port == nil {
            let launch = Process()
            launch.executableURL = URL(fileURLWithPath:"/usr/bin/open")
            launch.arguments = ["-g", Bundle.main.bundleURL.path]
            try launch.run()
            launch.waitUntilExit()
            for _ in 0..<40 {
                Thread.sleep(forTimeInterval:0.1)
                port = remote()
                if port != nil { break }
            }
        }
        guard let port else { throw CalendarFailure("无法连接 Colendar，请打开应用后重试") }
        let bytes = try JSONSerialization.data(withJSONObject:["name":name,"arguments":arguments] as Bridge.Object)
        var response: Unmanaged<CFData>?
        let status = CFMessagePortSendRequest(port,1,bytes as CFData,3,25,CFRunLoopMode.defaultMode.rawValue,&response)
        guard status == kCFMessagePortSuccess, let data = response?.takeRetainedValue(),
              let reply = try JSONSerialization.jsonObject(with:data as Data) as? Bridge.Object else { throw CalendarFailure("Colendar 未返回日历结果") }
        if let error = reply["error"] as? String { throw CalendarFailure(error) }
        guard let text = reply["text"] as? String else { throw CalendarFailure("Invalid response") }
        return text
    }
}
