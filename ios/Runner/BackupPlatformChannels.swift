import BackgroundTasks
import Flutter
import Foundation
import UIKit
import UniformTypeIdentifiers

final class BackupExecutionLock {
  static let shared = BackupExecutionLock()
  private let lock = NSLock()
  private var owner: ObjectIdentifier?

  private init() {}

  func tryAcquire(owner: AnyObject) -> Bool {
    lock.lock()
    defer { lock.unlock() }
    guard self.owner == nil else { return false }
    self.owner = ObjectIdentifier(owner)
    return true
  }

  func release(owner: AnyObject) {
    lock.lock()
    if self.owner == ObjectIdentifier(owner) {
      self.owner = nil
    }
    lock.unlock()
  }
}

enum BackupChannelError: LocalizedError {
  case flutter(String, String)
  case sizeLimitExceeded
  case folderAccessLost
  case invalidName

  var errorDescription: String? {
    switch self {
    case .flutter(_, let message): return message
    case .sizeLimitExceeded: return "Backup file exceeds maximum supported size."
    case .folderAccessLost: return "Selected folder access expired."
    case .invalidName: return "Invalid backup filename."
    }
  }

  var flutterError: FlutterError {
    switch self {
    case .flutter(let code, let message):
      return FlutterError(code: code, message: message, details: nil)
    case .sizeLimitExceeded:
      return FlutterError(code: "IMPORT_FILE_TOO_LARGE", message: errorDescription, details: nil)
    case .folderAccessLost:
      return FlutterError(code: "FOLDER_ACCESS_LOST", message: errorDescription, details: nil)
    case .invalidName:
      return FlutterError(code: "INVALID_ARGS", message: errorDescription, details: nil)
    }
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
  private static let scheduleLastCompletedKey = "mft_backup_last_completed_at"

  private static let ubiquityLock = NSLock()
  private static var cachedUbiquityToken: (NSCopying & NSObjectProtocol)?
  private static var cachedBackupsDir: URL?

  static var scheduledBackupTaskId: String {
    let bundleId = Bundle.main.bundleIdentifier ?? "com.kiwiscript.myfitnesstale"
    return "\(bundleId).scheduled_backup"
  }

  private static let schedulerQueue = DispatchQueue(label: "myfitnesstale.backup.scheduler", qos: .utility)

  private let presenterProvider: (() -> UIViewController?)?
  private var activeFolderPickerDelegate: FolderPickerDelegate?
  private(set) var didUpdateSchedule = false

  private var registeredChannels: [FlutterMethodChannel] = []

  init(presenterProvider: (() -> UIViewController?)?) {
    self.presenterProvider = presenterProvider
  }

  deinit {
    BackupExecutionLock.shared.release(owner: self)
  }

  func dispose() {
    for channel in registeredChannels {
      channel.setMethodCallHandler(nil)
    }
    registeredChannels.removeAll()
    activeFolderPickerDelegate = nil
    BackupExecutionLock.shared.release(owner: self)
  }

  func register(messenger: FlutterBinaryMessenger) {
    bind(messenger, Self.executionLockChannel) { [weak self] call, result in
      guard let self else { result(false); return }
      switch call.method {
      case "tryAcquire": result(BackupExecutionLock.shared.tryAcquire(owner: self))
      case "release":
        BackupExecutionLock.shared.release(owner: self)
        result(nil)
      default: result(FlutterMethodNotImplemented)
      }
    }
    bind(messenger, Self.iCloudBackupChannel) { [weak self] in self?.handleICloudCall($0, result: $1) }
    bind(messenger, Self.localFolderChannel) { [weak self] in self?.handleLocalFolderCall($0, result: $1) }
    bind(messenger, Self.backupSchedulerChannel) { [weak self] in self?.handleSchedulerCall($0, result: $1) }
  }

  private func bind(
    _ messenger: FlutterBinaryMessenger,
    _ name: String,
    _ handler: @escaping FlutterMethodCallHandler
  ) {
    let channel = FlutterMethodChannel(name: name, binaryMessenger: messenger)
    channel.setMethodCallHandler(handler)
    registeredChannels.append(channel)
  }

  static func registerBackgroundTaskRequest(earliestBeginSeconds: TimeInterval, requiresNetwork: Bool) throws {
    let request = BGProcessingTaskRequest(identifier: scheduledBackupTaskId)
    request.requiresNetworkConnectivity = requiresNetwork
    request.requiresExternalPower = false
    request.earliestBeginDate = Date(timeIntervalSinceNow: max(60, earliestBeginSeconds))
    do {
      try BGTaskScheduler.shared.submit(request)
    } catch let error as BGTaskScheduler.Error where error.code == .unavailable {
      // Expected on Simulator or when background app refresh is disabled.
    }
  }

  private struct ScheduleDefaults {
    let interval: TimeInterval
    let requiresNetwork: Bool
    let lastCompleted: TimeInterval

    static func loadEnabled() -> ScheduleDefaults? {
      let defaults = UserDefaults.standard
      guard defaults.bool(forKey: scheduleEnabledKey) else { return nil }
      let storedInterval = defaults.double(forKey: scheduleIntervalKey)
      return ScheduleDefaults(
        interval: storedInterval > 0 ? storedInterval : 86400,
        requiresNetwork: defaults.object(forKey: scheduleNetworkKey) as? Bool ?? true,
        lastCompleted: defaults.double(forKey: scheduleLastCompletedKey)
      )
    }
  }

  static func isScheduledBackupDueFromDefaults() -> Bool {
    guard let schedule = ScheduleDefaults.loadEnabled() else { return false }
    guard schedule.lastCompleted > 0 else { return true }
    let elapsed = Date().timeIntervalSince1970 - schedule.lastCompleted
    return elapsed < 0 || elapsed >= schedule.interval
  }

  static func rescheduleBackgroundTaskFromDefaultsIfEnabled(completion: (() -> Void)? = nil) {
    schedulerQueue.async {
      defer {
        if let completion {
          DispatchQueue.main.async { completion() }
        }
      }
      guard let schedule = ScheduleDefaults.loadEnabled() else { return }
      let earliest: TimeInterval
      if schedule.lastCompleted > 0 {
        let remaining = (schedule.lastCompleted + schedule.interval) - Date().timeIntervalSince1970
        earliest = min(max(60, remaining), schedule.interval)
      } else {
        earliest = schedule.interval
      }
      do {
        try registerBackgroundTaskRequest(
          earliestBeginSeconds: earliest,
          requiresNetwork: schedule.requiresNetwork
        )
      } catch {
        NSLog("[BackupScheduler] Failed to reschedule BGProcessingTaskRequest: \(error.localizedDescription)")
      }
    }
  }

  // MARK: - Path Validation, Async & Coordination Helpers

  static func isSafeManagedBackupFileName(_ name: String) -> Bool {
    guard !name.isEmpty,
          !name.contains("/"),
          !name.contains("\\"),
          !name.contains(".."),
          name == (name as NSString).lastPathComponent
    else { return false }
    return name.hasPrefix("my_fitness_tale_backup_") &&
      (name.hasSuffix(".emftbackup") || name.hasSuffix(".umftbackup"))
  }

  private static func isPath(_ candidate: URL, inside baseDir: URL) -> Bool {
    let prefix = baseDir.path.hasSuffix("/") ? baseDir.path : baseDir.path + "/"
    return candidate.path.hasPrefix(prefix)
  }

  private static func safeChildURL(in baseDir: URL, fileName: String) -> URL? {
    guard isSafeManagedBackupFileName(fileName) else { return nil }
    let resolvedBase = baseDir.standardizedFileURL.resolvingSymlinksInPath()
    let resolvedCandidate = resolvedBase.appendingPathComponent(fileName, isDirectory: false)
      .standardizedFileURL.resolvingSymlinksInPath()
    guard isPath(resolvedCandidate, inside: resolvedBase),
          resolvedCandidate.deletingLastPathComponent() == resolvedBase
    else {
      return nil
    }
    return resolvedCandidate
  }

  private static func resolveSandboxPath(_ path: String, insideSubdir subdir: String) throws -> URL {
    guard let docsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
      throw BackupChannelError.flutter("OPERATION_FAILED", "Documents directory unavailable.")
    }
    let allowedDir = docsDir.appendingPathComponent(subdir, isDirectory: true)
      .standardizedFileURL.resolvingSymlinksInPath()
    let target = URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath()
    guard isPath(target, inside: allowedDir) else {
      throw BackupChannelError.flutter("INVALID_ARGS", "Path is outside allowed \(subdir) directory.")
    }
    return target
  }

