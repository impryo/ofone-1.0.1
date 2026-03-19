# MeshTalk — Офлайн мессенджер для iOS

Зашифрованные сообщения через Bluetooth без интернета. Работает через MultipeerConnectivity (Apple).

---

## Структура проекта

```
MeshTalk/
│
├── App/
│   ├── MeshTalkApp.swift       # @main — точка входа
│   ├── AppState.swift          # Глобальное состояние, DI-контейнер
│   └── RootView.swift          # Роутинг: онбординг / основной экран
│
├── Core/                       # Бизнес-логика, никогда не импортирует SwiftUI
│   ├── Models/
│   │   └── Models.swift        # LocalUser, Contact, Message, MeshPacket, ...
│   ├── Bluetooth/
│   │   └── BluetoothService.swift  # MultipeerConnectivity: обнаружение + передача
│   ├── Crypto/
│   │   └── CryptoService.swift     # Curve25519 ECDH, AES-GCM, Ed25519 подписи
│   ├── Mesh/
│   │   └── MeshRouter.swift        # Роутинг пакетов, дедупликация, ретрансляция
│   └── Storage/
│       └── StorageService.swift    # Локальная БД (UserDefaults MVP → SQLCipher)
│
├── Features/                   # UI-слой, каждая фича — отдельная папка
│   ├── MainTabView.swift
│   ├── Onboarding/
│   │   └── OnboardingView.swift    # Создание профиля, генерация ключей
│   ├── Conversations/
│   │   └── ConversationsView.swift # Список чатов
│   ├── Chat/
│   │   └── ChatView.swift          # Переписка, пузырьки сообщений
│   ├── Contacts/
│   │   └── ContactsView.swift      # Контакты рядом + сохранённые
│   └── Settings/
│       └── SettingsView.swift      # Профиль, BT-статус, безопасность
│
├── Shared/
│   ├── Theme/
│   │   └── Theme.swift         # Цвета, шрифты, отступы, ViewModifiers
│   ├── Components/             # Переиспользуемые UI-компоненты
│   ├── Extensions/             # Swift extensions
│   └── Utils/                  # Хелперы, логгеры
│
└── Resources/
    └── Info.plist              # Разрешения Bluetooth, Bonjour
```

---

## Архитектура

```
AppState (ObservableObject)
    │
    ├── BluetoothService     ←→  MultipeerConnectivity (iOS)
    │       ↓
    ├── MeshRouter           ←    получает пакеты, ретранслирует
    │       ↓
    ├── CryptoService        ←    Curve25519 + AES-GCM (Apple CryptoKit)
    │       ↓
    └── StorageService       ←    JSON/UserDefaults (замени на SQLCipher)
```

Паттерн: **MVVM + Services**
- `Core/` — чистая бизнес-логика, без SwiftUI
- `Features/` — View + ViewModel (StateObject)
- `AppState` — центральный DI-контейнер, передаётся через `@EnvironmentObject`

---

## Как запустить

1. Создай новый iOS проект в Xcode (SwiftUI, минимальная версия iOS 16)
2. Скопируй все файлы в соответствующие папки
3. Добавь `Info.plist` записи или вставь в основной Info.plist проекта
4. Собери и запусти на **реальном устройстве** (симулятор не поддерживает MPC)
5. Запусти на двух устройствах в одной комнате

---

## Что уже работает (MVP)

- ✅ Онбординг с генерацией криптоключей (Curve25519)
- ✅ Bluetooth обнаружение (MultipeerConnectivity)
- ✅ E2E шифрование сообщений (ECDH + AES-GCM)
- ✅ Подпись пакетов (Ed25519)
- ✅ Mesh-ретрансляция с TTL и дедупликацией
- ✅ Локальное хранилище сообщений и контактов
- ✅ Список чатов, экран переписки, список контактов

---

## Следующие шаги

### Этап 2 — Надёжность
- [ ] Замена UserDefaults на SQLCipher
- [ ] Очередь сообщений (отправить когда появится пир)
- [ ] Уведомления о новых сообщениях
- [ ] Подтверждения доставки (ACK-пакеты)

### Этап 3 — Голосовые звонки
- [ ] P2P звонки через AVFoundation + DTLS
- [ ] SRTP для зашифрованного аудио

### Этап 4 — Расширенный mesh
- [ ] LoRa / Meshtastic интеграция
- [ ] Android-совместимость (Nearby Connections API)
- [ ] Store-and-forward для офлайн-доставки

---

## Разрешения

| Разрешение | Зачем |
|---|---|
| NSBluetoothAlwaysUsageDescription | MultipeerConnectivity |
| NSLocalNetworkUsageDescription | Wi-Fi Direct часть MPC |
| NSBonjourServices | Discovery через MPC |

> Тестируй только на реальных устройствах. Bluetooth не работает в симуляторе.
