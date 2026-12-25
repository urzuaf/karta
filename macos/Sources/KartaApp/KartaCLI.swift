import Foundation

struct KartaCLI: Sendable {
    enum CLIError: LocalizedError {
        case binaryNotFound
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .binaryNotFound:
                "No se encontró el binario 'karta'. Instálalo con 'go install ./cmd/karta' o define KARTA_BIN."
            case .failed(let message):
                message
            }
        }
    }

    func snapshot(dir: String) async throws -> Snapshot {
        try await runJSON(["snapshot", "--dir", dir])
    }

    func search(dir: String, query: String) async throws -> [SearchMatch] {
        try await runJSON(["search", "--dir", dir, "--json", query])
    }

    func create(dir: String, type: String, title: String, folder: String = "") async throws -> CreateResult {
        var args = ["new", "--dir", dir, "--json"]
        if !type.isEmpty { args += ["--type", type] }
        if !folder.isEmpty { args += ["--folder", folder] }
        if !title.isEmpty { args.append(title) }
        return try await runJSON(args)
    }

    func move(dir: String, src: String, destDir: String) async throws -> MoveResult {
        try await runJSON(["move", "--dir", dir, "--json", src, destDir])
    }

    func rename(dir: String, src: String, newName: String) async throws -> RenameResult {
        try await runJSON(["rename", "--dir", dir, "--json", src, newName])
    }

    func delete(dir: String, path: String) async throws {
        let _: [String: String] = try await runJSON(["delete", "--dir", dir, "--json", path])
    }

    func createFolder(dir: String, path: String) async throws {
        let _: [String: String] = try await runJSON(["folder", "create", "--dir", dir, "--json", path])
    }

    func deleteFolder(dir: String, path: String, force: Bool) async throws {
        var args = ["folder", "delete", "--dir", dir, "--json"]
        if force { args.append("--force") }
        args.append(path)
        let _: [String: String] = try await runJSON(args)
    }

    func initConfig(dir: String) async throws {
        let bin = try resolveBinary()
        _ = try await Task.detached(priority: .userInitiated) {
            try Self.exec(binary: bin, args: ["init", "--dir", dir], stdin: nil)
        }.value
    }

    func listTypes(dir: String) async throws -> [TypeDefinition] {
        try await runJSON(["types", "--dir", dir, "--json"])
    }

    func saveType(dir: String, type: TypeDefinition) async throws -> TypeDefinition {
        let bin = try resolveBinary()
        let payload = try JSONEncoder().encode(type)
        let data = try await Task.detached(priority: .userInitiated) {
            try Self.exec(binary: bin, args: ["type", "save", "--dir", dir], stdin: payload)
        }.value
        return try JSONDecoder().decode(TypeDefinition.self, from: data)
    }

    func deleteType(dir: String, name: String) async throws {
        let _: [String: String] = try await runJSON(["type", "delete", "--dir", dir, "--json", name])
    }

    func render(markdown: String) async throws -> String {
        let bin = try resolveBinary()
        let input = Data(markdown.utf8)
        let data = try await Task.detached(priority: .userInitiated) {
            try Self.exec(binary: bin, args: ["render"], stdin: input)
        }.value
        return String(data: data, encoding: .utf8) ?? ""
    }

    private func runJSON<T: Decodable & Sendable>(_ args: [String]) async throws -> T {
        let bin = try resolveBinary()
        let data = try await Task.detached(priority: .userInitiated) {
            try Self.exec(binary: bin, args: args, stdin: nil)
        }.value
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func resolveBinary() throws -> String {
        let fm = FileManager.default
        let env = ProcessInfo.processInfo.environment
        let home = fm.homeDirectoryForCurrentUser.path
        let bundled = Bundle.main.executableURL?
            .deletingLastPathComponent()
            .appendingPathComponent("karta-cli")
            .path
        let candidates = [
            bundled,
            env["KARTA_BIN"],
            "\(home)/go/bin/karta",
            "/opt/homebrew/bin/karta",
            "/usr/local/bin/karta",
        ].compactMap { $0 }

        for path in candidates where fm.isExecutableFile(atPath: path) {
            return path
        }
        return "/usr/bin/env"
    }

    private static func exec(binary: String, args: [String], stdin: Data?) throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: binary)
        process.arguments = binary == "/usr/bin/env" ? ["karta"] + args : args

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        var inPipe: Pipe?
        if stdin != nil {
            let pipe = Pipe()
            process.standardInput = pipe
            inPipe = pipe
        }

        do {
            try process.run()
        } catch {
            throw CLIError.binaryNotFound
        }

        if let stdin, let inPipe {
            inPipe.fileHandleForWriting.write(stdin)
            inPipe.fileHandleForWriting.closeFile()
        }

        // Read stdout before waitUntilExit to avoid deadlocks when output exceeds 64 KB.
        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            let msg = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
            throw CLIError.failed(msg?.isEmpty == false ? msg! : "karta falló (exit \(process.terminationStatus))")
        }
        return outData
    }
}
