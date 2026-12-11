# Pawlet iOS

SwiftUI ile yazılan iOS sürümü. Android kaynağı: Pawlet1-0/pawletcodeps.

- `PawletCore/`: oyun çekirdeği (Swift paketi). Ortak `game-data.json` burada
  (`Sources/PawletCore/Resources/`); Android'den gelen dosyanın kopyası, kimlikler değişmez.
- `Pawlet/`: SwiftUI uygulaması. Xcode projesi `project.yml`'den XcodeGen ile üretilir.
- Günlük görevler Java `Random` + `Collections.shuffle` kopyasıyla seçilir;
  `game-data.json` içindeki test tarihleri testlerde doğrulanır.

Derleme ve testler GitHub Actions'ta macOS üzerinde çalışır (`.github/workflows/ios.yml`).

## Adımlar
1. Temel oyun: veri, ihtiyaçlar, ruh hali, altın, seviye, görevler ✓
2. Hayvan, oda ve editör çizimleri
3. Mini oyunlar
4. Widget ve Dynamic Island
5. Reklam, premium, ikonlar
6. TestFlight
