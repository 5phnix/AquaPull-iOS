import UIKit
import Social
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
    private let appGroupID = "group.dev.5phnix.aquapull"

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        extractSharedURL { [weak self] shared in
            if let shared {
                let defaults = UserDefaults(suiteName: self?.appGroupID)
                var queue = defaults?.stringArray(forKey: "pending_shared_urls") ?? []
                queue.append(shared)
                defaults?.set(queue, forKey: "pending_shared_urls")
            }
            DispatchQueue.main.async {
                self?.extensionContext?.completeRequest(returningItems: nil)
            }
        }
    }

    private func extractSharedURL(completion: @escaping (String?) -> Void) {
        guard let item = extensionContext?.inputItems.first as? NSExtensionItem,
              let attachments = item.attachments else {
            completion(nil)
            return
        }
        for provider in attachments {
            if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.url.identifier) { data, _ in
                    completion((data as? URL)?.absoluteString)
                }
                return
            }
            if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) { data, _ in
                    completion(data as? String)
                }
                return
            }
        }
        completion(nil)
    }
}
