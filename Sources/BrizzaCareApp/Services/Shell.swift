import Foundation

/// Roda comandos do sistema como o usuário (sem privilégios), sem shell.
enum Shell {
    struct Output {
        let status: Int32
        let text: String
        var succeeded: Bool { status == 0 }
    }

    static func run(_ command: [String], timeout: TimeInterval = 120) async -> Output {
        await Task.detached(priority: .userInitiated) {
            runBlocking(command, timeout: timeout)
        }.value
    }

    static func runBlocking(_ command: [String], timeout: TimeInterval = 120) -> Output {
        guard let executable = command.first, FileManager.default.isExecutableFile(atPath: executable) else {
            return Output(status: -1, text: "")
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = Array(command.dropFirst())
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do {
            try process.run()
        } catch {
            return Output(status: -1, text: error.localizedDescription)
        }
        let watchdog = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: watchdog)
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        watchdog.cancel()
        return Output(status: process.terminationStatus, text: String(decoding: data, as: UTF8.self))
    }
}
