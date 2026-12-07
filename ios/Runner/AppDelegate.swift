import Flutter
import UIKit
import UniformTypeIdentifiers
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private static let storageBackupExclusionChannel =
    "myfitnesstale/storage_backup_exclusion"
  private static let fileExportChannel =
    "myfitnesstale/file_export"
  private static let fileImportChannel =
    "myfitnesstale/file_import"
  private static let maxImportBytes: Int64 = 50 * 1024 * 1024

  private var activeImportDelegate: ImportDocumentPickerDelegate?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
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
      }
    }

    let importChannel = FlutterMethodChannel(
      name: Self.fileImportChannel,
      binaryMessenger: messenger
    )
    importChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "pickImportFile" else {
        result(FlutterMethodNotImplemented)
        return
      }

      guard
        let args = call.arguments as? [String: Any],
        let destinationPath = args["destinationPath"] as? String,
        !destinationPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      else {
        result(
          FlutterError(
            code: "INVALID_ARGS",
            message: "A non-empty import destination path is required.",
            details: nil
          )
        )
        return
      }

      let destinationURL = URL(fileURLWithPath: destinationPath)
      let parentURL = destinationURL.deletingLastPathComponent()
      var isDirectory: ObjCBool = false
      guard
        FileManager.default.fileExists(atPath: parentURL.path, isDirectory: &isDirectory),
        isDirectory.boolValue
      else {
        result(
          FlutterError(
            code: "INVALID_ARGS",
            message: "Import destination directory does not exist.",
            details: nil
          )
        )
        return
      }

      DispatchQueue.main.async {
        guard let self = self else {
          result(
            FlutterError(
              code: "IMPORT_INTERRUPTED",
              message: "App delegate is unavailable.",
              details: nil
            )
          )
          return
        }

        if self.activeImportDelegate != nil {
          result(
            FlutterError(
              code: "IMPORT_IN_PROGRESS",
              message: "An import file picker is already active.",
              details: nil
            )
          )
          return
        }

        guard
          let presenter = Self.topViewController(),
          presenter.viewIfLoaded?.window != nil,
          !presenter.isBeingDismissed,
          presenter.presentedViewController == nil
        else {
          result(
            FlutterError(
              code: "NO_PRESENTER",
              message: "No active view controller available to present file picker.",
              details: nil
            )
          )
          return
        }

        let picker = UIDocumentPickerViewController(
          forOpeningContentTypes: [UTType.json, UTType.data],
          asCopy: true
        )
        picker.allowsMultipleSelection = false

        let completer = ExportResultCompleter(result: result)
        let delegate = ImportDocumentPickerDelegate(
          destinationURL: destinationURL,
          maxImportBytes: Self.maxImportBytes,
          completer: completer,
          onFinish: { [weak self] in
            self?.activeImportDelegate = nil
          }
        )
        self.activeImportDelegate = delegate
        picker.delegate = delegate
        picker.presentationController?.delegate = delegate

        presenter.present(picker, animated: true) { [weak self] in
          if picker.presentingViewController == nil && !completer.isCompleted {
            self?.activeImportDelegate = nil
            completer.complete(
              FlutterError(
                code: "PRESENTATION_FAILED",
                message: "Import file picker failed to present.",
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

private final class ImportDocumentPickerDelegate: NSObject,
  UIDocumentPickerDelegate,
  UIAdaptivePresentationControllerDelegate
{
  private let destinationURL: URL
  private let maxImportBytes: Int64
  private let completer: ExportResultCompleter
  private let onFinish: () -> Void

  init(
    destinationURL: URL,
    maxImportBytes: Int64,
    completer: ExportResultCompleter,
    onFinish: @escaping () -> Void
  ) {
    self.destinationURL = destinationURL
    self.maxImportBytes = maxImportBytes
    self.completer = completer
    self.onFinish = onFinish
  }

  private func finish(_ value: Any?) {
    if Thread.isMainThread {
      onFinish()
    } else {
      DispatchQueue.main.async { [onFinish] in
        onFinish()
      }
    }
    completer.complete(value)
  }

  func documentPicker(
    _ controller: UIDocumentPickerViewController,
    didPickDocumentsAt urls: [URL]
  ) {
    guard let sourceURL = urls.first else {
      finish(false)
      return
    }

    let destinationURL = self.destinationURL
    let maxImportBytes = self.maxImportBytes
    DispatchQueue.global(qos: .userInitiated).async { [self] in
      let accessed = sourceURL.startAccessingSecurityScopedResource()
      defer {
        if accessed {
          sourceURL.stopAccessingSecurityScopedResource()
        }
      }

      do {
        let attributes = try FileManager.default.attributesOfItem(atPath: sourceURL.path)
        if let fileSize = attributes[.size] as? NSNumber, fileSize.int64Value > maxImportBytes {
          finish(
            FlutterError(
              code: "PICK_IMPORT_FAILED",
              message: "Import file exceeds maximum supported size.",
              details: nil
            )
          )
          return
        }

        if FileManager.default.fileExists(atPath: destinationURL.path) {
          try FileManager.default.removeItem(at: destinationURL)
        }
        try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
        let originalFileName = sourceURL.lastPathComponent
        finish(originalFileName.isEmpty ? destinationURL.lastPathComponent : originalFileName)
      } catch {
        try? FileManager.default.removeItem(at: destinationURL)
        finish(
          FlutterError(
            code: "PICK_IMPORT_FAILED",
            message: error.localizedDescription,
            details: nil
          )
        )
      }
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finish(false)
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    finish(false)
  }
}
