import CoolRunCore
import UIKit
import UniformTypeIdentifiers

@objc(ShareViewController)
final class ShareViewController: UIViewController {
    private let titleLabel = UILabel()
    private let previewLabel = UILabel()
    private let clipboardButton = UIButton(type: .system)
    private let noteButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)

    private var pendingText = ""
    private var pendingImage: UIImage?
    private var loadingCount = 0

    private let lang: AppLanguage = {
        let code = Locale.preferredLanguages.first?.lowercased() ?? "en"
        if code.hasPrefix("zh") { return .chinese }
        if code.hasPrefix("ja") { return .japanese }
        if code.hasPrefix("ko") { return .korean }
        return .english
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        loadSharedItems()
    }

    private func setupUI() {
        view.backgroundColor = .systemBackground

        titleLabel.text = "CoolRun"
        titleLabel.font = .preferredFont(forTextStyle: .headline)
        titleLabel.textAlignment = .center

        previewLabel.font = .preferredFont(forTextStyle: .body)
        previewLabel.textColor = .secondaryLabel
        previewLabel.numberOfLines = 0
        previewLabel.textAlignment = .center
        previewLabel.text = lang.t("Loading…", "加载中…", "読み込み中…", "불러오는 중…")

        clipboardButton.setTitle(lang.t("Save to Clipboard", "保存到剪切板", "クリップボードに保存", "클립보드에 저장"), for: .normal)
        clipboardButton.addTarget(self, action: #selector(saveToClipboard), for: .touchUpInside)
        clipboardButton.isEnabled = false

        noteButton.setTitle(lang.t("Save to Notes", "保存到备忘录", "メモに保存", "메모에 저장"), for: .normal)
        noteButton.addTarget(self, action: #selector(saveToNotes), for: .touchUpInside)
        noteButton.isEnabled = false

        cancelButton.setTitle(lang.t("Cancel", "取消", "キャンセル", "취소"), for: .normal)
        cancelButton.addTarget(self, action: #selector(cancel), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [titleLabel, previewLabel, clipboardButton, noteButton, cancelButton])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            previewLabel.heightAnchor.constraint(lessThanOrEqualToConstant: 160)
        ])
    }

    private func loadSharedItems() {
        guard let items = extensionContext?.inputItems as? [NSExtensionItem] else {
            updatePreview()
            return
        }
        let providers = items.flatMap { $0.attachments ?? [] }
        loadingCount = providers.count
        if providers.isEmpty {
            updatePreview()
            return
        }

        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.image.identifier, options: nil) { [weak self] item, _ in
                    let image: UIImage? = switch item {
                    case let image as UIImage: image
                    case let data as Data: UIImage(data: data)
                    case let url as URL: (try? Data(contentsOf: url)).flatMap(UIImage.init(data:))
                    default: nil
                    }
                    Task { @MainActor in
                        if let image { self?.pendingImage = image }
                        self?.finishLoading()
                    }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { [weak self] item, _ in
                    let text: String? = switch item {
                    case let url as URL: url.absoluteString
                    case let string as String: string
                    default: nil
                    }
                    Task { @MainActor in
                        if let text, self?.pendingText.isEmpty == true { self?.pendingText = text }
                        self?.finishLoading()
                    }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { [weak self] item, _ in
                    let text: String? = switch item {
                    case let string as String: string
                    case let attributed as NSAttributedString: attributed.string
                    default: nil
                    }
                    Task { @MainActor in
                        if let text, self?.pendingText.isEmpty == true { self?.pendingText = text }
                        self?.finishLoading()
                    }
                }
            } else {
                finishLoading()
            }
        }
    }

    private func finishLoading() {
        loadingCount -= 1
        if loadingCount <= 0 {
            updatePreview()
        }
    }

    private func updatePreview() {
        if let image = pendingImage {
            previewLabel.text = lang.t(
                "Image \(Int(image.size.width))×\(Int(image.size.height))",
                "图片 \(Int(image.size.width))×\(Int(image.size.height))",
                "画像 \(Int(image.size.width))×\(Int(image.size.height))",
                "이미지 \(Int(image.size.width))×\(Int(image.size.height))"
            )
            clipboardButton.isEnabled = true
            noteButton.isEnabled = false
        } else if !pendingText.isEmpty {
            previewLabel.text = pendingText
            clipboardButton.isEnabled = true
            noteButton.isEnabled = true
        } else {
            previewLabel.text = lang.t("Nothing to share", "没有可分享的内容", "共有できる内容がありません", "공유할 내용이 없습니다")
            clipboardButton.isEnabled = false
            noteButton.isEnabled = false
        }
    }

    @objc private func saveToClipboard() {
        if let image = pendingImage {
            let maxDimension: CGFloat = 1600
            let longest = max(image.size.width, image.size.height)
            let scale = longest > maxDimension ? maxDimension / longest : 1
            let size = CGSize(width: max(1, image.size.width * scale), height: max(1, image.size.height * scale))
            let format = UIGraphicsImageRendererFormat.default()
            format.scale = 1
            let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
                image.draw(in: CGRect(origin: .zero, size: size))
            }
            let data = resized.jpegData(compressionQuality: 0.85)
            SharedInboxStore.append(SharedInboxItem(destination: .clipboard, text: "Image", imageData: data))
        } else if !pendingText.isEmpty {
            SharedInboxStore.append(SharedInboxItem(destination: .clipboard, text: pendingText))
        }
        extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
    }

    @objc private func saveToNotes() {
        guard !pendingText.isEmpty else { return }
        SharedInboxStore.append(SharedInboxItem(destination: .notes, text: pendingText))
        extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
    }

    @objc private func cancel() {
        extensionContext?.cancelRequest(withError: NSError(domain: "CoolRunShare", code: 0))
    }
}
