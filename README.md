# Tài liệu Tổng quan Kiến trúc, Vận hành & Phát hành Thương mại DRIVO (v2.0 Complete)

Nền tảng trung gian công nghệ kết nối **Chủ xe cá nhân, Bãi xe chuyên nghiệp, Doanh nghiệp vận tải Biển vàng (NĐ 158/2024/NĐ-CP)** với **Khách thuê tự lái, Khách đặt xe có tài xế/sự kiện, Khách quốc tế (Hộ chiếu điện tử ICAO 9303) và Khách hàng Doanh nghiệp B2B** tại **5 thành phố trọng điểm Việt Nam** (**TP.HCM `SGN`**, **Hà Nội `HAN`**, **Đà Nẵng `DAD`**, **Nha Trang `CXR`**, **Phú Quốc `PQC`**).

Kho mã nguồn Monorepo này hoàn thiện trọn vẹn **4 giai đoạn phát triển (Phase 0 → MVP → V1.5 → V2.0 → Phase 4 Commercial Release Hardening)**, sẵn sàng đóng gói phát hành thương mại trên Google Play, Apple App Store và vận hành Production tại vùng hạ tầng Việt Nam:

- **Mobile App Single-App, Dual-Role (`/r/*` & `/o/*`):** Flutter `3.50.1` / Dart `3.14.0`, Clean Architecture 4 lớp, Riverpod `autoDispose`, GoRouter, Drift v2, 4 plugin native Pigeon Kotlin/Swift, song ngữ `vi`/`en` (`145/145` khóa đối xứng), SPKI Certificate Pinning (REST & WebSocket) kèm xoay vòng Remote Config, freeRASP `prod` hard-block, `drivo_secure_screen` (`FLAG_SECURE` Android + Dynamic Watermark & Blur iOS), `TempEvidenceCacheCleaner` và bản phát hành Obfuscated AAB **`29.45 MiB` (`< 40 MB`)**.
- **Backend Core & Bảo mật Thương mại (`backend/`):** NestJS 11 strict TypeScript + TypeORM/PostGIS (6 TS migrations, không tệp `.sql`), Sổ cái kép (Double-Entry Ledger), Công cụ khấu trừ thuế NĐ 117/2025, Ed25519 Tier-2 Keyless, Dual-GPS SOC 24/7, ML Risk Scorecard v2, **KMS Envelope Encryption (`AES-256-GCM` + `HMAC-SHA256` `blind_index`)**, JIT PII bắt buộc `reasonCode` + `ticketId` với bảng `pii_access_audit_logs` chỉ ghi nối (append-only), `TieredRateLimitGuard` (6 nhóm), `AppCheckGuard`, cùng hệ thống quan sát SRE (`/v1/health/live`, `/v1/health/ready`, `/v1/metrics` không PII, `ContinuousInvariantVerifierService` 6 bất biến).
- **3 Cổng Web Next.js 15 Standalone (`web/`):** `/` Marketplace SEO song ngữ `VI | EN` 5 thành phố + 3 tuyến Biển vàng (`/co-tai-xe`, `/empty-leg`, `/rfq-su-kien`), `/b2b/*` Cổng Doanh nghiệp & Kho VAT TT78, `/admin/*` 13 bàn vận hành kèm SOC 24/7 & Gate 3 Scorecard, cùng `/api/health` và container `node:22-alpine` non-root (`USER nextjs`).
- **Hợp đồng API Hợp nhất (`openapi/openapi.yaml`):** OpenAPI `3.0.3` phiên bản `2.0.0` (**200 paths · 218 operations · 194 schemas**), đồng thời bảo toàn đầy đủ 3 thế hệ lịch sử (`openapi-v0.yaml` 83 paths, `openapi-v1.5.yaml` 134 paths, `openapi-v2.0.yaml` 190 paths).
- **Tự động hóa Tuân thủ, Hạ tầng VN & Phát hành Store:** Bộ quét `scripts/drivo_compliance_audit.mjs` (6 cổng kiểm định, `0` vi phạm), `scripts/release_rollback_guard.mjs` (chốt chặn Crash-Free `>= 99.5%`), Fastlane Staged Rollout (`5% → 20% → 50% → 100%` & iOS 7-Day Phased Release), `deploy/production-vn-stack.yaml`, `deploy/alerts-rules.yaml` và 3 pipeline GitHub Actions.

---

## 1. Tiến trình Kiến trúc 18 Tháng & Chuẩn hóa Thương mại (Phase 0 → Phase 4)

