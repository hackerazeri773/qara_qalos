import XCTest
@testable import ElnurKit

/// Abonelik kurallari: ses hicbir zaman susmaz, yalnizca hatirlatma okunur.
final class LicenseTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let hour: TimeInterval = 3600

    func testStatus() {
        typealias I = ElnurLicense.Info
        XCTAssertEqual(ElnurLicense.status(.locked, now: now), .ok, "kilit acilmadan once kisitlama yok")
        XCTAssertEqual(ElnurLicense.status(.missing, now: now), .inactive)
        XCTAssertEqual(ElnurLicense.status(I(active: false, expires: nil, willRenew: false), now: now), .inactive)
        XCTAssertEqual(ElnurLicense.status(I(active: true, expires: now + 100 * hour, willRenew: true), now: now), .ok)
        XCTAssertEqual(ElnurLicense.status(I(active: true, expires: now + 100 * hour, willRenew: false), now: now), .ok)
        XCTAssertEqual(ElnurLicense.status(I(active: true, expires: now + 20 * hour, willRenew: false), now: now), .endsSoon)
        XCTAssertEqual(ElnurLicense.status(I(active: true, expires: now + 20 * hour, willRenew: true), now: now), .ok)
        // Otomatik yenilenen abonelik, uygulama acilmadan bitis tarihini gecebilir.
        XCTAssertEqual(ElnurLicense.status(I(active: true, expires: now - 5 * 24 * hour, willRenew: true), now: now), .ok)
        XCTAssertEqual(ElnurLicense.status(I(active: true, expires: now - 40 * 24 * hour, willRenew: true), now: now), .inactive)
        XCTAssertEqual(ElnurLicense.status(I(active: true, expires: now - hour, willRenew: false), now: now), .inactive)
    }

    func testReminderGate() {
        let gate = ElnurReminderGate()
        XCTAssertFalse(gate.shouldRemind(.ok, now: now))
        XCTAssertTrue(gate.shouldRemind(.inactive, now: now))
        XCTAssertFalse(gate.shouldRemind(.inactive, now: now + 20))
        XCTAssertTrue(gate.shouldRemind(.inactive, now: now + 31))
        XCTAssertTrue(gate.shouldRemind(.endsSoon, now: now))
        XCTAssertFalse(gate.shouldRemind(.endsSoon, now: now + hour))
        XCTAssertTrue(gate.shouldRemind(.endsSoon, now: now + 7 * hour))
    }

    func testReminderText() {
        XCTAssertEqual(ElnurLicense.reminder(.inactive, language: "az-AZ"), "ElnurTTS abunəliyi aktiv deyil.")
        XCTAssertEqual(ElnurLicense.reminder(.inactive, language: "tr-TR"), "ElnurTTS aboneliği etkin değil.")
        XCTAssertNil(ElnurLicense.reminder(.ok, language: "ru-RU"))
    }
}
