import Foundation
import XCTest

final class AstroAtomicStateTests: XCTestCase {
    func testMissingStateForNewInstallationCanInitialize() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("atomic-state")
        do {
            _ = try Data(contentsOf: path)
            XCTFail("Expected a missing file")
        } catch {
            XCTAssertTrue(astroCanInitializeAtomicState(readError: error))
        }
    }

    func testAccessErrorCannotInitializeOrReplaceExistingState() {
        let accessError = NSError(domain: NSCocoaErrorDomain, code: NSFileReadNoPermissionError)
        XCTAssertFalse(astroCanInitializeAtomicState(readError: accessError))
    }
}
