import BackgroundTasks
import Flutter
import Foundation
import UIKit
import UniformTypeIdentifiers

final class BackupExecutionLock {
  static let shared = BackupExecutionLock()
  private let lock = NSLock()
  private var isLocked = false

  private init() {}

  func tryAcquire() -> Bool {
    lock.lock()
    defer { lock.unlock() }
    if isLocked {
      return false
    }
    isLocked = true
    return true
  }

  func release() {
    lock.lock()
    isLocked = false
    lock.unlock()
  }
}

final class BackupPlatformChannels {
  static let executionLockChannel = "myfitnesstale/backup_execution_lock"
  static let iCloudBackupChannel = "myfitnesstale/icloud_backup"
  static let localFolderChannel = "myfitnesstale/local_folder_backup"
  static let backupSchedulerChannel = "myfitnesstale/backup_scheduler"
  static let maxDownloadBytes: Int64 = 50 * 1024 * 1024

  private static let scheduleEnabledKey = "mft_backup_schedule_enabled"
  private static let scheduleIntervalKey = "mft_backup_schedule_interval_s"
  private static let scheduleNetworkKey = "mft_backup_schedule_requires_network"

  static var scheduledBackupTaskId: String {
    let bundleId = Bundle.main.bundleIdentifier ?? "com.example.myfitnesstale"
    return "\(bundleId).scheduled_backup"
  }

  private let presenterProvider: (() -> UIViewController?)?
  private var activeFolderPickerDelegate: FolderPickerDelegate?

  init(presenterProvider: (() -> UIViewController?)?) {
    self.presenterProvider = presenterProvider
  }

  func register(messenger: FlutterBinaryMessenger) {
    let lockChannel = FlutterMethodChannel(
      name: Self.executionLockChannel,
      binaryMessenger: messenger
    )
    lockChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "tryAcquire":
        result(BackupExecutionLock.shared.tryAcquire())
      case "release":
        BackupExecutionLock.shared.release()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    let iCloudChannel = FlutterMethodChannel(
      name: Self.iCloudBackupChannel,
      binaryMessenger: messenger
    )
    iCloudChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleICloudCall(call, result: result)
    }

    let localFolder = FlutterMethodChannel(
      name: Self.localFolderChannel,
      binaryMessenger: messenger
    )
    localFolder.setMethodCallHandler { [weak self] call, result in
      self?.handleLocalFolderCall(call, result: result)
    }