| Giai đoạn | Mục tiêu & Cột mốc | Các phân hệ cốt lõi đã hoàn thiện |
|---|---|---|
| **Phase 0 — Foundation** *(Tháng 1–2)* | Nền móng kỹ thuật, tuân thủ pháp lý & 4 PoC phần cứng | Workspace 10 gói (`apps/`, `packages/`, `plugins/`, `tool/`), kiểm định Clean Architecture (`check_clean_arch.dart`), 4 plugin Pigeon (`drivo_ekyc`, `drivo_media_watermark` dùng AndroidX Media3 / AVFoundation, `drivo_secure_screen`, `drivo_key_access`), Docker Compose (`postgis/postgis:16-3.4`, `redis:7-alpine`, `minio` WORM), Sổ cái kép, Công cụ Thuế NĐ 117/2025, TGTT IPN ký HMAC-SHA256, `/dev/poc-lab` (chỉ bật ở `dev`) |
| **Phase 1 — MVP** *(Tháng 3–5 · `SGN`)* | Khai trương tự lái TP.HCM an toàn & minh bạch | App Dual-Role (`/r/*` & `/o/*`), eKYC NFC CCCD + Liveness + GPLX (`BR-01`), định giá All-in VND nguyên đọc từ `system_configs`, Hợp đồng điện tử CA, Bàn giao 16+ điểm kèm Watermark phần cứng & kho WORM SHA-256, Phạt nguội `BR-08`, Bảo hiểm chuyến `BR-04`, Mini-SaaS cơ bản, Web Marketplace SEO TP.HCM & 7 bàn Admin (`/admin/*`) với RBAC và che PII mặc định |
| **Phase 2 — V1.5** *(Tháng 6–11 · Gate 1 → Gate 2)* | Tài chính thông minh, chống gian lận & mở rộng `HAN` | Feature Flags 3 nhịp & Circuit Breaker thí điểm phạt nguội (cảnh báo `70%`, tự ngắt `> 80%`), Pre-auth thẻ Hosted 3DS2 (`<= 7 ngày`, PCI DSS SAQ-A) + đồng ý MIT tách riêng, Trust Score v1 (`SHADOW_MODE` → `LIVE_MODE`), Kho ưu đãi / Giới thiệu 2 chiều CM2 Guard, Mini-SaaS Full (đa chi nhánh, 5 vai trò RBAC, P&L, ký DPA Luật 91/2025), Make an Offer, Quick Micro-Claim 2 bước, Multi-car RtB (`<= 3` khóa nguyên tử), Gói 12h (`CM1 > 0`), Thuê tháng, Chat AI/OCR chặn QR/SĐT, GPS 4G (`15–30p` `< L3` → realtime `>= L3`, SOP `L1`–`L4`), Tier-1 Smart Key-box, OCR táp-lô trên thiết bị, Stress Test 20× tải đỉnh Tết, 4 bàn Admin mới |
| **Phase 3 — V2.0** *(Tháng 12–18 · Gate 2 → Gate 3)* | IoT Keyless, SOC 24/7, Biển vàng, B2B VAT, ML v2, EV OEM & 5 Thành phố | Tier-2 IoT Keyless BLE + 4G (`OfflineAccessToken` ký Ed25519, StrongBox/TEE & Secure Enclave ECDSA P-256, `RevocationList` 4G MQTT, 3-Tier Fallback `L1→L2→L3`, SLA `>= 99.5%`, trả xe Offline tầng hầm có chữ ký phần cứng + đồng hồ đơn điệu, gói 4h/6h/8h khóa `has_stable_tier2_keyless && CM1 > 0`); Dual-GPS tương quan chéo → SOC 24/7 (`/admin/security-soc`) SLA `< 10 phút` + Police Legal Pack; Vận tải Biển vàng NĐ 158/2024 (`/co-tai-xe`, `/empty-leg` trọn xe `WHOLE_VEHICLE_CHARTER_ONLY`, `/rfq-su-kien`, chốt giờ lái `4h`/`10h`); Cổng B2B (`/b2b/*`) + Kho VAT TT78 + `/b2b/driver`; Trust Score ML v2 (khóa `< 10.000` chuyến gán nhãn); Giá động `[min_floor, max_ceiling]`; EV OEM Telemetry OAuth2; Hộ chiếu điện tử ICAO 9303 + `BR-01` (chấp nhận Vienna 1968, chặn tự lái Geneva 1949); song ngữ `VI/EN` & mở rộng 5 thành phố + `/admin/gate3-scale` |
| **Phase 4 — Commercial Hardening & Release** *(v2.0 Complete)* | Bảo mật chuẩn thương mại, Hiệu năng Store, SRE & Hạ tầng Production VN | Hợp nhất `openapi/openapi.yaml` (200 paths) & bộ quét `scripts/drivo_compliance_audit.mjs` (6 cổng, `0` vi phạm); Backend KMS Envelope `AES-256-GCM` + `blind_index` (CCCD, GPLX, Passport, MST, Tài khoản ngân hàng), JIT PII bắt buộc `reasonCode` + `ticketId` + bảng `pii_access_audit_logs` bất biến, Presigned TTL `<= 900s`, `TieredRateLimitGuard`, `AppCheckGuard`, `/v1/health/{live,ready}`, `/v1/metrics` không PII, `ContinuousInvariantVerifierService` 6 bất biến; Mobile SPKI Pinning (REST+WS), freeRASP `prod` hard-block, `drivo_secure_screen` dynamic iOS watermark, `TempEvidenceCacheCleaner`, `PiiRedactor` tắt log release, StartupOptimizer `< 2.5s`, R8 Obfuscated AAB **`29.45 MiB < 40 MB`**; Store compliance YAML; `backend/Dockerfile` & `web/Dockerfile` non-root + `HEALTHCHECK`; `deploy/production-vn-stack.yaml`, `deploy/alerts-rules.yaml`, Fastlane Staged Rollout, `scripts/release_rollback_guard.mjs` & 3 workflows CI/CD |

---

## 2. Tổng quan Kiến trúc Monorepo & Chỉ số Kiểm định Thực tế (v2.0 Complete)

