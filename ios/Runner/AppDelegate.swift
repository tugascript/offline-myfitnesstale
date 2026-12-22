import BackgroundTasks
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
  private static let backupWorkerCallbackChannel =
    "myfitnesstale/backup_worker_callback"
  private static let maxImportBytes: Int64 = 100 * 1024 * 1024

  private var activeImportDelegate: ImportDocumentPickerDelegate?
  private var backupPlatformChannels: BackupPlatformChannels?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    BGTaskScheduler.shared.register(
      forTaskWithIdentifier: BackupPlatformChannels.scheduledBackupTaskId,
      using: nil
    ) { [weak self] task in
      guard let processingTask = task as? BGProcessingTask else {
        task.setTaskCompleted(success: false)
        return
      }
      self?.handleScheduledBackupTask(processingTask)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func handleScheduledBackupTask(_ task: BGProcessingTask) {
    // Fast native short-circuit before spinning up a headless FlutterEngine.
    if !BackupPlatformChannels.isScheduledBackupDueFromDefaults() {
      BackupPlatformChannels.rescheduleBackgroundTaskFromDefaultsIfEnabled {
        task.setTaskCompleted(success: true)
      }
      return
    }

    let lockOwner = NSObject()
    guard BackupExecutionLock.shared.tryAcquire(owner: lockOwner) else {
      BackupPlatformChannels.rescheduleBackgroundTaskFromDefaultsIfEnabled {
        task.setTaskCompleted(success: true)
      }
      return
    }

    var finished = false
    var bgEngine: FlutterEngine?
    var bgChannels: BackupPlatformChannels?

    let cleanup: (Bool, Bool) -> Void = { success, rescheduleFromDefaults in
      dispatchPrecondition(condition: .onQueue(.main))
      guard !finished else { return }
      finished = true
      let engineToDestroy = bgEngine
      let channelsToDispose = bgChannels
      bgEngine = nil
      bgChannels = nil

      channelsToDispose?.dispose()
      engineToDestroy?.destroyContext()
      BackupExecutionLock.shared.release(owner: lockOwner)
      if rescheduleFromDefaults {
        BackupPlatformChannels.rescheduleBackgroundTaskFromDefaultsIfEnabled {
          task.setTaskCompleted(success: success)
        }
      } else {
        task.setTaskCompleted(success: success)
      }
    }

    task.expirationHandler = {
      DispatchQueue.main.async { cleanup(false, true) }
    }

    DispatchQueue.main.async {
      guard !finished else { return }
      let engine = FlutterEngine(name: "scheduled_backup_engine", project: nil, allowHeadlessExecution: true)
      bgEngine = engine

      guard engine.run(
        withEntrypoint: "runScheduledBackupEntrypoint",
        libraryURI: "package:myfitnesstale/src/data/services/backup/backup_background_entrypoint.dart"
      ) else {
        cleanup(false, true)
        return
      }
      GeneratedPluginRegistrant.register(with: engine)

      let messenger = engine.binaryMessenger
      Self.registerBackupExclusionChannel(messenger: messenger)
      let channels = BackupPlatformChannels(presenterProvider: nil)
      channels.register(messenger: messenger)
      bgChannels = channels

      let callbackChannel = FlutterMethodChannel(
        name: Self.backupWorkerCallbackChannel,
        binaryMessenger: messenger
      )
      callbackChannel.setMethodCallHandler { call, result in
        if call.method == "complete" {
          let args = call.arguments as? [String: Any]
          let outcome = args?["outcome"] as? String ?? "failure"
          let didUpdateSchedule = bgChannels?.didUpdateSchedule ?? false
          result(nil)
          // Reschedule from UserDefaults if Dart did not update or cancel the
          // schedule itself (e.g., initialization failed before reaching the
          // coordinator, or coordinator rescheduling failed).
          cleanup(outcome == "success", !didUpdateSchedule)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }

  private static func registerBackupExclusionChannel(messenger: FlutterBinaryMessenger) {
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

      DispatchQueue.global(qos: .utility).async {
        var targetURL = URL(fileURLWithPath: path)
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        do {
          try targetURL.setResourceValues(resourceValues)
          DispatchQueue.main.async { result(nil) }
        } catch {
          DispatchQueue.main.async {
            result(
              FlutterError(
                code: "BACKUP_EXCLUSION_FAILED",
                message: error.localizedDescription,
                details: nil
              )
            )
          }
        }
      }
    }
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()

    Self.registerBackupExclusionChannel(messenger: messenger)
    self.backupPlatformChannels?.dispose()
    let channels = BackupPlatformChannels(presenterProvider: { Self.topViewController() })
    channels.register(messenger: messenger)
    self.backupPlatformChannels = channels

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
          forOpeningContentTypes: [UTType.json, UTType.data, UTType.database],
          asCopy: false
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
  private var didStartImport = false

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
    guard !didStartImport else {
      return
    }
    guard let sourceURL = urls.first else {
      finish(false)
      return
    }
    didStartImport = true

    let destinationURL = self.destinationURL
    let maxBytesForFormat: Int64 = sourceURL.lastPathComponent.lowercased().hasSuffix(".db")
      ? self.maxImportBytes
      : 50 * 1024 * 1024
    DispatchQueue.global(qos: .userInitiated).async { [self] in
      let accessed = sourceURL.startAccessingSecurityScopedResource()
      defer {
        if accessed {
          sourceURL.stopAccessingSecurityScopedResource()
        }
      }

      do {
        try BackupPlatformChannels.coordinateReading(at: sourceURL) { coordinatedURL in
          try BackupPlatformChannels.copyFileWithLimit(
            from: coordinatedURL,
            to: destinationURL,
            maxBytes: maxBytesForFormat
          )
        }
      } catch BackupChannelError.sizeLimitExceeded {
        try? FileManager.default.removeItem(at: destinationURL)
        finish(
          FlutterError(
            code: "IMPORT_FILE_TOO_LARGE",
            message: "Import file exceeds maximum supported size.",
            details: nil
          )
        )
        return
      } catch {
        try? FileManager.default.removeItem(at: destinationURL)
        finish(
          FlutterError(
            code: "PICK_IMPORT_FAILED",
            message: error.localizedDescription,
            details: nil
          )
        )
        return
      }

      let originalFileName = sourceURL.lastPathComponent
      finish(originalFileName.isEmpty ? destinationURL.lastPathComponent : originalFileName)
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    guard !didStartImport else { return }
    finish(false)
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    guard !didStartImport else { return }
    finish(false)
  }
}
