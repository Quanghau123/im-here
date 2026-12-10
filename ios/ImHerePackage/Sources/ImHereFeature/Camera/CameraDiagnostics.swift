import Foundation
import os

enum CameraDiagnostics {
    private static let logger = Logger(subsystem: "io.github.duong6003.imhere", category: "camera")

    static func log(_ event: String, error: (any Error)? = nil, level: OSLogType = .error) {
        var message = "[camera] \(event)"
        if let error = error as NSError? {
            message += " domain=\(error.domain) code=\(error.code) description=\(error.localizedDescription)"
            if let underlying = error.userInfo[NSUnderlyingErrorKey] as? NSError {
                message += " underlyingDomain=\(underlying.domain) underlyingCode=\(underlying.code)"
            }
        }
        logger.log(level: level, "\(message, privacy: .public)")
        print(message)
    }
}
