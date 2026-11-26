import Foundation

func astroCanInitializeAtomicState(metadataDirectoryWasMissing: Bool, isFreshInstallation: Bool, readError: Error) -> Bool {
    let error = readError as NSError
    return metadataDirectoryWasMissing && isFreshInstallation && error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoSuchFileError
}