    let schedulerChannel = FlutterMethodChannel(
      name: Self.backupSchedulerChannel,
      binaryMessenger: messenger
    )
    schedulerChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleSchedulerCall(call, result: result)
    }
  }

  static func registerBackgroundTaskRequest(earliestBeginSeconds: TimeInterval, requiresNetwork: Bool) {
    let request = BGProcessingTaskRequest(identifier: scheduledBackupTaskId)
    request.requiresNetworkConnectivity = requiresNetwork
    request.requiresExternalPower = false
    request.earliestBeginDate = Date(timeIntervalSinceNow: max(60, earliestBeginSeconds))
    try? BGTaskScheduler.shared.submit(request)
  }

  static func rescheduleBackgroundTaskFromDefaultsIfEnabled() {
    let defaults = UserDefaults.standard
    guard defaults.bool(forKey: scheduleEnabledKey) else { return }
    let interval = defaults.double(forKey: scheduleIntervalKey)
    let requiresNetwork = defaults.object(forKey: scheduleNetworkKey) as? Bool ?? true
    registerBackgroundTaskRequest(
      earliestBeginSeconds: interval > 0 ? interval : 86400,
      requiresNetwork: requiresNetwork
    )
  }

  // MARK: - Filename & Path Validation

  static func isSafeManagedBackupFileName(_ name: String) -> Bool {
    guard !name.isEmpty,
          !name.contains("/"),
          !name.contains("\\"),
          !name.contains(".."),
          name == (name as NSString).lastPathComponent
    else {
      return false
    }
    return name.hasPrefix("my_fitness_tale_backup_") &&
      (name.hasSuffix(".emftbackup") || name.hasSuffix(".umftbackup"))
  }

  private static func safeChildURL(in baseDir: URL, fileName: String) -> URL? {
    guard isSafeManagedBackupFileName(fileName) else { return nil }
    let candidate = baseDir.appendingPathComponent(fileName, isDirectory: false)
    guard candidate.standardizedFileURL.deletingLastPathComponent() == baseDir.standardizedFileURL else {
      return nil
    }
    return candidate
  }

  private static func completeOnMain(_ result: @escaping FlutterResult, _ value: Any?) {
    if Thread.isMainThread {
      result(value)
    } else {
      DispatchQueue.main.async {
        result(value)
      }
    }
  }

  private static func coordinatedCopyReplacing(from sourceURL: URL, to destinationURL: URL) throws -> Int64 {
    var coordinatorError: NSError?
    var writeError: Error?
    let coordinator = NSFileCoordinator()
    coordinator.coordinate(writingItemAt: destinationURL, options: .forReplacing, error: &coordinatorError) { coordinatedURL in
      do {
        if FileManager.default.fileExists(atPath: coordinatedURL.path) {
          try FileManager.default.removeItem(at: coordinatedURL)
        }
        try FileManager.default.copyItem(at: sourceURL, to: coordinatedURL)
      } catch {
        writeError = error
      }
    }
    if let error = writeError ?? coordinatorError {
      throw error
    }
    let attrs = try? FileManager.default.attributesOfItem(atPath: sourceURL.path)
    return (attrs?[.size] as? NSNumber)?.int64Value ?? 0
  }

  private static func coordinatedDelete(at targetURL: URL) {
    var coordinatorError: NSError?
    NSFileCoordinator().coordinate(writingItemAt: targetURL, options: .forDeleting, error: &coordinatorError) { coordinatedURL in
      try? FileManager.default.removeItem(at: coordinatedURL)
    }
  }

  // MARK: - iCloud Drive

  private static func backupsDirectoryURL() -> URL? {
    guard
      FileManager.default.ubiquityIdentityToken != nil,
      let containerURL = FileManager.default.url(forUbiquityContainerIdentifier: nil)
    else {
      return nil
    }
    return containerURL
      .appendingPathComponent("Documents", isDirectory: true)
      .appendingPathComponent("Backups", isDirectory: true)
  }

  private static func normalizeICloudPlaceholderName(_ rawName: String) -> String {
    if rawName.hasPrefix("."), rawName.hasSuffix(".icloud") {
      let withoutPrefix = String(rawName.dropFirst())
      return String(withoutPrefix.dropLast(".icloud".count))
    }
    return rawName
  }

  private static func makeBackupEntry(
    fileName: String,
    sizeBytes: Int64,
    modifiedDate: Date,
    isDownloaded: Bool
  ) -> [String: Any] {
    [
      "id": fileName,
      "fileName": fileName,
      "sizeBytes": sizeBytes,
      "modifiedAtMs": Int64(modifiedDate.timeIntervalSince1970 * 1000.0),
      "isDownloaded": isDownloaded,
    ]
  }

  private func handleICloudCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isAvailable":
      DispatchQueue.global(qos: .userInitiated).async {
        Self.completeOnMain(result, Self.backupsDirectoryURL() != nil)
      }
    case "uploadFile":
      uploadICloudFile(call, result: result)
    case "listFiles":
      let args = call.arguments as? [String: Any]
      let includeDiscovery = args?["includeCloudDiscovery"] as? Bool ?? true
      listICloudBackupFiles(includeCloudDiscovery: includeDiscovery, result: result)
    case "downloadFile":
      guard
        let args = call.arguments as? [String: Any],
        let remoteId = args["remoteId"] as? String,
        let destinationPath = args["destinationPath"] as? String,
        !remoteId.isEmpty,
        !destinationPath.isEmpty
      else {
        result(FlutterError(code: "INVALID_ARGS", message: "remoteId and destinationPath are required.", details: nil))
        return
      }
      downloadICloudFile(remoteId: remoteId, destinationPath: destinationPath, result: result)
    case "deleteFile":
      deleteICloudFile(call, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func uploadICloudFile(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard
      let args = call.arguments as? [String: Any],
      let sourcePath = args["sourcePath"] as? String,
      let fileName = args["fileName"] as? String,
      !sourcePath.isEmpty,
      Self.isSafeManagedBackupFileName(fileName)
    else {
      result(FlutterError(code: "INVALID_ARGS", message: "Valid sourcePath and fileName are required.", details: nil))
      return
    }
    DispatchQueue.global(qos: .userInitiated).async {
      guard let backupsDir = Self.backupsDirectoryURL() else {
        Self.completeOnMain(result, FlutterError(code: "ICLOUD_UNAVAILABLE", message: "iCloud Drive is unavailable on this device.", details: nil))
        return
      }
      let sourceURL = URL(fileURLWithPath: sourcePath)
      guard FileManager.default.fileExists(atPath: sourceURL.path) else {
        Self.completeOnMain(result, FlutterError(code: "FILE_NOT_FOUND", message: "Source backup file not found.", details: nil))
        return
      }
      guard let destinationURL = Self.safeChildURL(in: backupsDir, fileName: fileName) else {
        Self.completeOnMain(result, FlutterError(code: "INVALID_ARGS", message: "Invalid backup filename.", details: nil))
        return
      }
      do {
        try FileManager.default.createDirectory(at: backupsDir, withIntermediateDirectories: true)
        let sizeBytes = try Self.coordinatedCopyReplacing(from: sourceURL, to: destinationURL)
        Self.completeOnMain(result, ["id": fileName, "sizeBytes": sizeBytes])
      } catch {
        Self.completeOnMain(result, FlutterError(code: "ICLOUD_UPLOAD_FAILED", message: error.localizedDescription, details: nil))
      }
    }
  }

  private func deleteICloudFile(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard
      let args = call.arguments as? [String: Any],
      let remoteId = args["remoteId"] as? String,
      Self.isSafeManagedBackupFileName(remoteId)
    else {
      result(nil)
      return
    }
    DispatchQueue.global(qos: .userInitiated).async {
      guard let backupsDir = Self.backupsDirectoryURL(),
            let targetURL = Self.safeChildURL(in: backupsDir, fileName: remoteId)
      else {
        Self.completeOnMain(result, nil)
        return
      }
      let placeholderURL = backupsDir.appendingPathComponent(".\(remoteId).icloud", isDirectory: false)
      if FileManager.default.fileExists(atPath: targetURL.path) {
        Self.coordinatedDelete(at: targetURL)
      } else if FileManager.default.fileExists(atPath: placeholderURL.path) {
        Self.coordinatedDelete(at: placeholderURL)
      }
      Self.completeOnMain(result, nil)
    }
  }

  private func listICloudBackupFiles(
    includeCloudDiscovery: Bool,
    result: @escaping FlutterResult
  ) {
    DispatchQueue.global(qos: .userInitiated).async {
      guard let backupsDir = Self.backupsDirectoryURL() else {
        Self.completeOnMain(result, FlutterError(code: "ICLOUD_UNAVAILABLE", message: "iCloud Drive is unavailable on this device.", details: nil))
        return
      }
      try? FileManager.default.createDirectory(at: backupsDir, withIntermediateDirectories: true)

      var entriesByName: [String: [String: Any]] = [:]
      if let urls = try? FileManager.default.contentsOfDirectory(
        at: backupsDir,
        includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey, .ubiquitousItemDownloadingStatusKey],
        options: []
      ) {
        for url in urls {
          let rawName = url.lastPathComponent
          let normalized = Self.normalizeICloudPlaceholderName(rawName)
          guard Self.isSafeManagedBackupFileName(normalized) else { continue }
          let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey, .ubiquitousItemDownloadingStatusKey])
          let isDownloaded = !rawName.hasSuffix(".icloud") &&
            (values?.ubiquitousItemDownloadingStatus == nil ||
             values?.ubiquitousItemDownloadingStatus == URLUbiquitousItemDownloadingStatus.current)
          entriesByName[normalized] = Self.makeBackupEntry(
            fileName: normalized,
            sizeBytes: Int64(values?.fileSize ?? 0),
            modifiedDate: values?.contentModificationDate ?? Date(),
            isDownloaded: isDownloaded
          )
        }
      }

      if !includeCloudDiscovery {
        let sorted = Self.sortBackupEntries(entriesByName.values)
        Self.completeOnMain(result, sorted)
        return
      }

      let expectedBackupsDir = backupsDir.standardizedFileURL
      DispatchQueue.main.async {
        let query = NSMetadataQuery()
        query.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope]
        query.predicate = NSPredicate(format: "%K LIKE 'my_fitness_tale_backup_*'", NSMetadataItemFSNameKey)

        var observer: NSObjectProtocol?
        var timeoutWorkItem: DispatchWorkItem?
        var completed = false

        let finishQuery: () -> Void = {
          guard !completed else { return }
          completed = true
          timeoutWorkItem?.cancel()
          if let observer {
            NotificationCenter.default.removeObserver(observer)
          }
          query.disableUpdates()
          query.stop()
          for item in query.results {
            guard let metadataItem = item as? NSMetadataItem else { continue }
            guard let itemURL = metadataItem.value(forAttribute: NSMetadataItemURLKey) as? URL,
                  itemURL.deletingLastPathComponent().standardizedFileURL == expectedBackupsDir
            else {
              continue
            }
            guard let rawName = metadataItem.value(forAttribute: NSMetadataItemFSNameKey) as? String else { continue }
            let normalized = Self.normalizeICloudPlaceholderName(rawName)
            guard Self.isSafeManagedBackupFileName(normalized) else { continue }
            let sizeBytes = (metadataItem.value(forAttribute: NSMetadataItemFSSizeKey) as? NSNumber)?.int64Value ?? 0
            let modDate = (metadataItem.value(forAttribute: NSMetadataItemFSContentChangeDateKey) as? Date) ?? Date()
            let status = metadataItem.value(forAttribute: NSMetadataUbiquitousItemDownloadingStatusKey) as? String
            let isDownloaded = status == nil || status == NSMetadataUbiquitousItemDownloadingStatusCurrent
            entriesByName[normalized] = Self.makeBackupEntry(
              fileName: normalized,
              sizeBytes: sizeBytes,
              modifiedDate: modDate,
              isDownloaded: isDownloaded
            )
          }
          let snapshot = Array(entriesByName.values)
          DispatchQueue.global(qos: .userInitiated).async {
            let sorted = Self.sortBackupEntries(snapshot)
            Self.completeOnMain(result, sorted)
          }
        }

        observer = NotificationCenter.default.addObserver(
          forName: .NSMetadataQueryDidFinishGathering,
          object: query,
          queue: .main
        ) { _ in
          finishQuery()
        }

        let workItem = DispatchWorkItem { finishQuery() }
        timeoutWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0, execute: workItem)
        if !query.start() {
          finishQuery()
        }
      }
    }
  }

  private static func sortBackupEntries<S: Sequence>(_ entries: S) -> [[String: Any]] where S.Element == [String: Any] {
    entries.sorted {
      let aTime = ($0["modifiedAtMs"] as? Int64) ?? 0
      let bTime = ($1["modifiedAtMs"] as? Int64) ?? 0
      if aTime != bTime { return aTime > bTime }
      let aName = ($0["fileName"] as? String) ?? ""
      let bName = ($1["fileName"] as? String) ?? ""
      return aName > bName
    }
  }

  private func downloadICloudFile(
    remoteId: String,
    destinationPath: String,
    result: @escaping FlutterResult
  ) {
    guard Self.isSafeManagedBackupFileName(remoteId) else {
      result(FlutterError(code: "INVALID_ARGS", message: "Invalid backup filename.", details: nil))
      return
    }
    DispatchQueue.global(qos: .userInitiated).async {
      guard let backupsDir = Self.backupsDirectoryURL(),
            let sourceURL = Self.safeChildURL(in: backupsDir, fileName: remoteId)
      else {
        Self.completeOnMain(result, FlutterError(code: "ICLOUD_UNAVAILABLE", message: "iCloud Drive is unavailable.", details: nil))
        return
      }
      let destinationURL = URL(fileURLWithPath: destinationPath)
      try? FileManager.default.startDownloadingUbiquitousItem(at: sourceURL)
      self.awaitDownloadAndCopy(
        sourceURL: sourceURL,
        destinationURL: destinationURL,
        deadline: Date().addingTimeInterval(30.0),
        backoffSeconds: 0.25,
        result: result
      )
    }
  }

  private func awaitDownloadAndCopy(
    sourceURL: URL,
    destinationURL: URL,
    deadline: Date,
    backoffSeconds: TimeInterval,
    result: @escaping FlutterResult
  ) {
    var mutableSourceURL = sourceURL
    mutableSourceURL.removeAllCachedResourceValues()
    let values = try? mutableSourceURL.resourceValues(
      forKeys: [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemDownloadingErrorKey]
    )
    if let downloadError = values?.ubiquitousItemDownloadingError {
      Self.completeOnMain(
        result,
        FlutterError(code: "ICLOUD_DOWNLOAD_FAILED", message: downloadError.localizedDescription, details: nil)
      )
      return
    }

    let isReady =
      values?.ubiquitousItemDownloadingStatus == .current ||
      (values?.ubiquitousItemDownloadingStatus == nil && FileManager.default.fileExists(atPath: mutableSourceURL.path))

    if isReady {
      var coordinatorError: NSError?
      var copyError: Error?
      NSFileCoordinator().coordinate(readingItemAt: mutableSourceURL, options: [], error: &coordinatorError) { coordinatedURL in
        do {
          try Self.copyFileWithLimit(from: coordinatedURL, to: destinationURL, maxBytes: Self.maxDownloadBytes)
        } catch {
          copyError = error
        }
      }
      if let error = copyError ?? coordinatorError {
        try? FileManager.default.removeItem(at: destinationURL)
        let code = error is BackupDownloadSizeLimitError ? "IMPORT_FILE_TOO_LARGE" : "ICLOUD_DOWNLOAD_FAILED"
        Self.completeOnMain(result, FlutterError(code: code, message: error.localizedDescription, details: nil))
        return
      }
      Self.completeOnMain(result, true)
      return
    }

    if Date() >= deadline {
      Self.completeOnMain(
        result,
        FlutterError(code: "ICLOUD_DOWNLOAD_FAILED", message: "Timed out waiting for iCloud download.", details: nil)
      )
      return
    }

    let nextDelay = min(backoffSeconds, max(0.05, deadline.timeIntervalSinceNow))
    DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + nextDelay) { [weak self] in
      self?.awaitDownloadAndCopy(
        sourceURL: mutableSourceURL,
        destinationURL: destinationURL,
        deadline: deadline,
        backoffSeconds: min(backoffSeconds * 2.0, 2.0),
        result: result
      )
    }
  }

  // MARK: - Local Folder (Security-Scoped Bookmarks)

  private static func withSecurityScopedFolder<T>(
    bookmarkBase64: String,
    _ body: (URL) throws -> T
  ) throws -> T {
    guard let bookmarkData = Data(base64Encoded: bookmarkBase64) else {
      throw LocalFolderAccessError()
    }
    var isStale = false
    guard let folderURL = try? URL(
      resolvingBookmarkData: bookmarkData,
      options: [],
      relativeTo: nil,
      bookmarkDataIsStale: &isStale
    ) else {
      throw LocalFolderAccessError()
    }
    let accessed = folderURL.startAccessingSecurityScopedResource()
    defer { if accessed { folderURL.stopAccessingSecurityScopedResource() } }
    return try body(folderURL)
  }

  private func handleLocalFolderCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "pickFolder":
      pickLocalFolder(result: result)
    case "isFolderAccessible":
      checkLocalFolderAccessible(call, result: result)
    case "writeFile":
      writeLocalFolderFile(call, result: result)
    case "listFiles":
      listLocalFolderFiles(call, result: result)
    case "deleteFile":
      deleteLocalFolderFile(call, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func pickLocalFolder(result: @escaping FlutterResult) {
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      if self.activeFolderPickerDelegate != nil {
        result(FlutterError(code: "PICK_IN_PROGRESS", message: "A folder picker is already active.", details: nil))
        return
      }
      guard
        let presenter = self.presenterProvider?(),
        presenter.viewIfLoaded?.window != nil,
        !presenter.isBeingDismissed,
        presenter.presentedViewController == nil
      else {
        result(FlutterError(code: "NO_PRESENTER", message: "No active view controller available to pick a folder.", details: nil))
        return
      }

      let picker = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.folder], asCopy: false)
      picker.allowsMultipleSelection = false
      let delegate = FolderPickerDelegate(result: result) { [weak self] in
        self?.activeFolderPickerDelegate = nil
      }
      self.activeFolderPickerDelegate = delegate
      picker.delegate = delegate
      picker.presentationController?.delegate = delegate
      presenter.present(picker, animated: true) { [weak self] in
        if picker.presentingViewController == nil {
          self?.activeFolderPickerDelegate = nil
          delegate.failPresentation()
        }
      }
    }
  }

  private func checkLocalFolderAccessible(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard
      let args = call.arguments as? [String: Any],
      let bookmarkBase64 = args["bookmark"] as? String
    else {
      result(false)
      return
    }
    DispatchQueue.global(qos: .userInitiated).async {
      let accessible = (try? Self.withSecurityScopedFolder(bookmarkBase64: bookmarkBase64) { url in
        FileManager.default.isWritableFile(atPath: url.path)
      }) ?? false
      Self.completeOnMain(result, accessible)
    }
  }

  private func writeLocalFolderFile(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard
      let args = call.arguments as? [String: Any],
      let bookmarkBase64 = args["bookmark"] as? String,
      let sourcePath = args["sourcePath"] as? String,
      let fileName = args["fileName"] as? String,
      !sourcePath.isEmpty,
      Self.isSafeManagedBackupFileName(fileName)
    else {
      result(FlutterError(code: "INVALID_ARGS", message: "Valid bookmark, sourcePath, and fileName are required.", details: nil))
      return
    }
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        let sizeBytes = try Self.withSecurityScopedFolder(bookmarkBase64: bookmarkBase64) { folderURL in
          guard let destURL = Self.safeChildURL(in: folderURL, fileName: fileName) else {
            throw LocalFolderInvalidNameError()
          }
          let sourceURL = URL(fileURLWithPath: sourcePath)
          return try Self.coordinatedCopyReplacing(from: sourceURL, to: destURL)
        }
        Self.completeOnMain(result, ["id": fileName, "sizeBytes": sizeBytes])
      } catch is LocalFolderAccessError {
        Self.completeOnMain(result, FlutterError(code: "FOLDER_ACCESS_LOST", message: "Selected folder access expired.", details: nil))
      } catch is LocalFolderInvalidNameError {
        Self.completeOnMain(result, FlutterError(code: "INVALID_ARGS", message: "Invalid backup filename.", details: nil))
      } catch {
        let nsErr = error as NSError
        let isPermError = nsErr.domain == NSCocoaErrorDomain &&
          (nsErr.code == NSFileWriteNoPermissionError || nsErr.code == NSFileReadNoPermissionError)
        let code = isPermError ? "FOLDER_ACCESS_LOST" : "WRITE_FAILED"
        Self.completeOnMain(result, FlutterError(code: code, message: error.localizedDescription, details: nil))
      }
    }
  }

  private func listLocalFolderFiles(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard
      let args = call.arguments as? [String: Any],
      let bookmarkBase64 = args["bookmark"] as? String
    else {
      result(FlutterError(code: "FOLDER_ACCESS_LOST", message: "Missing folder bookmark.", details: nil))
      return
    }
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        let items: [[String: Any]] = try Self.withSecurityScopedFolder(bookmarkBase64: bookmarkBase64) { folderURL in
          let urls = try FileManager.default.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
            options: []
          )
          let mapped: [[String: Any]] = urls.compactMap { url in
            let name = url.lastPathComponent
            guard Self.isSafeManagedBackupFileName(name) else { return nil }
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            return Self.makeBackupEntry(
              fileName: name,
              sizeBytes: Int64(values?.fileSize ?? 0),
              modifiedDate: values?.contentModificationDate ?? Date(),
              isDownloaded: true
            )
          }
          return Self.sortBackupEntries(mapped)
        }
        Self.completeOnMain(result, items)
      } catch {
        Self.completeOnMain(result, FlutterError(code: "FOLDER_ACCESS_LOST", message: "Selected backup folder is no longer accessible.", details: nil))
      }
    }
  }

  private func deleteLocalFolderFile(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard
      let args = call.arguments as? [String: Any],
      let bookmarkBase64 = args["bookmark"] as? String,
      let fileName = args["fileName"] as? String,
      Self.isSafeManagedBackupFileName(fileName)
    else {
      result(nil)
      return
    }
    DispatchQueue.global(qos: .userInitiated).async {
      try? Self.withSecurityScopedFolder(bookmarkBase64: bookmarkBase64) { folderURL in
        guard let targetURL = Self.safeChildURL(in: folderURL, fileName: fileName) else { return }
        Self.coordinatedDelete(at: targetURL)
      }
      Self.completeOnMain(result, nil)
    }
  }

  // MARK: - Scheduler

  private func handleSchedulerCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let defaults = UserDefaults.standard
    switch call.method {
    case "syncSchedule":
      let args = call.arguments as? [String: Any]
      let enabled = args?["enabled"] as? Bool ?? false
      defaults.set(enabled, forKey: Self.scheduleEnabledKey)
      if !enabled {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.scheduledBackupTaskId)
        result(nil)
        return
      }
      let earliestSeconds = Double(args?["earliestBeginSeconds"] as? Int ?? 86400)
      let requiresNetwork = args?["requiresNetwork"] as? Bool ?? true
      defaults.set(earliestSeconds, forKey: Self.scheduleIntervalKey)
      defaults.set(requiresNetwork, forKey: Self.scheduleNetworkKey)
      Self.registerBackgroundTaskRequest(
        earliestBeginSeconds: earliestSeconds,
        requiresNetwork: requiresNetwork
      )
      result(nil)

    case "cancelSchedule":
      defaults.set(false, forKey: Self.scheduleEnabledKey)
      BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.scheduledBackupTaskId)
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  static func copyFileWithLimit(from sourceURL: URL, to destinationURL: URL, maxBytes: Int64) throws {
    if let attrs = try? FileManager.default.attributesOfItem(atPath: sourceURL.path),
       let fileSize = attrs[.size] as? NSNumber,
       fileSize.int64Value > maxBytes {
      throw BackupDownloadSizeLimitError()
    }
    if FileManager.default.fileExists(atPath: destinationURL.path) {
      try FileManager.default.removeItem(at: destinationURL)
    }
    FileManager.default.createFile(atPath: destinationURL.path, contents: nil)
    let inputHandle = try FileHandle(forReadingFrom: sourceURL)
    defer { try? inputHandle.close() }
    let outputHandle = try FileHandle(forWritingTo: destinationURL)
    defer { try? outputHandle.close() }

    let chunkSize = 64 * 1024
    var totalRead: Int64 = 0
    while true {
      let shouldContinue = try autoreleasepool { () -> Bool in
        let chunk = try inputHandle.read(upToCount: chunkSize)
        guard let data = chunk, !data.isEmpty else { return false }
        totalRead += Int64(data.count)
        if totalRead > maxBytes {
          throw BackupDownloadSizeLimitError()
        }
        try outputHandle.write(contentsOf: data)
        return true
      }
      if !shouldContinue { break }
    }
    try outputHandle.synchronize()
  }
}