| Cấu phần | Công nghệ & Chuẩn kỹ thuật | Thư mục / Cổng | Kết quả kiểm định đã xác thực |
|---|---|---|---|
| **Mobile App Dual-Role & 4 Pigeon Plugins** | Flutter `3.50.1` / Dart `3.14.0` · Riverpod `autoDispose` · GoRouter · Drift v2 · SPKI REST+WS Pinning · freeRASP · `drivo_secure_screen` · `flutter gen-l10n` | `apps/drivo_app/`, `packages/` (5), `plugins/` (4), `tool/` | `dart format`: `361` tệp (`0` sai lệch); Clean Arch: `0` vi phạm trên `232` tệp; `flutter analyze`: `0` lỗi trên 10 gói + 3 Patrol E2E; `drivo_l10n`: `145/145` khóa `vi`/`en`; **257/257 tests PASS** (gồm 4 OpenAPI contracts, **12/12 Alchemist Goldens**, **3/3 Patrol E2E**, +8 Phase 4 hardening tests); LCOV **`80.78%`** (`>= 80%`); Debug APK `231.14 MiB`; **Release Obfuscated AAB `29.45 MiB` (`< 40 MB`)** |
| **Backend Core & SRE Observability** | NestJS 11 strict · TypeORM + 6 TS migrations (`postgis`, `btree_gist`, `pgcrypto`) · KMS `AES-256-GCM` + `blind_index` · Prometheus `/v1/metrics` · `backend/Dockerfile` (`USER drivo` UID 1001) | `backend/` · REST `:3001/v1` · WS `:3001/ws` | `validate:specs`: PASS (`openapi/openapi.yaml` 200 paths + `v0`/`v1.5`/`v2.0` + `docker-compose.yml`); `lint`/`typecheck`/`build`: `0` lỗi; **10/10 suites · 35/35 tests PASS**; Coverage **`90.64%` Stmts / `90.54%` Lines / `94.40%` Funcs** (`observability/`: `94.33%` Stmts) |
| **3 Cổng Web Next.js Standalone** | Next.js 15 App Router (`output: 'standalone'`) · Tailwind CSS · Security Headers · `/api/health` · `web/Dockerfile` (`USER nextjs` UID 1001) | `web/` · `:3000` (`/` · `/b2b/*` · `/admin/*`) | `eslint` & `tsc --noEmit`: `0` lỗi; `npm run build`: **65 trang SSG + `/tim-xe` SSR + `/api/health` động + `.next/standalone/server.js`**; smoke-test `200 OK` cả 3 cổng & header bảo mật |
| **Stress Test 20× Tải Đỉnh Tết** | `k6` (`stress-test/k6/*.js`) + TypeScript Verification Harness | `stress-test/` | `lint:k6`, `typecheck` & `stress:verify`: **4/4 kịch bản PASS** trên Backend đã harden (`0` đặt trùng trên 500 khách tranh 1 xe, chống lặp IPN HMAC, 1.500 GPS 4G) |
| **Tuân thủ, Hạ tầng VN & Release CI/CD** | Node 22 ESM Scanners · Fastlane · Kubernetes VN Manifest · PrometheusRule · GitHub Actions (3 workflows) | `scripts/`, `deploy/`, `config/store_compliance/`, `apps/drivo_app/fastlane/`, `.github/workflows/` | `drivo_compliance_audit.mjs`: **6/6 PASS (`0` vi phạm)** trên 834 tệp; `release_rollback_guard.mjs --self-test`: **6/6 PASS**; toàn bộ 8 tệp YAML hợp lệ qua `js-yaml` |

> **Lưu ý phát hành iOS:** Android Studio trên Windows phục vụ lập trình, chạy giả lập và đóng gói Android (APK/AAB). Việc biên dịch, ký chứng chỉ Apple Distribution, upload dSYM và phát hành TestFlight / App Store **bắt buộc thực hiện trên macOS + Xcode** (máy Mac cục bộ hoặc workflow `.github/workflows/release-ios.yml` chạy trên runner `macos-15`).

---

## 3. Khởi chạy Nhanh Cục bộ: Full-Stack Docker & Android Studio (`Drivo Dev`)

### Yêu cầu môi trường (Windows PowerShell 5.1)
- **Flutter `3.50.1` / Dart `3.14.0`**, Android Studio + plugin Flutter/Dart, JDK 17, Android SDK 36 (`compileSdk 36`, `targetSdk 36`, `minSdk 26`), NDK `28.2.13676358` (r28+).
- Bật **Windows Developer Mode** và cấu hình `git config --global core.longpaths true`.
- **Node.js `22+`** và `npm` (cho `backend/`, `web/`, `stress-test/`, `scripts/`).
- **Docker Desktop** (chạy Postgres PostGIS, Redis, MinIO WORM và build kiểm thử container `backend/Dockerfile`, `web/Dockerfile`).

### 3.1. Khởi chạy Full-Stack Docker (Hạ tầng Local + Build Production Images)

```powershell
# 1. Tạo tệp .env cục bộ từ mẫu (KHÔNG commit .env lên Git) & bật Postgres PostGIS + Redis + MinIO WORM
Copy-Item .env.example .env
docker compose up -d
docker compose ps
```

- **PostgreSQL 16 + PostGIS (`postgis/postgis:16-3.4`)**: `localhost:5432` — tự bật extension `postgis`, `btree_gist`, `pgcrypto` bằng `docker/postgres/init-extensions.sh`.
- **Redis (`redis:7-alpine`)**: `localhost:6379` (AOF persistence).
- **MinIO WORM**: API `http://localhost:9000`, Console `http://localhost:9001` — bucket `drivo-evidence-worm` bật **Object Lock + Versioning + lưu giữ 365 ngày**.

```powershell
# 2. (Tùy chọn) Đóng gói & chạy thử ảnh Docker Production chuẩn non-root + HEALTHCHECK
docker build -t drivo-backend:2.0.0 ./backend
docker build -t drivo-web:2.0.0 --build-arg NEXT_PUBLIC_API_BASE_URL=http://localhost:3001/v1 ./web

# Khởi chạy container Backend (chỉ dùng biến môi trường tạm tại runtime, không nhúng vào image)
docker run --rm -p 3001:3001 -e USE_IN_MEMORY_STORE=true -e APP_CHECK_ENFORCE=false drivo-backend:2.0.0
# Kiểm tra probes: http://localhost:3001/v1/health/live | /v1/health/ready | /v1/metrics

# Khởi chạy container Web Next.js Standalone (non-root USER nextjs)
docker run --rm -p 3000:3000 drivo-web:2.0.0
# Kiểm tra probe: http://localhost:3000/api/health
```

### 3.2. Khởi chạy Backend (`:3001`) & 3 Cổng Web (`:3000`)

```powershell
# Terminal 1 — Backend Core V2.0 + Phase 4 Hardening
Push-Location backend
npm ci
# Nếu kết nối Docker Postgres thật: đặt USE_IN_MEMORY_STORE=false trong ..\.env rồi chạy 6 TS migrations:
# npm run migration:run
npm run start:dev
Pop-Location
```

```powershell
# Terminal 2 — 3 Cổng Web Next.js 15 (/ Marketplace · /b2b/* · /admin/*)
Push-Location web
npm ci
npm run dev
Pop-Location
```

### 3.3. Khởi chạy Mobile App trên Android Studio (`Drivo Dev`)

```powershell
# Tại thư mục gốc d:\github\Drivo
flutter pub get
```

1. Mở trực tiếp thư mục gốc **`d:\github\Drivo`** (hoặc `apps\drivo_app`) trong **Android Studio**.
2. Khởi chạy máy ảo Android (ví dụ **`Medium Phone`**, API 35/36 — `config/dev.json` đã cấu hình sẵn `LOCAL_API_BASE_URL=http://10.0.2.2:3001/v1` và `LOCAL_WS_URL=ws://10.0.2.2:3001/ws`).
3. Chọn Run Configuration sẵn có **`.run/Drivo Dev.run.xml`** (**`Drivo Dev`**: `--flavor dev --dart-define-from-file=../../config/dev.json`) và nhấn **Run (`▶`)**.
   Hoặc chạy CLI:
   ```powershell
   Push-Location apps\drivo_app
   flutter run --flavor dev --dart-define-from-file=../../config/dev.json
   Pop-Location
   ```

