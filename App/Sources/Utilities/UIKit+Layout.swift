import UIKit

extension UIView {
    /// Adds subviews with Auto Layout enabled.
    func addSubviews(_ views: UIView...) {
        views.forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }
    }

    func pinEdges(to other: UIView, insets: UIEdgeInsets = .zero) {
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: other.topAnchor, constant: insets.top),
            leadingAnchor.constraint(equalTo: other.leadingAnchor, constant: insets.left),
            trailingAnchor.constraint(equalTo: other.trailingAnchor, constant: -insets.right),
            bottomAnchor.constraint(equalTo: other.bottomAnchor, constant: -insets.bottom)
        ])
    }
}

extension UIViewController {
    func presentError(_ error: Error) {
        let alert = UIAlertController(title: L10n.tr("error.title"), message: error.localizedDescription, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L10n.tr("common.ok"), style: .default))
        present(alert, animated: true)
    }

    func confirmDestructive(title: String, message: String?, action: String, sourceItem: UIPopoverPresentationControllerSourceItem?,
                            handler: @escaping () -> Void) {
        let sheet = UIAlertController(title: title, message: message, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: action, style: .destructive) { _ in handler() })
        sheet.addAction(UIAlertAction(title: L10n.tr("common.cancel"), style: .cancel))
        sheet.popoverPresentationController?.sourceItem = sourceItem
        present(sheet, animated: true)
    }
}

extension UITableView {
    /// Typed dequeue; a mismatch is a programmer error caught immediately in development.
    func dequeue<Cell: UITableViewCell>(_ identifier: String, for indexPath: IndexPath) -> Cell {
        guard let cell = dequeueReusableCell(withIdentifier: identifier, for: indexPath) as? Cell else {
            preconditionFailure("Cell \(identifier) is not registered as \(Cell.self)")
        }
        return cell
    }
}
