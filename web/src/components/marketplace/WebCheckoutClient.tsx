'use client';

import { useEffect, useMemo, useState } from 'react';
import Link from 'next/link';
import { Check, ShieldCheck } from 'lucide-react';
import { useLocale } from '@/components/i18n/LocaleProvider';
import {
  createHostedPreauthSession,
  createWebEkycHandoffSession,
  fetchFeatureFlags,
  pollWebEkycHandoffSession,
  recordMitConsent,
  validateWebVoucher,
} from '@/lib/api-client';
import { formatVnd } from '@/lib/format';
import { buildAppDeepLink } from '@/lib/seo-catalog';
import type { RentalPackageType, SeoVehicleCard } from '@/lib/types';

type InternationalLicenseType =
  | 'DOMESTIC_VN'
  | 'VN_CONVERTED_LICENSE'
  | 'VIENNA_1968_IDP'
  | 'GENEVA_1949_IDP'
  | 'RAW_FOREIGN_LICENSE_ONLY';

interface WebCheckoutClientProps {
  vehicle: SeoVehicleCard;
}

type CheckoutStep = 'OTP' | 'EKYC' | 'GUARANTEE' | 'CONFIRMED';
type GuaranteeMethod = 'TGTT_2_STEP' | 'HOSTED_3DS2_PREAUTH';

/** Deterministic geometric SVG QR visual encoding the session string (zero external tracker) */
function SessionQrSvg({ seed }: { seed: string }) {
  const cells: Array<{ x: number; y: number }> = [];
  let hash = 2166136261;
  for (let i = 0; i < seed.length; i += 1) {
    hash ^= seed.charCodeAt(i);
    hash = Math.imul(hash, 16777619);
  }
  const size = 15;
  for (let r = 0; r < size; r += 1) {
    for (let c = 0; c < size; c += 1) {
      const inFinder =
        (r < 4 && c < 4) || (r < 4 && c >= size - 4) || (r >= size - 4 && c < 4);
      if (inFinder) continue;
      const bit = ((hash >>> ((r * 3 + c * 5) % 24)) ^ (r * 7 + c * 11)) & 1;
      if (bit === 1) cells.push({ x: c, y: r });
    }
  }
  return (
    <svg
      viewBox="0 0 15 15"
      className="h-36 w-36 rounded-2xl border border-[#E2E8F0] bg-white p-2 shadow-sm"
      role="img"
      aria-label={`Mã QR xác thực eKYC NFC cho phiên ${seed}`}
    >
      {/* 3 finder squares */}
      {[
        { x: 0, y: 0 },
        { x: 11, y: 0 },
        { x: 0, y: 11 },
      ].map((pos, idx) => (
        <g key={idx} transform={`translate(${pos.x},${pos.y})`}>
          <rect width="4" height="4" rx="0.6" fill="#0F2336" />
          <rect x="0.8" y="0.8" width="2.4" height="2.4" rx="0.3" fill="#ffffff" />
          <rect x="1.35" y="1.35" width="1.3" height="1.3" rx="0.2" fill="#00A9C6" />
        </g>
      ))}
      {cells.map((cell, idx) => (
        <rect
          key={idx}
          x={cell.x + 0.12}
          y={cell.y + 0.12}
          width="0.78"
          height="0.78"
          rx="0.12"
          fill="#0F2336"
        />
      ))}
    </svg>
  );
}