private struct BackupDownloadSizeLimitError: LocalizedError {
  var errorDescription: String? { "Backup file exceeds maximum supported size." }
}

private struct LocalFolderAccessError: Error {}
private struct LocalFolderInvalidNameError: Error {}

private final class FolderPickerDelegate: NSObject,
  UIDocumentPickerDelegate,
  UIAdaptivePresentationControllerDelegate
{
  private var result: FlutterResult?
  private let onFinish: () -> Void

  init(result: @escaping FlutterResult, onFinish: @escaping () -> Void) {
    self.result = result
    self.onFinish = onFinish
  }

  private func finish(_ value: Any?) {
    guard let callback = result else { return }
    result = nil
    onFinish()
    callback(value)
  }

  func failPresentation() {
    finish(
      FlutterError(
        code: "PRESENTATION_FAILED",
        message: "Folder picker failed to present.",
        details: nil
      )
    )
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let url = urls.first else {
      finish(nil)
      return
    }
    let accessed = url.startAccessingSecurityScopedResource()
    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
    do {
      let bookmarkData = try url.bookmarkData(
        options: .minimalBookmark,
        includingResourceValuesForKeys: nil,
        relativeTo: nil
      )
      finish([
        "uri": "ios_bookmark",
        "bookmark": bookmarkData.base64EncodedString(),
        "displayName": url.lastPathComponent.isEmpty ? "Selected folder" : url.lastPathComponent,
      ])
    } catch {
      finish(FlutterError(code: "PICK_FOLDER_FAILED", message: error.localizedDescription, details: nil))
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finish(nil)
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    finish(nil)
  }
}