#### Bản đồ phân hệ chính trên App Dual-Role & 3 Cổng Web
- **Khách thuê (`/r/*`, `/ekyc/*`, `/trips/:bookingId/*`, `/b2b/driver`):** Chọn 5 thành phố (`SGN`/`HAN`/`DAD`/`CXR`/`PQC`), chuyển ngữ `VI`/`EN`, eKYC NFC CCCD + Hộ chiếu điện tử ICAO 9303 + kiểm định GPLX `BR-01` (tự động khóa tự lái với IDP Geneva 1949 và gợi ý `/r/chauffeur`), Pre-auth Hosted 3DS2 (`<= 7 ngày`) + MIT, Chìa khóa số Tier-2 BLE/4G (Ed25519 + StrongBox/Secure Enclave + 3-Tier Fallback `L1→L2→L3` + trả xe Offline tầng hầm), Tier-1 Key-box, Bàn giao 16+ điểm kèm Watermark phần cứng & OCR táp-lô, Vận tải Biển vàng (`/r/chauffeur`, `/r/empty-leg`, `/r/rfq`), Tài xế B2B (`/b2b/driver`), Trust Score ML v2 (`/r/trust`), Kho ưu đãi (`/r/growth`).
- **Chủ xe & Đội xe (`/o/*`):** Gợi ý Giá động `[min_floor, max_ceiling]` (`/o/pricing`), Sức khỏe Dual-GPS (`/o/tracking`), Điều phối tài xế Biển vàng chốt giờ lái `4h`/`10h` (`/o/driver-dispatch`), Mini-SaaS đa chi nhánh 5 vai trò RBAC (`/o/team`), Lãi lỗ P&L & DPA Luật 91/2025 (`/o/pnl`), Quản lý Phạt nguội (`/o/fines`), kết nối EV OEM Telemetry OAuth2.
- **Phòng thử nghiệm phần cứng (`/dev/poc-lab`):** Chỉ hiển thị ở flavor `dev`, bị loại khỏi luồng vận hành `staging`/`prod`.
- **3 Cổng Web (`http://localhost:3000`):** `/` (Marketplace SEO 5 thành phố + `/co-tai-xe`, `/empty-leg`, `/rfq-su-kien`, `/tim-xe`, `/xe/[id]`), `/b2b/*` (Công nợ trả sau, Cost Center, Nhân sự, Đặt lô `is_b2b_vat_ready`, Kho VAT PDF/XML TT78), `/admin/*` (13 bàn vận hành kèm `/admin/security-soc`, `/admin/gate3-scale`, `/admin/configs` và JIT PII Reveal có bắt buộc `reasonCode` + `ticketId`).

---

## 4. Playbook Điều khiển Feature Flags theo Cổng (Gate 0 → Gate 1 → Gate 2 → Gate 3)

Mọi tính năng rủi ro cao về tài chính, pháp lý, IoT và mở rộng địa lý được khóa bằng **Feature Flags động** điều khiển qua `GET /v1/feature-flags`, `PUT /v1/admin/feature-flags`, `PUT /v1/admin/trust-score/mode`, `PUT /v1/admin/trust-score/ml/mode` và bàn quản trị **`/admin/configs`** (toàn bộ tham số thuế, phí, trần/sàn, TTL đọc từ `system_configs`, không hard-code):

| Cổng mở rộng | Điều kiện mở cổng (Exit Criteria) | Danh sách Feature Flags kích hoạt | Ràng buộc & Chốt chặn an toàn tự động |
|---|---|---|---|
| **Gate 0 — Pre-Launch & MVP (`SGN`)** | Hoàn tất `drivo_compliance_audit.mjs` (`0` vi phạm), 4 PoC phần cứng, Sổ cái kép cân bằng, ký hợp đồng pháp lý TGTT/eKYC/CA/WORM | Bật lõi MVP TP.HCM (`SGN`); **tắt toàn bộ cờ V1.5 & V2.0**; `APP_CHECK_ENFORCE=true` trên `staging`/`prod` | Không tồn tại `ACCESS_BACKGROUND_LOCATION`, không nhập PAN/CVV thô (PCI DSS SAQ-A), không có cờ ngắt máy từ xa |
| **Gate 1 — Tài chính thông minh & Mở rộng `HAN` (V1.5)** | Đơn vị kinh tế dương (`CM1 > 0`), kiểm định Stress Test 20× tải Tết (`0` double-booking, chống lặp IPN), kiểm toán đối soát TGTT T+1 | Nhịp 1: `flag_v15_preauth_card`, `flag_v15_minisaas_full`, `flag_v15_dispute_auto`, `flag_v15_antifraud_engine`<br>Nhịp 2: `flag_gate1_hanoi_expansion`, `flag_gate1_voucher_referral_scale`, `flag_v15_web_marketplace_checkout`<br>Nhịp 3: `flag_v15_trust_score_live`, `flag_v15_fine_support_pilot` | Trust Score v1 chạy `SHADOW_MODE` tối thiểu `>= 90 ngày` trước khi mở `LIVE_MODE`; **Circuit Breaker thí điểm phạt nguội**: cảnh báo ở `70%` và **tự động ngắt `false` ngay khi `loss_ratio > 80%`**; Pre-auth thẻ khóa trần `<= 7 ngày` |
| **Gate 2 — IoT Keyless, SOC 24/7, Biển vàng & B2B (V2.0)** | Hoàn thiện pháp lý hợp tác doanh nghiệp vận tải NĐ 158/2024, chứng nhận phần cứng BLE/4G Tier-2, trực SOC 24/7, quy trình xuất hóa đơn điện tử VAT TT78 | `flag_v20_tier2_iot_keyless`, `flag_v20_hourly_4h_8h`, `flag_v20_dual_gps_soc`, `flag_v20_chauffeur_yellow_plate`, `flag_v20_empty_leg_charter`, `flag_v20_rfq_events`, `flag_v20_b2b_portal` | Gói thuê giờ 4h/6h/8h đòi hỏi **đồng thời** `vehicle.has_stable_tier2_keyless == true` và `estimated_CM1 > 0`; Biển vàng bắt buộc GPKD + biển vàng + Phù hiệu Hợp đồng + chốt lái `4h`/`10h`; Empty-Leg khóa cứng `WHOLE_VEHICLE_CHARTER_ONLY`; B2B xuất VAT tự lọc `is_b2b_vat_ready == true` |
| **Gate 3 — Quy mô 5 Thành phố, ML v2 & Quốc tế** | Theo dõi trực tiếp tại `/admin/gate3-scale`: `>= 5.000` chuyến/tháng, `Burn Multiple <= 2.0`, `>= 2` thành phố `CM1 > 0`, Tier-2 IoT SLA `>= 99.5%`, SOC L4 SLA `< 10 phút` | `flag_v20_trust_score_ml`, `flag_v20_dynamic_pricing_suggest`, `flag_v20_passport_icao9303` + mở `DAD`, `CXR`, `PQC` | **Khóa cứng ML v2:** cấm chuyển sang `ACTIVE_DECISION` khi chưa đạt `>= 10.000` chuyến hoàn tất gán nhãn (chỉ chạy `CHAMPION_CHALLENGER_SHADOW`, kèm Top 3 lý do song ngữ & quyền kháng nghị Luật 91/2025); Giá động khóa trong `[min_floor, max_ceiling]`; `BR-01` chặn tự lái với IDP Geneva 1949 |

