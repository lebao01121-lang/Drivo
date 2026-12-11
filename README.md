# Drivo — Ứng dụng Cho thuê Xe ô tô Tự lái (Flutter / Dart)

Nền tảng trung gian công nghệ kết nối **Chủ xe cá nhân & Bãi xe truyền thống** với **Khách thuê xe tự lái** theo kiến trúc **Single-App, Dual-Role**, phát triển bằng **Flutter (Dart) trên Android Studio**.

- **Lộ trình sản phẩm & kỹ thuật chi tiết:** xem [lotrinh.md](lotrinh.md)
- **Hướng dẫn cài đặt Android Studio (Windows) & đưa mã nguồn lên GitHub:** xem [docs/SETUP_ANDROID_STUDIO.md](docs/SETUP_ANDROID_STUDIO.md)

---

## 1. Ranh giới kiến trúc hệ thống

| Cấu phần | Công nghệ | Repo |
|---|---|---|
| Mobile App Dual-Role (Android & iOS) | **Flutter 3.50+ / Dart 3.14+** + plugin native Kotlin/Swift | Repo này (`drivo-mobile`) |
| Web Marketplace chuẩn SEO, B2B Portal & Admin | **Next.js (SSR/ISR)** | Repo web riêng |
| Backend Core (Booking, Ledger, Tax Engine, TGTT, Chat, IoT) | NestJS / Go / Spring Boot + PostgreSQL/PostGIS + Redis | Repo backend riêng |

> **Lưu ý nền tảng iOS:** Android Studio trên Windows build/debug trực tiếp Android (APK/AAB). Để build, ký và phát hành iOS (App Store / TestFlight) **bắt buộc cần macOS + Xcode** (máy Mac cục bộ và/hoặc CI macOS như Codemagic / GitHub Actions `macos-*`).

---

## 2. Cấu trúc Monorepo (Dart Pub Workspaces)

```text
Drivo/
├── pubspec.yaml                  # Workspace root (Dart pub workspaces)
├── melos.yaml                    # Script vận hành monorepo
├── analysis_options.yaml         # Strict lints dùng chung toàn workspace
├── lotrinh.md                    # Lộ trình xây dựng sản phẩm & kỹ thuật v2.0
├── config/                       # Cấu hình công khai --dart-define-from-file (KHÔNG bí mật)
│   ├── dev.json
│   ├── staging.json
│   └── prod.json
├── .run/                         # Android Studio Run Configurations (Dev / Staging / Prod)
├── .github/                      # CI workflow, PR & Issue templates
├── apps/
│   └── drivo_app/                # Ứng dụng Flutter Dual-Role (Clean Architecture + Feature-First)
│       ├── android/              # build.gradle.kts (3 flavor), ProGuard, AndroidManifest tối thiểu
│       ├── ios/                  # Khung iOS chuẩn Flutter
│       └── lib/
│           ├── main.dart / bootstrap.dart
│           ├── app/              # DrivoApp, AppEnv, GoRouter 2 shell (/r/* và /o/*)
│           ├── core/             # network, security, storage
│           ├── shared/           # SessionState Dual-Role, shared widgets
│           └── features/         # renter/*, owner/*, handover, chat, payment, ekyc...
├── packages/
│   ├── drivo_core/               # Money (VND int), Result, AppFailure, AppEnv
│   ├── drivo_design_system/      # DrivoTheme 2 vai trò, DrivoPriceBadge, DrivoRoleBanner
│   ├── drivo_l10n/               # Chuỗi đa ngôn ngữ (vi mặc định, en)
│   ├── drivo_api_client/         # REST client (sinh từ OpenAPI Backend)
│   └── drivo_analytics/          # Wrapper Analytics/Crashlytics có PiiRedactor
└── plugins/                      # Khung plugin native (Pigeon): eKYC, watermark video, keyless, secure screen
```

---

## 3. Khởi chạy nhanh trên Windows (PowerShell 5.1)

Yêu cầu: Flutter `3.50.1` (Dart `3.14.0`), Android Studio + plugin Flutter/Dart, bật **Windows Developer Mode**.

```powershell
# 1. Cài dependencies cho toàn bộ workspace (chạy tại thư mục gốc d:\github\Drivo)
flutter pub get

# 2. Chạy kiểm tra định dạng, phân tích tĩnh và test
dart format --output=none --set-exit-if-changed apps packages
flutter analyze apps/drivo_app packages/drivo_core packages/drivo_design_system packages/drivo_l10n packages/drivo_api_client packages/drivo_analytics

# 3. Chạy unit test & widget test
Push-Location packages\drivo_core; flutter test; Pop-Location
Push-Location packages\drivo_design_system; flutter test; Pop-Location
Push-Location apps\drivo_app; flutter test; Pop-Location
```

### Chạy ứng dụng trên Android Studio

1. Mở thư mục gốc `d:\github\Drivo` trong Android Studio, cấu hình **Settings → Languages & Frameworks → Flutter** (trỏ tới thư mục Flutter SDK, ví dụ `D:\dev\flutter`) và bật Dart support trong **Languages & Frameworks → Dart**.
   *(Nếu muốn mở riêng app mà không cần cấu hình thêm ở root, bạn cũng có thể mở trực tiếp `d:\github\Drivo\apps\drivo_app`.)*
2. Mở **`Device Manager`** (biểu tượng điện thoại bên phải Android Studio) và khởi chạy máy ảo Android (ví dụ **`Medium Phone`**) hoặc cắm điện thoại Android đã bật USB Debugging.
3. Trên thanh công cụ trên cùng, chọn một trong 3 cấu hình đã dựng sẵn trong `.run/`:
   - **Drivo Dev** (`vn.drivo.app.dev` · `config/dev.json`)
   - **Drivo Staging** (`vn.drivo.app.stg` · `config/staging.json`)
   - **Drivo Prod** (`vn.drivo.app` · `config/prod.json`)
4. Bấm **Run (`▶`)** hoặc **Debug (`🐞`)**.

Hoặc chạy bằng dòng lệnh từ `apps/drivo_app`:

```powershell
Push-Location apps\drivo_app
flutter run --flavor dev --dart-define-from-file=../../config/dev.json
Pop-Location
```

---

## 4. Quy ước Git & Bảo mật

- **Nhánh:** `main` (ổn định phát hành), `develop` (tích hợp), nhánh tính năng `feat/<mô-tả>`, sửa lỗi `fix/<mô-tả>`.
- **Commit:** Conventional Commits (`feat(renter): ...`, `fix(owner): ...`, `chore(ci): ...`).
- **Tuyệt đối không commit bí mật:** `*.jks`, `*.keystore`, `key.properties`, `google-services.json`, `GoogleService-Info.plist`, `.env*`, `*.p12`, `*.mobileprovision` đều đã bị chặn trong `.gitignore`.
- **Tuân thủ dữ liệu cá nhân (Luật BVDLCN 91/2025/QH15 + NĐ 356/2025):** không log CCCD, SĐT, biển số xe, dữ liệu sinh trắc hay thông tin tài khoản; luôn lọc qua `PiiRedactor`.
