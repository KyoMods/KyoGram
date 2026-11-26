import Foundation
import XCTest

final class AstroAtomicStateTests: XCTestCase {
    func testMissingStateForNewInstallationCanInitialize() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("atomic-state")
        do {
            _ = try Data(contentsOf: path)
            XCTFail("Expected a missing file")
        } catch {
            XCTAssertTrue(astroCanInitializeAtomicState(metadataDirectoryWasMissing: true, isFreshInstallation: true, readError: error))
            XCTAssertFalse(astroCanInitializeAtomicState(metadataDirectoryWasMissing: false, isFreshInstallation: true, readError: error))
            XCTAssertFalse(astroCanInitializeAtomicState(metadataDirectoryWasMissing: true, isFreshInstallation: false, readError: error))
        }
    }

    func testAccessErrorCannotInitializeOrReplaceExistingState() {
        let accessError = NSError(domain: NSCocoaErrorDomain, code: NSFileReadNoPermissionError)
        XCTAssertFalse(astroCanInitializeAtomicState(metadataDirectoryWasMissing: true, isFreshInstallation: true, readError: accessError))
        XCTAssertFalse(astroCanInitializeAtomicState(metadataDirectoryWasMissing: false, isFreshInstallation: false, readError: accessError))
    }
}
