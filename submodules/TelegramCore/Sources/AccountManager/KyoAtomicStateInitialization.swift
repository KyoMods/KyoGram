import Foundation

func kyoCanInitializeAtomicState(readError: Error) -> Bool {
    let error = readError as NSError
    return error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoSuchFileError
}
