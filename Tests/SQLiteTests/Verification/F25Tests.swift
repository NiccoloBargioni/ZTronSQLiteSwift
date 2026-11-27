import Foundation
import XCTest

/// F25. Plan 9.4 (G9): `make coverage` "runs `swift test --enable-code-coverage`, reads
/// `llvm-cov report` for the files under `Sources/`, and fails below 97.5% in total or below
/// 90% for any file"; CHANGELOG.md: the target "gates line coverage of `Sources/`". Which files
/// are measured must depend on where they are inside the package, not on the folder the package
/// is checked out in. The Makefile picks them with `-ignore-filename-regex='(\.build|Tests)/'`
/// (Makefile:66), and llvm-cov matches that regex anywhere in each source file's absolute path.
/// In a checkout below a folder whose name ends in "Tests" (AcceptanceTests, UnitTests, ...) or
/// below a folder named `.build` (where SwiftPM checks out a dependency) it skips every file
/// under Sources/, the report keeps only `TOTAL 0 lines 0 missed -%`, and the gate fails with
/// "total line coverage -% is below 97.5%" whatever the coverage is.
///
/// Each test runs the repository's Makefile with the real llvm-cov and awk in a stand-in
/// checkout: an instrumented program built from one source file, Sources/SQLite/Covered.swift,
/// and run once, so that file is fully covered. A `swift` script first on PATH stands in for
/// SwiftPM: `swift test --enable-code-coverage` does nothing, and `swift test
/// --show-codecov-path` points to the program's profile, laid out as SwiftPM lays out its own
/// (.build/out/Products/Debug/codecov next to SQLiteTests.xctest). The same stand-in in a
/// neutral folder is the control: there the gate measures the file and passes.
final class F25Tests: XCTestCase {

    /// A clone kept in a folder such as AcceptanceTests or UnitTests, any name that ends in "Tests".
    func test_F25_coverageGateMeasuresSourcesOfACheckoutBelowAFolderEndingInTests() throws {
        #if os(macOS)
        let control = try Self.runCoverageGate(inCheckoutAt: "Projects/ZTronSQLiteSwift")
        XCTAssertEqual(control.status, 0,
                       "F25: control: in Projects/ZTronSQLiteSwift the gate must measure the fully covered "
                       + "Sources/SQLite/Covered.swift and pass, but make exited \(control.status):\n\(control.output)")

        let gate = try Self.runCoverageGate(inCheckoutAt: "AcceptanceTests/ZTronSQLiteSwift")
        XCTAssertEqual(gate.total, control.total,
                       "F25: below AcceptanceTests/ the gate must measure Sources/ as it does in Projects/, "
                       + "but it printed:\n\(gate.output)")
        XCTAssertEqual(gate.status, 0,
                       "F25: below AcceptanceTests/ the fully covered Sources/ must pass the gate, "
                       + "but make exited \(gate.status):\n\(gate.output)")
        #else
        throw XCTSkip("F25: this proof runs make and xcrun through Process, on macOS only")
        #endif
    }

    /// A package that depends on the fork has it checked out in .build/checkouts/ZTronSQLiteSwift.
    func test_F25_coverageGateMeasuresSourcesOfACheckoutBelowAFolderNamedBuild() throws {
        #if os(macOS)
        let control = try Self.runCoverageGate(inCheckoutAt: "Projects/ZTronSQLiteSwift")
        XCTAssertEqual(control.status, 0,
                       "F25: control: in Projects/ZTronSQLiteSwift the gate must measure the fully covered "
                       + "Sources/SQLite/Covered.swift and pass, but make exited \(control.status):\n\(control.output)")

        let gate = try Self.runCoverageGate(inCheckoutAt: "App/.build/checkouts/ZTronSQLiteSwift")
        XCTAssertEqual(gate.total, control.total,
                       "F25: below App/.build/checkouts/ the gate must measure Sources/ as it does in Projects/, "
                       + "but it printed:\n\(gate.output)")
        XCTAssertEqual(gate.status, 0,
                       "F25: below App/.build/checkouts/ the fully covered Sources/ must pass the gate, "
                       + "but make exited \(gate.status):\n\(gate.output)")
        #else
        throw XCTSkip("F25: this proof runs make and xcrun through Process, on macOS only")
        #endif
    }

    #if os(macOS)
    private struct SetupFailure: Error, CustomStringConvertible {
        let description: String
    }