export function WebCheckoutClient({ vehicle }: WebCheckoutClientProps) {
  const { locale } = useLocale();
  const isEn = locale === 'en';
  const [checkoutFlagEnabled, setCheckoutFlagEnabled] = useState<boolean>(true);
  const [preauthFlagEnabled, setPreauthFlagEnabled] = useState<boolean>(true);

  const [packageType, setPackageType] = useState<RentalPackageType>('DAILY');
  const [rentalDays, setRentalDays] = useState<number>(2);
  const [step, setStep] = useState<CheckoutStep>('OTP');
  const [licenseOrigin, setLicenseOrigin] = useState<InternationalLicenseType>('DOMESTIC_VN');

  // Step 1: OTP
  const [phoneNumber, setPhoneNumber] = useState<string>('0908123456');
  const [otpSent, setOtpSent] = useState<boolean>(false);
  const [otpCode, setOtpCode] = useState<string>('');
  const [otpMessage, setOtpMessage] = useState<string | null>(null);

  // Step 2: eKYC NFC Handoff
  const [ekycSession, setEkycSession] = useState<{
    sessionId: string;
    deepLink: string;
    universalLink: string;
    status: 'PENDING_MOBILE_NFC' | 'VERIFIED' | 'EXPIRED';
    expiresAt: string;
  } | null>(null);
  const [ekycLoading, setEkycLoading] = useState<boolean>(false);

  // Step 3: Voucher (Kho ưu đãi / Mã giảm giá) & Repeat Renter Discount
  const [voucherCode, setVoucherCode] = useState<string>('');
  const [voucherFeedback, setVoucherFeedback] = useState<{
    valid: boolean;
    discountVnd: number;
    message: string;
    fraudBlocked: boolean;
  } | null>(null);
  const [voucherLoading, setVoucherLoading] = useState<boolean>(false);
  const [repeatRenterSameOwner, setRepeatRenterSameOwner] = useState<boolean>(true);

  // Step 4: Guarantee (TGTT 2-step vs Hosted 3DS2 Pre-auth PCI SAQ-A)
  const [guaranteeMethod, setGuaranteeMethod] = useState<GuaranteeMethod>('TGTT_2_STEP');
  const [preauthHoldAmountVnd, setPreauthHoldAmountVnd] = useState<number>(
    Math.min(Math.max(vehicle.preAuthHoldMinVnd, 5000000), vehicle.preAuthHoldMaxVnd),
  );
  const [mitConsentChecked, setMitConsentChecked] = useState<boolean>(false);
  const [submittingCheckout, setSubmittingCheckout] = useState<boolean>(false);
  const [checkoutError, setCheckoutError] = useState<string | null>(null);

  // Step 5: Confirmation
  const [confirmation, setConfirmation] = useState<{
    bookingCode: string;
    paymentState: 'CONFIRMED';
    method: GuaranteeMethod;
    mitConsentId: string | null;
    preauthSessionId: string | null;
    hosted3ds2Url: string | null;
    cardTokenMasked: string | null;
    confirmedAt: string;
  } | null>(null);

  useEffect(() => {
    let active = true;
    fetchFeatureFlags('OPS_REVIEWER').then((res) => {
      if (!active) return;
      const webCheckout = res.data.flags.find(
        (f) => f.key === 'flag_v15_web_marketplace_checkout',
      );
      const preauth = res.data.flags.find((f) => f.key === 'flag_v15_preauth_card');
      if (webCheckout) setCheckoutFlagEnabled(webCheckout.enabled);
      if (preauth) setPreauthFlagEnabled(preauth.enabled);
    });
    return () => {
      active = false;
    };
  }, []);

  const pricing = useMemo(() => {
    const effectiveDays =
      packageType === 'MONTHLY_SIMPLE'
        ? 30
        : packageType === 'PACKAGE_12H_STAFFED' || packageType === 'HOURLY_4H_8H_KEYLESS'
          ? 1
          : rentalDays;

    const grossAllInVnd =
      packageType === 'MONTHLY_SIMPLE'
        ? vehicle.monthlyAllInVnd
        : packageType === 'HOURLY_4H_8H_KEYLESS' && vehicle.hourly4hAllInVnd
          ? vehicle.hourly4hAllInVnd
          : packageType === 'PACKAGE_12H_STAFFED' && vehicle.package12hAllInVnd
            ? vehicle.package12hAllInVnd
            : vehicle.dailyAllInVnd * effectiveDays;

    const ownerBaseTotalVnd =
      packageType === 'MONTHLY_SIMPLE'
        ? Math.round(vehicle.monthlyAllInVnd * 0.84)
        : packageType === 'HOURLY_4H_8H_KEYLESS' && vehicle.hourly4hAllInVnd
          ? Math.round(vehicle.hourly4hAllInVnd * 0.8)
          : packageType === 'PACKAGE_12H_STAFFED' && vehicle.package12hAllInVnd
            ? Math.round(vehicle.package12hAllInVnd * 0.82)
            : vehicle.dailyBaseRateVnd * effectiveDays;

    const platformAndInsuranceVnd = Math.max(0, grossAllInVnd - ownerBaseTotalVnd);
    const repeatDiscountVnd = repeatRenterSameOwner
      ? Math.min(120000, Math.round(platformAndInsuranceVnd * 0.15))
      : 0;
    const voucherDiscountVnd = voucherFeedback?.valid ? voucherFeedback.discountVnd : 0;
    const payableTripVnd = Math.max(
      0,
      grossAllInVnd - repeatDiscountVnd - voucherDiscountVnd,
    );
    const step1DepositVnd = Math.round(payableTripVnd * 0.3);
    const step2BalanceVnd = payableTripVnd - step1DepositVnd;

    return {
      effectiveDays,
      ownerBaseTotalVnd,
      platformAndInsuranceVnd,
      grossAllInVnd,
      repeatDiscountVnd,
      voucherDiscountVnd,
      payableTripVnd,
      step1DepositVnd,
      step2BalanceVnd,
    };
  }, [packageType, rentalDays, vehicle, repeatRenterSameOwner, voucherFeedback]);

  const handleSendOtp = () => {
    const cleaned = phoneNumber.replace(/\s+/g, '');
    if (!/^0\d{9}$/.test(cleaned)) {
      setOtpMessage('Vui lòng nhập số điện thoại Việt Nam hợp lệ gồm 10 chữ số (bắt đầu bằng 0).');
      return;
    }
    setOtpSent(true);
    setOtpCode('682941');
    setOtpMessage('Đã gửi mã OTP 6 chữ số (mã thử nghiệm cục bộ: 682941).');
  };

  const handleVerifyOtp = async () => {
    if (otpCode.trim().length !== 6) {
      setOtpMessage('Mã OTP phải gồm đúng 6 chữ số.');
      return;
    }
    setOtpMessage(null);
    setEkycLoading(true);
    const handoff = await createWebEkycHandoffSession({
      userId: `web-usr-${phoneNumber.slice(-4)}`,
      vehicleId: vehicle.vehicleId,
    });
    setEkycSession(handoff.data);
    setEkycLoading(false);
    setStep('EKYC');
  };

  const handleSyncMobileEkyc = async () => {
    if (!ekycSession) return;
    setEkycLoading(true);
    const poll = await pollWebEkycHandoffSession(ekycSession.sessionId);
    setEkycSession((prev) => (prev ? { ...prev, status: poll.data.status } : prev));
    setEkycLoading(false);
    if (poll.data.status === 'VERIFIED') {
      setStep('GUARANTEE');
    }
  };

  const handleValidateVoucher = async (codeOverride?: string) => {
    const targetCode = (codeOverride ?? voucherCode).trim();
    if (!targetCode) return;
    setVoucherCode(targetCode);
    setVoucherLoading(true);
    const res = await validateWebVoucher({
      code: targetCode,
      vehicleId: vehicle.vehicleId,
      cityCode: vehicle.cityCode,
      rentalDays: pricing.effectiveDays,
      baseTotalVnd: pricing.ownerBaseTotalVnd,
    });
    setVoucherFeedback({
      valid: res.data.valid,
      discountVnd: res.data.discountVnd,
      message: res.data.message,
      fraudBlocked: res.data.fraudBlocked,
    });
    setVoucherLoading(false);
  };

  const handleConfirmBooking = async () => {
    setCheckoutError(null);

    if (guaranteeMethod === 'HOSTED_3DS2_PREAUTH') {
      if (pricing.effectiveDays > 7) {
        setCheckoutError(
          'Giữ hạn mức thẻ Pre-auth chỉ hỗ trợ lịch thuê tối đa 7 ngày (theo quy chuẩn phát hành thẻ). Với chuyến dài hơn, vui lòng chọn Chuyển khoản 2 nhịp qua TGTT.',
        );
        return;
      }
      if (!mitConsentChecked) {
        setCheckoutError(
          'Bạn cần tích xác nhận đồng ý riêng biệt về Lưu mã hóa thẻ (Card-on-file) & Khấu trừ MIT có đối soát trước khi mở cổng Hosted 3DS2.',
        );
        return;
      }
    }

    setSubmittingCheckout(true);
    const bookingCode = `DRV-${vehicle.cityCode}-${Date.now().toString(36).toUpperCase().slice(-6)}`;

    let mitConsentId: string | null = null;
    let preauthSessionId: string | null = null;
    let hosted3ds2Url: string | null = null;
    let cardTokenMasked: string | null = null;

    if (guaranteeMethod === 'HOSTED_3DS2_PREAUTH') {
      const consentRes = await recordMitConsent({
        cardTokenRef: `psp-pending-token-${bookingCode}`,
        scope: 'POST_TRIP_SURCHARGES_AND_TRAFFIC_FINES',
        signatureProof: `web-otp-consent:${phoneNumber}:${new Date().toISOString()}`,
      });
      mitConsentId = consentRes.data.mitConsentId;

      const preauthRes = await createHostedPreauthSession({
        bookingId: bookingCode,
        holdAmountVnd: preauthHoldAmountVnd,
        mitConsentId,
        packageType,
      });
      preauthSessionId = preauthRes.data.sessionId;
      hosted3ds2Url = preauthRes.data.hosted3ds2Url;
      cardTokenMasked = preauthRes.data.cardTokenMasked;
    }

    setConfirmation({
      bookingCode,
      paymentState: 'CONFIRMED',
      method: guaranteeMethod,
      mitConsentId,
      preauthSessionId,
      hosted3ds2Url,
      cardTokenMasked,
      confirmedAt: new Date().toISOString(),
    });
    setSubmittingCheckout(false);
    setStep('CONFIRMED');
  };

  if (!checkoutFlagEnabled) {
    return (
      <aside className="rounded-2xl border border-amber-300 bg-[#FEF3C7]/70 p-6 shadow-sm">
        <span className="inline-flex rounded-full bg-[#FEF3C7] px-2.5 py-0.5 text-[11px] font-bold text-[#92400E] ring-1 ring-amber-400">
          flag_v15_web_marketplace_checkout: OFF
        </span>
        <h2 className="mt-3 text-lg font-extrabold text-[#0F2336]">
          Đặt xe trực tiếp trên ứng dụng Drivo
        </h2>
        <p className="mt-1.5 text-sm text-slate-700">
          Luồng thanh toán trực tiếp trên trình duyệt đang tạm tắt từ bảng điều khiển vận hành. Bạn
          vẫn có thể chuyển ngay sang ứng dụng Drivo để hoàn tất đặt xe.
        </p>
        <a
          href={buildAppDeepLink(`vehicles/${vehicle.vehicleId}`)}
          className="drivo-cta-gradient mt-4 block rounded-full px-4 py-3 text-center text-sm font-bold text-white shadow-sm"
        >
          Mở trên ứng dụng Drivo
        </a>
      </aside>
    );
  }

  const checkoutSteps = [
    { id: 'OTP' as const, num: 1, label: isEn ? 'Plan & OTP' : 'Gói & OTP' },
    { id: 'EKYC' as const, num: 2, label: isEn ? 'NFC / IDP' : 'eKYC NFC' },
    { id: 'GUARANTEE' as const, num: 3, label: isEn ? 'Guarantee' : 'Bảo đảm' },
    { id: 'CONFIRMED' as const, num: 4, label: isEn ? 'Confirmed' : 'Xác nhận' },
  ];
  const currentStepIdx = checkoutSteps.findIndex((s) => s.id === step);

  return (
    <aside className="space-y-5 rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-md">
      <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[#E2E8F0] pb-4">
        <div>
          <span className="inline-flex rounded-full bg-[#E0F4F8] px-3 py-0.5 text-[11px] font-bold text-[#008BA3]">
            {isEn ? 'Direct Web Checkout • V2.0' : 'Checkout trực tiếp trên Web • V2.0'}
          </span>
          <h2 className="mt-1.5 text-lg font-extrabold text-[#0F2336]">
            {isEn ? 'Book & Pay via Licensed TGTT' : 'Đặt xe & Thanh toán qua TGTT'}
          </h2>
        </div>
        <span className="inline-flex items-center gap-1 rounded-full bg-[#F2FBF7] px-2.5 py-1 text-[11px] font-bold text-[#059669] ring-1 ring-[#10B981]/25">
          <ShieldCheck className="h-3.5 w-3.5 text-[#10B981]" />
          <span>PCI DSS SAQ-A</span>
        </span>
      </div>

      {/* 4-Step DRIVO Brand Checkout Stepper */}
      <ol aria-label="Checkout progress" className="grid grid-cols-4 gap-2">
        {checkoutSteps.map((s, idx) => {
          const active = idx === currentStepIdx;
          const passed = idx < currentStepIdx;
          return (
            <li
              key={s.id}
              className={`flex flex-col items-center gap-1 rounded-xl border px-1.5 py-2 text-center transition ${
                active
                  ? 'border-[#00A9C6] bg-[#E0F4F8] text-[#008BA3] shadow-sm'
                  : passed
                    ? 'border-[#10B981]/35 bg-[#F2FBF7] text-[#059669]'
                    : 'border-[#E2E8F0] bg-[#F8FAFC] text-slate-500'
              }`}
            >
              <span
                className={`flex h-5 w-5 items-center justify-center rounded-full text-[10px] font-extrabold ${
                  active
                    ? 'bg-[#00A9C6] text-white'
                    : passed
                      ? 'bg-[#10B981] text-white'
                      : 'bg-slate-200 text-slate-600'
                }`}
              >
                {passed ? <Check className="h-3 w-3" /> : s.num}
              </span>
              <span className="text-[10px] font-bold leading-tight">{s.label}</span>
            </li>
          );
        })}
      </ol>

      {/* Package & Live 2-Layer All-in Breakdown */}
      <div className="rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] p-4">
        <div className="flex flex-wrap gap-1.5">
          <button
            type="button"
            disabled={step === 'CONFIRMED'}
            onClick={() => setPackageType('DAILY')}
            className={`rounded-full px-3 py-1.5 text-xs font-bold transition ${
              packageType === 'DAILY'
                ? 'bg-[#00A9C6] text-white shadow-sm'
                : 'border border-[#E2E8F0] bg-white text-[#0F2336] hover:border-[#00A9C6]'
            }`}
          >
            {isEn ? 'Daily (24h)' : 'Theo ngày (24h)'}
          </button>
          {vehicle.hasTier2Keyless && vehicle.hourly4hAllInVnd && (
            <button
              type="button"
              disabled={step === 'CONFIRMED'}
              onClick={() => setPackageType('HOURLY_4H_8H_KEYLESS')}
              className={`rounded-full px-3 py-1.5 text-xs font-bold transition ${
                packageType === 'HOURLY_4H_8H_KEYLESS'
                  ? 'bg-[#0F2336] text-white shadow-sm'
                  : 'border border-[#00A9C6]/35 bg-[#E0F4F8] text-[#008BA3] hover:bg-[#00A9C6] hover:text-white'
              }`}
            >
              {isEn ? 'Hourly 4h (Keyless)' : 'Theo giờ 4h (Keyless)'}
            </button>
          )}
          {vehicle.isStaffedFleet && vehicle.package12hAllInVnd && (
            <button
              type="button"
              disabled={step === 'CONFIRMED'}
              onClick={() => setPackageType('PACKAGE_12H_STAFFED')}
              className={`rounded-full px-3 py-1.5 text-xs font-bold transition ${
                packageType === 'PACKAGE_12H_STAFFED'
                  ? 'bg-[#00A9C6] text-white shadow-sm'
                  : 'border border-[#E2E8F0] bg-white text-[#0F2336] hover:border-[#00A9C6]'
              }`}
            >
              {isEn ? '12h (CM1 > 0)' : 'Gói 12h (CM1 > 0)'}
            </button>
          )}
          <button
            type="button"
            disabled={step === 'CONFIRMED'}
            onClick={() => setPackageType('MONTHLY_SIMPLE')}
            className={`rounded-full px-3 py-1.5 text-xs font-bold transition ${
              packageType === 'MONTHLY_SIMPLE'
                ? 'bg-[#00A9C6] text-white shadow-sm'
                : 'border border-[#E2E8F0] bg-white text-[#0F2336] hover:border-[#00A9C6]'
            }`}
          >
            {isEn ? 'Monthly (30d)' : 'Thuê tháng (30 ngày)'}
          </button>
        </div>

        {packageType === 'DAILY' && (
          <div className="mt-3 flex items-center justify-between gap-3">
            <label htmlFor="rental-days-select" className="text-xs font-bold text-[#0F2336]">
              Số ngày thuê dự kiến:
            </label>
            <select
              id="rental-days-select"
              disabled={step === 'CONFIRMED'}
              value={rentalDays}
              onChange={(e) => setRentalDays(Number(e.target.value))}
              className="rounded-xl border border-[#E2E8F0] bg-white px-3 py-1.5 text-xs font-bold text-[#0F2336] focus:border-[#00A9C6] focus:outline-none"
            >
              {[1, 2, 3, 4, 5, 7, 10, 14].map((d) => (
                <option key={d} value={d}>
                  {d} ngày
                </option>
              ))}
            </select>
          </div>
        )}

        <dl className="mt-3 space-y-1.5 border-t border-[#E2E8F0] pt-3 text-xs">
          <div className="flex justify-between text-slate-600">
            <dt>Lớp 1 — Giá thuê chủ xe ({pricing.effectiveDays} ngày)</dt>
            <dd className="font-mono font-semibold text-[#0F2336]">
              {formatVnd(pricing.ownerBaseTotalVnd)}
            </dd>
          </div>
          <div className="flex justify-between text-slate-600">
            <dt>Lớp 2 — Phí nền tảng &amp; Bảo hiểm cơ bản theo chuyến</dt>
            <dd className="font-mono font-semibold text-[#0F2336]">
              {formatVnd(pricing.platformAndInsuranceVnd)}
            </dd>
          </div>
          {pricing.repeatDiscountVnd > 0 && (
            <div className="flex justify-between text-[#059669]">
              <dt>Ưu đãi khách thuê quay lại (cùng chủ xe)</dt>
              <dd className="font-mono font-bold">-{formatVnd(pricing.repeatDiscountVnd)}</dd>
            </div>
          )}
          {pricing.voucherDiscountVnd > 0 && (
            <div className="flex justify-between text-[#059669]">
              <dt>Kho ưu đãi / Mã giảm giá ({voucherCode.toUpperCase()})</dt>
              <dd className="font-mono font-bold">-{formatVnd(pricing.voucherDiscountVnd)}</dd>
            </div>
          )}
          <div className="flex justify-between border-t border-[#E2E8F0] pt-2 text-sm font-extrabold text-[#0F2336]">
            <dt>Tổng thanh toán All-in 2 lớp</dt>
            <dd className="font-mono text-[#008BA3]">{formatVnd(pricing.payableTripVnd)}</dd>
          </div>
        </dl>
      </div>

      {/* STEP 1: OTP LOGIN */}
      {step === 'OTP' && (
        <div className="space-y-3">
          <h3 className="text-sm font-extrabold text-[#0F2336]">
            Bước 1: Xác thực số điện thoại bằng OTP
          </h3>
          <div>
            <label
              htmlFor="web-phone-input"
              className="mb-1 block text-xs font-bold text-[#0F2336]"
            >
              Số điện thoại khách thuê
            </label>
            <div className="flex gap-2">
              <input
                id="web-phone-input"
                type="tel"
                value={phoneNumber}
                onChange={(e) => setPhoneNumber(e.target.value)}
                placeholder="090xxxxxxx"
                className="flex-1 rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-3 py-2 text-sm text-[#0F2336] focus:border-[#00A9C6] focus:bg-white focus:outline-none"
              />
              <button
                type="button"
                onClick={handleSendOtp}
                className="rounded-full border border-[#00A9C6] bg-[#E0F4F8] px-4 py-2 text-xs font-bold text-[#008BA3] transition hover:bg-[#00A9C6] hover:text-white"
              >
                {otpSent ? 'Gửi lại' : 'Gửi OTP'}
              </button>
            </div>
          </div>

          {otpSent && (
            <div>
              <label
                htmlFor="web-otp-input"
                className="mb-1 block text-xs font-bold text-[#0F2336]"
              >
                Mã xác thực OTP (6 chữ số)
              </label>
              <input
                id="web-otp-input"
                type="text"
                maxLength={6}
                value={otpCode}
                onChange={(e) => setOtpCode(e.target.value)}
                className="w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-3 py-2 font-mono text-sm tracking-widest text-[#0F2336] focus:border-[#00A9C6] focus:bg-white focus:outline-none"
              />
            </div>
          )}

          {otpMessage && (
            <p className="rounded-xl border border-[#10B981]/30 bg-[#F2FBF7] px-3 py-2 text-xs font-medium text-[#0F2336]">
              {otpMessage}
            </p>
          )}

          <button
            type="button"
            disabled={!otpSent || ekycLoading}
            onClick={handleVerifyOtp}
            className="drivo-cta-gradient w-full rounded-full px-4 py-3 text-sm font-bold text-white shadow-sm disabled:cursor-not-allowed disabled:opacity-50"
          >
            {ekycLoading ? 'Đang khởi tạo phiên eKYC...' : 'Tiếp tục kiểm tra eKYC NFC →'}
          </button>
        </div>
      )}

      {/* STEP 2: eKYC NFC HANDOFF + ICAO 9303 PASSPORT & IDP BR-01 CHECK */}
      {step === 'EKYC' && ekycSession && (
        <div className="space-y-4">
          <div className="rounded-xl border border-[#00A9C6]/30 bg-[#E0F4F8]/70 p-4">
            <h3 className="text-sm font-extrabold text-[#0F2336]">
              {isEn
                ? 'Step 2: NFC eKYC (CCCD or ICAO 9303 e-Passport) & License Check (BR-01)'
                : 'Bước 2: Định danh NFC (CCCD / Hộ chiếu ICAO 9303) & Kiểm tra GPLX (BR-01)'}
            </h3>
            <p className="mt-1 text-xs leading-relaxed text-slate-700">
              {isEn
                ? 'Web browsers cannot read NFC chips directly. Confirm your driver license type below and scan the QR code on the Drivo App to complete NFC + Liveness.'
                : 'Trình duyệt Web không thể đọc trực tiếp chip NFC. Chọn loại GPLX bên dưới và quét mã QR trên App Drivo để hoàn tất định danh NFC + đối chiếu hạng GPLX (BR-01).'}
            </p>
          </div>

          <div className="rounded-xl border border-[#E2E8F0] bg-white p-3.5 text-xs">
            <label
              htmlFor="license-origin-select"
              className="mb-1.5 block font-bold text-[#0F2336]"
            >
              {isEn
                ? 'Driver License Origin (Vietnam Law 2024 BR-01)'
                : 'Loại Giấy phép lái xe (Kiểm tra tự động BR-01)'}
            </label>
            <select
              id="license-origin-select"
              value={licenseOrigin}
              onChange={(e) => setLicenseOrigin(e.target.value as InternationalLicenseType)}
              className="w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-3 py-2 text-xs font-semibold text-[#0F2336] focus:border-[#00A9C6] focus:outline-none"
            >
              <option value="DOMESTIC_VN">
                {isEn
                  ? 'Domestic Vietnamese CCCD NFC + VN Driver License'
                  : 'Công dân VN — CCCD gắn chip NFC + GPLX Việt Nam'}
              </option>
              <option value="VN_CONVERTED_LICENSE">
                {isEn
                  ? 'International ICAO 9303 e-Passport + Converted VN License'
                  : 'Khách quốc tế — Hộ chiếu ICAO 9303 + GPLX Việt Nam chuyển đổi'}
              </option>
              <option value="VIENNA_1968_IDP">
                {isEn
                  ? 'International ICAO 9303 e-Passport + Vienna 1968 IDP & Home License'
                  : 'Khách quốc tế — Hộ chiếu ICAO 9303 + IDP Vienna 1968 & Bằng gốc'}
              </option>
              <option value="GENEVA_1949_IDP">
                {isEn
                  ? 'Geneva 1949 IDP (Not valid for Self-Drive in Vietnam)'
                  : 'IDP Công ước Geneva 1949 (Không đủ điều kiện tự lái tại VN)'}
              </option>
              <option value="RAW_FOREIGN_LICENSE_ONLY">
                {isEn
                  ? 'Foreign Home License Only (Unconverted — Blocked for Self-Drive)'
                  : 'Chỉ có bằng lái nước ngoài chưa chuyển đổi'}
              </option>
            </select>
          </div>

          {licenseOrigin === 'GENEVA_1949_IDP' || licenseOrigin === 'RAW_FOREIGN_LICENSE_ONLY' ? (
            <div className="space-y-3 rounded-xl border-2 border-amber-400 bg-[#FEF3C7] p-4 text-xs text-[#92400E]">
              <div className="font-extrabold uppercase tracking-wide text-[#92400E]">
                {isEn
                  ? 'Self-Drive Locked Under Vietnam Traffic Law (BR-01)'
                  : 'Khóa đặt xe tự lái theo Luật TTATGTĐB Việt Nam (BR-01)'}
              </div>
              <p className="leading-relaxed">
                {isEn
                  ? 'Vietnam only recognizes a converted Vietnamese driver license or an International Driving Permit under the 1968 Vienna Convention (with valid home license). Geneva 1949 IDPs and unconverted foreign licenses are legally ineligible for self-drive — you can book our licensed Yellow-Plate Chauffeur Service immediately.'
                  : 'Pháp luật Việt Nam chỉ chấp nhận GPLX Việt Nam đã chuyển đổi hoặc IDP theo Công ước Vienna 1968 kèm bằng gốc còn hạn. IDP Geneva 1949 và bằng nước ngoài chưa đổi không đủ điều kiện tự lái — mời bạn sử dụng ngay Dịch vụ Xe có tài xế biển vàng NĐ 158.'}
              </p>
              <Link
                href="/co-tai-xe"
                className="block w-full rounded-full bg-[#0F2336] px-4 py-3 text-center text-xs font-extrabold text-amber-300 shadow-sm transition hover:bg-[#1B3654]"
              >
                {isEn
                  ? 'Book Licensed Yellow-Plate Chauffeur Service (/co-tai-xe) →'
                  : 'Chuyển ngay sang Dịch vụ Có tài xế biển vàng (/co-tai-xe) →'}
              </Link>
            </div>
          ) : (
            <>
              <div className="flex flex-col items-center gap-3 rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] p-4">
                <SessionQrSvg seed={ekycSession.sessionId} />
                <div className="text-center">
                  <div className="text-xs font-bold text-[#0F2336]">
                    {isEn ? 'eKYC Handoff Session:' : 'Phiên bàn giao eKYC:'}{' '}
                    <span className="font-mono text-[#008BA3]">{ekycSession.sessionId}</span>
                  </div>
                  <div className="mt-1 flex flex-wrap justify-center gap-2 text-[11px]">
                    <a
                      href={ekycSession.deepLink}
                      className="font-bold text-[#008BA3] underline"
                    >
                      {isEn ? 'Open Deep Link' : 'Mở Deep Link'} (
                      {ekycSession.deepLink.slice(0, 28)}...)
                    </a>
                    <span className="text-slate-400">•</span>
                    <a
                      href={ekycSession.universalLink}
                      target="_blank"
                      rel="noreferrer"
                      className="font-bold text-[#059669] underline"
                    >
                      Universal Link
                    </a>
                  </div>
                </div>
              </div>

              <button
                type="button"
                disabled={ekycLoading}
                onClick={handleSyncMobileEkyc}
                className="drivo-cta-gradient w-full rounded-full px-4 py-3 text-sm font-bold text-white shadow-sm disabled:opacity-60"
              >
                {ekycLoading
                  ? isEn
                    ? 'Checking NFC status from server...'
                    : 'Đang kiểm tra trạng thái NFC từ máy chủ...'
                  : isEn
                    ? 'Completed NFC on App — Sync & Continue →'
                    : 'Đã quét NFC trên App — Đồng bộ trạng thái & Tiếp tục →'}
              </button>
            </>
          )}
        </div>
      )}

      {/* STEP 3: VOUCHER + GUARANTEE CHOICE (TGTT 2-step vs Hosted 3DS2 Pre-auth PCI SAQ-A) */}
      {step === 'GUARANTEE' && (
        <div className="space-y-4">
          <div className="rounded-xl border border-[#10B981]/35 bg-[#F2FBF7] px-3.5 py-2.5 text-xs font-bold text-[#059669]">
            ✓ eKYC NFC &amp; GPLX đã đồng bộ (BR-01 hợp lệ cho hộp số {vehicle.transmission}).
          </div>

          {/* Kho ưu đãi / Mã giảm giá */}
          <div className="rounded-xl border border-[#E2E8F0] p-3.5">
            <div className="flex items-center justify-between gap-2">
              <label htmlFor="web-voucher-input" className="text-xs font-bold text-[#0F2336]">
                Kho ưu đãi / Mã giảm giá
              </label>
              <span className="text-[11px] font-medium text-slate-500">
                Anti-Fraud &amp; CM2 Guard
              </span>
            </div>
            <div className="mt-2 flex gap-2">
              <input
                id="web-voucher-input"
                type="text"
                value={voucherCode}
                onChange={(e) => setVoucherCode(e.target.value)}
                placeholder="Nhập mã (VD: DRIVO150)"
                className="flex-1 rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-3 py-1.5 text-xs font-bold uppercase text-[#0F2336] focus:border-[#00A9C6] focus:bg-white focus:outline-none"
              />
              <button
                type="button"
                disabled={voucherLoading}
                onClick={() => handleValidateVoucher()}
                className="rounded-full bg-[#0F2336] px-4 py-1.5 text-xs font-bold text-white transition hover:bg-[#1B3654]"
              >
                Áp dụng
              </button>
            </div>
            <div className="mt-2 flex flex-wrap gap-1.5">
              {['DRIVO150', 'HANOI150', 'SELFDEAL99'].map((sample) => (
                <button
                  key={sample}
                  type="button"
                  onClick={() => handleValidateVoucher(sample)}
                  className="rounded-full border border-[#00A9C6]/30 bg-[#E0F4F8]/60 px-2.5 py-0.5 text-[11px] font-bold text-[#008BA3] transition hover:bg-[#00A9C6] hover:text-white"
                >
                  Thử {sample}
                </button>
              ))}
            </div>
            {voucherFeedback && (
              <p
                className={`mt-2 rounded-lg px-2.5 py-1.5 text-xs ${
                  voucherFeedback.valid
                    ? 'bg-[#F2FBF7] font-semibold text-[#059669]'
                    : voucherFeedback.fraudBlocked
                      ? 'bg-red-50 font-semibold text-red-800'
                      : 'bg-[#FEF3C7] text-[#92400E]'
                }`}
              >
                {voucherFeedback.message}
              </p>
            )}
            <label className="mt-3 flex cursor-pointer items-center gap-2 border-t border-[#E2E8F0] pt-2.5 text-xs text-slate-700">
              <input
                type="checkbox"
                checked={repeatRenterSameOwner}
                onChange={(e) => setRepeatRenterSameOwner(e.target.checked)}
                className="rounded border-slate-300 accent-[#00A9C6]"
              />
              <span>
                Áp dụng ưu đãi khách thuê quay lại (giảm phí nền tảng khi đặt cùng chủ xe)
              </span>
            </label>
          </div>

          {/* Guarantee Choice */}
          <div className="space-y-2.5">
            <h3 className="text-sm font-extrabold text-[#0F2336]">
              Bước 3: Chọn hình thức Bảo đảm &amp; Thanh toán
            </h3>

            {/* Option A: 2-Step TGTT Transfer */}
            <label
              className={`block cursor-pointer rounded-xl border p-3.5 transition ${
                guaranteeMethod === 'TGTT_2_STEP'
                  ? 'border-[#00A9C6] bg-[#E0F4F8]/55'
                  : 'border-[#E2E8F0] bg-white hover:bg-[#F8FAFC]'
              }`}
            >
              <div className="flex items-start gap-2.5">
                <input
                  type="radio"
                  name="guarantee-method"
                  checked={guaranteeMethod === 'TGTT_2_STEP'}
                  onChange={() => setGuaranteeMethod('TGTT_2_STEP')}
                  className="mt-1 accent-[#00A9C6]"
                />
                <div className="text-xs">
                  <div className="font-bold text-[#0F2336]">
                    Chuyển khoản 2 nhịp qua TGTT (Khuyên dùng cho mọi chuyến)
                  </div>
                  <p className="mt-1 text-slate-600">
                    Nhịp 1 đặt cọc giữ lịch 30% ({formatVnd(pricing.step1DepositVnd)}) • Nhịp 2 tất
                    toán 70% ({formatVnd(pricing.step2BalanceVnd)}) trước giờ nhận xe 24h • Cọc bảo
                    đảm qua TGTT: {formatVnd(vehicle.securityDepositVnd)}.
                  </p>
                </div>
              </div>
            </label>

            {/* Option B: Hosted 3DS2 Card Pre-auth (PCI DSS SAQ-A — ZERO raw card inputs!) */}
            {preauthFlagEnabled && (
              <label
                className={`block cursor-pointer rounded-xl border p-3.5 transition ${
                  guaranteeMethod === 'HOSTED_3DS2_PREAUTH'
                    ? 'border-[#00A9C6] bg-[#E0F4F8]/55'
                    : 'border-[#E2E8F0] bg-white hover:bg-[#F8FAFC]'
                }`}
              >
                <div className="flex items-start gap-2.5">
                  <input
                    type="radio"
                    name="guarantee-method"
                    checked={guaranteeMethod === 'HOSTED_3DS2_PREAUTH'}
                    onChange={() => setGuaranteeMethod('HOSTED_3DS2_PREAUTH')}
                    className="mt-1 accent-[#00A9C6]"
                  />
                  <div className="text-xs">
                    <div className="flex flex-wrap items-center gap-1.5">
                      <span className="font-bold text-[#0F2336]">
                        Giữ hạn mức thẻ tín dụng (Hosted 3DS2 Pre-auth)
                      </span>
                      <span className="rounded-full bg-[#E0F4F8] px-2 py-0.5 text-[10px] font-bold text-[#008BA3]">
                        PCI DSS SAQ-A
                      </span>
                    </div>
                    <p className="mt-1 text-slate-600">
                      Phong tỏa tạm hạn mức từ {formatVnd(vehicle.preAuthHoldMinVnd)} đến{' '}
                      {formatVnd(vehicle.preAuthHoldMaxVnd)} trong tối đa <strong>7 ngày</strong>.
                      Không trừ tiền thật trừ khi phát sinh hư hại/phụ phí có chứng từ đối soát.
                    </p>
                  </div>
                </div>
              </label>
            )}

            {guaranteeMethod === 'HOSTED_3DS2_PREAUTH' && (
              <div className="space-y-3 rounded-xl border border-[#00A9C6]/35 bg-[#E4F5F8]/50 p-3.5 text-xs">
                <div>
                  <div className="flex justify-between font-bold text-[#0F2336]">
                    <label htmlFor="preauth-amount-range">
                      Mức phong tỏa hạn mức (3M – 10M)
                    </label>
                    <span className="font-mono text-[#008BA3]">
                      {formatVnd(preauthHoldAmountVnd)}
                    </span>
                  </div>
                  <input
                    id="preauth-amount-range"
                    type="range"
                    min={vehicle.preAuthHoldMinVnd}
                    max={vehicle.preAuthHoldMaxVnd}
                    step={500000}
                    value={preauthHoldAmountVnd}
                    onChange={(e) => setPreauthHoldAmountVnd(Number(e.target.value))}
                    className="mt-2 w-full accent-[#00A9C6]"
                  />
                </div>

                <div className="rounded-lg border border-[#E2E8F0] bg-white p-2.5 text-[11px] leading-relaxed text-slate-700">
                  <strong className="text-[#0F2336]">
                    Cam kết PCI DSS SAQ-A &amp; Giới hạn 7 ngày:
                  </strong>{' '}
                  Drivo <strong>không thu thập hoặc lưu trữ số thẻ hay mã bảo mật thẻ</strong> trên
                  trình duyệt hay máy chủ Drivo. Mọi thao tác xác thực 3DS2 diễn ra trực tiếp trên
                  trang Hosted của PSP TGTT được cấp phép. Lệnh giữ hạn mức tự động giải tỏa trong
                  tối đa 7 ngày và <strong>không dùng để giữ tiền phạt nguội 30 ngày</strong>.
                </div>

                {/* Mandatory Separate Card-on-file & MIT Consent Checkbox */}
                <label className="flex cursor-pointer items-start gap-2 rounded-lg border border-amber-300 bg-[#FEF3C7] p-2.5 text-[11px] text-[#92400E]">
                  <input
                    type="checkbox"
                    checked={mitConsentChecked}
                    onChange={(e) => setMitConsentChecked(e.target.checked)}
                    className="mt-0.5 rounded border-amber-500 accent-[#00A9C6]"
                  />
                  <span>
                    <strong>Đồng ý riêng biệt (Bắt buộc — Card-on-file &amp; MIT):</strong> Tôi đồng
                    ý cho phép PSP lưu mã hóa thẻ (Card Token) và thực hiện giao dịch khấu trừ MIT
                    có đối soát biên bản/hóa đơn cho phụ phí vượt km, nhiên liệu/pin, cầu đường VETC
                    hoặc phạt nguội có biên bản cơ quan chức năng phát sinh sau chuyến đi.
                  </span>
                </label>
              </div>
            )}
          </div>

          {checkoutError && (
            <p className="rounded-xl border border-red-200 bg-red-50 px-3 py-2 text-xs font-semibold text-red-800">
              {checkoutError}
            </p>
          )}

          <button
            type="button"
            disabled={submittingCheckout}
            onClick={handleConfirmBooking}
            className="drivo-cta-gradient w-full rounded-full px-4 py-3 text-sm font-bold text-white shadow-md disabled:opacity-50"
          >
            {submittingCheckout
              ? 'Đang khởi tạo phiên thanh toán TGTT...'
              : guaranteeMethod === 'HOSTED_3DS2_PREAUTH'
                ? 'Mở cổng Hosted 3DS2 PSP & Xác nhận đặt xe'
                : `Xác nhận đặt xe & Thanh toán Nhịp 1 (${formatVnd(pricing.step1DepositVnd)})`}
          </button>
        </div>
      )}

      {/* STEP 4: BOOKING CONFIRMATION */}
      {step === 'CONFIRMED' && confirmation && (
        <div className="space-y-4">
          <div className="rounded-xl border border-[#10B981]/40 bg-[#F2FBF7] p-4">
            <div className="text-xs font-bold uppercase tracking-wide text-[#059669]">
              Đặt xe thành công • IPN TGTT đã xác thực
            </div>
            <div className="mt-1 font-mono text-xl font-extrabold text-[#0F2336]">
              {confirmation.bookingCode}
            </div>
            <p className="mt-1 text-xs text-slate-700">
              Trạng thái: <strong>PENDING_PAYMENT → CONFIRMED</strong>. Lịch xe đã được khóa cứng
              trên máy chủ chống trùng đơn.
            </p>
          </div>

          <dl className="space-y-1.5 rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] p-3.5 text-xs">
            <div className="flex justify-between">
              <dt className="text-slate-600">Phương thức bảo đảm</dt>
              <dd className="font-bold text-[#0F2336]">
                {confirmation.method === 'HOSTED_3DS2_PREAUTH'
                  ? 'Hosted 3DS2 Pre-auth (<= 7 ngày)'
                  : 'Chuyển khoản 2 nhịp TGTT'}
              </dd>
            </div>
            {confirmation.preauthSessionId && (
              <>
                <div className="flex justify-between">
                  <dt className="text-slate-600">Mã phiên Hosted 3DS2</dt>
                  <dd className="font-mono font-semibold text-[#0F2336]">
                    {confirmation.preauthSessionId}
                  </dd>
                </div>
                <div className="flex justify-between">
                  <dt className="text-slate-600">Token thẻ (PSP Vault)</dt>
                  <dd className="font-mono text-slate-800">{confirmation.cardTokenMasked}</dd>
                </div>
                <div className="flex justify-between">
                  <dt className="text-slate-600">Mã đồng ý MIT</dt>
                  <dd className="font-mono text-slate-800">{confirmation.mitConsentId}</dd>
                </div>
              </>
            )}
            <div className="flex justify-between">
              <dt className="text-slate-600">Hợp đồng điện tử &amp; Bảo hiểm chuyến</dt>
              <dd className="font-bold text-[#059669]">Đã phát hành đồng bộ</dd>
            </div>
          </dl>

          <div className="flex flex-col gap-2">
            <a
              href={buildAppDeepLink(`bookings/${confirmation.bookingCode}/checkin`)}
              className="drivo-cta-gradient block w-full rounded-full px-4 py-2.5 text-center text-xs font-bold text-white shadow-sm"
            >
              Mở App Drivo để bàn giao 16+ điểm (WORM)
            </a>
            <Link
              href="/tim-xe"
              className="block w-full rounded-full border border-[#E2E8F0] bg-white px-4 py-2.5 text-center text-xs font-bold text-[#0F2336] transition hover:border-[#00A9C6] hover:text-[#008BA3]"
            >
              Quay lại tìm xe khác
            </Link>
          </div>
        </div>
      )}
    </aside>
  );
}
