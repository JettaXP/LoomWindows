import Foundation
import LoomTiledImport
import XCTest

final class TiledWireTests: XCTestCase {
    private func map(_ bytes: Data) -> String {
        """
        {"width":1,"height":1,"tilewidth":16,"tileheight":16,"tilesets":[{"firstgid":1,"image":"tiles.png","imagewidth":16,"imageheight":16,"tilecount":1,"columns":1}],"layers":[{"type":"tilelayer","name":"ground","encoding":"base64","compression":"zlib","data":"\(bytes.base64EncodedString())"}]}
        """
    }

    func testNumericLayerPreservesGidBitsAndRejectsInvalidCells() throws {
        func parse(_ cells: String) throws -> [UInt32]? {
            let map = """
            {"width":4,"height":1,"tilewidth":16,"tileheight":16,"layers":[{"type":"tilelayer","data":\(cells)}]}
            """
            return try LoomTiled.parse(map).layers.first?.gids
        }
        XCTAssertEqual(try parse("[0,1.0,2147483648,4294967295]"), [0, 1, 0x8000_0000, UInt32.max])
        for invalid in ["-1", "1.5", "4294967296", "null", "\"1\""] {
            XCTAssertThrowsError(try parse("[0,1,2,\(invalid)]"))
        }
        XCTAssertThrowsError(try parse("[0,1,2]"))
        XCTAssertThrowsError(try parse("\"0123\""))
    }

    func testCompressedLayerRequiresExactStreamAndChecksum() throws {
        let bytes = Data([120, 156, 99, 100, 96, 96, 0, 0, 0, 8, 0, 2])
        XCTAssertEqual(try LoomTiled.parse(map(bytes)).layers.first?.gids, [1])
        XCTAssertThrowsError(try LoomTiled.parse(map(bytes + Data([0]))))
        for length in 0..<bytes.count {
            XCTAssertThrowsError(try LoomTiled.parse(map(bytes.prefix(length))))
        }
        var corrupt = bytes
        corrupt[corrupt.count - 1] ^= 1
        XCTAssertThrowsError(try LoomTiled.parse(map(corrupt)))
    }

    func testObjectPropertiesKeepBooleansDistinctFromNumbers() throws {
        let dictionary = #"{"truth":true,"falsehood":false,"zero":0,"one":1,"whole":1.0,"negative":-2,"fraction":1.5,"exponent":1e3,"text":"false","null":null,"array":[],"object":{}}"#
        let array = #"[{"name":"truth","value":true},{"name":"falsehood","value":false},{"name":"zero","value":0},{"name":"one","value":1},{"name":"whole","value":1.0},{"name":"negative","value":-2},{"name":"fraction","value":1.5},{"name":"exponent","value":1e3},{"name":"text","value":"false"},{"name":"null","value":null},{"name":"array","value":[]},{"name":"object","value":{}}]"#
        let expected = ["truth": "true", "falsehood": "false", "zero": "0", "one": "1", "whole": "1", "negative": "-2", "fraction": "1.5", "exponent": "1000", "text": "false"]
        for properties in [dictionary, array] {
            let source = """
            {"width":1,"height":1,"tilewidth":16,"tileheight":16,"layers":[{"type":"objectgroup","objects":[{"id":1,"properties":\(properties)}]}]}
            """
            let object = try XCTUnwrap(LoomTiled.parse(source).objects.first)
            XCTAssertEqual(object.properties, expected)
        }
    }
}
