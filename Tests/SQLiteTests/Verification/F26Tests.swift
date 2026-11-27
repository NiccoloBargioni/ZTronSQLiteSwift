import Foundation
import XCTest

// F26: SQLite.xcodeproj builds the SQLite module once per platform, and a framework target
// compiles only the files that its Sources build phase lists (fork plan 9.1: a file that is
// not registered is not built). The G3 API in the third CHANGELOG bullet (`WindowSpec`,
// `WindowFrame`, `over(_:)`, and the spec overloads such as `rowNumber(_ spec:)`) is
// declared in Sources/SQLite/Typed/WindowFunctions.swift. The SQLite visionOS target does
// not list that file, so the visionOS SQLite.framework that the project builds (with
// Carthage, or as an Xcode sub-project) has none of that API: `nm` finds no WindowSpec
// symbol in it, against 34 in the iOS simulator build, and the SQLiteTests visionOS target
// stops at "cannot find 'ntile' in scope". Upstream fa0763a leaves the file out of that
// target too; the fork registered each file it added in all five framework targets.
final class F26Tests: XCTestCase {

    private static let projectFile = "SQLite.xcodeproj/project.pbxproj"

    /// The G3 declarations named by the CHANGELOG, with the text that declares each one.
    private static let windowAPI: [(name: String, declaration: String)] = [
        ("WindowSpec", "public struct WindowSpec"),
        ("WindowFrame", "public struct WindowFrame"),
        ("over(_:)", "public func over(_ spec: WindowSpec"),
        ("rowNumber(_ spec:)", "public func rowNumber(_ spec: WindowSpec)")
    ]

    func test_F26_everyFrameworkTarget_compilesTheFileThatDeclaresWindowSpec() throws {
        #if os(macOS)
        let root = try XCTUnwrap(Self.repositoryRoot(), "F26: no \(Self.projectFile) above \(#filePath)")
        let sourcesByTarget = try Self.sourcesByFrameworkTarget(in: root)
        XCTAssertNotNil(sourcesByTarget["SQLite visionOS"],
                        "F26: SQLite.xcodeproj has no SQLite visionOS framework target, only \(sourcesByTarget.keys.sorted())")
        for (file, names) in try Self.files(declaring: Self.windowAPI, in: root) {
            let listing = sourcesByTarget.filter { $0.value.contains(file) }.keys.sorted()
            for (target, sources) in sourcesByTarget.sorted(by: { $0.key < $1.key }) {
                XCTAssertTrue(sources.contains(file),
                              "F26: the \(target) framework target's Sources phase lists \(sources.count) files "
                                + "but not \(file), where \(names.joined(separator: ", ")) are declared, "
                                + "so the framework it builds has none of them; "
                                + "\(listing.joined(separator: ", ")) list it")
            }
        }
        #else
        throw XCTSkip("F26: SQLite.xcodeproj is read with the macOS property list parser")
        #endif
    }

    // MARK: - Helpers

    /// The checkout that holds this test file: the nearest directory above it with SQLite.xcodeproj.
    private static func repositoryRoot(testFile: String = #filePath) -> URL? {
        var directory = URL(fileURLWithPath: testFile).deletingLastPathComponent()
        while !FileManager.default.fileExists(atPath: directory.appendingPathComponent(projectFile).path) {
            guard directory.pathComponents.count > 1 else { return nil }
            directory.deleteLastPathComponent()
        }
        return directory
    }

    /// Each file under Sources/SQLite (relative to the repository root) that declares one of
    /// `api`, with the names it declares.
    private static func files(declaring api: [(name: String, declaration: String)],
                              in root: URL) throws -> [(file: String, names: [String])] {
        let sources = root.appendingPathComponent("Sources/SQLite")
        var found = [String: [String]]()
        for subpath in try FileManager.default.subpathsOfDirectory(atPath: sources.path) where subpath.hasSuffix(".swift") {
            let text = try String(contentsOf: sources.appendingPathComponent(subpath), encoding: .utf8)
            for (name, declaration) in api where text.contains(declaration) {
                found["Sources/SQLite/" + subpath, default: []].append(name)
            }
        }
        for (name, declaration) in api where !found.values.contains(where: { $0.contains(name) }) {
            XCTFail("F26: no file under Sources/SQLite contains `\(declaration)`")
        }
        return found.sorted { $0.key < $1.key }.map { (file: $0.key, names: $0.value) }
    }

    /// The files (relative to the repository root) that each framework target of
    /// SQLite.xcodeproj compiles, read from the target's Sources build phase.
    private static func sourcesByFrameworkTarget(in root: URL) throws -> [String: Set<String>] {
        let data = try Data(contentsOf: root.appendingPathComponent(projectFile))
        let plist = try XCTUnwrap(try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
                                    as? [String: Any], "F26: \(projectFile) is not a property list")
        let objects = try XCTUnwrap(plist["objects"] as? [String: [String: Any]], "F26: \(projectFile) has no objects")
        let project = try XCTUnwrap(objects[try XCTUnwrap(plist["rootObject"] as? String)], "F26: no root project object")

        // A file reference's path is relative to its group, so walk the groups from the main group.
        var paths = [String: String]()
        func visit(_ objectID: String, under parent: String) {
            guard let object = objects[objectID] else { return }
            var path = parent
            if let component = object["path"] as? String {
                switch object["sourceTree"] as? String {
                case "<group>": path = parent.isEmpty ? component : parent + "/" + component
                case "SOURCE_ROOT": path = component
                default: return
                }
            }
            paths[objectID] = path
            for child in object["children"] as? [String] ?? [] {
                visit(child, under: path)
            }
        }
        visit(try XCTUnwrap(project["mainGroup"] as? String, "F26: no main group"), under: "")

        var sourcesByTarget = [String: Set<String>]()
        for targetID in project["targets"] as? [String] ?? [] {
            guard let target = objects[targetID],
                  target["productType"] as? String == "com.apple.product-type.framework",
                  let name = target["name"] as? String else { continue }
            var sources = Set<String>()
            for phaseID in target["buildPhases"] as? [String] ?? []
            where objects[phaseID]?["isa"] as? String == "PBXSourcesBuildPhase" {
                for buildFileID in objects[phaseID]?["files"] as? [String] ?? [] {
                    if let fileRef = objects[buildFileID]?["fileRef"] as? String, let path = paths[fileRef] {
                        sources.insert(path)
                    }
                }
            }
            sourcesByTarget[name] = sources
        }
        return sourcesByTarget
    }
}
