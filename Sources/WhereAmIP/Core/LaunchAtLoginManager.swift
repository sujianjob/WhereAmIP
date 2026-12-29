import Foundation
import ServiceManagement

/// 开机自启注册状态（映射自 macOS 13+ `SMAppService.Status`）
public enum LaunchAtLoginStatus: Equatable, Sendable {
    case notRegistered
    case enabled
    case requiresApproval
    case notFound
}

/// 抽象 `SMAppService.mainApp` 操作，便于单元测试覆盖各状态与异常分支
@MainActor
public protocol LaunchAtLoginServicing {
    var status: LaunchAtLoginStatus { get }
    func register() throws
    func unregister() throws
    func openSystemSettingsLoginItems()
}

/// 原生 macOS 13+ `SMAppService.mainApp` 实现
@MainActor
public struct MainAppLaunchAtLoginService: LaunchAtLoginServicing {
    public init() {}

    public var status: LaunchAtLoginStatus {
        switch SMAppService.mainApp.status {
        case .notRegistered:
            return .notRegistered
        case .enabled:
            return .enabled
        case .requiresApproval:
            return .requiresApproval
        case .notFound:
            return .notFound
        @unknown default:
            return .notFound
        }
    }

    public func register() throws {
        try SMAppService.mainApp.register()
    }

    public func unregister() throws {
        try SMAppService.mainApp.unregister()
    }

    public func openSystemSettingsLoginItems() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

/// 负责管理 macOS 登录时自动启动（直接读取系统 `SMAppService.mainApp` 实时状态）
@MainActor
public final class LaunchAtLoginManager {
    public static let shared = LaunchAtLoginManager()

    private let service: any LaunchAtLoginServicing
    private let isAppBundleProvider: @MainActor () -> Bool

    /// 最近一次注册或取消注册失败的错误描述（成功或用户跳转设置后清除）
    public private(set) var lastErrorMessage: String?

    public init(
        service: any LaunchAtLoginServicing = MainAppLaunchAtLoginService(),
        isAppBundleProvider: @escaping @MainActor () -> Bool = {
            Bundle.main.bundleURL.pathExtension.lowercased() == "app"
        }
    ) {
        self.service = service
        self.isAppBundleProvider = isAppBundleProvider
    }

    /// 当前是否以标准 `.app` 应用包形式运行（`SMAppService.mainApp` 要求必须有 App Bundle）
    public var isSupported: Bool {
        isAppBundleProvider()
    }

    /// 实时查询系统登录项状态
    public var status: LaunchAtLoginStatus {
        guard isSupported else { return .notFound }
        return service.status
    }

    /// 是否已启用开机自动启动
    public var isEnabled: Bool {
        status == .enabled
    }

    /// 是否需要在 macOS「系统设置 → 通用 → 登录项」中手动批准
    public var requiresApproval: Bool {
        status == .requiresApproval
    }

    /// 开启或关闭开机自动启动
    /// - Parameter enabled: `true` 注册为登录项，`false` 取消注册
    /// - Returns: 操作是否未抛出错误（若处于非 `.app` 环境或系统返回错误则返回 `false`）
    @discardableResult
    public func setEnabled(_ enabled: Bool) -> Bool {
        guard isSupported else {
            lastErrorMessage = "当前非 .app 应用包环境，无法注册登录项"
            return false
        }

        lastErrorMessage = nil
        do {
            if enabled {
                try service.register()
            } else {
                try service.unregister()
            }
            return true
        } catch {
            lastErrorMessage = error.localizedDescription
            return false
        }
    }

    /// 打开 macOS 系统设置的「登录项」面板，便于用户手动允许或管理登录项
    public func openSystemSettingsLoginItems() {
        lastErrorMessage = nil
        service.openSystemSettingsLoginItems()
    }

    /// 清除已记录的错误提示
    public func clearLastError() {
        lastErrorMessage = nil
    }
}
