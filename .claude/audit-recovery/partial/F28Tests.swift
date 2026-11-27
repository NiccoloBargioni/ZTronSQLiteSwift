import Foundation
import XCTest

/// F28: the three `raiseWhen` overloads (Sources/SQLite/Typed/Trigger.swift:108, 125 and 147)
/// return an opaque `some TriggerStatement`, and Swift allows an opaque result type only from
/// tvOS 13 (iOS 13, macOS 10.15, watchOS 6). The package declares an older tvOS minimum:
/// `.tvOS(.v12)` in Package.swift, `s.tvos.deployment_target = '12.0'` in SQLite.swift.podspec
/// and `TVOS_DEPLOYMENT_TARGET = 12.0` in the tvOS targets of SQLite.xcodeproj. So Sources/SQLite
/// no longer compiles for the minimum it declares, while upstream fa0763a does. The fork plan keeps
/// Package.swift as it is (ground rule 4) and new API additive (ground rule 2), and the README fork
/// note says nothing that exists upstream changed.
///
/// Xcode 27 hides the failure: SwiftPM raises the declared tvOS 12.0 to 15.0, the oldest target it
/// supports, and xcodebuild rejects TVOS_DEPLOYMENT_TARGET 12.0 for upstream and the fork alike. A
/// toolchain that still deploys to tvOS 12 and reads tools-version 6.1 manifests (Xcode 16.3, 16.4)
/// builds upstream and fails on the fork. So the proof typechecks the module with swiftc for the
/// oldest tvOS version the repository declares, as
/// `xcrun --sdk appletvos swiftc -typecheck -target arm64-apple-tvos12.0 …` does by hand.
final class F28Tests: XCTestCase {

    func test_F28_sourcesCompileForTheDeclaredTvOSMinimum() throws {
        #if os(macOS)
        let root = try XCTUnwrap(Self.packageRoot(), "F28: no directory above \(#filePath) holds Package.swift and Sources/SQLite")
        let declared = try Self.declaredTvOSMinimums(in: root)
        let minimum = try XCTUnwrap(declared.map { $0.version }.min { $0.compare($1, options: .numeric) == .orderedAscending },
                                    "F28: Package.swift, SQLite.swift.podspec and SQLite.xcodeproj declare no tvOS minimum")

        guard try Self.xcrun(["--sdk", "appletvos", "--show-sdk-path"]).status == 0 else {
            throw XCTSkip("F28: the tvOS SDK is not installed")
        }
        let directory = root.appendingPathComponent("Sources/SQLite")
        let sources = try XCTUnwrap(FileManager.default.enumerator(at: directory, includingPropertiesForKeys: nil),
                                    "F28: cannot list the files of \(directory.path)")
        let files = sources.compactMap { ($0 as? URL)?.path }.filter { $0.hasSuffix(".swift") }.sorted()
        let cache = FileManager.default.temporaryDirectory.appendingPathComponent("F28-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: cache) }

        // The module as the default build compiles it: Swift 6 language mode (swiftLanguageModes: [.v6])
        // and the SystemSQLite trait.
        let result = try Self.xcrun(["--sdk", "appletvos", "swiftc", "-typecheck", "-target", "arm64-apple-tvos\(minimum)",
                                     "-swift-version", "6", "-module-name", "SQLite", "-D", "SystemSQLite",
                                     "-module-cache-path", cache.path] + files)

        let errors = result.output.split(separator: "\n").filter { $0.contains(": error: ") }
            .map { $0.replacingOccurrences(of: root.path + "/", with: "") }
        XCTAssertEqual(0, result.status, """
            F28: Sources/SQLite (\(files.count) files) must compile for tvOS \(minimum), the minimum declared by \
            \(declared.map { "\($0.source) (\($0.version))" }.joined(separator: ", ")), but swiftc exited with \(result.status):
            \(errors.isEmpty ? result.output : errors.joined(separator: "\n"))
            """)
        #else
        throw XCTSkip("F28: this proof runs swiftc through xcrun, on macOS only")
        #endif
    }

    #if os(macOS)
    /// The nearest directory above this file that holds Package.swift and Sources/SQLite.
    private static func packageRoot() -> URL? {
        var url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        while url.path != "/" {
            if FileManager.default.fileExists(atPath: url.appendingPathComponent("Package.swift").path),
               FileManager.default.fileExists(atPath: url.appendingPathComponent("Sources/SQLite").path) {
                return url
            }
            url.deleteLastPathComponent()
        }
        return nil
    }

    /// The oldest tvOS version each build description of the repository declares, such as "12.0".
    private static func declaredTvOSMinimums(in root: URL) throws -> [(source: String, version: String)] {
        let patterns = [
            ("Package.swift", #"\.tvOS\(\.v(\d+(?:_\d+)*)\)"#),
            ("SQLite.swift.podspec", #"\.tvos\.deployment_target\s*=\s*['"]([\d.]+)['"]"#),
            ("SQLite.xcodeproj/project.pbxproj", #"TVOS_DEPLOYMENT_TARGET = "?([\d.]+)"?;"#)
        ]
        return try patterns.compactMap { source, pattern in
            let path = root.appendingPathComponent(source)
            guard FileManager.default.fileExists(atPath: path.path) else { return nil }
            let text = try String(contentsOf: path, encoding: .utf8)
            let regex = try NSRegularExpression(pattern: pattern)
            let versions = regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
                Range(match.range(at: 1), in: text).map { version -> String in
                    let dotted = text[version].replacingOccurrences(of: "_", with: ".")
                    return dotted.contains(".") ? dotted : dotted + ".0"
                }
            }
            return versions.min { $0.compare($1, options: .numeric) == .orderedAscending }.map { (source: source, version: $0) }
        }
    }

    /// Runs `xcrun <arguments>` and returns its exit status with stdout and stderr together.
    private static func xcrun(_ arguments: [String]) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        process.arguments = arguments
        // xcrun hands swiftc the SDK that --sdk names; an SDKROOT of the test run would only confuse it.
        process.environment = ProcessInfo.processInfo.environment.filter { $0.key != "SDKROOT" }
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