  private static func completeOnMain(_ result: @escaping FlutterResult, _ value: Any?) {
    if Thread.isMainThread {
      result(value)
    } else {
      DispatchQueue.main.async { result(value) }
    }
  }

  private static func runAsync(
    _ result: @escaping FlutterResult,
    fallbackCode: String = "OPERATION_FAILED",
    _ work: @escaping () throws -> Any?
  ) {
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        completeOnMain(result, try work())
      } catch let channelErr as BackupChannelError {
        completeOnMain(result, channelErr.flutterError)
      } catch {
        completeOnMain(result, FlutterError(code: fallbackCode, message: error.localizedDescription, details: nil))
      }
    }
  }

  static func coordinateReading<T>(at url: URL, _ body: (URL) throws -> T) throws -> T {
    var coordErr: NSError?
    var innerErr: Error?
    var output: T?
    NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordErr) { coordinatedURL in
      do { output = try body(coordinatedURL) } catch { innerErr = error }
    }
    if let err = innerErr ?? coordErr { throw err }
    return output!
  }

  private static func coordinateWriting(
    at url: URL,
    options: NSFileCoordinator.WritingOptions,
    _ body: (URL) throws -> Void
  ) throws {
    var coordErr: NSError?
    var innerErr: Error?
    NSFileCoordinator().coordinate(writingItemAt: url, options: options, error: &coordErr) { coordinatedURL in
      do { try body(coordinatedURL) } catch { innerErr = error }
    }
    if let err = innerErr ?? coordErr { throw err }
  }

  private static func coordinatedCopyReplacing(from sourceURL: URL, to destinationURL: URL) throws -> Int64 {
    try coordinateWriting(at: destinationURL, options: .forReplacing) { coordinatedURL in
      let tempURL = coordinatedURL.deletingLastPathComponent()
        .appendingPathComponent(".\(coordinatedURL.lastPathComponent).tmp-\(UUID().uuidString)")
      do {
        try FileManager.default.copyItem(at: sourceURL, to: tempURL)
        if FileManager.default.fileExists(atPath: coordinatedURL.path) {
          _ = try FileManager.default.replaceItemAt(coordinatedURL, withItemAt: tempURL)
        } else {
          try FileManager.default.moveItem(at: tempURL, to: coordinatedURL)
        }
      } catch {
        try? FileManager.default.removeItem(at: tempURL)
        throw error
      }
    }
    let attrs = try? FileManager.default.attributesOfItem(atPath: sourceURL.path)
    return (attrs?[.size] as? NSNumber)?.int64Value ?? 0
  }

  private static func coordinatedDelete(at targetURL: URL) {
    var coordErr: NSError?
    NSFileCoordinator().coordinate(writingItemAt: targetURL, options: .forDeleting, error: &coordErr) { coordinatedURL in
      try? FileManager.default.removeItem(at: coordinatedURL)
    }
  }

  // MARK: - iCloud Drive

  private static func backupsDirectoryURL() -> URL? {
    guard let token = FileManager.default.ubiquityIdentityToken else {
      ubiquityLock.lock()
      cachedUbiquityToken = nil
      cachedBackupsDir = nil
      ubiquityLock.unlock()
      return nil
    }
    ubiquityLock.lock()
    if let cached = cachedBackupsDir, let prevToken = cachedUbiquityToken, prevToken.isEqual(token) {
      ubiquityLock.unlock()
      return cached
    }
    ubiquityLock.unlock()

    guard let containerURL = FileManager.default.url(forUbiquityContainerIdentifier: nil) else {
      return nil
    }
    let dir = containerURL
      .appendingPathComponent("Documents", isDirectory: true)
      .appendingPathComponent("Backups", isDirectory: true)
    ubiquityLock.lock()
    cachedUbiquityToken = token
    cachedBackupsDir = dir
    ubiquityLock.unlock()
    return dir
  }

  private static func normalizeICloudPlaceholderName(_ rawName: String) -> String {
    if rawName.hasPrefix("."), rawName.hasSuffix(".icloud") {
      return String(rawName.dropFirst().dropLast(".icloud".count))
    }
    return rawName
  }

  private static func makeEntryDict(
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

  private static func scanBackupEntries(in dir: URL, checkUbiquitous: Bool) throws -> [String: [String: Any]] {
    var keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey, .isDirectoryKey]
    if checkUbiquitous { keys.append(.ubiquitousItemDownloadingStatusKey) }
    let urls = try FileManager.default.contentsOfDirectory(
      at: dir,
      includingPropertiesForKeys: keys,
      options: []
    )

    let keySet = Set(keys)
    var entries: [String: [String: Any]] = [:]
    for url in urls {
      let rawName = url.lastPathComponent
      let normalized = checkUbiquitous ? normalizeICloudPlaceholderName(rawName) : rawName
      guard isSafeManagedBackupFileName(normalized) else { continue }
      let values = try? url.resourceValues(forKeys: keySet)
      if values?.isDirectory == true { continue }
      let isDownloaded = !checkUbiquitous || (!rawName.hasSuffix(".icloud") &&
        (values?.ubiquitousItemDownloadingStatus == nil ||
         values?.ubiquitousItemDownloadingStatus == .current))
      let modDate = values?.contentModificationDate ?? Date(timeIntervalSince1970: 0)
      entries[normalized] = makeEntryDict(
        fileName: normalized,
        sizeBytes: Int64(values?.fileSize ?? 0),
        modifiedDate: modDate,
        isDownloaded: isDownloaded
      )
    }
    return entries
  }

  private func handleICloudCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "isAvailable":
      Self.runAsync(result) { Self.backupsDirectoryURL() != nil }
    case "uploadFile":
      guard let sourcePath = args?["sourcePath"] as? String,
            let fileName = args?["fileName"] as? String,
            !sourcePath.isEmpty,
            Self.isSafeManagedBackupFileName(fileName) else {
        result(FlutterError(code: "INVALID_ARGS", message: "Valid sourcePath and fileName are required.", details: nil))
        return
      }
      Self.runAsync(result, fallbackCode: "ICLOUD_UPLOAD_FAILED") {
        let sourceURL = try Self.resolveSandboxPath(sourcePath, insideSubdir: "exports")
        guard let backupsDir = Self.backupsDirectoryURL() else {
          throw BackupChannelError.flutter("ICLOUD_UNAVAILABLE", "iCloud Drive is unavailable on this device.")
        }
        guard FileManager.default.fileExists(atPath: sourceURL.path) else {
          throw BackupChannelError.flutter("FILE_NOT_FOUND", "Source backup file not found.")
        }
        guard let destURL = Self.safeChildURL(in: backupsDir, fileName: fileName) else {
          throw BackupChannelError.invalidName
        }
        try FileManager.default.createDirectory(at: backupsDir, withIntermediateDirectories: true)
        let sizeBytes = try Self.coordinatedCopyReplacing(from: sourceURL, to: destURL)
        return ["id": fileName, "sizeBytes": sizeBytes]
      }
    case "listFiles":
      let includeDiscovery = args?["includeCloudDiscovery"] as? Bool ?? true
      listICloudBackupFiles(includeCloudDiscovery: includeDiscovery, result: result)
    case "downloadFile":
      guard let remoteId = args?["remoteId"] as? String,
            let destinationPath = args?["destinationPath"] as? String,
            Self.isSafeManagedBackupFileName(remoteId),
            !destinationPath.isEmpty else {
        result(FlutterError(code: "INVALID_ARGS", message: "Valid remoteId and destinationPath are required.", details: nil))
        return
      }
      Self.runAsync(result, fallbackCode: "ICLOUD_DOWNLOAD_FAILED") {
        let destinationURL = try Self.resolveSandboxPath(destinationPath, insideSubdir: "imports")
        guard let backupsDir = Self.backupsDirectoryURL(),
              let sourceURL = Self.safeChildURL(in: backupsDir, fileName: remoteId) else {
          throw BackupChannelError.flutter("ICLOUD_UNAVAILABLE", "iCloud Drive is unavailable.")
        }
        try? FileManager.default.startDownloadingUbiquitousItem(at: sourceURL)
        try Self.awaitDownloadAndCopy(
          sourceURL: sourceURL,
          destinationURL: destinationURL,
          deadline: Date().addingTimeInterval(30.0),
          backoffSeconds: 0.05
        )
        return true
      }
    case "deleteFiles":
      deleteICloudFiles(remoteIds: args?["remoteIds"] as? [String] ?? [], result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func deleteICloudFiles(remoteIds: [String], result: @escaping FlutterResult) {
    let validIds = remoteIds.filter { Self.isSafeManagedBackupFileName($0) }
    guard !validIds.isEmpty else { result(nil); return }
    Self.runAsync(result) {
      guard let backupsDir = Self.backupsDirectoryURL() else { return nil }
      for remoteId in validIds {
        guard let targetURL = Self.safeChildURL(in: backupsDir, fileName: remoteId) else { continue }
        let placeholderURL = backupsDir.appendingPathComponent(".\(remoteId).icloud", isDirectory: false)
        if FileManager.default.fileExists(atPath: targetURL.path) {
          Self.coordinatedDelete(at: targetURL)
        } else if FileManager.default.fileExists(atPath: placeholderURL.path) {
          Self.coordinatedDelete(at: placeholderURL)
        }
      }
      return nil
    }
  }

  private func listICloudBackupFiles(includeCloudDiscovery: Bool, result: @escaping FlutterResult) {
    DispatchQueue.global(qos: .userInitiated).async {
      guard let backupsDir = Self.backupsDirectoryURL() else {
        Self.completeOnMain(result, FlutterError(code: "ICLOUD_UNAVAILABLE", message: "iCloud Drive is unavailable on this device.", details: nil))
        return
      }
      try? FileManager.default.createDirectory(at: backupsDir, withIntermediateDirectories: true)
      var entriesByName = (try? Self.scanBackupEntries(in: backupsDir, checkUbiquitous: true)) ?? [:]
      if !includeCloudDiscovery {
        Self.completeOnMain(result, Self.sortBackupEntries(entriesByName.values))
        return
      }

      let expectedBackupsDir = backupsDir.resolvingSymlinksInPath().standardizedFileURL
      self.discoverCloudMetadataEntries(
        in: expectedBackupsDir,
        existing: entriesByName,
        result: result
      )
    }
  }

  private func discoverCloudMetadataEntries(
    in expectedBackupsDir: URL,
    existing: [String: [String: Any]],
    result: @escaping FlutterResult
  ) {
    var entriesByName = existing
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
        timeoutWorkItem = nil
        if let obs = observer { NotificationCenter.default.removeObserver(obs) }
        observer = nil
        query.disableUpdates()
        query.stop()

        let snapshot = query.results.compactMap { item -> (URL, String, Int64, Date, Bool)? in
          guard let m = item as? NSMetadataItem,
                let url = m.value(forAttribute: NSMetadataItemURLKey) as? URL,
                let rawName = m.value(forAttribute: NSMetadataItemFSNameKey) as? String
          else { return nil }
          let size = (m.value(forAttribute: NSMetadataItemFSSizeKey) as? NSNumber)?.int64Value ?? 0
          let modDate = (m.value(forAttribute: NSMetadataItemFSContentChangeDateKey) as? Date) ?? Date(timeIntervalSince1970: 0)
          let status = m.value(forAttribute: NSMetadataUbiquitousItemDownloadingStatusKey) as? String
          let isDownloaded = status == nil || status == NSMetadataUbiquitousItemDownloadingStatusCurrent
          return (url, rawName, size, modDate, isDownloaded)
        }

        DispatchQueue.global(qos: .userInitiated).async {
          for (url, rawName, size, modDate, isDownloaded) in snapshot {
            guard url.deletingLastPathComponent().resolvingSymlinksInPath().standardizedFileURL == expectedBackupsDir else {
              continue
            }
            let normalized = Self.normalizeICloudPlaceholderName(rawName)
            guard Self.isSafeManagedBackupFileName(normalized) else { continue }
            entriesByName[normalized] = Self.makeEntryDict(
              fileName: normalized,
              sizeBytes: size,
              modifiedDate: modDate,
              isDownloaded: isDownloaded
            )
          }
          Self.completeOnMain(result, Self.sortBackupEntries(entriesByName.values))
        }
      }

      observer = NotificationCenter.default.addObserver(
        forName: .NSMetadataQueryDidFinishGathering,
        object: query,
        queue: .main
      ) { _ in finishQuery() }

      let workItem = DispatchWorkItem { finishQuery() }
      timeoutWorkItem = workItem
      DispatchQueue.main.asyncAfter(deadline: .now() + 4.0, execute: workItem)
      if !query.start() { finishQuery() }
    }
  }

  private static func sortBackupEntries<S: Sequence>(_ entries: S) -> [[String: Any]] where S.Element == [String: Any] {
    entries.sorted {
      let aTime = ($0["modifiedAtMs"] as? Int64) ?? 0
      let bTime = ($1["modifiedAtMs"] as? Int64) ?? 0
      if aTime != bTime { return aTime > bTime }
      return (($0["fileName"] as? String) ?? "") > (($1["fileName"] as? String) ?? "")
    }
  }

  private static func awaitDownloadAndCopy(
    sourceURL: URL,
    destinationURL: URL,
    deadline: Date,
    backoffSeconds: TimeInterval
  ) throws {
    let placeholderURL = sourceURL.deletingLastPathComponent()
      .appendingPathComponent(".\(sourceURL.lastPathComponent).icloud", isDirectory: false)
    var currentDelay = backoffSeconds
    var consecutiveMisses = 0

    while true {
      var mutableSourceURL = sourceURL
      mutableSourceURL.removeAllCachedResourceValues()
      let values = try? mutableSourceURL.resourceValues(
        forKeys: [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemDownloadingErrorKey]
      )
      if let downloadError = values?.ubiquitousItemDownloadingError {
        throw BackupChannelError.flutter("ICLOUD_DOWNLOAD_FAILED", downloadError.localizedDescription)
      }
      let status = values?.ubiquitousItemDownloadingStatus
      let sourceExists = FileManager.default.fileExists(atPath: mutableSourceURL.path)
      let placeholderExists = FileManager.default.fileExists(atPath: placeholderURL.path)

      if status == .current || (status == nil && sourceExists) {
        do {
          try coordinateReading(at: mutableSourceURL) { coordinatedURL in
            try copyFileWithLimit(from: coordinatedURL, to: destinationURL, maxBytes: maxDownloadBytes)
          }
          return
        } catch {
          try? FileManager.default.removeItem(at: destinationURL)
          throw error
        }
      }

      if status == nil && !sourceExists && !placeholderExists {
        consecutiveMisses += 1
        if consecutiveMisses >= 4 {
          throw BackupChannelError.flutter("FILE_NOT_FOUND", "Selected iCloud backup no longer exists.")
        }
      } else {
        consecutiveMisses = 0
      }

      if Date() >= deadline {
        throw BackupChannelError.flutter("ICLOUD_DOWNLOAD_FAILED", "Timed out waiting for iCloud download.")
      }

      let sleepInterval = min(currentDelay, max(0.05, deadline.timeIntervalSinceNow))
      Thread.sleep(forTimeInterval: sleepInterval)
      currentDelay = min(currentDelay * 2.0, 0.4)
    }
  }

  // MARK: - Local Folder (Security-Scoped Bookmarks)

  private static func withSecurityScopedFolder<T>(
    bookmarkBase64: String,
    _ body: (URL, String?) throws -> T
  ) throws -> T {
    guard let bookmarkData = Data(base64Encoded: bookmarkBase64) else {
      throw BackupChannelError.folderAccessLost
    }
    var isStale = false
    guard let folderURL = try? URL(
      resolvingBookmarkData: bookmarkData,
      options: [],
      relativeTo: nil,
      bookmarkDataIsStale: &isStale
    ) else {
      throw BackupChannelError.folderAccessLost
    }
    guard folderURL.startAccessingSecurityScopedResource() else {
      throw BackupChannelError.folderAccessLost
    }
    defer { folderURL.stopAccessingSecurityScopedResource() }
    var refreshedBookmark: String?
    if isStale, let freshData = try? folderURL.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil) {
      refreshedBookmark = freshData.base64EncodedString()
    }
    return try body(folderURL, refreshedBookmark)
  }

  private func handleLocalFolderCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "pickFolder":
      pickLocalFolder(result: result)
    case "isFolderAccessible":
      guard let bookmark = args?["bookmark"] as? String else { result(false); return }
      Self.runAsync(result) {
        (try? Self.withSecurityScopedFolder(bookmarkBase64: bookmark) { url, _ in
          FileManager.default.isWritableFile(atPath: url.path)
        }) ?? false
      }
    case "writeFile":
      guard let bookmark = args?["bookmark"] as? String,
            let sourcePath = args?["sourcePath"] as? String,
            let fileName = args?["fileName"] as? String,
            !sourcePath.isEmpty,
            Self.isSafeManagedBackupFileName(fileName) else {
        result(FlutterError(code: "INVALID_ARGS", message: "Valid bookmark, sourcePath, and fileName are required.", details: nil))
        return
      }
      Self.runAsync(result, fallbackCode: "WRITE_FAILED") {
        let sourceURL = try Self.resolveSandboxPath(sourcePath, insideSubdir: "exports")
        do {
          return try Self.withSecurityScopedFolder(bookmarkBase64: bookmark) { folderURL, refreshedBookmark in
            guard let destURL = Self.safeChildURL(in: folderURL, fileName: fileName) else {
              throw BackupChannelError.invalidName
            }
            let sizeBytes = try Self.coordinatedCopyReplacing(from: sourceURL, to: destURL)
            var payload: [String: Any] = ["id": fileName, "sizeBytes": sizeBytes]
            if let refreshedBookmark { payload["refreshedBookmark"] = refreshedBookmark }
            return payload
          }
        } catch let err as BackupChannelError {
          throw err
        } catch {
          let nsErr = error as NSError
          if nsErr.domain == NSCocoaErrorDomain &&
              (nsErr.code == NSFileWriteNoPermissionError || nsErr.code == NSFileReadNoPermissionError) {
            throw BackupChannelError.folderAccessLost
          }
          throw error
        }
      }
    case "listFiles":
      guard let bookmark = args?["bookmark"] as? String else {
        result(FlutterError(code: "FOLDER_ACCESS_LOST", message: "Missing folder bookmark.", details: nil))
        return
      }
      Self.runAsync(result, fallbackCode: "FOLDER_ACCESS_LOST") {
        try Self.withSecurityScopedFolder(bookmarkBase64: bookmark) { folderURL, _ in
          Self.sortBackupEntries(try Self.scanBackupEntries(in: folderURL, checkUbiquitous: false).values)
        }
      }
    case "deleteFiles":
      deleteLocalFolderFiles(
        bookmark: args?["bookmark"] as? String,
        fileNames: args?["fileNames"] as? [String] ?? [],
        result: result
      )
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func deleteLocalFolderFiles(bookmark: String?, fileNames: [String], result: @escaping FlutterResult) {
    let validNames = fileNames.filter { Self.isSafeManagedBackupFileName($0) }
    guard let bookmark, !validNames.isEmpty else { result(nil); return }
    Self.runAsync(result) {
      try? Self.withSecurityScopedFolder(bookmarkBase64: bookmark) { folderURL, _ in
        for fileName in validNames {
          if let targetURL = Self.safeChildURL(in: folderURL, fileName: fileName) {
            Self.coordinatedDelete(at: targetURL)
          }
        }
      }
      return nil
    }
  }

  private func pickLocalFolder(result: @escaping FlutterResult) {
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      if self.activeFolderPickerDelegate != nil {
        result(FlutterError(code: "PICK_IN_PROGRESS", message: "A folder picker is already active.", details: nil))
        return
      }
      guard let presenter = self.presenterProvider?(),
            presenter.viewIfLoaded?.window != nil,
            !presenter.isBeingDismissed,
            presenter.presentedViewController == nil else {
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

  // MARK: - Scheduler

  private func cancelScheduledTask(defaults: UserDefaults, result: @escaping FlutterResult) {
    Self.schedulerQueue.async { [weak self] in
      defaults.set(false, forKey: Self.scheduleEnabledKey)
      defaults.removeObject(forKey: Self.scheduleLastCompletedKey)
      BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.scheduledBackupTaskId)
      DispatchQueue.main.async {
        self?.didUpdateSchedule = true
        result(nil)
      }
    }
  }

  private func handleSchedulerCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let defaults = UserDefaults.standard
    switch call.method {
    case "syncSchedule":
      let args = call.arguments as? [String: Any]
      let enabled = args?["enabled"] as? Bool ?? false
      if !enabled {
        cancelScheduledTask(defaults: defaults, result: result)
        return
      }
      let intervalSeconds = Double(
        args?["intervalSeconds"] as? Int ?? ((args?["intervalHours"] as? Int ?? 24) * 3600)
      )
      let earliestSeconds = Double(args?["earliestBeginSeconds"] as? Int ?? Int(intervalSeconds))
      let requiresNetwork = args?["requiresNetwork"] as? Bool ?? true
      let lastCompletedAt = (args?["lastCompletedAt"] as? NSNumber)?.doubleValue
      Self.schedulerQueue.async { [weak self] in
        let previousEnabled = defaults.object(forKey: Self.scheduleEnabledKey)
        let previousInterval = defaults.object(forKey: Self.scheduleIntervalKey)
        let previousNetwork = defaults.object(forKey: Self.scheduleNetworkKey)
        let previousLastCompleted = defaults.object(forKey: Self.scheduleLastCompletedKey)

        defaults.set(true, forKey: Self.scheduleEnabledKey)
        defaults.set(max(60, intervalSeconds), forKey: Self.scheduleIntervalKey)
        defaults.set(requiresNetwork, forKey: Self.scheduleNetworkKey)
        if let lastCompletedAt, lastCompletedAt > 0 {
          defaults.set(lastCompletedAt, forKey: Self.scheduleLastCompletedKey)
        } else {
          defaults.removeObject(forKey: Self.scheduleLastCompletedKey)
        }
        do {
          try Self.registerBackgroundTaskRequest(earliestBeginSeconds: earliestSeconds, requiresNetwork: requiresNetwork)
          DispatchQueue.main.async {
            self?.didUpdateSchedule = true
            result(nil)
          }
        } catch {
          func restore(_ value: Any?, forKey key: String) {
            if let value {
              defaults.set(value, forKey: key)
            } else {
              defaults.removeObject(forKey: key)
            }
          }
          restore(previousEnabled, forKey: Self.scheduleEnabledKey)
          restore(previousInterval, forKey: Self.scheduleIntervalKey)
          restore(previousNetwork, forKey: Self.scheduleNetworkKey)
          restore(previousLastCompleted, forKey: Self.scheduleLastCompletedKey)
          DispatchQueue.main.async {
            result(FlutterError(code: "SCHEDULER_ERR", message: error.localizedDescription, details: nil))
          }
        }
      }
    case "recordLastCompletedAt":
      let args = call.arguments as? [String: Any]
      if let completedAt = (args?["lastCompletedAt"] as? NSNumber)?.doubleValue, completedAt > 0 {
        Self.schedulerQueue.async {
          defaults.set(completedAt, forKey: Self.scheduleLastCompletedKey)
          DispatchQueue.main.async { result(nil) }
        }
      } else {
        result(nil)
      }
    case "cancelSchedule":
      cancelScheduledTask(defaults: defaults, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  static func copyFileWithLimit(from sourceURL: URL, to destinationURL: URL, maxBytes: Int64) throws {
    if let attrs = try? FileManager.default.attributesOfItem(atPath: sourceURL.path),
       let fileSize = attrs[.size] as? NSNumber,
       fileSize.int64Value > maxBytes {
      throw BackupChannelError.sizeLimitExceeded
    }

    if FileManager.default.fileExists(atPath: destinationURL.path) {
      try FileManager.default.removeItem(at: destinationURL)
    }
    FileManager.default.createFile(atPath: destinationURL.path, contents: nil)
    let inputHandle = try FileHandle(forReadingFrom: sourceURL)
    defer { try? inputHandle.close() }
    let outputHandle = try FileHandle(forWritingTo: destinationURL)
    defer { try? outputHandle.close() }

    let chunkSize = 256 * 1024
    var totalRead: Int64 = 0
    while true {
      let shouldContinue = try autoreleasepool { () -> Bool in
        let chunk = try inputHandle.read(upToCount: chunkSize)
        guard let data = chunk, !data.isEmpty else { return false }
        totalRead += Int64(data.count)
        if totalRead > maxBytes { throw BackupChannelError.sizeLimitExceeded }
        try outputHandle.write(contentsOf: data)
        return true
      }
      if !shouldContinue { break }
    }
    try outputHandle.synchronize()
  }
}

private final class FolderPickerDelegate: NSObject,
  UIDocumentPickerDelegate,
  UIAdaptivePresentationControllerDelegate
{
  private var result: FlutterResult?
  private let onFinish: () -> Void
  private var didStartPick = false

  init(result: @escaping FlutterResult, onFinish: @escaping () -> Void) {
    self.result = result
    self.onFinish = onFinish
  }

  deinit {
    let pending = result
    result = nil
    if let pending {
      DispatchQueue.main.async { pending(nil) }
    }
  }

  private func finish(_ value: Any?) {
    guard let callback = result else { return }
    result = nil
    onFinish()
    callback(value)
  }

  func failPresentation() {
    finish(FlutterError(code: "PRESENTATION_FAILED", message: "Folder picker failed to present.", details: nil))
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard !didStartPick else { return }
    guard let url = urls.first else { finish(nil); return }
    didStartPick = true
    let displayName = url.lastPathComponent.isEmpty ? "Selected folder" : url.lastPathComponent
    DispatchQueue.global(qos: .userInitiated).async {
      let accessed = url.startAccessingSecurityScopedResource()
      defer { if accessed { url.stopAccessingSecurityScopedResource() } }
      do {
        let bookmarkData = try url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
        let payload: [String: Any] = [
          "uri": "ios_bookmark",
          "bookmark": bookmarkData.base64EncodedString(),
          "displayName": displayName,
        ]
        DispatchQueue.main.async { self.finish(payload) }
      } catch {
        let err = FlutterError(code: "PICK_FOLDER_FAILED", message: error.localizedDescription, details: nil)
        DispatchQueue.main.async { self.finish(err) }
      }
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    guard !didStartPick else { return }
    finish(nil)
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    guard !didStartPick else { return }
    finish(nil)
  }
}
