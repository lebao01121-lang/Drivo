'use client';

import { useState } from 'react';
import { Camera, FileCheck2, ShieldAlert } from 'lucide-react';
import { useLocale } from '@/components/i18n/LocaleProvider';
import {
  HANDOVER_WORM_COPY,
  HANDOVER_WORM_COPY_EN,
  INSURANCE_DEDUCTIBLE_COPY,
  INSURANCE_DEDUCTIBLE_COPY_EN,
  LEGAL_SLOGAN,
  LEGAL_SLOGAN_EN,
  TGTT_CUSTODY_COPY,
  TGTT_CUSTODY_COPY_EN,
  YELLOW_PLATE_SEPARATION_NOTE,
  YELLOW_PLATE_SEPARATION_NOTE_EN,
} from '@/lib/legal';

export interface BilingualLegalPreviewProps {
  mode?: 'SELF_DRIVE' | 'YELLOW_PLATE_CHAUFFEUR' | 'B2B_FRAMEWORK';
  vehicleTitle?: string;
  cityLabel?: string;
  yellowPlate?: string;
  enterpriseName?: string;
  transportLicenseNo?: string;
  contractBadgeNo?: string;
  passengerCount?: number;
  corporateCompanyName?: string;
  corporateTaxId?: string;
}

type LegalTab = 'CONTRACT' | 'HANDOVER_16PT' | 'INSURANCE_EXCLUSIONS';
type ViewLang = 'AUTO' | 'BOTH' | 'VI' | 'EN';

