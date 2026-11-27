import XCTest

#if os(macOS)
/// F15: plan 9.4 (G9), Gate: "`make coverage` runs `swift test --enable-code-coverage`, reads
/// `llvm-cov report` for the files under `Sources/`, and fails below 97.5% in total or below
/// 90% for any file". CHANGELOG.md: the target "gates line coverage of `Sources/` at 97.5% (90%
/// per file)". A run in which llvm-cov produced no report has measured nothing, so the gate
/// must not pass.
///
/// The recipe pipes `$(LLVM_COV) report ...` into awk under `set -e` but without `pipefail`
/// (which the same Makefile's `test` and `build` targets use), so the status of the pipeline
/// is awk's alone, and awk ends with `exit failed`, which is 0 when it read no row (and so no
/// TOTAL row) at all.
///
/// Each test runs the repository's Makefile with a stub `swift` first on PATH, so that no
/// nested build starts: `swift test --enable-code-coverage` succeeds at once, and
/// `swift test --show-codecov-path` points into a temporary Products directory. There the
/// recipe finds a test binary (an executable file) and a profile, both present and not empty,
/// so that a gate which checks for them before it runs llvm-cov still reaches llvm-cov.
/// Neither is real, so only a stub llvm-cov can print a report from them.
final class F15Tests: XCTestCase {
    /// Set in the environment of every gate this class starts, so that a gate that does run
    /// the real `swift test` cannot start this class again.
    private static let childKey = "ZTRON_F15_COVERAGE_GATE_CHILD"

    private var work: URL!
    private var bin: URL { work.appendingPathComponent("bin", isDirectory: true) }
    private var products: URL { work.appendingPathComponent("Products", isDirectory: true) }
    private var codecov: URL { products.appendingPathComponent("codecov", isDirectory: true) }
    /// What the recipe's `find ... -name '*.xctest'` picks up as the test binary.
    private var testBinary: URL { products.appendingPathComponent("SQLiteTests.xctest") }
    private var profile: URL { codecov.appendingPathComponent("default.profdata") }

