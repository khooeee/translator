import UIKit

/// Anything with edges to pin to: a view or one of its layout guides.
@MainActor
protocol LayoutBox {
    var topAnchor: NSLayoutYAxisAnchor { get }
    var bottomAnchor: NSLayoutYAxisAnchor { get }
    var leadingAnchor: NSLayoutXAxisAnchor { get }
    var trailingAnchor: NSLayoutXAxisAnchor { get }
}

extension UIView: LayoutBox {}
extension UILayoutGuide: LayoutBox {}

extension UIView {
    /// Fills `box`, less `insets`. `sides` replaces `box` for the leading and trailing edges.
    func pinEdges(to box: any LayoutBox, sides: (any LayoutBox)? = nil, insets: NSDirectionalEdgeInsets = .zero) {
        let sides = sides ?? box
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: box.topAnchor, constant: insets.top),
            bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -insets.bottom),
            leadingAnchor.constraint(equalTo: sides.leadingAnchor, constant: insets.leading),
            trailingAnchor.constraint(equalTo: sides.trailingAnchor, constant: -insets.trailing),
        ])
    }

    /// Fills a table cell between its side margins, `spacing` from the rows above and below.
    func pinToRow(of cell: UITableViewCell, spacing: CGFloat) {
        pinEdges(
            to: cell.contentView,
            sides: cell.contentView.layoutMarginsGuide,
            insets: NSDirectionalEdgeInsets(top: spacing, leading: 0, bottom: spacing, trailing: 0)
        )
    }
}
