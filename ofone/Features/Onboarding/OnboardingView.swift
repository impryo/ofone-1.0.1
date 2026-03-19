import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var appState: AppState

    @State private var name = ""
    @State private var selectedEmoji = "👤"
    @State private var step: Step = .welcome
    @State private var isCreating = false

    private let emojiOptions = ["👤","🦊","🐺","🦁","🐉","🌙","⚡️","🔥","🎭","🌊","🎯","🛸"]

    enum Step { case welcome, profile, ready }

    var body: some View {
        ZStack {
            Color.mtBackground.ignoresSafeArea()

            // Background glow
            Circle()
                .fill(Color.mtAccent.opacity(0.08))
                .frame(width: 400, height: 400)
                .blur(radius: 80)
                .offset(y: -100)

            VStack(spacing: 0) {
                Spacer()

                switch step {
                case .welcome: welcomeContent
                case .profile: profileContent
                case .ready:   readyContent
                }

                Spacer()

                // Progress dots
                HStack(spacing: 6) {
                    ForEach(0..<3) { i in
                        Capsule()
                            .fill(stepIndex == i ? Color.mtAccent : Color.mtBorder)
                            .frame(width: stepIndex == i ? 20 : 6, height: 6)
                            .animation(.spring(), value: stepIndex)
                    }
                }
                .padding(.bottom, 40)
            }
            .padding(.horizontal, 32)
        }
    }

    private var stepIndex: Int {
        switch step { case .welcome: return 0; case .profile: return 1; case .ready: return 2 }
    }

    // MARK: - Welcome
    private var welcomeContent: some View {
        VStack(spacing: MT.lg) {
            Text("🔒")
                .font(.system(size: 72))

            VStack(spacing: MT.sm) {
                Text("MeshTalk")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundColor(.mtTextPrimary)

                Text("Зашифрованные сообщения\nбез интернета · через Bluetooth")
                    .font(.mtBody)
                    .foregroundColor(.mtTextSecondary)
                    .multilineTextAlignment(.center)
            }

            VStack(alignment: .leading, spacing: MT.sm) {
                featureRow("🔐", "E2E шифрование каждого сообщения")
                featureRow("📡", "Работает без Wi-Fi и сотовой сети")
                featureRow("🕸️", "Mesh-сеть: сообщения прыгают между устройствами")
                featureRow("🗝️", "Ключи хранятся только у тебя")
            }
            .padding(MT.md)
            .mtCard()

            MTButton(title: "Начать") { withAnimation { step = .profile } }
        }
    }

    // MARK: - Profile
    private var profileContent: some View {
        VStack(spacing: MT.lg) {
            Text("Создай профиль")
                .font(.mtTitle)
                .foregroundColor(.mtTextPrimary)

            Text("Твоё имя будет видно контактам рядом")
                .font(.mtBody)
                .foregroundColor(.mtTextSecondary)
                .multilineTextAlignment(.center)

            // Avatar picker
            Text(selectedEmoji).font(.system(size: 64))

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: MT.sm) {
                ForEach(emojiOptions, id: \.self) { emoji in
                    Text(emoji)
                        .font(.system(size: 28))
                        .frame(width: 44, height: 44)
                        .background(selectedEmoji == emoji ? Color.mtAccentSoft : Color.clear)
                        .cornerRadius(MT.cornerSm)
                        .overlay(
                            RoundedRectangle(cornerRadius: MT.cornerSm)
                                .strokeBorder(selectedEmoji == emoji ? Color.mtAccent : Color.clear, lineWidth: 1.5)
                        )
                        .onTapGesture { selectedEmoji = emoji }
                }
            }

            // Name field
            VStack(alignment: .leading, spacing: MT.xs) {
                Text("Имя").font(.mtSmall).foregroundColor(.mtTextSecondary)
                TextField("Например, Алекс", text: $name)
                    .font(.mtBody)
                    .foregroundColor(.mtTextPrimary)
                    .padding(MT.md)
                    .background(Color.mtSurface2)
                    .cornerRadius(MT.cornerSm)
                    .overlay(
                        RoundedRectangle(cornerRadius: MT.cornerSm)
                            .strokeBorder(name.isEmpty ? Color.mtBorder : Color.mtAccent, lineWidth: 1)
                    )
                    .autocorrectionDisabled()
            }

            MTButton(title: "Продолжить", disabled: name.trimmingCharacters(in: .whitespaces).isEmpty) {
                withAnimation { step = .ready }
            }
        }
    }

    // MARK: - Ready
    private var readyContent: some View {
        VStack(spacing: MT.lg) {
            ZStack {
                Circle().fill(Color.mtAccentSoft).frame(width: 100, height: 100)
                Text(selectedEmoji).font(.system(size: 48))
            }

            Text(name).font(.mtTitle).foregroundColor(.mtTextPrimary)

            VStack(spacing: MT.sm) {
                Text("Всё готово").font(.system(size: 28, weight: .bold, design: .rounded)).foregroundColor(.mtTextPrimary)
                Text("Приложение генерирует твои\nкриптографические ключи")
                    .font(.mtBody).foregroundColor(.mtTextSecondary).multilineTextAlignment(.center)
            }

            MTButton(title: isCreating ? "Генерируем ключи..." : "Войти в сеть",
                     disabled: isCreating) {
                createUser()
            }
        }
    }

    private func featureRow(_ icon: String, _ text: String) -> some View {
        HStack(spacing: MT.sm) {
            Text(icon)
            Text(text).font(.mtBody).foregroundColor(.mtTextSecondary)
        }
    }

    private func createUser() {
        isCreating = true
        // Ключи генерируются в CryptoService при инициализации AppState
        let pubKey = appState.cryptoService.signingPublicKeyData
        let user = LocalUser(
            displayName: name.trimmingCharacters(in: .whitespaces),
            avatarEmoji: selectedEmoji,
            publicKeyData: pubKey
        )
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            appState.completeOnboarding(user: user)
        }
    }
}

// MARK: - MTButton
struct MTButton: View {
    let title: String
    var disabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.mtHeadline)
                .foregroundColor(disabled ? .mtTextSecondary : .white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(disabled ? Color.mtSurface2 : Color.mtAccent)
                .cornerRadius(MT.cornerMd)
        }
        .disabled(disabled)
        .animation(.easeInOut(duration: 0.2), value: disabled)
    }
}