    override func setUpWithError() throws {
        try super.setUpWithError()
        try XCTSkipIf(ProcessInfo.processInfo.environment[Self.childKey] != nil,
                      "F15: started by a coverage gate of F15Tests itself")
        work = FileManager.default.temporaryDirectory
            .appendingPathComponent("F15Tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: codecov, withIntermediateDirectories: true)
        try Self.writeExecutable(bin.appendingPathComponent("swift"), """
            #!/bin/sh
            case "$*" in
              *--show-codecov-path*) echo '\(codecov.path)/SQLite.swift.json' ;;
              *) exit 0 ;;
            esac

            """)
        try Self.writeExecutable(testBinary, "not a test binary\n")
        try Data("not an indexed profile\n".utf8).write(to: profile)
    }

    override func tearDownWithError() throws {
        if let work { try? FileManager.default.removeItem(at: work) }
        try super.tearDownWithError()
    }

    /// The Makefile's own llvm-cov (`xcrun llvm-cov` on macOS) cannot read the profile, as when
    /// it comes from another LLVM than the one that wrote the profile. llvm-cov prints
    /// "invalid instrumentation profile data (bad magic)" on stderr, nothing on stdout, and
    /// exits 1.
    func test_F15_coverageGateFailsWhenLlvmCovCannotReadTheProfile() throws {
        let gate = try runCoverageGate()

        XCTAssertNotEqual(gate.status, 0, """
            F15: make coverage must fail when llvm-cov cannot read the profile and so produced no \
            report, since nothing was measured, but it exited \(gate.status). Output:
            \(gate.output)
            """)
    }

    /// The recipe finds no test binary, so BINARY is empty: llvm-cov prints
    /// "No filenames specified!" on stderr, nothing on stdout, and exits 1.
    func test_F15_coverageGateFailsWhenNoTestBinaryIsFound() throws {
        try FileManager.default.removeItem(at: testBinary)

        let gate = try runCoverageGate()

        XCTAssertNotEqual(gate.status, 0, """
            F15: make coverage must fail when it found no test binary and so produced no report, \
            since nothing was measured, but it exited \(gate.status). Output:
            \(gate.output)
            """)
    }

    /// Control: when llvm-cov does print a report, the gate judges it by both thresholds. A
    /// fix for F15 must keep this, so that a gate that always fails does not pass this class.
    func test_F15_coverageGateAppliesBothThresholdsToAReadableReport() throws {
        // Three rows of this repository's `llvm-cov report` (Xcode 27: 13 columns per row,
        // for regions, functions, lines and branches) with shorter spacing, and their total:
        // 1187 lines, 28 missed, 97.64%; the lowest file, Typed/Coding.swift, is at 92.31%.
        let report = """
            Filename Regions Missed Regions Cover Functions Missed Functions Executed Lines Missed Lines Cover Branches Missed Branches Cover
            ------------------------------------------------------------------------------------------------------------------
            Core/Backup.swift   28  0 100.00%  12  0 100.00%   66  0 100.00% 0 0 -
            Typed/Coding.swift 168 14  91.67%  87 12  86.21%  364 28  92.31% 0 0 -
            Typed/Query.swift  246  1  99.59% 150  0 100.00%  757  0 100.00% 0 0 -
            ------------------------------------------------------------------------------------------------------------------
            TOTAL              442 15  96.61% 249 12  95.18% 1187 28  97.64% 0 0 -
            """
        let llvmCov = bin.appendingPathComponent("llvm-cov")
        try Self.writeExecutable(llvmCov, "#!/bin/sh\ncat <<'REPORT'\n\(report)\nREPORT\n")

        let passing = try runCoverageGate("LLVM_COV=\(llvmCov.path)")
        XCTAssertEqual(passing.status, 0,
                       "F15: make coverage must pass a report at 97.64% in total and 92.31% or more per file, " +
                       "but it exited \(passing.status). Output:\n\(passing.output)")

        let totalBelow = try runCoverageGate("LLVM_COV=\(llvmCov.path)", "COVERAGE_TOTAL_MIN=99")
        XCTAssertNotEqual(totalBelow.status, 0,
                          "F15: make coverage must fail when the total, 97.64%, is below COVERAGE_TOTAL_MIN=99, " +
                          "but it exited 0. Output:\n\(totalBelow.output)")

        let fileBelow = try runCoverageGate("LLVM_COV=\(llvmCov.path)", "COVERAGE_FILE_MIN=95")
        XCTAssertNotEqual(fileBelow.status, 0,
                          "F15: make coverage must fail when Typed/Coding.swift, at 92.31%, is below COVERAGE_FILE_MIN=95, " +
                          "but it exited 0. Output:\n\(fileBelow.output)")
    }

    /// Runs `make -f <repository>/Makefile coverage <overrides>` in `work` with the stubs first
    /// on PATH. The variables an outer make exports are dropped, so the gate runs with the
    /// Makefile's own settings even when this suite itself runs under make.
    private func runCoverageGate(_ overrides: String...) throws -> (status: Int32, output: String) {
        let makefile = try XCTUnwrap(Self.repositoryMakefile(),
                                     "F15: no Makefile next to a Package.swift above \(#filePath)")
        let make = Process()
        make.executableURL = URL(fileURLWithPath: "/usr/bin/make")
        make.arguments = ["-f", makefile.path, "coverage"] + overrides
        make.currentDirectoryURL = work
        var environment = ProcessInfo.processInfo.environment
        for name in ["MAKEFLAGS", "MFLAGS", "MAKELEVEL", "MAKEOVERRIDES", "GNUMAKEFLAGS"] {
            environment[name] = nil
        }
        environment["PATH"] = bin.path + ":" + (environment["PATH"] ?? "/usr/bin:/bin")
        environment[Self.childKey] = "1"
        make.environment = environment
        let pipe = Pipe()
        make.standardOutput = pipe
        make.standardError = pipe
        try make.run()
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        make.waitUntilExit()
        return (make.terminationStatus, String(decoding: output, as: UTF8.self))
    }

    /// The Makefile of the nearest directory above this file that also holds Package.swift.
    private static func repositoryMakefile(file: String = #filePath) -> URL? {
        var directory = URL(fileURLWithPath: file).deletingLastPathComponent()
        while directory.pathComponents.count > 1 {
            let makefile = directory.appendingPathComponent("Makefile")
            if FileManager.default.fileExists(atPath: makefile.path),
               FileManager.default.fileExists(atPath: directory.appendingPathComponent("Package.swift").path) {
                return makefile
            }
            directory.deleteLastPathComponent()
        }
        return nil
    }

    private static func writeExecutable(_ url: URL, _ contents: String) throws {
        try contents.write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
    }
}
#endif
