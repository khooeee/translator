import TranslatorCore
import UIKit

/// Shows a complete result. Closing the sheet cancels any pending request.
final class SummaryViewController: UIViewController {
    private struct Generation {
        let client: InworldClient
        let transcript: String
        let onComplete: (TranscriptSummary) -> Void
    }

    private let options: TranscriptSummary.Options
    private let generation: Generation?
    private let textView = UITextView()
    private var result: TranscriptSummary?
    private var task: Task<Void, Never>?

    /// Viewing an existing summary works offline and cannot trigger a new request.
    init(summary: TranscriptSummary) {
        options = summary.options
        result = summary
        generation = nil
        super.init(nibName: nil, bundle: nil)
    }

    init(
        client: InworldClient, transcript: String, options: TranscriptSummary.Options,
        cached: TranscriptSummary?, onComplete: @escaping (TranscriptSummary) -> Void
    ) {
        self.options = options
        result = cached
        generation = Generation(client: client, transcript: transcript, onComplete: onComplete)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func presentSheet(from presenter: UIViewController) {
        let sheet = UINavigationController(rootViewController: self)
        sheet.modalPresentationStyle = .pageSheet
        sheet.sheetPresentationController?.prefersGrabberVisible = true
        presenter.present(sheet, animated: true)
    }

    override func loadView() {
        view = textView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = options.output.title
        navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in
            self?.task?.cancel()
            self?.dismiss(animated: true)
        })
        textView.isEditable = false
        textView.adjustsFontForContentSizeCategory = true
        textView.font = TranslationTheme.captionFont(.body)
        textView.backgroundColor = TranslationTheme.canvas
        textView.accessibilityLanguage = options.language.rawValue
        textView.textContainerInset = UIEdgeInsets(top: 16, left: 16, bottom: 24, right: 16)
        if let result {
            display(result)
        } else {
            generate()
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        task?.cancel()
    }

    private func display(_ summary: TranscriptSummary) {
        contentUnavailableConfiguration = nil
        textView.text = summary.text
        textView.setContentOffset(CGPoint(x: 0, y: -textView.adjustedContentInset.top), animated: false)
        let copy = UIBarButtonItem(image: UIImage(systemName: "doc.on.doc"), primaryAction: UIAction { _ in
            UIPasteboard.general.string = summary.text
            UIAccessibility.post(notification: .announcement, argument: String(localized: "Copied", bundle: .appLanguage))
        })
        copy.accessibilityLabel = String(localized: "Copy Summary", bundle: .appLanguage)
        var buttons = [copy]
        if generation != nil {
            let regenerate = UIBarButtonItem(image: UIImage(systemName: "arrow.clockwise"), primaryAction: UIAction { [weak self] _ in
                self?.generate()
            })
            regenerate.accessibilityLabel = String(localized: "Regenerate Summary", bundle: .appLanguage)
            buttons.append(regenerate)
        }
        navigationItem.rightBarButtonItems = buttons
    }

    private func generate() {
        guard let generation, task == nil else { return }
        navigationItem.rightBarButtonItems = nil
        textView.text = nil
        var loading = UIContentUnavailableConfiguration.loading()
        loading.text = String(localized: "Summarizing…", bundle: .appLanguage)
        contentUnavailableConfiguration = loading
        task = Task { [weak self, options] in
            do {
                let summary = try await generation.client.summarize(generation.transcript, options: options)
                guard let self, !Task.isCancelled else { return }
                task = nil
                result = summary
                generation.onComplete(summary)
                display(summary)
                UIAccessibility.post(notification: .screenChanged, argument: textView)
            } catch {
                guard let self, !Task.isCancelled else { return }
                task = nil
                failed(error)
            }
        }
    }

    private func failed(_ error: any Error) {
        let title = String(localized: "Couldn’t Summarize", bundle: .appLanguage)
        let message = Self.message(for: error)
        if let result {
            display(result)
            present(UIAlertController.notice(title, message: message), animated: true)
            return
        }
        var failure = UIContentUnavailableConfiguration.empty()
        failure.text = title
        failure.secondaryText = message
        failure.button = .bordered()
        failure.button.title = String(localized: "Try Again", bundle: .appLanguage)
        failure.buttonProperties.primaryAction = UIAction { [weak self] _ in self?.generate() }
        contentUnavailableConfiguration = failure
    }

    static func message(for error: any Error) -> String {
        switch error as? ServiceError {
        case .notConfigured: String(localized: "Add your Inworld API key in Settings.", bundle: .appLanguage)
        case .unauthorized: String(localized: "Check your Inworld API key and its permissions.", bundle: .appLanguage)
        case .quotaExceeded: String(localized: "Your Inworld account is out of credits.", bundle: .appLanguage)
        case .rateLimited: String(localized: "Inworld is busy. Try again in a moment.", bundle: .appLanguage)
        case .server(400), .server(413), .invalidResponse:
            String(localized: "This model couldn’t complete the request. Try a different model or a shorter transcript.", bundle: .appLanguage)
        default: String(localized: "Check your connection and try again.", bundle: .appLanguage)
        }
    }
}
