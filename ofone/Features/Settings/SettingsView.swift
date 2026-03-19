import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var showClearAlert = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.mtBackground.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: MT.md) {
                        profileCard
                        btStatusCard
                        securityCard
                        dangerCard
                    }
                    .padding(MT.md)
                }
            }
            .navigationTitle("Настройки")
        }
        .alert("Удалить все данные?", isPresented: $showClearAlert) {
            Button("Удалить", role: .destructive) {
                appState.storageService.clearAll()
                UserDefaults.standard.set(false, forKey: "isOnboarded")
                appState.isOnboarded = false
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Все сообщения и контакты будут удалены безвозвратно.")
        }
    }

    // MARK: - Profile card
    private var profileCard: some View {
        VStack(spacing: MT.md) {
            HStack(spacing: MT.md) {
                ZStack {
                    Circle().fill(Color.mtAccentSoft).frame(width: 60, height: 60)
                    Text(appState.currentUser?.avatarEmoji ?? "👤")
                        .font(.system(size: 30))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(appState.currentUser?.displayName ?? "—")
                        .font(.mtTitle).foregroundColor(.mtTextPrimary)
                    Text("Локальный пользователь")
                        .font(.mtSmall).foregroundColor(.mtTextSecondary)
                }
                Spacer()
            }
        }
        .padding(MT.md)
        .mtCard()
    }

    // MARK: - BT status card
    private var btStatusCard: some View {
        VStack(alignment: .leading, spacing: MT.sm) {
            Label("Bluetooth", systemImage: "antenna.radiowaves.left.and.right")
                .font(.mtHeadline).foregroundColor(.mtTextPrimary)

            Divider().background(Color.mtBorder)

            btStatusRow
        }
        .padding(MT.md)
        .mtCard()
    }

    private var btStatusRow: some View {
        HStack {
            Text("Статус").font(.mtBody).foregroundColor(.mtTextSecondary)
            Spacer()
            HStack(spacing: 5) {
                Circle()
                    .fill(btColor)
                    .frame(width: 8, height: 8)
                Text(btLabel)
                    .font(.mtSmall).foregroundColor(.mtTextPrimary)
            }
        }
    }

    private var btLabel: String {
        switch appState.bluetoothService.connectionState {
        case .idle:          return "Выключен"
        case .scanning:      return "Поиск..."
        case .advertising:   return "Видим для других"
        case .connected(let n): return "\(n) устр. рядом"
        }
    }

    private var btColor: Color {
        switch appState.bluetoothService.connectionState {
        case .idle:       return .mtTextSecondary
        case .scanning:   return .mtTextSecondary
        case .advertising: return Color.yellow
        case .connected:  return .mtGreen
        }
    }

    // MARK: - Security card
    private var securityCard: some View {
        VStack(alignment: .leading, spacing: MT.sm) {
            Label("Безопасность", systemImage: "lock.shield.fill")
                .font(.mtHeadline).foregroundColor(.mtTextPrimary)

            Divider().background(Color.mtBorder)

            settingsRow("Шифрование", value: "Curve25519 + AES-GCM")
            settingsRow("Подпись", value: "Ed25519")
            settingsRow("Транспорт", value: "MPC (обязательное)")

            if let pubKey = appState.currentUser?.publicKeyData {
                Divider().background(Color.mtBorder)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Публичный ключ (отпечаток)")
                        .font(.mtSmall).foregroundColor(.mtTextSecondary)
                    Text(pubKey.prefix(20).hexString + "...")
                        .font(.mtCaption).foregroundColor(.mtTextPrimary)
                }
            }
        }
        .padding(MT.md)
        .mtCard()
    }

    private func settingsRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label).font(.mtBody).foregroundColor(.mtTextSecondary)
            Spacer()
            Text(value).font(.mtSmall).foregroundColor(.mtTextPrimary)
        }
    }

    // MARK: - Danger zone
    private var dangerCard: some View {
        Button(action: { showClearAlert = true }) {
            HStack {
                Image(systemName: "trash.fill")
                Text("Удалить все данные")
                    .font(.mtHeadline)
            }
            .foregroundColor(.red)
            .frame(maxWidth: .infinity)
            .padding(MT.md)
            .background(Color.red.opacity(0.08))
            .cornerRadius(MT.cornerMd)
            .overlay(
                RoundedRectangle(cornerRadius: MT.cornerMd)
                    .strokeBorder(Color.red.opacity(0.3), lineWidth: 0.5)
            )
        }
    }
}

// MARK: - Data hex helper
private extension Data {
    var hexString: String {
        map { String(format: "%02x", $0) }.joined()
    }
}