export function BilingualLegalPreview({
  mode = 'SELF_DRIVE',
  vehicleTitle = 'Mitsubishi Xpander Cross 1.5 AT (2024)',
  cityLabel = 'TP.HCM (SGN)',
  yellowPlate,
  enterpriseName,
  transportLicenseNo,
  contractBadgeNo,
  passengerCount,
  corporateCompanyName,
  corporateTaxId,
}: BilingualLegalPreviewProps) {
  const { locale } = useLocale();
  const [activeTab, setActiveTab] = useState<LegalTab>('CONTRACT');
  const [viewLang, setViewLang] = useState<ViewLang>('AUTO');

  const showVi = viewLang === 'BOTH' || viewLang === 'VI' || (viewLang === 'AUTO' && locale === 'vi');
  const showEn = viewLang === 'BOTH' || viewLang === 'EN' || (viewLang === 'AUTO' && locale === 'en');

  const isEn = locale === 'en';

  return (
    <section className="overflow-hidden rounded-2xl border border-[#E2E8F0] bg-white shadow-sm">
      <div className="flex flex-wrap items-center justify-between gap-3 border-b border-[#E2E8F0] bg-[#F8FAFC] px-5 py-3.5">
        <div>
          <span className="inline-flex items-center gap-1.5 text-xs font-bold uppercase tracking-wider text-[#008BA3]">
            <FileCheck2 className="h-3.5 w-3.5" />
            <span>
              {isEn
                ? 'Bilingual Legal Documents Preview (VI / EN)'
                : 'Xem trước Hồ sơ Pháp lý Song ngữ (VI / EN)'}
            </span>
          </span>
          <h3 className="mt-0.5 text-sm font-bold text-[#0F2336]">
            {mode === 'YELLOW_PLATE_CHAUFFEUR'
              ? isEn
                ? 'Decree 158/2024 Electronic Passenger Transport Contract & Compliance'
                : 'Hợp đồng Vận tải Hành khách Điện tử NĐ 158/2024/NĐ-CP & Tuân thủ'
              : mode === 'B2B_FRAMEWORK'
                ? isEn
                  ? 'B2B Corporate Framework Contract, 16+ pt Handover & Exclusions'
                  : 'Hợp đồng Nguyên tắc Doanh nghiệp B2B, Biên bản 16+ điểm & Loại trừ BH'
                : isEn
                  ? 'Electronic Rental Contract, 16+ pt WORM Handover & BR-04 Exclusions'
                  : 'Hợp đồng Thuê xe Điện tử, Biên bản Bàn giao 16+ điểm WORM & Loại trừ BR-04'}
          </h3>
        </div>

        <div className="flex flex-wrap items-center gap-1 rounded-lg border border-[#E2E8F0] bg-white p-0.5 text-[11px] font-bold">
          {(
            [
              { id: 'AUTO', label: isEn ? 'Active Lang' : 'Theo ngôn ngữ' },
              { id: 'VI', label: 'Tiếng Việt' },
              { id: 'EN', label: 'English' },
              { id: 'BOTH', label: 'VI + EN' },
            ] as const
          ).map((opt) => (
            <button
              key={opt.id}
              type="button"
              onClick={() => setViewLang(opt.id)}
              className={`rounded-md px-2.5 py-1 transition ${
                viewLang === opt.id
                  ? 'bg-[#0F2336] text-white'
                  : 'text-slate-600 hover:bg-[#F8FAFC]'
              }`}
            >
              {opt.label}
            </button>
          ))}
        </div>
      </div>

      {/* Document Tabs */}
      <div className="flex flex-wrap gap-2 border-b border-[#E2E8F0] bg-white px-5 py-2.5 text-xs font-semibold">
        <button
          type="button"
          onClick={() => setActiveTab('CONTRACT')}
          className={`inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 transition ${
            activeTab === 'CONTRACT'
              ? 'bg-[#00A9C6] text-white shadow-sm'
              : 'bg-[#F8FAFC] text-slate-700 hover:bg-[#E0F4F8] hover:text-[#008BA3]'
          }`}
        >
          <FileCheck2 className="h-3.5 w-3.5" />
          <span>
            {mode === 'YELLOW_PLATE_CHAUFFEUR'
              ? isEn
                ? '1. NĐ 158 Passenger Contract'
                : '1. Hợp đồng Vận tải NĐ 158'
              : isEn
                ? '1. Electronic Contract'
                : '1. Hợp đồng Điện tử'}
          </span>
        </button>

        <button
          type="button"
          onClick={() => setActiveTab('HANDOVER_16PT')}
          className={`inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 transition ${
            activeTab === 'HANDOVER_16PT'
              ? 'bg-[#00A9C6] text-white shadow-sm'
              : 'bg-[#F8FAFC] text-slate-700 hover:bg-[#E0F4F8] hover:text-[#008BA3]'
          }`}
        >
          <Camera className="h-3.5 w-3.5" />
          <span>{isEn ? '2. 16+ pt Handover (WORM)' : '2. Biên bản 16+ điểm (WORM)'}</span>
        </button>

        <button
          type="button"
          onClick={() => setActiveTab('INSURANCE_EXCLUSIONS')}
          className={`inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 transition ${
            activeTab === 'INSURANCE_EXCLUSIONS'
              ? 'bg-[#00A9C6] text-white shadow-sm'
              : 'bg-[#F8FAFC] text-slate-700 hover:bg-[#E0F4F8] hover:text-[#008BA3]'
          }`}
        >
          <ShieldAlert className="h-3.5 w-3.5" />
          <span>{isEn ? '3. Insurance Exclusions (BR-04)' : '3. Điểm loại trừ Bảo hiểm (BR-04)'}</span>
        </button>
      </div>

      {/* Content */}
      <div className={`grid gap-4 p-5 text-xs ${showVi && showEn ? 'lg:grid-cols-2' : 'grid-cols-1'}`}>
        {showVi && (
          <div className="space-y-3 rounded-xl border border-[#C6EFE0] bg-[#F2FBF7]/80 p-4">
            <div className="flex items-center justify-between border-b border-[#C6EFE0] pb-2">
              <span className="rounded bg-[#059669] px-2 py-0.5 font-mono text-[10px] font-bold text-white">
                BẢN TIẾNG VIỆT (VI)
              </span>
              <span className="font-mono text-[11px] text-slate-500">CA / SHA-256 WORM</span>
            </div>

            {activeTab === 'CONTRACT' && (
              <div className="space-y-2.5 leading-relaxed text-slate-700">
                <p className="font-bold text-slate-900">
                  {mode === 'YELLOW_PLATE_CHAUFFEUR'
                    ? 'HỢP ĐỒNG VẬN TẢI HÀNH KHÁCH THEO HỢP ĐỒNG (ĐIỆN TỬ — NĐ 158/2024/NĐ-CP)'
                    : mode === 'B2B_FRAMEWORK'
                      ? 'HỢP ĐỒNG NGUYÊN TẮC CUNG ỨNG PHƯƠNG TIỆN DOANH NGHIỆP B2B'
                      : 'HỢP ĐỒNG THUÊ XE Ô TÔ TỰ LÁI ĐIỆN TỬ (KÝ SỐ CA)'}
                </p>
                <ul className="space-y-1">
                  <li>
                    • <strong>Phương tiện / Khu vực:</strong> {vehicleTitle} · {cityLabel}
                  </li>
                  {mode === 'YELLOW_PLATE_CHAUFFEUR' && (
                    <>
                      <li>
                        • <strong>Đơn vị kinh doanh vận tải:</strong>{' '}
                        {enterpriseName ?? 'Công ty TNHH Vận tải Hành khách Biển Vàng'} · GPKD:{' '}
                        <code>{transportLicenseNo ?? 'GPKD-VT-79-2024-0881'}</code>
                      </li>
                      <li>
                        • <strong>Biển số vàng &amp; Phù hiệu hợp đồng:</strong>{' '}
                        <code>{yellowPlate ?? '51B-392.18'}</code> · Phù hiệu:{' '}
                        <code>{contractBadgeNo ?? 'PH-HD-2026-9941'}</code> · Hành khách khai báo:{' '}
                        <strong>{passengerCount ?? 4} người</strong>
                      </li>
                    </>
                  )}
                  {mode === 'B2B_FRAMEWORK' && (
                    <li>
                      • <strong>Khách hàng Doanh nghiệp:</strong>{' '}
                      {corporateCompanyName ?? 'Công ty Cổ phần Công nghệ Ánh Dương Việt Nam'} · MST:{' '}
                      <code>{corporateTaxId ?? '0316894210'}</code>
                    </li>
                  )}
                  <li>
                    • <strong>Minh bạch giá:</strong> {LEGAL_SLOGAN}.
                  </li>
                  <li>
                    • <strong>Quản lý dòng tiền TGTT:</strong> {TGTT_CUSTODY_COPY}
                  </li>
                  {mode === 'YELLOW_PLATE_CHAUFFEUR' && (
                    <li>
                      • <strong>Tuân thủ tách biệt pháp lý:</strong> {YELLOW_PLATE_SEPARATION_NOTE}
                    </li>
                  )}
                </ul>
              </div>
            )}

            {activeTab === 'HANDOVER_16PT' && (
              <div className="space-y-2.5 leading-relaxed text-slate-700">
                <p className="font-bold text-slate-900">
                  BIÊN BẢN BÀN GIAO XE DẪN HƯỚNG 16+ ĐIỂM (LƯU TRỮ BẤT BIẾN WORM)
                </p>
                <p>{HANDOVER_WORM_COPY}</p>
                <div className="grid grid-cols-2 gap-1.5 rounded-lg bg-white p-2.5 text-[11px]">
                  <span>1–4. 4 góc ngoại thất &amp; cản trước/sau</span>
                  <span>5–8. 4 mặt thân xe &amp; kính chiếu hậu</span>
                  <span>9–12. 4 lốp, la-zăng &amp; gầm thấp</span>
                  <span>13–14. Kính chắn gió, đèn pha &amp; cốp xe</span>
                  <span>15. Khoang nội thất, ghế &amp; mùi</span>
                  <span>16+. Táp-lô ODO / Nhiên liệu / %SoC pin EV</span>
                </div>
                <p className="text-[11px] text-slate-500">
                  Hỗ trợ chụp offline dưới tầng hầm kèm chữ ký phần cứng thiết bị (Hardware Keystore /
                  Secure Enclave) và đồng bộ dấu thời gian máy chủ khi có kết nối.
                </p>
              </div>
            )}

            {activeTab === 'INSURANCE_EXCLUSIONS' && (
              <div className="space-y-2.5 leading-relaxed text-slate-700">
                <p className="font-bold text-slate-900">
                  PHẠM VI BẢO HIỂM CHUYẾN &amp; MA TRẬN ĐIỂM LOẠI TRỪ (BR-04)
                </p>
                <p className="rounded-lg border border-amber-200 bg-amber-50 p-2.5 text-amber-950">
                  {INSURANCE_DEDUCTIBLE_COPY}
                </p>
                <ul className="space-y-1">
                  <li>
                    • <strong>Loại trừ 1:</strong> Lái xe có nồng độ cồn / chất kích thích vượt quy
                    định pháp luật hiện hành.
                  </li>
                  <li>
                    • <strong>Loại trừ 2:</strong> Không có GPLX hợp lệ theo hạng xe (BR-01) hoặc
                    tự ý giao xe cho người không đăng ký Người lái phụ / Tài xế B2B được ủy quyền.
                  </li>
                  <li>
                    • <strong>Loại trừ 3:</strong> Khách quốc tế dùng bằng gốc chưa chuyển đổi hoặc
                    IDP Geneva 1949 (chỉ chấp nhận GPLX VN đổi hoặc IDP Vienna 1968 + bằng gốc).
                  </li>
                  <li>
                    • <strong>Loại trừ 4:</strong> Cố tình khởi động lại khi ngập nước (thủy kích),
                    chở hàng cấm, đua xe hoặc tự ý tháo gỡ thiết bị GPS.
                  </li>
                </ul>
              </div>
            )}
          </div>
        )}

        {showEn && (
          <div className="space-y-3 rounded-xl border border-[#00A9C6]/30 bg-[#E0F4F8]/45 p-4">
            <div className="flex items-center justify-between border-b border-[#00A9C6]/25 pb-2">
              <span className="rounded bg-[#008BA3] px-2 py-0.5 font-mono text-[10px] font-bold text-white">
                ENGLISH VERSION (EN)
              </span>
              <span className="font-mono text-[11px] text-slate-500">Bilingual Legal Parity</span>
            </div>

            {activeTab === 'CONTRACT' && (
              <div className="space-y-2.5 leading-relaxed text-slate-700">
                <p className="font-bold text-slate-900">
                  {mode === 'YELLOW_PLATE_CHAUFFEUR'
                    ? 'ELECTRONIC PASSENGER TRANSPORT CONTRACT (DECREE 158/2024/ND-CP)'
                    : mode === 'B2B_FRAMEWORK'
                      ? 'CORPORATE B2B MOBILITY MASTER FRAMEWORK AGREEMENT'
                      : 'ELECTRONIC SELF-DRIVE VEHICLE RENTAL CONTRACT (CA-SIGNED)'}
                </p>
                <ul className="space-y-1">
                  <li>
                    • <strong>Vehicle / Hub:</strong> {vehicleTitle} · {cityLabel}
                  </li>
                  {mode === 'YELLOW_PLATE_CHAUFFEUR' && (
                    <>
                      <li>
                        • <strong>Licensed Transport Enterprise:</strong>{' '}
                        {enterpriseName ?? 'Licensed Yellow-Plate Transport Co., Ltd.'} · GPKD:{' '}
                        <code>{transportLicenseNo ?? 'GPKD-VT-79-2024-0881'}</code>
                      </li>
                      <li>
                        • <strong>Yellow Commercial Plate &amp; Contract Badge:</strong>{' '}
                        <code>{yellowPlate ?? '51B-392.18'}</code> · Badge:{' '}
                        <code>{contractBadgeNo ?? 'PH-HD-2026-9941'}</code> · Manifest:{' '}
                        <strong>{passengerCount ?? 4} passengers</strong>
                      </li>
                    </>
                  )}
                  {mode === 'B2B_FRAMEWORK' && (
                    <li>
                      • <strong>Corporate Client:</strong>{' '}
                      {corporateCompanyName ?? 'Anh Duong Vietnam Technology JSC'} · Tax ID (MST):{' '}
                      <code>{corporateTaxId ?? '0316894210'}</code>
                    </li>
                  )}
                  <li>
                    • <strong>Price Transparency:</strong> {LEGAL_SLOGAN_EN}.
                  </li>
                  <li>
                    • <strong>Licensed Custody:</strong> {TGTT_CUSTODY_COPY_EN}
                  </li>
                  {mode === 'YELLOW_PLATE_CHAUFFEUR' && (
                    <li>
                      • <strong>Legal Isolation:</strong> {YELLOW_PLATE_SEPARATION_NOTE_EN}
                    </li>
                  )}
                </ul>
              </div>
            )}

            {activeTab === 'HANDOVER_16PT' && (
              <div className="space-y-2.5 leading-relaxed text-slate-700">
                <p className="font-bold text-slate-900">
                  GUIDED 16+ POINT VEHICLE HANDOVER REPORT (IMMUTABLE WORM STORAGE)
                </p>
                <p>{HANDOVER_WORM_COPY_EN}</p>
                <div className="grid grid-cols-2 gap-1.5 rounded-lg bg-white p-2.5 text-[11px]">
                  <span>1–4. All 4 exterior corners &amp; bumpers</span>
                  <span>5–8. All 4 body panels &amp; side mirrors</span>
                  <span>9–12. All 4 tires, rims &amp; lower sill</span>
                  <span>13–14. Windshield, headlights &amp; trunk</span>
                  <span>15. Cabin seats, trim &amp; odor check</span>
                  <span>16+. Dashboard ODO / Fuel / EV %SoC</span>
                </div>
                <p className="text-[11px] text-slate-500">
                  Supports offline basement checkout signed by device hardware key (Android StrongBox
                  / iOS Secure Enclave) with monotonic timestamp synced to WORM upon reconnection.
                </p>
              </div>
            )}

            {activeTab === 'INSURANCE_EXCLUSIONS' && (
              <div className="space-y-2.5 leading-relaxed text-slate-700">
                <p className="font-bold text-slate-900">
                  TRIP MATERIAL INSURANCE &amp; EXCLUSION MATRIX (BR-04)
                </p>
                <p className="rounded-lg border border-amber-200 bg-amber-50 p-2.5 text-amber-950">
                  {INSURANCE_DEDUCTIBLE_COPY_EN}
                </p>
                <ul className="space-y-1">
                  <li>
                    • <strong>Exclusion 1:</strong> Driving under the influence of alcohol or
                    prohibited substances under Vietnam traffic law.
                  </li>
                  <li>
                    • <strong>Exclusion 2:</strong> Driving without a valid matching license class
                    (BR-01) or handing vehicle to an unregistered driver.
                  </li>
                  <li>
                    • <strong>Exclusion 3:</strong> International drivers using unconverted foreign
                    licenses or Geneva 1949 IDPs (only converted VN license or Vienna 1968 IDP +
                    valid home license accepted for Self-Drive).
                  </li>
                  <li>
                    • <strong>Exclusion 4:</strong> Restarting a flooded engine (hydro-lock),
                    illegal cargo, street racing, or tampering with GPS security hardware.
                  </li>
                </ul>
              </div>
            )}
          </div>
        )}
      </div>
    </section>
  );
}
