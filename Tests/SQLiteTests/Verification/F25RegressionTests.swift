import Foundation
import XCTest

/// Regression pins for F25: `make coverage` measures the files under the checkout's Sources/ and
/// nothing else, whatever the checkout's path holds and however the shell reached it. The F25
/// proof builds its stand-in program from Sources/ alone, so it cannot see a gate that also
/// measures Tests/ or build files.
///
/// Here the program is built from a fully covered Sources/SQLite/Covered.swift, a mostly
/// uncovered Tests/SQLiteTests/main.swift and an uncovered file under .build/, where SwiftPM
/// writes the files it generates. A gate that measures either of the last two fails below 90%
/// for it. llvm-cov measures every file when the path it is given matches none: it did when the
/// shell expanded the `$` of a checkout path inside the Sources path, and when llvm-cov resolved
/// the relative path Sources against a PWD that reached the checkout through a symbolic link or
/// in another letter case, while SwiftPM records the checkout's real path.
final class F25RegressionTests: XCTestCase {

    func test_coverageGate_measuresOnlySources() throws {
        #if os(macOS)
        try assertGateMeasuresOnlySources(inCheckoutAt: "Projects/ZTronSQLiteSwift")
        #else
        throw XCTSkip("F25: this test runs make and xcrun through Process, on macOS only")
        #endif
    }

    func test_coverageGate_measuresOnlySources_ofACheckoutWhosePathHoldsADollarSign() throws {
        #if os(macOS)
        try assertGateMeasuresOnlySources(inCheckoutAt: "Pro$jects/ZTronSQLiteSwift")
        #else
        throw XCTSkip("F25: this test runs make and xcrun through Process, on macOS only")
        #endif
    }

    func test_coverageGate_measuresOnlySources_ofACheckoutReachedThroughASymbolicLink() throws {
        #if os(macOS)
        try assertGateMeasuresOnlySources(inCheckoutAt: "Projects/ZTronSQLiteSwift", enteredThrough: .symbolicLink)
        #else
        throw XCTSkip("F25: this test runs make and xcrun through Process, on macOS only")
        #endif
    }

    func test_coverageGate_measuresOnlySources_ofACheckoutSpelledInAnotherLetterCase() throws {
        #if os(macOS)
        try assertGateMeasuresOnlySources(inCheckoutAt: "Projects/ZTronSQLiteSwift", enteredThrough: .otherLetterCase)
        #else
        throw XCTSkip("F25: this test runs make and xcrun through Process, on macOS only")
        #endif
    }

    #if os(macOS)
    private struct SetupFailure: Error, CustomStringConvertible {
        let description: String
    }

    /// The path by which the shell that runs make entered the checkout, as its working directory
    /// and its PWD.
    private enum Entry {
        case realPath, symbolicLink, otherLetterCase
    }

    private func assertGateMeasuresOnlySources(inCheckoutAt relativePath: String, enteredThrough entry: Entry = .realPath,
                                               file: StaticString = #filePath, line: UInt = #line) throws {
        let gate = try Self.runCoverageGate(inCheckoutAt: relativePath, enteredThrough: entry)
        let rows = gate.output.split(separator: "\n").filter { $0.contains(".swift ") }
        let checkout = "\(relativePath) entered through \(entry)"
        XCTAssertTrue(rows.contains { $0.contains("Covered.swift") },
                      "F25: in \(checkout) the gate must measure Sources/SQLite/Covered.swift:\n\(gate.output)",
                      file: file, line: line)
        XCTAssertFalse(rows.contains { $0.contains("main.swift") },
                       "F25: in \(checkout) the gate must not measure Tests/SQLiteTests/main.swift:\n\(gate.output)",
                       file: file, line: line)
        XCTAssertFalse(rows.contains { $0.contains("resource_bundle_accessor.swift") },
                       "F25: in \(checkout) the gate must not measure the generated file under .build/:\n\(gate.output)",
                       file: file, line: line)
        XCTAssertEqual(gate.status, 0, "F25: in \(checkout) the fully covered Sources/ must pass:\n\(gate.output)",
                       file: file, line: line)
    }

