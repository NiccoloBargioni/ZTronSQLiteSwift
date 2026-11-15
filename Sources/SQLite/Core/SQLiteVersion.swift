import Foundation

public struct SQLiteVersion: Comparable, CustomStringConvertible, Sendable {
    public let major: Int
    public let minor: Int
    public var point: Int = 0

    /// Creates a version from its components.
    ///
    /// - Parameters:
    ///
    ///   - major: The major version, the `3` of SQLite 3.35.5.
    ///
    ///   - minor: The minor version, the `35` of SQLite 3.35.5.
    ///
    ///   - point: The point release, the `5` of SQLite 3.35.5.
    ///
    ///     Default: `0`.
    public init(major: Int, minor: Int, point: Int = 0) {
        self.major = major
        self.minor = minor
        self.point = point
    }

    public var description: String {
        "SQLite \(major).\(minor).\(point)"
    }

    public static func <(lhs: SQLiteVersion, rhs: SQLiteVersion) -> Bool {
        lhs.tuple < rhs.tuple
    }

    public static func ==(lhs: SQLiteVersion, rhs: SQLiteVersion) -> Bool {
        lhs.tuple == rhs.tuple
    }

    static let zero: SQLiteVersion = .init(major: 0, minor: 0)
    private var tuple: (Int, Int, Int) { (major, minor, point) }
}
