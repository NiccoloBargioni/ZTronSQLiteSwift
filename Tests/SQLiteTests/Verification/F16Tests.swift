import Foundation
import XCTest

/// F16. `Tests/SPM` is the repository's own SwiftPM dependent. Both CI jobs run it in their
/// "Run tests (SPM integration test)" step (.github/workflows/build.yml) through
/// `SPM=run ./run-tests.sh`, that is `cd Tests/SPM && swift run`, and README.md points to it
/// as the demo project that uses SPM. Plan 9.1 ("Name") and the README fork note call the
/// fork's repository ZTronSQLiteSwift and say a dependent writes
/// `.product(name: "SQLite", package: "ZTronSQLiteSwift")`. A clone of the fork, the
/// actions/checkout workspace and the main checkout therefore sit in a directory named
/// ZTronSQLiteSwift, and SwiftPM gives `.package(path: "../..")` the identity of that
/// directory. The integration package has to resolve there, as upstream's does in a
/// directory named SQLite.swift.
///
/// Tests/SPM stays as upstream wrote it. `make spm` copies the library and Tests/SPM into a
/// folder named SQLite.swift and runs the package there, so the proof runs `make spm` in
/// checkouts named like the fork's repository, like upstream's and like a git worktree. A plain
/// `cd Tests/SPM && swift run` still resolves only in a checkout named SQLite.swift.
final class F16Tests: XCTestCase {

    func test_F16_spmIntegrationPackageResolvesInACheckoutNamedZTronSQLiteSwift() throws {
        #if os(macOS)
        let fileManager = FileManager.default
        let root = try XCTUnwrap(Self.repositoryRoot(),
                                 "F16: no directory above \(#filePath) holds Package.swift and Tests/SPM/Package.swift")
        let base = fileManager.temporaryDirectory.appendingPathComponent("F16-\(UUID().uuidString)")
        defer { try? fileManager.removeItem(at: base) }

        for name in ["ZTronSQLiteSwift", "SQLite.swift", "some-worktree"] {
            // A checkout with what SwiftPM reads to resolve Tests/SPM, the library's manifest and
            // sources and the integration package itself, and the Makefile that runs it.
            let checkout = base.appendingPathComponent(name)
            try fileManager.createDirectory(at: checkout.appendingPathComponent("Tests/SPM"),
                                            withIntermediateDirectories: true)
            for item in ["Makefile", "Package.swift", "Sources", "Tests/SPM/Package.swift", "Tests/SPM/Sources"] {
                try fileManager.copyItem(at: root.appendingPathComponent(item), to: checkout.appendingPathComponent(item))
            }

            let result = try Self.make(["spm", "SPM=package show-dependencies"], in: checkout)

            XCTAssertFalse(result.output.contains("unknown package"),
                           "F16: `make spm` must resolve Tests/SPM in a checkout named \(name), "
                           + "but SwiftPM rejected its manifest:\n\(result.output)")
            XCTAssertEqual(result.status, 0,
                           "F16: `make spm SPM=\"package show-dependencies\"` must succeed in a checkout named \(name), "
                           + "but it exited with \(result.status):\n\(result.output)")
        }
        #else
        throw XCTSkip("F16: this proof runs `make` and `swift package` through Process, on macOS only")
        #endif
    }

    #if os(macOS)
    /// The nearest directory above this file that holds Package.swift and Tests/SPM/Package.swift.
    private static func repositoryRoot() -> URL? {
        let fileManager = FileManager.default
        var url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        while url.path != "/" {
            if fileManager.fileExists(atPath: url.appendingPathComponent("Package.swift").path),
               fileManager.fileExists(atPath: url.appendingPathComponent("Tests/SPM/Package.swift").path) {
                return url
            }
            url.deleteLastPathComponent()
        }
        return nil
    }

    /// Runs `make <arguments>` in `directory` and returns its exit status with stdout and stderr
    /// together. A `make coverage` that runs this test passes its flags down in the environment;
    /// the nested make takes none of them.
    private static func make(_ arguments: [String], in directory: URL) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/make")
        process.arguments = ["-C", directory.path] + arguments
        process.environment = ProcessInfo.processInfo.environment.filter { !["MAKEFLAGS", "MAKELEVEL", "MFLAGS"].contains($0.key) }
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (process.terminationStatus, output)
    }
    #endif
}
