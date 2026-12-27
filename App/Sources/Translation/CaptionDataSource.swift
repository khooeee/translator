import TranslatorCore
import UIKit

/// The rows of a captions table: one section with a row for each phrase.
final class CaptionDataSource: UITableViewDiffableDataSource<Int, PhraseID> {
    /// Shows `phrases` after `changes` to them. `completion` hears whether the rows animated.
    func apply(
        _ changes: TranslationViewModel.PhraseChanges,
        to phrases: [Phrase],
        completion: @escaping (_ animated: Bool) -> Void
    ) {
        var snapshot = self.snapshot()
        let structureChanged = !changes.inserted.isEmpty || !changes.removed.isEmpty
        if structureChanged || snapshot.numberOfSections == 0 {
            snapshot = Self.snapshot(of: phrases)
        }
        let updated = changes.updated.filter { snapshot.indexOfItem($0) != nil }
        if !updated.isEmpty {
            snapshot.reconfigureItems(updated)
        }
        // Revisions arrive many times a second; animating each one makes the
        // list shimmer, so only insertions and removals animate.
        let animate = structureChanged && !UIAccessibility.isReduceMotionEnabled
        apply(snapshot, animatingDifferences: animate) { completion(animate) }
    }

    /// Redraws every row.
    func reload(_ phrases: [Phrase], completion: @escaping () -> Void) {
        applySnapshotUsingReloadData(Self.snapshot(of: phrases), completion: completion)
    }

    private static func snapshot(of phrases: [Phrase]) -> NSDiffableDataSourceSnapshot<Int, PhraseID> {
        var snapshot = NSDiffableDataSourceSnapshot<Int, PhraseID>()
        snapshot.appendSections([0])
        snapshot.appendItems(phrases.map(\.id))
        return snapshot
    }
}
