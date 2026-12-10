import XCTest
@testable import GymTrackerDrafts

final class AdaptiveLayoutPolicyTests: XCTestCase {
    func testRegularWidthUsesAvailableSpaceAfterInsets() {
        XCTAssertFalse(AdaptiveLayoutPolicy.usesColumns(width: 559, regularWidth: true, accessibilitySize: false))
        XCTAssertTrue(AdaptiveLayoutPolicy.usesColumns(width: 560, regularWidth: true, accessibilitySize: false))
    }

    func testCompactAndAccessibilityStaySingleColumnEvenWithSpace() {
        XCTAssertFalse(AdaptiveLayoutPolicy.usesColumns(width: 900, regularWidth: false, accessibilitySize: false))
        XCTAssertFalse(AdaptiveLayoutPolicy.usesColumns(width: 900, regularWidth: true, accessibilitySize: true))
    }

    func testInvalidProposalsAndLargerEditorsStaySingleColumn() {
        XCTAssertFalse(AdaptiveLayoutPolicy.usesColumns(width: .infinity, regularWidth: true, accessibilitySize: false))
        XCTAssertFalse(AdaptiveLayoutPolicy.usesColumns(width: 580, regularWidth: true, accessibilitySize: false, minimumWidth: 600))
    }
}
