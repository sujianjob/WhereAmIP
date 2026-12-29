import Foundation
import XCTest
@testable import WhereAmIP

private enum MockLaunchAtLoginError: LocalizedError {
    case registerFailed
    case unregisterFailed

    var errorDescription: String? {
        switch self {
        case .registerFailed:
            return "Operation not permitted"
        case .unregisterFailed:
            return "Failed to unregister login item"
        }
    }
}

@MainActor
private final class MockLaunchAtLoginService: LaunchAtLoginServicing {
    var status: LaunchAtLoginStatus
    var registerResultStatus: LaunchAtLoginStatus?
    var registerError: Error?
    var unregisterError: Error?

    private(set) var registerCallCount = 0
    private(set) var unregisterCallCount = 0
    private(set) var openSystemSettingsCallCount = 0

    init(status: LaunchAtLoginStatus = .notRegistered) {
        self.status = status
    }

    func register() throws {
        registerCallCount += 1
        if let registerError {
            throw registerError
        }
        status = registerResultStatus ?? .enabled
    }

    func unregister() throws {
        unregisterCallCount += 1
        if let unregisterError {
            throw unregisterError
        }
        status = .notRegistered
    }

    func openSystemSettingsLoginItems() {
        openSystemSettingsCallCount += 1
    }
}

final class LaunchAtLoginManagerTests: XCTestCase {
    @MainActor
    func testReflectsLiveStatusStates() {
        let service = MockLaunchAtLoginService(status: .notRegistered)
        let manager = LaunchAtLoginManager(service: service, isAppBundleProvider: { true })

        XCTAssertTrue(manager.isSupported)
        XCTAssertEqual(manager.status, .notRegistered)
        XCTAssertFalse(manager.isEnabled)
        XCTAssertFalse(manager.requiresApproval)

        service.status = .enabled
        XCTAssertEqual(manager.status, .enabled)
        XCTAssertTrue(manager.isEnabled)
        XCTAssertFalse(manager.requiresApproval)

        service.status = .requiresApproval
        XCTAssertEqual(manager.status, .requiresApproval)
        XCTAssertFalse(manager.isEnabled)
        XCTAssertTrue(manager.requiresApproval)

        service.status = .notFound
        XCTAssertEqual(manager.status, .notFound)
        XCTAssertFalse(manager.isEnabled)
        XCTAssertFalse(manager.requiresApproval)
    }

    @MainActor
    func testEnableAndDisableInvokeServiceRegisterAndUnregister() {
        let service = MockLaunchAtLoginService(status: .notRegistered)
        let manager = LaunchAtLoginManager(service: service, isAppBundleProvider: { true })

        let enabledResult = manager.setEnabled(true)
        XCTAssertTrue(enabledResult)
        XCTAssertEqual(service.registerCallCount, 1)
        XCTAssertEqual(service.unregisterCallCount, 0)
        XCTAssertTrue(manager.isEnabled)
        XCTAssertNil(manager.lastErrorMessage)

        let disabledResult = manager.setEnabled(false)
        XCTAssertTrue(disabledResult)
        XCTAssertEqual(service.registerCallCount, 1)
        XCTAssertEqual(service.unregisterCallCount, 1)
        XCTAssertFalse(manager.isEnabled)
        XCTAssertEqual(manager.status, .notRegistered)
        XCTAssertNil(manager.lastErrorMessage)
    }

    @MainActor
    func testRequiresApprovalStateAfterRegistration() {
        let service = MockLaunchAtLoginService(status: .notRegistered)
        service.registerResultStatus = .requiresApproval
        let manager = LaunchAtLoginManager(service: service, isAppBundleProvider: { true })

        let result = manager.setEnabled(true)
        XCTAssertTrue(result)
        XCTAssertEqual(service.registerCallCount, 1)
        XCTAssertFalse(manager.isEnabled)
        XCTAssertTrue(manager.requiresApproval)
        XCTAssertNil(manager.lastErrorMessage)
    }

    @MainActor
    func testRegisterAndUnregisterErrorsAreCaughtAndRecorded() {
        let service = MockLaunchAtLoginService(status: .notRegistered)
        service.registerError = MockLaunchAtLoginError.registerFailed
        let manager = LaunchAtLoginManager(service: service, isAppBundleProvider: { true })

        let enableResult = manager.setEnabled(true)
        XCTAssertFalse(enableResult)
        XCTAssertEqual(service.registerCallCount, 1)
        XCTAssertFalse(manager.isEnabled)
        XCTAssertEqual(manager.lastErrorMessage, "Operation not permitted")

        service.status = .enabled
        service.unregisterError = MockLaunchAtLoginError.unregisterFailed
        let disableResult = manager.setEnabled(false)
        XCTAssertFalse(disableResult)
        XCTAssertEqual(service.unregisterCallCount, 1)
        XCTAssertTrue(manager.isEnabled)
        XCTAssertEqual(manager.lastErrorMessage, "Failed to unregister login item")

        manager.openSystemSettingsLoginItems()
        XCTAssertEqual(service.openSystemSettingsCallCount, 1)
        XCTAssertNil(manager.lastErrorMessage)
    }

    @MainActor
    func testNonAppBundleGuardsRegistrationAndStatus() {
        let service = MockLaunchAtLoginService(status: .enabled)
        let manager = LaunchAtLoginManager(service: service, isAppBundleProvider: { false })

        XCTAssertFalse(manager.isSupported)
        XCTAssertEqual(manager.status, .notFound)
        XCTAssertFalse(manager.isEnabled)
        XCTAssertFalse(manager.requiresApproval)

        XCTAssertFalse(manager.setEnabled(true))
        XCTAssertFalse(manager.setEnabled(false))
        XCTAssertEqual(service.registerCallCount, 0)
        XCTAssertEqual(service.unregisterCallCount, 0)
        XCTAssertNotNil(manager.lastErrorMessage)
    }
}