    /// Builds the stand-in checkout at `relativePath` in a new temporary folder, runs
    /// `make coverage` there, entered through `entry`, and returns make's exit status with its output.
    private static func runCoverageGate(inCheckoutAt relativePath: String,
                                        enteredThrough entry: Entry) throws -> (status: Int32, output: String) {
        let fileManager = FileManager.default
        // The paths in the coverage mapping name the folder without symbolic links (the temporary
        // folder is below /var, a link to /private/var), as SwiftPM's do.
        guard let resolved = realpath(fileManager.temporaryDirectory.path, nil) else {
            throw SetupFailure(description: "F25: setup: realpath failed for \(fileManager.temporaryDirectory.path)")
        }
        let temporary = String(cString: resolved)
        free(resolved)
        let base = URL(fileURLWithPath: temporary, isDirectory: true).appendingPathComponent("F25R-\(UUID().uuidString)")
        defer { try? fileManager.removeItem(at: base) }

        let checkout = base.appendingPathComponent(relativePath)
        let covered = checkout.appendingPathComponent("Sources/SQLite/Covered.swift")
        let main = checkout.appendingPathComponent("Tests/SQLiteTests/main.swift")
        let generated = checkout.appendingPathComponent(
            ".build/out/Intermediates.noindex/SQLiteTests.build/DerivedSources/resource_bundle_accessor.swift")
        let products = checkout.appendingPathComponent(".build/out/Products/Debug")
        let codecov = products.appendingPathComponent("codecov")
        let program = products.appendingPathComponent("SQLiteTests.xctest/Contents/MacOS/SQLiteTests")
        let stubs = base.appendingPathComponent("stub-bin")
        for directory in [covered, main, generated, program].map({ $0.deletingLastPathComponent() }) + [codecov, stubs] {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        try fileManager.copyItem(at: repositoryRoot().appendingPathComponent("Makefile"),
                                 to: checkout.appendingPathComponent("Makefile"))
        try "func covered() -> Int { 42 }\n".write(to: covered, atomically: true, encoding: .utf8)
        try """
            func uncovered(_ value: Int) -> Int {
                let doubled = value * 2
                let tripled = value * 3
                return doubled + tripled
            }
            print(covered())

            """.write(to: main, atomically: true, encoding: .utf8)
        try """
            func generated(_ value: Int) -> Int {
                let doubled = value * 2
                return doubled + 1
            }

            """.write(to: generated, atomically: true, encoding: .utf8)

        let rawProfile = codecov.appendingPathComponent("default.profraw").path
        try prepare(["xcrun", "swiftc", "-profile-generate", "-profile-coverage-mapping",
                     covered.path, main.path, generated.path, "-o", program.path], in: checkout)
        try prepare(["LLVM_PROFILE_FILE=\(rawProfile)", program.path], in: checkout)
        try prepare(["xcrun", "llvm-profdata", "merge", "-sparse", rawProfile,
                     "-o", codecov.appendingPathComponent("default.profdata").path], in: checkout)
        // Stands in for SwiftPM: the test run does nothing, and the profile is where it keeps one.
        let swift = stubs.appendingPathComponent("swift")
        try """
            #!/bin/sh
            case "$*" in
              *--show-codecov-path*) echo '\(codecov.appendingPathComponent("SQLite.swift.json").path)' ;;
            esac
            """.write(to: swift, atomically: true, encoding: .utf8)
        try fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)

        let entered: URL
        switch entry {
        case .realPath:
            entered = checkout
        case .symbolicLink:
            entered = base.appendingPathComponent("link")
            try fileManager.createSymbolicLink(at: entered, withDestinationURL: checkout)
        case .otherLetterCase:
            entered = base.appendingPathComponent(relativePath.uppercased())
            guard fileManager.fileExists(atPath: entered.path) else {
                throw XCTSkip("F25: the temporary folder's volume tells letter case apart")
            }
        }
        return try run(["make", "coverage"], in: entered, pathPrefix: stubs.path, pwd: entered.path)
    }

    /// Runs a setup step and throws when it fails.
    private static func prepare(_ arguments: [String], in directory: URL) throws {
        let result = try run(arguments, in: directory)
        guard result.status == 0 else {
            throw SetupFailure(description: "F25: setup: `\(arguments.joined(separator: " "))` exited "
                               + "\(result.status):\n\(result.output)")
        }
    }

    /// Runs `arguments` through /usr/bin/env in `directory`, with `pathPrefix` in front of PATH, `pwd`
    /// as PWD and without the flags an outer make passes down, and returns the exit status with the
    /// output.
    private static func run(_ arguments: [String], in directory: URL,
                            pathPrefix: String? = nil, pwd: String? = nil) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = arguments
        process.currentDirectoryURL = directory
        var environment = ProcessInfo.processInfo.environment
        for key in ["MAKEFLAGS", "MAKELEVEL", "MFLAGS", "MAKEOVERRIDES", "GNUMAKEFLAGS"] {
            environment[key] = nil
        }
        if let pathPrefix {
            environment["PATH"] = pathPrefix + ":" + (environment["PATH"] ?? "/usr/bin:/bin")
        }
        if let pwd {
            environment["PWD"] = pwd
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
        throw SetupFailure(description: "F25: no folder above \(#filePath) holds a Makefile and Package.swift")
    }
    #endif
}