```powershell
# Kiểm tra Feature Flags, Gate 3 Scorecard & 6 Bất biến SRE trực tiếp (khi Backend chạy tại :3001)
Invoke-RestMethod -Uri "http://localhost:3001/v1/feature-flags"
Invoke-RestMethod -Uri "http://localhost:3001/v1/admin/gate3-scorecard" -Headers @{ "X-Admin-Role" = "SUPER_ADMIN" }
Invoke-RestMethod -Uri "http://localhost:3001/v1/admin/observability/invariants" -Headers @{ "X-Admin-Role" = "SUPER_ADMIN" }
```

---

## 5. Bộ Quét Tuân thủ Tự động, 7 Bất biến “Won't Have” & Kỷ luật `.gitignore`

### 5.1. Bộ Quét Tuân thủ Tự động (`scripts/drivo_compliance_audit.mjs`)

Được tích hợp làm cổng chặn bắt buộc trên mọi Pull Request (`.github/workflows/ci.yml`) và trước mọi lần phát hành Android/iOS:

```powershell
# Chạy tại thư mục gốc d:\github\Drivo (trả exit code 0 CHỈ KHI 0 vi phạm trên cả 6 cổng)
node scripts/drivo_compliance_audit.mjs
# Xuất báo cáo JSON thuần cho pipeline:
node scripts/drivo_compliance_audit.mjs --json
```

1. **Check 1 — Đối khớp Hợp đồng API (API Contract Parity):** Xác thực `openapi/openapi.yaml` (OpenAPI 3.0.3, `v2.0.0`, 200 paths / 218 operations / 194 schemas) + 3 spec lịch sử (`v0`, `v1.5`, `v2.0`) và đối chiếu toàn bộ route trong 31 NestJS controllers, Flutter `drivo_api_client` và Web `api-client.ts`.
2. **Check 2 — Kiểm toán Hằng số Tài chính/Nghiệp vụ:** Quét toàn bộ `backend/src/modules/` và `apps/drivo_app/lib/features/` phát hiện mọi thuế suất, phí sàn, tỷ lệ cọc, hệ số giá, TTL bị gán cứng thay vì đọc từ `system_configs`.
3. **Check 3 — Thuật ngữ Tài chính & Truyền thông Pháp lý:** Đảm bảo không xuất hiện thuật ngữ hàm ý Drivo vận hành tài khoản lưu ký trung gian thanh toán nội bộ hoặc các tuyên bố tiếp thị/pháp lý bị cấm trên toàn bộ 519 tệp ARB, Web, App, Backend, OpenAPI.
4. **Check 4 — 7 Bất biến “Won't Have” & Quyền/Thư viện cấm:** Khẳng định không có phương tiện hai bánh, không có API/nút ngắt máy xe từ xa, không ghép khách/bán lẻ ghế Empty-Leg, không tự chấm 5 sao, không có `ACCESS_BACKGROUND_LOCATION` / `NSLocationAlways*` / `UIBackgroundModes: location`, và không dùng `ffmpeg_kit_flutter` hoặc `flutter_blue_plus`.
5. **Check 5 — Ranh giới Clean Architecture & Cách ly Dual-Role:** Thực thi `dart run tool/check_clean_arch.dart` (`presentation → application → domain ← data`, `0` vi phạm trên `232` tệp), xác nhận `autoDispose` tách biệt `/r/*` vs `/o/*` và `0` sử dụng BLoC.
6. **Check 6 — Vệ sinh `.gitignore` & Bí mật:** Kiểm tra `git status` và tệp cấu hình đảm bảo `0` tệp `.sql`, `.db`, `.sqlite`, `.env` thật, keystore/khóa riêng hay tệp `.md` trái phép ngoài `README.md` ở gốc.

