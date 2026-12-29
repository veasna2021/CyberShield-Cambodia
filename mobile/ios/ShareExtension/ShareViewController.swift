import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
  private let appGroupId = "group.kh.cybershield.app"

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    processSharedItems()
  }

  private func processSharedItems() {
    guard let items = extensionContext?.inputItems as? [NSExtensionItem] else {
      completeExtension()
      return
    }

    for item in items {
      guard let providers = item.attachments else { continue }
      for provider in providers {
        if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
          provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { [weak self] data, _ in
            if let url = data as? URL {
              self?.saveAndOpen(kind: "text", text: url.absoluteString, filePath: nil)
            } else {
              self?.completeExtension()
            }
          }
          return
        }
        if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
          provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { [weak self] data, _ in
            if let text = data as? String {
              self?.saveAndOpen(kind: "text", text: text, filePath: nil)
            } else {
              self?.completeExtension()
            }
          }
          return
        }
        if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
          provider.loadItem(forTypeIdentifier: UTType.image.identifier, options: nil) { [weak self] data, _ in
            guard let self = self,
                  let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: self.appGroupId)
            else {
              self?.completeExtension()
              return
            }
            let dest = container.appendingPathComponent("shared_\(Int(Date().timeIntervalSince1970)).png")
            if let url = data as? URL, let bytes = try? Data(contentsOf: url) {
              try? bytes.write(to: dest)
              self.saveAndOpen(kind: "image", text: nil, filePath: dest.path)
            } else if let image = data as? UIImage, let bytes = image.pngData() {
              try? bytes.write(to: dest)
              self.saveAndOpen(kind: "image", text: nil, filePath: dest.path)
            } else {
              self.completeExtension()
            }
          }
          return
        }
      }
    }
    completeExtension()
  }

  private func saveAndOpen(kind: String, text: String?, filePath: String?) {
    if let defaults = UserDefaults(suiteName: appGroupId) {
      defaults.set(kind, forKey: "pending_share_kind")
      defaults.set(text, forKey: "pending_share_text")
      defaults.set(filePath, forKey: "pending_share_file")
      defaults.synchronize()
    }
    DispatchQueue.main.async { [weak self] in
      if let url = URL(string: "cybershield://share") {
        self?.openHostApp(url: url)
      }
      self?.completeExtension()
    }
  }

  private func openHostApp(url: URL) {
    var responder: UIResponder? = self
    while responder != nil {
      if let application = responder as? UIApplication {
        application.open(url, options: [:], completionHandler: nil)
        return
      }
      responder = responder?.next
    }
  }

  private func completeExtension() {
    extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
  }
}
