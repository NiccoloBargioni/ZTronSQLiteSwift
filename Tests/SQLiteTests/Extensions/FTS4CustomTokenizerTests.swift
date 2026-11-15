import XCTest
@testable import SQLite

class FTS4CustomTokenizerTests: XCTestCase {
    func test_custom_namesTheModuleAndTheTokenizer() {
        let tokenizer = Tokenizer.Custom("tokenizer")

        XCTAssertEqual("\"SQLite.swift\"", tokenizer.name)
        XCTAssertEqual(["\"tokenizer\""], tokenizer.arguments)
    }

    func test_create_onVirtualTable_withCustomTokenizer_compilesCreateVirtualTableExpression() {
        XCTAssertEqual(
            "CREATE VIRTUAL TABLE \"virtual_table\" USING fts4(tokenize=\"\"\"SQLite.swift\"\" \"\"tokenizer\"\"\")",
            virtualTable.create(.FTS4(tokenize: .Custom("tokenizer")))
        )
    }
}