### 5.2. 7 Bất biến “Won't Have” & Cơ sở Pháp lý Việt Nam
1. **Chỉ ôtô từ 4 chỗ trở lên:** Từ chối hoàn toàn phương tiện hai bánh ở cơ sở dữ liệu, API, Web và Mobile.
2. **Không vận hành trung gian thanh toán nội bộ:** Mọi luồng thu/chi B2C & B2B đi qua tổ chức TGTT/Ngân hàng được NHNN cấp phép kèm Sổ cái kép và Công cụ Thuế NĐ 117/2025; giao diện chỉ dùng *Thu nhập chờ thanh toán* (`pending_earnings`), *Số dư đối soát* (`reconciliation_balance`), *Kho ưu đãi / Mã giảm giá* và *Hạn mức công nợ B2B*.
3. **Không bảo lãnh phạt nguội không giới hạn:** Chịu kiểm soát Circuit Breaker (`70%` cảnh báo / `> 80%` tự ngắt) và quy trình tra cứu/đối soát `BR-08`.
4. **Cấm ngắt máy xe từ xa:** Không tồn tại API, lệnh MQTT hay nút bấm ngắt động cơ từ xa ở bất kỳ trạng thái nào (kể cả `OVERDUE` hay báo động `L4` trên SOC 24/7).
5. **Cấm bán lẻ ghế / ghép khách trên Empty-Leg:** Bắt buộc thuê trọn xe (`WHOLE_VEHICLE_CHARTER_ONLY`), có Danh sách hành khách & Hợp đồng vận chuyển điện tử theo NĐ 158/2024/NĐ-CP.
6. **Không hard-code tham số tài chính & Chuẩn dữ liệu:** Toàn bộ giá, thuế, phí, trần/sàn, TTL, SLA đọc từ `system_configs` bằng số nguyên VND; chuẩn **PCI DSS SAQ-A**; không tự chấm 5 sao; không gắn nhãn sạc miễn phí mặc định cho xe điện; không truy vấn CIC/BHXH trái phép.
7. **Tuân thủ pháp lý Việt Nam & Vệ sinh `.gitignore`:** Luật Bảo vệ dữ liệu cá nhân `91/2025/QH15` (5 nhóm đồng ý phân tách, mã hóa KMS `AES-256-GCM` + `blind_index`, JIT PII có `reasonCode` + `ticketId` & audit append-only, quyền kháng nghị chấm điểm tự động), NĐ `53/2022/NĐ-CP` (lưu trú dữ liệu tại Việt Nam), NĐ `356/2025/NĐ-CP`, Luật TMĐT `122/2025/QH15`, NĐ `117/2025/NĐ-CP`, NĐ `158/2024/NĐ-CP`, Luật TTATGTĐB `2024`. Nghiêm cấm nới lỏng `.gitignore` (chặn `*.jks`, `*.keystore`, `key.properties`, `*.p8`, `*.p12`, `fastlane/AuthKey*`, `.env*` trừ `.env.example`, `*.sql`, `*.db`, `*.sqlite`, `.agent/`, `SKILL.md`, `*.md` ngoài `/README.md`).

---

## 6. Hạ tầng Production Việt Nam & Quan sát SRE (`deploy/`)

### 6.1. Kiến trúc Triển khai Vùng Việt Nam (`deploy/production-vn-stack.yaml`)

Manifest Kubernetes đơn tài liệu (`apiVersion: v1`, `kind: List`) ghim chặt workload vào **lãnh thổ Việt Nam** để đáp ứng Luật `91/2025/QH15` và NĐ `53/2022/NĐ-CP`:

- **Ghim vùng địa lý (Data Residency Pinning):** `nodeAffinity` bắt buộc `topology.kubernetes.io/region` thuộc **`vn-hcm-1`** (vùng chính TP.HCM) và **`vn-han-1`** (vùng dự phòng DR Hà Nội) cho mọi dữ liệu PII, sinh trắc học eKYC, CCCD/GPLX/Hộ chiếu và tọa độ GPS — không chuyển dữ liệu ra ngoài Việt Nam.
- **Tầng dữ liệu HA & Kho bằng chứng WORM 12+ tháng:**
  - **PostgreSQL 16 + PostGIS HA** (`postgis/postgis:16-3.4`, 2 replicas, đồng bộ `synchronous_commit=on`, `ssl_min_protocol_version=TLSv1.2`, múi giờ `Asia/Ho_Chi_Minh`, ổ đĩa mã hóa KMS `vn-kms-ssd-encrypted`).
  - **Redis Sentinel HA** (`redis:7-alpine`, 3 nodes quorum + AOF) phục vụ khóa nguyên tử đặt xe và `TieredRateLimitGuard`.
  - **MinIO / S3 WORM Object Lock HA** (4 nodes, chế độ `COMPLIANCE`, lưu giữ mặc định **`365` ngày / 12+ tháng**) bảo vệ biên bản bàn giao 16+ điểm, hồ sơ phạt nguội `BR-08` và Police Legal Pack; trần Presigned URL `<= 900s`.
- **Tầng Ứng dụng Hardened & Tự động mở rộng (HPA):**
  - `drivo-backend` (`backend/Dockerfile`): non-root `USER drivo` (UID `1001`), `readOnlyRootFilesystem: true`, bỏ toàn bộ Linux capabilities, probes `/v1/health/live` & `/v1/health/ready`, Prometheus scrape `/v1/metrics`, HPA **`3 → 30` pods** (chịu tải 20× Tết), PDB `minAvailable: 2`.
  - `drivo-web` (`web/Dockerfile` standalone): non-root `USER nextjs` (UID `1001`), `readOnlyRootFilesystem: true`, probes `/api/health`, HPA **`3 → 20` pods**, PDB `minAvailable: 2`.
- **Bảo mật Biên & Cách ly Mạng:**
  - Ingress `drivo-prod-ingress` (`drivo.vn`, `www.drivo.vn`, `api.drivo.vn`, `ws.drivo.vn`) bắt buộc **`TLSv1.2` / `TLSv1.3`**, HSTS 1 năm (`preload`), WAF OWASP Core Rules và WebSocket upgrade.
  - `NetworkPolicy` (`drivo-data-tier-isolation`) cách ly hoàn toàn Postgres, Redis và MinIO WORM — chỉ cho phép `drivo-backend` kết nối.
  - Mọi khóa bí mật nạp qua `secretKeyRef` (External Secrets / VN Cloud KMS Vault), không có bí mật lưu trong YAML.

### 6.2. Giám sát SRE & Cảnh báo 6 Bất biến (`deploy/alerts-rules.yaml`)

Đồng bộ trực tiếp với bộ xuất metric Prometheus không PII tại `GET /v1/metrics` (`backend/src/observability/metrics.service.ts`):

