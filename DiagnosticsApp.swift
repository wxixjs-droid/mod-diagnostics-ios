import SwiftUI

@main
@MainActor
struct DiagnosticsApp: App {
    private let diagnostics = ModDiagnostics(version: "0.1.0")

    var body: some Scene {
        WindowGroup {
            ReportScreen(diagnostics: diagnostics)
        }
    }
}

@MainActor
private struct ReportScreen: View {
    let diagnostics: ModDiagnostics
    @State private var address = "http://192.168.1.101:18766/report"
    @State private var key = ""
    @State private var status = ""
    @State private var isSending = false
    @State private var didOpen = false

    var body: some View {
        NavigationView {
            Form {
                Section("Приёмник на ПК") {
                    TextField("Адрес приёмника", text: $address)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Ключ из access-key.txt", text: $key)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section {
                    Button(isSending ? "Отправляю…" : "Отправить тестовый отчёт") {
                        send()
                    }
                    .disabled(isSending || key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if !status.isEmpty {
                        Text(status)
                    }
                }
            }
            .disabled(isSending)
            .navigationTitle("Диагностика")
        }
        .navigationViewStyle(.stack)
        .onAppear {
            guard !didOpen else { return }
            didOpen = true
            diagnostics.record(.started)
            diagnostics.record(.settingsOpened)
        }
    }

    private func send() {
        guard let receiver = URL(string: address.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            status = "Проверь адрес приёмника."
            return
        }
        let accessKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        isSending = true
        status = ""
        diagnostics.record(.manualTest)
        Task {
            defer { isSending = false }
            do {
                try await diagnostics.send(to: receiver, accessKey: accessKey)
                status = "Отчёт сохранён на компьютере."
            } catch ModDiagnostics.SendError.invalidReceiver {
                status = "Проверь адрес. Он должен заканчиваться на /report."
            } catch ModDiagnostics.SendError.receiverRejected(let code) {
                status = code == 403 ? "Приёмник отклонил ключ. Проверь его." : "Ошибка приёмника (\(code))."
            } catch {
                status = "Не удалось отправить отчёт. Проверь сеть, доступ к локальной сети и приёмник."
            }
        }
    }
}
