import Foundation
import Testing
@testable import ImHereFeature

@Suite("Back camera badge")
struct CameraBadgeTests {
    @Test(arguments: try CameraBadgeFixture.load())
    fileprivate func backCameraBadgeMatchesSharedRule(_ fixture: CameraBadgeFixture) {
        #expect(fixture.checkIn.isBackCameraOnly == fixture.showsBackCameraBadge)
    }
}

private struct CameraBadgeFixture: Decodable, Sendable, CustomTestStringConvertible {
    let id: String
    let checkIn: CheckIn
    let showsBackCameraBadge: Bool

    var testDescription: String { id }

    static func load() throws -> [Self] {
        struct Document: Decodable { let cameraBadgeCases: [CameraBadgeFixture] }
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let file = root.appending(path: "shared/test-cases.json")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let cases = try decoder.decode(Document.self, from: Data(contentsOf: file)).cameraBadgeCases
        try #require(!cases.isEmpty)
        return cases
    }
}