| Mã cảnh báo PrometheusRule | Mức độ | Điều kiện kích hoạt & Hành động ứng phó |
|---|---|---|
| `LEDGER_IMBALANCE` | P1 Critical (`0m`) | `drivo_invariant_status{invariant="LEDGER_IMBALANCE"} == 0` (`SUM(debit) != SUM(credit)`) → đóng băng chi trả tự động & kiểm toán bút toán ngay |
| `PSP_RECONCILIATION_DRIFT` | P1 Critical (`5m`) | Lệch đối soát T+1 giữa Sổ cái kép và TGTT, hoặc lệnh Pre-auth thẻ giữ quá `<= 7 ngày` |
| `TAX_ENGINE_DRIFT` | P1 Critical (`5m`) | Lệch tính khấu trừ thuế NĐ 117/2025 hoặc đối chiếu hóa đơn VAT B2B TT78 |
| `IOT_KEYLESS_SLA_BREACH` | P1 Critical (`2m`) | Tỷ lệ mở khóa Tier-2 BLE/4G `< 99.5%` hoặc thời gian chờ hỗ trợ kỹ thuật fallback `> 5 phút` |
| `SOC_L4_SLA_BREACH` | P1 Critical (`1m`) | Sự cố Dual-GPS mức L4 chưa được SOC 24/7 xác nhận sau `10 phút` → báo động Chỉ huy SOC & xuất Police Legal Pack (cấm ngắt máy từ xa) |
| `FINE_SUPPORT_CIRCUIT_TRIP` | P1 Critical (`1m`) | Tỷ lệ tổn thất thí điểm phạt nguội `loss_ratio > 80%` → xác nhận Circuit Breaker đã tự động ngắt `flag_v15_fine_support_pilot = false` |
| `MOBILE_CRASH_FREE_BELOW_99_5` | P1 Critical (`5m`) | `drivo_mobile_crash_free_sessions_ratio < 0.995` (tối thiểu `500` phiên) → kích hoạt ngay `scripts/release_rollback_guard.mjs` & `fastlane android halt_rollout` / `fastlane ios pause_phased_release` |

Kèm theo nhóm cảnh báo hạ tầng & bảo mật: `DRIVO_BACKEND_READINESS_DOWN`, `DRIVO_API_HIGH_5XX_ERROR_RATE` (`> 1%`), `DRIVO_API_HIGH_P95_LATENCY` (`> 500ms`), `MOBILE_COLD_START_P95_BUDGET_BREACH` (`> 2.5s`), `DRIVO_SECURITY_IDOR_OR_APPCHECK_SURGE` và `DRIVO_SECURITY_PII_REVEAL_SPIKE`.

---

## 7. Đóng gói Obfuscated AAB/IPA, Fastlane Staged Rollout & Release Rollback Guard

### 7.1. Kiểm định Toàn bộ Monorepo trước Phát hành

```powershell
# 1. Automated Monorepo Compliance Audit (6/6 cổng, 0 vi phạm) & Rollback Guard Self-Test (6/6 PASS)
node scripts/drivo_compliance_audit.mjs
node scripts/release_rollback_guard.mjs --self-test

# 2. Backend Core (validate 4 OpenAPI + compose, lint, typecheck, build, 10 suites / 35 tests >= 80% coverage)
Push-Location backend
npm run validate:specs; npm run lint; npm run typecheck; npm run build; npm test -- --coverage
Pop-Location

# 3. Stress Test 20x Tải Đỉnh Tết (4/4 kịch bản PASS)
Push-Location stress-test
npm run lint:k6; npm run typecheck; npm run stress:verify
Pop-Location

# 4. Web 3 Cổng Next.js Standalone (lint, tsc, build + .next/standalone/server.js)
Push-Location web
npm run lint; npx tsc --noEmit; npm run build
Pop-Location

# 5. Flutter & Native Plugins (format, Clean Arch, l10n 145/145, analyze 10 gói + 3 Patrol, 257/257 tests, LCOV >= 80%)
dart format --output=none --set-exit-if-changed apps packages plugins tool
dart run tool/check_clean_arch.dart
flutter analyze apps packages plugins
flutter analyze apps/drivo_app/integration_test/mvp_e2e_test.dart apps/drivo_app/integration_test/v15_e2e_test.dart apps/drivo_app/integration_test/v20_e2e_test.dart
Push-Location packages\drivo_l10n; flutter gen-l10n; flutter test test/l10n_parity_test.dart; Pop-Location
Push-Location packages\drivo_api_client; dart test; Pop-Location
Push-Location apps\drivo_app; flutter test --coverage; Pop-Location
```

### 7.2. Build Obfuscated Android AAB (`< 40 MB`, 16 KB Page Size) & iOS IPA

```powershell
# Android Debug APK (flavor dev -> apps\drivo_app\build\app\outputs\flutter-apk\app-dev-debug.apk)
Push-Location apps\drivo_app
flutter build apk --debug --flavor dev --dart-define-from-file=../../config/dev.json

# Android Release Obfuscated AAB (R8 minify/shrink, split debug symbols, arm64-v8a 16 KB page size)
# Lưu ý: Máy dev không có android/key.properties tự fallback sang debug signing để kiểm chứng R8 & dung lượng;
# CI release-android.yml nạp keystore thật từ GitHub Secrets vào $RUNNER_TEMP rồi hủy ngay sau build.
flutter build appbundle --release `
  --flavor prod `
  --obfuscate `
  --split-debug-info=build/symbols/android `
  --dart-define-from-file=../../config/prod.json
Pop-Location
# Kết quả đã xác thực: app-prod-release.aab = 29.45 MiB (30,884,607 bytes < 40 MB)
```

```bash
# iOS (chạy trên macOS + Xcode / GitHub Actions macos-15)
cd apps/drivo_app
flutter build ios --no-codesign --debug --dart-define-from-file=../../config/dev.json
flutter build ipa --release \
  --obfuscate \
  --split-debug-info=build/symbols/ios \
  --export-method app-store \
  --dart-define-from-file=../../config/prod.json
```

