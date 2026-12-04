import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private static let storageBackupExclusionChannel =
    "myfitnesstale/storage_backup_exclusion"
  private static let fileExportChannel =
    "myfitnesstale/file_export"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()

    let backupExclusionChannel = FlutterMethodChannel(
      name: Self.storageBackupExclusionChannel,
      binaryMessenger: messenger
    )
    backupExclusionChannel.setMethodCallHandler { call, result in
      guard call.method == "excludeFromBackup" else {
        result(FlutterMethodNotImplemented)
        return
      }

      guard
        let args = call.arguments as? [String: Any],
        let path = args["path"] as? String,
        !path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      else {
        result(
          FlutterError(
            code: "INVALID_ARGS",
            message: "A non-empty filesystem path is required.",
            details: nil
          )
        )
        return
      }

      var targetURL = URL(fileURLWithPath: path)
      var resourceValues = URLResourceValues()
      resourceValues.isExcludedFromBackup = true
      do {
        try targetURL.setResourceValues(resourceValues)
        result(nil)
      } catch {
        result(
          FlutterError(
            code: "BACKUP_EXCLUSION_FAILED",
            message: error.localizedDescription,
            details: nil
          )
        )
      }
    }

    let exportChannel = FlutterMethodChannel(
      name: Self.fileExportChannel,
      binaryMessenger: messenger
    )
    exportChannel.setMethodCallHandler { call, result in
      guard call.method == "saveExportFile" else {
        result(FlutterMethodNotImplemented)
        return
      }

      guard
        let args = call.arguments as? [String: Any],
        let path = args["path"] as? String,
        !path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      else {
        result(
          FlutterError(
            code: "INVALID_ARGS",
            message: "A non-empty filesystem path is required.",
            details: nil
          )
        )
        return
      }

      let fileURL = URL(fileURLWithPath: path)
      guard FileManager.default.fileExists(atPath: fileURL.path) else {
        result(
          FlutterError(
            code: "FILE_NOT_FOUND",
            message: "Export file does not exist.",
            details: nil
          )
        )
        return
      }

      DispatchQueue.main.async {
        guard
          let presenter = Self.topViewController(),
          presenter.viewIfLoaded?.window != nil,
          !presenter.isBeingDismissed,
          presenter.presentedViewController == nil
        else {
          result(
            FlutterError(
              code: "NO_PRESENTER",
              message: "No active view controller available to present export sheet.",
              details: nil
            )
          )
          return
        }

        let completer = ExportResultCompleter(result: result)
        let activityController = UIActivityViewController(
          activityItems: [fileURL],
          applicationActivities: nil
        )
        if let popover = activityController.popoverPresentationController {
          popover.sourceView = presenter.view
          popover.sourceRect = CGRect(
            x: presenter.view.bounds.midX,
            y: presenter.view.bounds.midY,
            width: 0,
            height: 0
          )
          popover.permittedArrowDirections = []
        }
        activityController.completionWithItemsHandler = { [weak activityController] _, completed, _, activityError in
          activityController?.completionWithItemsHandler = nil
          if let activityError = activityError {
            completer.complete(
              FlutterError(
                code: "SAVE_EXPORT_FAILED",
                message: activityError.localizedDescription,
                details: nil
              )
            )
            return
          }
          completer.complete(completed)
        }

        presenter.present(activityController, animated: true) {
          if activityController.presentingViewController == nil && !completer.isCompleted {
            activityController.completionWithItemsHandler = nil
            completer.complete(
              FlutterError(
                code: "PRESENTATION_FAILED",
                message: "Export share sheet failed to present.",
                details: nil
              )
            )
          }
        }

        DispatchQueue.main.async {
          if activityController.presentingViewController == nil && !completer.isCompleted {
            activityController.completionWithItemsHandler = nil
            completer.complete(
              FlutterError(
                code: "PRESENTATION_FAILED",
                message: "Export share sheet failed to present.",
                details: nil
              )
            )
          }
        }
      }
    }
  }

  private static func topViewController() -> UIViewController? {
    let windowScenes = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
    let keyWindow =
      windowScenes
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }
      ?? windowScenes.first?.windows.first

    var current = keyWindow?.rootViewController
    while let presented = current?.presentedViewController {
      current = presented
    }
    return current
  }
}

private final class ExportResultCompleter {
  private let lock = NSLock()
  private var result: FlutterResult?

  init(result: @escaping FlutterResult) {
    self.result = result
  }

  var isCompleted: Bool {
    lock.lock()
    defer { lock.unlock() }
    return result == nil
  }

  func complete(_ value: Any?) {
    let callback: FlutterResult? = {
      lock.lock()
      defer { lock.unlock() }
      let current = result
      result = nil
      return current
    }()
    guard let callback else { return }
    if Thread.isMainThread {
      callback(value)
    } else {
      DispatchQueue.main.async {
        callback(value)
      }
    }
  }

  deinit {
    complete(false)
  }
}
