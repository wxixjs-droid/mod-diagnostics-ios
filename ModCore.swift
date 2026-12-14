import UIKit

@MainActor
final class ModCore: NSObject {
    static let shared = ModCore(start: ())
    private let diagnostics = ModDiagnostics(version: "0.2.0")
    private weak var bar: UITabBar?
    private var originalTint: UIColor?
    private var originalRadius: CGFloat = 0
    private var originalClipping = false
    private weak var window: UIWindow?
    private weak var gesture: UILongPressGestureRecognizer?
    private var lastSelection: UIColor?
    private let receiver = URL(string: "http://192.168.1.101:18766/report")

    private init(start: Void) {
        super.init()
        diagnostics.record(.started)
        NotificationCenter.default.addObserver(
            self, selector: #selector(windowBecameKey(_:)),
            name: UIWindow.didBecomeKeyNotification, object: nil
        )
        for scene in UIApplication.shared.connectedScenes {
            if let keyWindow = (scene as? UIWindowScene)?.windows.first(where: { $0.isKeyWindow }) {
                attach(to: keyWindow)
            }
        }
    }

    @objc private func windowBecameKey(_ notification: Notification) {
        if let keyWindow = notification.object as? UIWindow {
            attach(to: keyWindow)
        }
    }

    private func attach(to keyWindow: UIWindow) {
        guard window !== keyWindow else { return }
        if let gesture { window?.removeGestureRecognizer(gesture) }
        let recognizer = UILongPressGestureRecognizer(target: self, action: #selector(openFromGesture(_:)))
        recognizer.numberOfTouchesRequired = 3
        recognizer.minimumPressDuration = 0.7
        recognizer.cancelsTouchesInView = false
        keyWindow.addGestureRecognizer(recognizer)
        gesture = recognizer
        window = keyWindow
    }

    @objc private func openFromGesture(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began { openMenu() }
    }

    private func visibleController(_ root: UIViewController) -> UIViewController {
        if let presented = root.presentedViewController { return visibleController(presented) }
        if let navigation = root as? UINavigationController, let child = navigation.visibleViewController {
            return visibleController(child)
        }
        if let tabs = root as? UITabBarController, let selected = tabs.selectedViewController {
            return visibleController(selected)
        }
        return root
    }

    private func firstTabBar(in view: UIView) -> UITabBar? {
        guard !view.isHidden else { return nil }
        if let tabBar = view as? UITabBar { return tabBar }
        for child in view.subviews {
            if let result = firstTabBar(in: child) { return result }
        }
        return nil
    }

    private func remember(_ newBar: UITabBar) {
        if bar === newBar { return }
        restore()
        bar = newBar
        originalTint = newBar.tintColor
        originalRadius = newBar.layer.cornerRadius
        originalClipping = newBar.clipsToBounds
    }

    private func restore() {
        bar?.tintColor = originalTint
        bar?.layer.cornerRadius = originalRadius
        bar?.clipsToBounds = originalClipping
        lastSelection = nil
    }

    private func apply(to tabBar: UITabBar, color: UIColor, rounding: Bool) {
        remember(tabBar)
        lastSelection = color
        tabBar.tintColor = color
        tabBar.layer.cornerRadius = rounding ? 16 : originalRadius
        tabBar.clipsToBounds = rounding || originalClipping
        diagnostics.record(.styleChanged)
    }

    func openMenu() {
        guard let root = window?.rootViewController else { return }
        let owner = visibleController(root)
        guard !(owner is UIAlertController) else { return }
        let candidate = root.viewIfLoaded.flatMap { firstTabBar(in: $0) }
        diagnostics.record(.settingsOpened)
        diagnostics.record(candidate == nil ? .tabBarUnavailable : .tabBarReady)
        let menu = UIAlertController(
            title: "Настройки мода",
            message: candidate == nil ? "На этом экране стандартная нижняя панель не найдена." : nil,
            preferredStyle: .alert
        )
        if let candidate {
            menu.addAction(UIAlertAction(title: "Бирюзовый цвет", style: .default) { [weak self, weak candidate] _ in
                guard let self, let candidate else { return }
                self.apply(to: candidate, color: .systemTeal, rounding: false)
            })
            menu.addAction(UIAlertAction(title: "Розовый цвет и скругление", style: .default) { [weak self, weak candidate] _ in
                guard let self, let candidate else { return }
                self.apply(to: candidate, color: .systemPink, rounding: true)
            })
        }
        if lastSelection != nil {
            menu.addAction(UIAlertAction(title: "Вернуть обычную панель", style: .default) { [weak self] _ in
                self?.restore()
                self?.diagnostics.record(.styleRestored)
            })
        }
        menu.addAction(UIAlertAction(title: "Отправить отчёт", style: .default) { [weak self, weak owner] _ in
            // Present after UIKit dismisses the menu.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                if let owner { self?.askForKey(from: owner) }
            }
        })
        menu.addAction(UIAlertAction(title: "Закрыть", style: .cancel))
        owner.present(menu, animated: true)
    }

    private func askForKey(from owner: UIViewController) {
        let form = UIAlertController(title: "Отчёт на ПК", message: "Введи ключ из access-key.txt.", preferredStyle: .alert)
        form.addTextField { field in
            field.isSecureTextEntry = true
            field.placeholder = "Ключ"
        }
        form.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        form.addAction(UIAlertAction(title: "Отправить", style: .default) { [weak self, weak form, weak owner] _ in
            guard let self, let owner, let receiver = self.receiver else { return }
            let key = form?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            self.diagnostics.record(.manualTest)
            Task {
                let message: String
                do {
                    try await self.diagnostics.send(to: receiver, accessKey: key)
                    message = "Отчёт сохранён на компьютере."
                } catch ModDiagnostics.SendError.receiverRejected(403) {
                    message = "Приёмник отклонил ключ."
                } catch {
                    message = "Отправка не удалась. Проверь локальную сеть и приёмник."
                }
                try? await Task.sleep(nanoseconds: 350_000_000)
                guard owner.presentedViewController == nil else { return }
                let result = UIAlertController(title: "Диагностика", message: message, preferredStyle: .alert)
                result.addAction(UIAlertAction(title: "OK", style: .cancel))
                owner.present(result, animated: true)
            }
        })
        owner.present(form, animated: true)
    }
}

@_cdecl("StartOwnMod")
public func StartOwnMod() {
    DispatchQueue.main.async { _ = ModCore.shared }
}