**Hồ sơ tuân thủ Store đã sẵn sàng kiểm duyệt:**
- Google Play: `config/store_compliance/google_play_data_safety.yaml` + `apps/drivo_app/android/data_safety_declaration.json` (`targetSdk 36`, `minSdk 26`, NDK r28+, `16 KB page size`, `BLUETOOTH_SCAN neverForLocation`, không `ACCESS_BACKGROUND_LOCATION`, xóa tài khoản trong app).
- Apple App Store: `config/store_compliance/app_store_review_checklist.yaml` + `apps/drivo_app/ios/Runner/PrivacyInfo.xcprivacy` (`NSPrivacyTracking = false`, Required Reason APIs `CA92.1`/`C617.1`/`E174.1`/`35F9.1`) + `Info.plist` song ngữ `VI/EN` (Guideline 3.1.5(a) dịch vụ thuê xe vật lý không dùng IAP, Guideline 4.8 Sign in with Apple, Guideline 5.1.1 xóa tài khoản trong app).

### 7.3. Fastlane Staged Rollout (`5% → 20% → 50% → 100%`) & Rollback Guard (`>= 99.5%`)

Cấu hình tại `apps/drivo_app/fastlane/Fastfile` và `apps/drivo_app/fastlane/Appfile` (hoàn toàn không chứa secret cứng; đọc toàn bộ biến môi trường từ CI):

- **Android Google Play Lanes:**
  - `fastlane android deploy_internal` — đẩy AAB `staging`/`prod` lên kênh Internal Testing (kèm kiểm định AAB `< 40 MB` và `mapping.txt`).
  - `fastlane android rollout_5` → `rollout_20` → `rollout_50` → `rollout_100` — phát hành theo nấc **`5% → 20% → 50% → 100%`**; mọi bước nâng nấc từ `20%` trở lên bắt buộc vượt qua chốt chặn **`scripts/release_rollback_guard.mjs`** (`Crash-Free Sessions >= 99.5%`).
  - `fastlane android halt_rollout` — dừng khẩn cấp đợt rollout khi Crash-Free tụt dưới `99.5%`.
- **iOS App Store Connect Lanes:**
  - `fastlane ios beta_testflight` — đẩy IPA đã ký lên TestFlight qua App Store Connect API Key (nạp base64 từ env, không tạo tệp `AuthKey*.p8` trong repo).
  - `fastlane ios release_phased_7d` — nộp App Store bật **7-Day Phased Release** (`1% → 2% → 5% → 10% → 20% → 50% → 100%`).
  - `fastlane ios pause_phased_release` — tạm dừng khẩn cấp Phased Release khi Rollback Guard phát hiện tụt SLO.

```powershell
# Kiểm định tự kiểm tra (self-test) của Rollback Guard: 99.7% -> CONTINUE (exit 0) | 99.2% -> HALT_ROLLOUT (exit 2)
node scripts/release_rollback_guard.mjs --self-test

# Đánh giá telemetry Crashlytics thực tế trong CI/CD:
node scripts/release_rollback_guard.mjs --platform android --stage 20 --crash-free-pct 99.7 --sessions 5000
node scripts/release_rollback_guard.mjs --platform android --stage 20 --crash-free-pct 99.2 --sessions 4200
```

### 7.4. Hệ thống 3 GitHub Actions Pipelines (`.github/workflows/`)

| Workflow | Kích hoạt | Nhiệm vụ & Cổng kiểm định chính |
|---|---|---|
| `.github/workflows/ci.yml` | `push` / `pull_request` (`main`, `develop`) | 6 job song song: **`compliance-and-release-gate`** (`drivo_compliance_audit.mjs` + `release_rollback_guard.mjs --self-test` + kiểm định 8 tệp YAML bằng `js-yaml` + Dockerfiles non-root + Fastlane), `mobile-android-ubuntu` (Format, Clean Arch, `gen-l10n`, 4 OpenAPI contracts, 10 packages analyze, 257 tests, 12 Goldens, 3 Patrol, LCOV `>= 80%`, SDK 36/NDK r28+/R8/BLE `neverForLocation`, Debug APK + 16 KB check), `mobile-ios-macos` (`macos-15`, `plutil -lint`, `PrivacyInfo.xcprivacy`, debug build), `backend-ci`, `stress-test-ci`, `web-ci` (xác thực `.next/standalone/server.js`, `/api/health` & 3 cổng Web) |
| `.github/workflows/release-android.yml` | Tag `v*.*.*` / `workflow_dispatch` | Chạy Compliance Audit + Rollback Guard self-test → build `staging`/`prod` AAB (`--obfuscate --split-debug-info=build/symbols/android`) → chốt chặn **`< 40 MB`** → kiểm định **16 KB page size** (`readelf` `>= 0x4000` + `zipalign -c -P 16 -v 4`) → tải symbol lên Firebase Crashlytics → kích hoạt Fastlane Staged Rollout `5% → 20% → 50% → 100%` kèm tự động `halt_rollout` khi Crash-Free `< 99.5%` → hủy sạch khóa tạm trong `$RUNNER_TEMP` |
| `.github/workflows/release-ios.yml` | Tag `v*.*.*` / `workflow_dispatch` (`macos-15`) | Chạy Compliance Audit + Rollback Guard self-test → xác thực `PrivacyInfo.xcprivacy` & `Info.plist` → build IPA (`--obfuscate --split-debug-info=build/symbols/ios`) bằng Keychain tạm → tải dSYM lên Crashlytics → đẩy TestFlight / cấu hình **7-Day Phased Release** qua Fastlane kèm tự động `pause_phased_release` khi Crash-Free `< 99.5%` → xóa Keychain tạm |

**Danh mục GitHub Secrets (nghiêm cấm lưu trong kho mã nguồn):**
- **Android:** `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_PROPERTIES`, `GOOGLE_SERVICES_STAGING_JSON`, `GOOGLE_SERVICES_PROD_JSON`, `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`, `FIREBASE_ANDROID_APP_ID`, `FIREBASE_TOKEN`.
- **iOS:** `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_API_KEY_P8`, `APPLE_DEVELOPER_TEAM_ID`, `APP_STORE_CONNECT_TEAM_ID`, `IOS_DISTRIBUTION_CERT_P12`, `IOS_DISTRIBUTION_CERT_PASSWORD`, `IOS_PROVISIONING_PROFILE_BASE64`, `GOOGLE_SERVICE_INFO_PLIST_BASE64`, `FIREBASE_IOS_APP_ID`.
