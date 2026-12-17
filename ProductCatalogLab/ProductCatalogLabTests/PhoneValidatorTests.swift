import XCTest
@testable import ProductCatalogLab

@MainActor
final class PhoneValidatorTests: XCTestCase {
    func testAcceptsInternationalRussianMobileNumber() {
        XCTAssertTrue(PhoneValidator.isValidRussianPhone("+7 (999) 123-45-67"))
    }

    func testAcceptsFederalRussianMobileNumber() {
        XCTAssertTrue(PhoneValidator.isValidRussianPhone("8 999 123 45 67"))
    }

    func testAcceptsTenDigitNationalNumber() {
        XCTAssertTrue(PhoneValidator.isValidRussianPhone("9991234567"))
    }

    func testAcceptsRussianLandlineNumber() {
        XCTAssertTrue(PhoneValidator.isValidRussianPhone("+7 (495) 123-45-67"))
    }

    func testRejectsForeignCountryCode() {
        XCTAssertFalse(PhoneValidator.isValidRussianPhone("+1 202 555 0143"))
        XCTAssertFalse(PhoneValidator.isValidRussianPhone("+8 999 123-45-67"))
    }

    func testRejectsTooShortNumber() {
        XCTAssertFalse(PhoneValidator.isValidRussianPhone("+7 999 123"))
    }

    func testRejectsLettersAndExtraSymbols() {
        XCTAssertFalse(PhoneValidator.isValidRussianPhone("+7 (999) CALL-NOW"))
        XCTAssertFalse(PhoneValidator.isValidRussianPhone("+7/999/123-45-67"))
    }

    func testRejectsEmptyValue() {
        XCTAssertFalse(PhoneValidator.isValidRussianPhone("  "))
    }
}