    /// Builds the stand-in checkout at `relativePath` in a new temporary folder, runs
    /// `make coverage` there and returns make's exit status, its output and the gate's TOTAL row.
    private static func runCoverageGate(inCheckoutAt relativePath: String) throws
        -> (status: Int32, output: String, total: String) {
        let fileManager = FileManager.default
        // make's CURDIR and the paths in the coverage mapping both name the folder without
        // symbolic links (the temporary folder is below /var, a link to /private/var).
        guard let resolved = realpath(fileManager.temporaryDirectory.path, nil) else {
            throw SetupFailure(description: "F25: setup: realpath failed for \(fileManager.temporaryDirectory.path)")
        }
        let temporary = String(cString: resolved)
        free(resolved)
        let base = URL(fileURLWithPath: temporary, isDirectory: true).appendingPathComponent("F25-\(UUID().uuidString)")
        defer { try? fileManager.removeItem(at: base) }

        let checkout = base.appendingPathComponent(relativePath)
        let source = checkout.appendingPathComponent("Sources/SQLite/Covered.swift")
        let products = checkout.appendingPathComponent(".build/out/Products/Debug")
        let codecov = products.appendingPathComponent("codecov")
        let program = products.appendingPathComponent("SQLiteTests.xctest/Contents/MacOS/SQLiteTests")
        let stubs = base.appendingPathComponent("stub-bin")
        for directory in [source.deletingLastPathComponent(), codecov, program.deletingLastPathComponent(), stubs] {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        try fileManager.copyItem(at: repositoryRoot().appendingPathComponent("Makefile"),
                                 to: checkout.appendingPathComponent("Makefile"))
        try "func covered() -> Int { 42 }\nprint(covered())\n".write(to: source, atomically: true, encoding: .utf8)

        // The program covers every line of Covered.swift; its profile is where SwiftPM keeps one.
        let rawProfile = codecov.appendingPathComponent("default.profraw").path
        try prepare(["xcrun", "swiftc", "-profile-generate", "-profile-coverage-mapping",
                     source.path, "-o", program.path], in: checkout)
        try prepare(["LLVM_PROFILE_FILE=\(rawProfile)", program.path], in: checkout)
        try prepare(["xcrun", "llvm-profdata", "merge", "-sparse", rawProfile,
                     "-o", codecov.appendingPathComponent("default.profdata").path], in: checkout)

        let swift = stubs.appendingPathComponent("swift")
        try """
            #!/bin/sh
            case "$*" in
              *--show-codecov-path*) echo '\(codecov.appendingPathComponent("SQLite.swift.json").path)' ;;
            esac
            """.write(to: swift, atomically: true, encoding: .utf8)
        try fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)

        let result = try run(["make", "coverage"], in: checkout, pathPrefix: stubs.path)
        let totalRow = result.output.split(separator: "\n").last { $0.hasPrefix("TOTAL ") }
        let total = totalRow.map { $0.split(separator: " ").joined(separator: " ") } ?? "no TOTAL row"
        return (result.status, result.output, total)
    }

    /// Runs a setup step and throws when it fails.
    private static func prepare(_ arguments: [String], in directory: URL) throws {
        let result = try run(arguments, in: directory)
        guard result.status == 0 else {
            throw SetupFailure(description: "F25: setup: `\(arguments.joined(separator: " "))` exited "
                               + "\(result.status):\n\(result.output)")
        }
    }

    /// Runs `arguments` through /usr/bin/env in `directory`, with `pathPrefix` in front of PATH,
    /// and returns the exit status with stdout and stderr together.
    private static func run(_ arguments: [String], in directory: URL,
                            pathPrefix: String? = nil) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = arguments
        process.currentDirectoryURL = directory
        var environment = ProcessInfo.processInfo.environment
        for key in ["MAKEFLAGS", "MAKELEVEL", "MFLAGS"] {
            environment[key] = nil
        }
        if let pathPrefix {
            environment["PATH"] = pathPrefix + ":" + (environment["PATH"] ?? "/usr/bin:/bin")
        }
        process.environment = environment
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (process.terminationStatus, output)
    }

    /// The nearest folder above this file that holds the Makefile and Package.swift.
    private static func repositoryRoot() throws -> URL {
        let fileManager = FileManager.default
        var url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        while url.path != "/" {
            if fileManager.fileExists(atPath: url.appendingPathComponent("Makefile").path),
               fileManager.fileExists(atPath: url.appendingPathComponent("Package.swift").path) {
                return url
            }
            url.deleteLastPathComponent()
        }
        throw SetupFailure(description: "F25: setup: no folder above \(#filePath) holds Makefile and Package.swift")
    }
    #endif
}
