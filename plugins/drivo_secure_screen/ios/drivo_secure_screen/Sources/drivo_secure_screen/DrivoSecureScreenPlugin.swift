import Flutter
import Foundation
import UIKit

/// Plugin bảo vệ màn hình nhạy cảm trên iOS:
/// - Gắn lớp phủ làm mờ (privacy blur overlay) khi ứng dụng vào App Switcher (`willResignActiveNotification`).
/// - Gỡ lớp phủ khi quay lại foreground (`didBecomeActiveNotification`).
/// - Gắn lớp phủ Dynamic Watermark (mã người dùng ẩn danh, mã màn hình, phiên & thời gian) chống rò rỉ khi chụp ảnh màn hình trên iOS.
/// - Lắng nghe `UIApplication.userDidTakeScreenshotNotification` và `UIScreen.capturedDidChangeNotification`
///   để phát sự kiện thời gian thực về Flutter qua `EventChannel`.
public class DrivoSecureScreenPlugin: NSObject, FlutterPlugin, SecureScreenHostApi, FlutterStreamHandler {
  public static let eventsChannelName = "vn.drivo.plugins/drivo_secure_screen/events"
  private static let privacyShieldTag = 948_271
  private static let dynamicWatermarkTag = 948_272

  private var secureModeEnabled = false
  private var activeWatermarkConfig: SecureScreenWatermarkConfig?
  private var eventsSink: FlutterEventSink?
  private weak var privacyShieldView: UIView?
  private weak var dynamicWatermarkView: UIView?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = DrivoSecureScreenPlugin()
    SecureScreenHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: instance)
    let eventChannel = FlutterEventChannel(
      name: eventsChannelName,
      binaryMessenger: registrar.messenger()
    )
    eventChannel.setStreamHandler(instance)
    instance.startObservingLifecycle()
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
  }

  public func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    eventsSink = events
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventsSink = nil
    return nil
  }

  func setSecureModeEnabled(enabled: Bool) throws {
    secureModeEnabled = enabled
    if !enabled {
      activeWatermarkConfig = nil
      removePrivacyShield()
      removeDynamicWatermark()
    } else if let config = activeWatermarkConfig {
      showDynamicWatermark(config: config)
    }
    emitEvent(type: "secureModeChanged")
  }

  func setDynamicWatermark(config: SecureScreenWatermarkConfig?) throws {
    activeWatermarkConfig = config
    if let config = config, secureModeEnabled {
      showDynamicWatermark(config: config)
    } else {
      removeDynamicWatermark()
    }
    emitEvent(type: "watermarkUpdated")
  }

  func isSecureModeEnabled() throws -> Bool {
    return secureModeEnabled
  }

  func isScreenCaptured() throws -> Bool {
    return detectScreenCaptured()
  }

  func getStatus() throws -> SecureScreenStatus {
    return SecureScreenStatus(
      isSecureModeEnabled: secureModeEnabled,
      isScreenCaptured: detectScreenCaptured(),
      platformMechanism:
        "iOS App Switcher Privacy Blur + Dynamic Watermark + userDidTakeScreenshotNotification",
      activeWatermarkText: formatWatermarkText(activeWatermarkConfig)
    )
  }

  private func formatWatermarkText(_ config: SecureScreenWatermarkConfig?) -> String? {
    guard let config = config else { return nil }
    return "\(config.userLabel) · \(config.screenCode) · \(config.sessionTag) · \(config.timestampIso)"
  }

  private func startObservingLifecycle() {
    let center = NotificationCenter.default
    center.addObserver(
      self,
      selector: #selector(handleWillResignActive),
      name: UIApplication.willResignActiveNotification,
      object: nil
    )
    center.addObserver(
      self,
      selector: #selector(handleDidBecomeActive),
      name: UIApplication.didBecomeActiveNotification,
      object: nil
    )
    center.addObserver(
      self,
      selector: #selector(handleScreenshotTaken),
      name: UIApplication.userDidTakeScreenshotNotification,
      object: nil
    )
    center.addObserver(
      self,
      selector: #selector(handleCapturedDidChange),
      name: UIScreen.capturedDidChangeNotification,
      object: nil
    )
  }

  @objc private func handleWillResignActive() {
    guard secureModeEnabled else { return }
    showPrivacyShield()
    emitEvent(type: "appSwitcherShieldShown")
  }

  @objc private func handleDidBecomeActive() {
    let hadShield = privacyShieldView != nil
    removePrivacyShield()
    if hadShield {
      emitEvent(type: "appSwitcherShieldHidden")
    }
  }

  @objc private func handleScreenshotTaken() {
    emitEvent(type: "screenshotTaken")
  }

  @objc private func handleCapturedDidChange() {
    let captured = detectScreenCaptured()
    emitEvent(type: captured ? "screenRecordingStarted" : "screenRecordingStopped")
  }

  private func activeWindow() -> UIWindow? {
    let windowScenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    for scene in windowScenes {
      if let keyWindow = scene.windows.first(where: { $0.isKeyWindow }) {
        return keyWindow
      }
    }
    return windowScenes.first?.windows.first
  }

  private func detectScreenCaptured() -> Bool {
    let windowScenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    if windowScenes.contains(where: { $0.screen.isCaptured }) {
      return true
    }
    return UIScreen.main.isCaptured
  }

  private func showDynamicWatermark(config: SecureScreenWatermarkConfig) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self, let window = self.activeWindow() else { return }
      self.dynamicWatermarkView?.removeFromSuperview()
      window.viewWithTag(Self.dynamicWatermarkTag)?.removeFromSuperview()

      let container = UIView(frame: window.bounds)
      container.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      container.isUserInteractionEnabled = false
      container.backgroundColor = .clear
      container.tag = Self.dynamicWatermarkTag

      let text = self.formatWatermarkText(config) ?? "Drivo Confidential"
      let clampedAlpha = CGFloat(min(max(config.opacity, 0.06), 0.35))
      let rows = 5
      let cols = 2
      let stepY = max(window.bounds.height / CGFloat(rows), 120)
      let stepX = max(window.bounds.width / CGFloat(cols), 180)

      for row in 0..<rows {
        for col in 0..<cols {
          let label = UILabel()
          label.text = text
          label.font = UIFont.monospacedSystemFont(ofSize: 11, weight: .semibold)
          label.textColor = UIColor.label.withAlphaComponent(clampedAlpha)
          label.numberOfLines = 1
          label.sizeToFit()
          label.center = CGPoint(
            x: (CGFloat(col) + 0.5) * stepX,
            y: (CGFloat(row) + 0.5) * stepY
          )
          label.transform = CGAffineTransform(rotationAngle: -.pi / 6)
          container.addSubview(label)
        }
      }

      window.addSubview(container)
      self.dynamicWatermarkView = container
    }
  }

  private func removeDynamicWatermark() {
    DispatchQueue.main.async { [weak self] in
      self?.dynamicWatermarkView?.removeFromSuperview()
      self?.dynamicWatermarkView = nil
      if let window = self?.activeWindow(),
        let existing = window.viewWithTag(Self.dynamicWatermarkTag)
      {
        existing.removeFromSuperview()
      }
    }
  }

  private func showPrivacyShield() {
    DispatchQueue.main.async { [weak self] in
      guard let self = self, let window = self.activeWindow() else { return }
      if window.viewWithTag(Self.privacyShieldTag) != nil { return }

      let blurEffect = UIBlurEffect(style: .systemUltraThinMaterialDark)
      let blurView = UIVisualEffectView(effect: blurEffect)
      blurView.frame = window.bounds
      blurView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      blurView.tag = Self.privacyShieldTag

      let shieldLabel = UILabel()
      if let watermarkSummary = self.formatWatermarkText(self.activeWatermarkConfig) {
        shieldLabel.text = "Drivo — Nội dung bảo mật\n\(watermarkSummary)"
        shieldLabel.numberOfLines = 2
        shieldLabel.textAlignment = .center
      } else {
        shieldLabel.text = "Drivo — Nội dung bảo mật"
      }
      shieldLabel.textColor = .white
      shieldLabel.font = UIFont.preferredFont(forTextStyle: .headline)
      shieldLabel.translatesAutoresizingMaskIntoConstraints = false
      blurView.contentView.addSubview(shieldLabel)
      NSLayoutConstraint.activate([
        shieldLabel.centerXAnchor.constraint(equalTo: blurView.contentView.centerXAnchor),
        shieldLabel.centerYAnchor.constraint(equalTo: blurView.contentView.centerYAnchor),
        shieldLabel.leadingAnchor.constraint(
          greaterThanOrEqualTo: blurView.contentView.leadingAnchor,
          constant: 20
        ),
        shieldLabel.trailingAnchor.constraint(
          lessThanOrEqualTo: blurView.contentView.trailingAnchor,
          constant: -20
        ),
      ])

      window.addSubview(blurView)
      self.privacyShieldView = blurView
    }
  }

  private func removePrivacyShield() {
    DispatchQueue.main.async { [weak self] in
      self?.privacyShieldView?.removeFromSuperview()
      self?.privacyShieldView = nil
      if let window = self?.activeWindow(),
        let existing = window.viewWithTag(Self.privacyShieldTag)
      {
        existing.removeFromSuperview()
      }
    }
  }

  private func emitEvent(type: String) {
    var payload: [String: Any] = [
      "type": type,
      "isScreenCaptured": detectScreenCaptured(),
      "isSecureModeEnabled": secureModeEnabled,
      "platform": "ios",
      "timestampEpochMs": Int64(Date().timeIntervalSince1970 * 1000.0),
    ]
    if let watermarkText = formatWatermarkText(activeWatermarkConfig) {
      payload["activeWatermarkText"] = watermarkText
    }
    DispatchQueue.main.async { [weak self] in
      self?.eventsSink?(payload)
    }
  }
}
