import SwiftUI
import UIKit

@main
struct TestModApp: App {
    var body: some Scene {
        WindowGroup {
            TestTabs()
                .ignoresSafeArea()
                .onAppear { StartOwnMod() }
        }
    }
}

private struct TestTabs: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UITabBarController {
        let tabs = UITabBarController()
        tabs.viewControllers = [
            makeTab("Панель", icon: "rectangle.bottomthird.inset.filled", text: "Проверь цвет, углы и возврат стандартной панели."),
            makeTab("Переходы", icon: "arrow.left.arrow.right", text: "Переключай вкладки и проверь, сохраняется ли выбранный стиль."),
            makeTab("Отчёты", icon: "doc.text", text: "В меню мода можно отправить журнал на свой ПК.")
        ]
        return tabs
    }

    func updateUIViewController(_ controller: UITabBarController, context: Context) {}

    private func makeTab(_ name: String, icon: String, text: String) -> UIViewController {
        let screen = UIHostingController(rootView: TestScreen(title: name, text: text))
        screen.tabBarItem = UITabBarItem(title: name, image: UIImage(systemName: icon), tag: 0)
        return screen
    }
}

private struct TestScreen: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            Text(text).foregroundStyle(.secondary)
            Button("Открыть меню мода") { ModCore.shared.openMenu() }
                .buttonStyle(.borderedProminent)
            Text("Можно также удерживать экран тремя пальцами.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(28)
        .padding(.top, 44)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .systemGroupedBackground))
    }
}
