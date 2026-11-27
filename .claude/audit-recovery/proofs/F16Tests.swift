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
final class F16Tests: XCTestCase {

    func test_F16_spmIntegrationPackageResolvesInACheckoutNamedZTronSQLiteSwift() throws {
        #if os(macOS)
        let fileManager = FileManager.default
        let root = try XCTUnwrap(Self.repositoryRoot(),
                                 "F16: no directory above \(#filePath) holds Package.swift and Tests/SPM/Package.swift")
        let base = fileManager.temporaryDirectory.appendingPathComponent("F16-\(UUID().uuidString)")
        defer { try? fileManager.removeItem(at: base) }

        // A checkout named like the fork's repository, with what SwiftPM reads to resolve
        // Tests/SPM: the library's manifest and sources, and the integration package itself.
        let checkout = base.appendingPathComponent("ZTronSQLiteSwift")
        try fileManager.createDirectory(at: checkout.appendingPathComponent("Tests/SPM"),
                                        withIntermediateDirectories: true)
        for item in ["Package.swift", "Sources", "Tests/SPM/Package.swift", "Tests/SPM/Sources"] {
            try fileManager.copyItem(at: root.appendingPathComponent(item), to: checkout.appendingPathComponent(item))
        }

        let result = try Self.swiftPackage(["show-dependencies"], at: checkout.appendingPathComponent("Tests/SPM"))

        XCTAssertFalse(result.output.contains("unknown package"),
                       "F16: Tests/SPM must name the package that `.package(path: \"../..\")` resolves to in a checkout "
                       + "named ZTronSQLiteSwift, but SwiftPM rejected its manifest:\n\(result.output)")
        XCTAssertEqual(result.status, 0,
                       "F16: `swift package show-dependencies` must succeed for Tests/SPM in a checkout named "
                       + "ZTronSQLiteSwift, but it exited with \(result.status):\n\(result.output)")
        #else
        throw XCTSkip("F16: this proof runs `swift package` through Process, on macOS only")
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

    /// Runs `swift package <arguments>` on the package at `packagePath` and returns its exit
    /// status with stdout and stderr together.
    private static func swiftPackage(_ arguments: [String], at packagePath: URL) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        process.arguments = ["swift", "package", "--package-path", packagePath.path] + arguments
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
