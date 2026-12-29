import Foundation

/// Manages iOS system-daemon background HTTP/HTTPS downloads via `URLSessionConfiguration.background`.
/// Transfers continue via `nsurlsessiond` even if the app is suspended or terminated.
final class BackgroundURLSessionManager: NSObject, URLSessionDownloadDelegate {
    static let shared = BackgroundURLSessionManager()
    static let sessionIdentifier = "dev.5phnix.aquapull.bg"

    var onProgress: ((UUID, Int64, Int64) -> Void)?
    var onFinished: ((UUID, URL) -> Void)?
    var onFailed: ((UUID, Error) -> Void)?
    var backgroundCompletionHandler: (() -> Void)?

    private var taskToItemMap: [Int: UUID] = [:]
    private var activeBackgroundItemIDs: Set<UUID> = []
    private var savedResumeData: [UUID: Data] = [:]

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.background(withIdentifier: Self.sessionIdentifier)
        config.isDiscretionary = false
        config.sessionSendsLaunchEvents = true
        config.waitsForConnectivity = true
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    func isTracked(_ itemID: UUID) -> Bool {
        activeBackgroundItemIDs.contains(itemID)
    }

    func enqueue(itemID: UUID, url: URL) {
        guard !activeBackgroundItemIDs.contains(itemID) else { return }
        activeBackgroundItemIDs.insert(itemID)
        let task: URLSessionDownloadTask
        if let resumeData = savedResumeData.removeValue(forKey: itemID) {
            task = session.downloadTask(withResumeData: resumeData)
        } else {
            task = session.downloadTask(with: url)
        }
        taskToItemMap[task.taskIdentifier] = itemID
        task.resume()
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard let itemID = taskToItemMap[downloadTask.taskIdentifier] else { return }
        onProgress?(itemID, totalBytesWritten, totalBytesExpectedToWrite)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let itemID = taskToItemMap[downloadTask.taskIdentifier] else { return }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let filename = downloadTask.originalRequest?.url?.lastPathComponent ?? "download-\(itemID.uuidString).bin"
        let destination = docs.appendingPathComponent(filename)
        try? FileManager.default.removeItem(at: destination)
        do {
            try FileManager.default.moveItem(at: location, to: destination)
            onFinished?(itemID, destination)
        } catch {
            onFailed?(itemID, error)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error, let itemID = taskToItemMap[task.taskIdentifier] else { return }
        activeBackgroundItemIDs.remove(itemID)
        if let resumeData = (error as NSError).userInfo[NSURLSessionDownloadTaskResumeData] as? Data {
            savedResumeData[itemID] = resumeData
        }
        onFailed?(itemID, error)
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        DispatchQueue.main.async {
            self.backgroundCompletionHandler?()
            self.backgroundCompletionHandler = nil
        }
    }
}
