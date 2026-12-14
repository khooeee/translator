import TranslatorCore
import UIKit

/// Shows a complete result. Closing the sheet cancels any pending request.
final class SummaryViewController: UIViewController {
    private let client: InworldClient
    private let transcript: String
    private let options: TranscriptSummary.Options
    private let canGenerate: Bool
    private let onComplete: (TranscriptSummary) -> Void
    private let textView = UITextView()
    private var result: TranscriptSummary?
    private var task: Task<Void, Never>?

    init(
        client: InworldClient, transcript: String, options: TranscriptSummary.Options,
        cached: TranscriptSummary?, canGenerate: Bool, onComplete: @escaping (TranscriptSummary) -> Void
    ) {
        self.client = client
        self.transcript = transcript
        self.options = options
        self.result = cached
        self.canGenerate = canGenerate
        self.onComplete = onComplete
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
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
            UIAccessibility.post(notification: .announcement, argument: String(localized: "Copied"))
        })
        copy.accessibilityLabel = String(localized: "Copy Summary")
        var buttons = [copy]
        if canGenerate {
            let regenerate = UIBarButtonItem(image: UIImage(systemName: "arrow.clockwise"), primaryAction: UIAction { [weak self] _ in
                self?.generate()
            })
            regenerate.accessibilityLabel = String(localized: "Regenerate Summary")
            buttons.append(regenerate)
        }
        navigationItem.rightBarButtonItems = buttons
    }

    private func generate() {
        guard canGenerate, task == nil else { return }
        navigationItem.rightBarButtonItems = nil
        textView.text = nil
        var loading = UIContentUnavailableConfiguration.loading()
        loading.text = String(localized: "Summarizing…")
        contentUnavailableConfiguration = loading
        task = Task { [weak self, client, transcript, options] in
            do {
                let summary = try await client.summarize(transcript, options: options)
                guard let self, !Task.isCancelled else { return }
                task = nil
                result = summary
                onComplete(summary)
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
        let title = String(localized: "Couldn’t Summarize")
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
        failure.button.title = String(localized: "Try Again")
        failure.buttonProperties.primaryAction = UIAction { [weak self] _ in self?.generate() }
        contentUnavailableConfiguration = failure
    }

    static func message(for error: any Error) -> String {
        switch error as? ServiceError {
        case .notConfigured: String(localized: "Add your Inworld API key in Settings.")
        case .unauthorized: String(localized: "Check your Inworld API key and its permissions.")
        case .quotaExceeded: String(localized: "Your Inworld account is out of credits.")
        case .rateLimited: String(localized: "Inworld is busy. Try again in a moment.")
        case .server(400), .server(413), .invalidResponse:
            String(localized: "This model couldn’t complete the request. Try a different model or a shorter transcript.")
        default: String(localized: "Check your connection and try again.")
        }
    }
}
