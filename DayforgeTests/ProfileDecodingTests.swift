import XCTest
@testable import Dayforge

/// A save written by another build must never make the whole file unreadable: the app used to throw on one
/// unknown theme, start empty, and lose the profile photo with everything else.
final class ProfileDecodingTests: XCTestCase {
    private func decode(_ json: String) throws -> Profile {
        try JSONDecoder().decode(Profile.self, from: Data(json.utf8))
    }

    func testUnknownThemeKeepsThePhotoAndTheRestOfTheProfile() throws {
        let photo = Data([1, 2, 3, 4]).base64EncodedString()
        let profile = try decode(#"{"name":"Sahil","theme":"hologram","avatarData":"\#(photo)"}"#)
        XCTAssertEqual(profile.theme, .moss)
        XCTAssertEqual(profile.avatarData, Data([1, 2, 3, 4]))
        XCTAssertEqual(profile.name, "Sahil")
    }

    func testUnknownThemeFallsBackToTheDefault() throws {
        XCTAssertEqual(try decode(#"{"theme":"does-not-exist"}"#).theme, .moss)
    }

    func testUnknownCardsAreDroppedAndTheRestKeepTheirOrder() throws {
        let profile = try decode(#"{"hiddenSections":["news","gone"],"sectionOrder":["news","gone","pulse"]}"#)
        XCTAssertEqual(profile.hiddenSections, [.news])
        XCTAssertEqual(Array(profile.orderedSections.prefix(2)), [.news, .pulse])
    }

    func testANewCardSlotsInAfterTheOneBeforeItNotAtTheBottom() throws {
        // A save from before the streak card existed: the streak card belongs right after the pulse card.
        let profile = try decode(#"{"sectionOrder":["pulse","partner","shortcuts","habits","alarm","spending","brain","news"]}"#)
        XCTAssertEqual(profile.orderedSections.prefix(3), [.pulse, .streak, .partner])
        XCTAssertEqual(profile.orderedSections.count, TodaySection.allCases.count)
    }

    func testAWrongTypedFieldOnlyLosesThatField() throws {
        let profile = try decode(#"{"name":"Sahil","theme":5,"avatarData":"%%%"}"#)
        XCTAssertEqual(profile.name, "Sahil")
        XCTAssertEqual(profile.theme, .moss)
        XCTAssertNil(profile.avatarData)
    }

    func testAnEmptyProfileIsTheDefaultProfile() throws {
        XCTAssertEqual(try decode("{}"), Profile())
    }
}
