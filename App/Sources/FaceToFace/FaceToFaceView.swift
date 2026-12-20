import TranslatorCore
import UIKit

/// The conversation split for two people facing each other across the phone.
/// The far half is upside down and reads in From; the near half reads in To.
final class FaceToFaceView: UIView {
    var onChooseLanguage: ((LanguagePickerViewController.Mode) -> Void)? {
        didSet {
            for half in halves {
                half.onChooseLanguage = { [weak self, mode = half.mode] in self?.onChooseLanguage?(mode) }
            }
        }
    }
    var onCopy: ((String) -> Void)? {
        didSet { for half in halves { half.onCopy = onCopy } }
    }

    private let far: FaceToFaceHalf
    private let near: FaceToFaceHalf
    private var halves: [FaceToFaceHalf] { [far, near] }
    private var shownLanguages: [TranslationLanguage?] = []

    init(viewModel: TranslationViewModel) {
        far = FaceToFaceHalf(viewModel: viewModel, mode: .source)
        near = FaceToFaceHalf(viewModel: viewModel, mode: .target)
        super.init(frame: .zero)
        backgroundColor = TranslationTheme.canvas
        far.transform = CGAffineTransform(rotationAngle: .pi)

        let divider = UIView()
        divider.backgroundColor = TranslationTheme.outline
        let stack = UIStackView(arrangedSubviews: [far, divider, near])
        stack.axis = .vertical
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            far.heightAnchor.constraint(equalTo: near.heightAnchor),
            divider.heightAnchor.constraint(equalToConstant: 1),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Redraws both halves from the conversation as it is now.
    func reload() {
        shownLanguages = halves.map(\.language)
        for half in halves {
            half.renderHeading()
            half.reload()
        }
    }

    /// Updates the headings, and the turns when a language changed.
    func renderLanguages() {
        guard shownLanguages == halves.map(\.language) else {
            reload()
            return
        }
        for half in halves { half.renderHeading() }
    }

    func apply(_ changes: TranslationViewModel.PhraseChanges) {
        for half in halves { half.apply(changes) }
    }

    func showSpokenWord(_ range: NSRange?, for id: PhraseID) {
        for half in halves { half.showSpokenWord(range, for: id) }
    }
}
