import Foundation

final class AgyUsageClient: @unchecked Sendable {
    private let timeout: TimeInterval
    private let fileManager: FileManager

    init(timeout: TimeInterval = 20, fileManager: FileManager = .default) {
        self.timeout = timeout
        self.fileManager = fileManager
    }

    func fetch() async throws -> AgyUsageSnapshot {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                do {
                    continuation.resume(returning: try self.fetchSynchronously())
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func fetchSynchronously() throws -> AgyUsageSnapshot {
        guard let agyURL = locateAgy() else {
            throw AgyUsageError.agyNotFound
        }

        let process = Process()
        let standardOutput = Pipe()
        let standardError = Pipe()
        let outputBuffer = LockedDataBuffer()
        let errorBuffer = LockedDataBuffer()
        let completed = DispatchSemaphore(value: 0)

        process.executableURL = agyURL
        process.arguments = ["usage", "--json"]
        process.standardOutput = standardOutput
        process.standardError = standardError
        process.environment = environmentForGUIApp()

        standardOutput.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            if data.isEmpty {
                handle.readabilityHandler = nil
            } else {
                outputBuffer.append(data)
            }
        }

        standardError.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            if data.isEmpty {
                handle.readabilityHandler = nil
            } else {
                errorBuffer.append(data)
            }
        }

        process.terminationHandler = { _ in
            completed.signal()
        }

        do {
            try process.run()
        } catch {
            standardOutput.fileHandleForReading.readabilityHandler = nil
            standardError.fileHandleForReading.readabilityHandler = nil
            throw AgyUsageError.launchFailed(error.localizedDescription)
        }

        let waitResult = completed.wait(timeout: .now() + timeout)

        if waitResult == .timedOut {
            standardOutput.fileHandleForReading.readabilityHandler = nil
            standardError.fileHandleForReading.readabilityHandler = nil
            if process.isRunning {
                process.terminate()
            }
            throw AgyUsageError.timedOut
        }

        standardOutput.fileHandleForReading.readabilityHandler = nil
        standardError.fileHandleForReading.readabilityHandler = nil

        let remainingOut = standardOutput.fileHandleForReading.readDataToEndOfFile()
        if !remainingOut.isEmpty {
            outputBuffer.append(remainingOut)
        }
        let remainingErr = standardError.fileHandleForReading.readDataToEndOfFile()
        if !remainingErr.isEmpty {
            errorBuffer.append(remainingErr)
        }

        let stdoutData = outputBuffer.snapshot()
        let stderrData = errorBuffer.snapshot()

        if process.terminationStatus != 0 {
            if let parsed = try? AgyUsageParser.parse(data: stdoutData) {
                return parsed
            }
            let message = extractErrorMessage(stderr: stderrData, stdout: stdoutData, status: process.terminationStatus)
            throw AgyUsageError.commandFailed(message)
        }

        return try AgyUsageParser.parse(data: stdoutData)
    }

    private func locateAgy() -> URL? {
        var candidates: [String] = []
        if let configuredPath = ProcessInfo.processInfo.environment["AGY_PATH"], !configuredPath.isEmpty {
            candidates.append(configuredPath)
        }

        let home = fileManager.homeDirectoryForCurrentUser.path
        candidates.append(contentsOf: [
            "\(home)/.local/bin/agy",
            "/opt/homebrew/bin/agy",
            "/usr/local/bin/agy",
            "/Applications/Antigravity.app/Contents/Resources/agy"
        ])

        return candidates
            .map(URL.init(fileURLWithPath:))
            .first { fileManager.isExecutableFile(atPath: $0.path) }
    }

    private func environmentForGUIApp() -> [String: String] {
        var environment = ProcessInfo.processInfo.environment
        let home = fileManager.homeDirectoryForCurrentUser.path
        let usefulPaths = [
            "\(home)/.local/bin",
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "/usr/bin",
            "/bin",
            "/usr/sbin",
            "/sbin"
        ]
        environment["PATH"] = usefulPaths.joined(separator: ":")
        return environment
    }

    private func extractErrorMessage(stderr: Data, stdout: Data, status: Int32) -> String {
        for data in [stderr, stdout] {
            if let text = String(data: data, encoding: .utf8) {
                let lines = text
                    .split(whereSeparator: \.isNewline)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                if let lastLine = lines.last {
                    return lastLine
                }
            }
        }
        return "종료 코드 \(status)"
    }
}

private final class LockedDataBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var data = Data()

    func append(_ chunk: Data) {
        lock.lock()
        data.append(chunk)
        lock.unlock()
    }

    func snapshot() -> Data {
        lock.lock()
        defer { lock.unlock() }
        return data
    }
}
