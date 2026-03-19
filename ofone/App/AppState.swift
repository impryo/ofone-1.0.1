import SwiftUI
import Combine

/// Глобальное состояние приложения. Живёт на верхнем уровне,
/// передаётся вниз через @EnvironmentObject.
final class AppState: ObservableObject {

    // MARK: - Services (Core layer)
    let bluetoothService  = BluetoothService()
    let cryptoService     = CryptoService()
    let meshRouter        = MeshRouter()
    let storageService    = StorageService()

    // MARK: - App state
    @Published var currentUser: LocalUser?
    @Published var isOnboarded: Bool = false
    @Published var activeTab: Tab = .conversations

    enum Tab: Hashable {
        case conversations, contacts, settings
    }

    init() {
        isOnboarded = UserDefaults.standard.bool(forKey: "isOnboarded")
        currentUser = storageService.loadLocalUser()

        // Связываем сервисы
        bluetoothService.meshRouter = meshRouter
        meshRouter.cryptoService    = cryptoService
        meshRouter.storageService   = storageService
    }

    func completeOnboarding(user: LocalUser) {
        self.currentUser = user
        self.isOnboarded = true
        storageService.saveLocalUser(user)
        UserDefaults.standard.set(true, forKey: "isOnboarded")
        bluetoothService.startAdvertising(user: user)
        bluetoothService.startScanning()
    }
}
