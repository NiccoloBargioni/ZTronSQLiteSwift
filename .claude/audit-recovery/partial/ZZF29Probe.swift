import XCTest
@testable import SQLite

final class ZZF29Probe: SQLiteTestCase {
    func test_probe() throws {
        print("PROBE sqlite version: \(db.sqliteVersion)")
        let numbers = Table("numbers")
        let value = SQLite.Expression<Int>("value")
        try db.run(numbers.create { $0.column(value) })
        for number in 1...3 { try db.run(numbers.insert(value <- number)) }

        db.createAggregation("mysum", argumentCount: 1, initialValue: Int64(0),
                             reduce: { total, arguments in total + (arguments[0] as? Int64 ?? 0) },
                             result: { $0 })
        let mysum = SQLite.Expression<Int>(literal: "mysum(\"value\")")
        print("PROBE plain: \(try db.scalar(numbers.select(mysum)))")

        let running = mysum.over(WindowSpec(orderBy: [value]))
        let query = numbers.select(value, running).order(value)
        print("PROBE SQL: \(query.asSQL())")
        do {
            let sums = try db.prepare(query).map { $0[running] }
            print("PROBE sums: \(sums)")
        } catch {
            print("PROBE error: \(error)")
        }

        // Built-in sum over the same window, for comparison.
        let builtin = value.sum.over(WindowSpec(orderBy: [value]))
        print("PROBE builtin: \(try db.prepare(numbers.select(value, builtin).order(value)).map { $0[builtin] })")

        // Raw SQL form, to show it is SQLite rejecting it, not the builder.
        do {
            _ = try db.prepare("SELECT mysum(value) OVER (ORDER BY value) FROM numbers")
            print("PROBE raw: prepared")
        } catch {
            print("PROBE raw error: \(error)")
        }

        // The low-level createAggregation overload (step/final/state).
        let step = { (bindings: [Binding?], state: UnsafeMutablePointer<Int64>) in
            if let v = bindings[0] as? Int64 { state.pointee += v }
        }
        let final = { (state: UnsafeMutablePointer<Int64>) -> Binding? in
            let v = state.pointee
            state.deallocate()
            return v
        }
        db.createAggregation("mysum2", argumentCount: 1, step: step, final: final) {
            let p = UnsafeMutablePointer<Int64>.allocate(capacity: 1)
            p.initialize(to: 0)
            return p
        }
        do {
            _ = try db.prepare("SELECT mysum2(value) OVER (ORDER BY value) FROM numbers")
            print("PROBE raw2: prepared")
        } catch {
            print("PROBE raw2 error: \(error)")
        }
    }
}
