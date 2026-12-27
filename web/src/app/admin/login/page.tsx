'use client';

import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useEffect, useState, type FormEvent } from 'react';
import {
  AlertCircle,
  ArrowLeft,
  ArrowRight,
  CheckCircle2,
  Clock,
  Eye,
  EyeOff,
  Globe,
  KeyRound,
  Loader2,
  Lock,
  Mail,
  ShieldCheck,
  Sparkles,
} from 'lucide-react';
import { useAdminContext } from '@/components/admin/AdminProvider';
import { DrivoLogoSvg } from '@/components/brand/DrivoBrandMark';
import { adminLoginRequest, adminVerifyTwoFactor } from '@/lib/api-client';
import { ADMIN_ROLE_DEFINITIONS, type AdminRole } from '@/lib/rbac';
import type { AdminAuthChallenge, DataSourceMode } from '@/lib/types';

const ROLE_ORDER: AdminRole[] = [
  'SUPER_ADMIN',
  'OPS_REVIEWER',
  'FINANCE_OPS',
  'DISPUTE_LEAD',
];

function formatCountdown(totalSeconds: number): string {
  const safe = Math.max(0, totalSeconds);
  const mins = Math.floor(safe / 60);
  const secs = safe % 60;
  return `${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}`;
}

export default function AdminLoginPage() {
  const router = useRouter();
  const { authReady, isAuthenticated, loginWithSession, quickDevLogin } = useAdminContext();

  const [step, setStep] = useState<'CREDENTIALS' | 'OTP'>('CREDENTIALS');
  const [email, setEmail] = useState('superadmin@drivo.vn');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);

  const [challenge, setChallenge] = useState<AdminAuthChallenge | null>(null);
  const [otpCode, setOtpCode] = useState('');
  const [secondsLeft, setSecondsLeft] = useState(0);

  const [submitting, setSubmitting] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [authSource, setAuthSource] = useState<DataSourceMode | null>(null);

  const allowDevQuickLogin =
    process.env.NEXT_PUBLIC_ADMIN_DEV_QUICK_LOGIN !== 'false' &&
    (process.env.NODE_ENV !== 'production' ||
      process.env.NEXT_PUBLIC_ADMIN_DEV_QUICK_LOGIN === 'true' ||
      authSource === 'offline_preview');

  useEffect(() => {
    if (authReady && isAuthenticated) {
      router.replace('/admin');
    }
  }, [authReady, isAuthenticated, router]);

  useEffect(() => {
    if (step !== 'OTP' || secondsLeft <= 0) return;
    const timer = setInterval(() => {
      setSecondsLeft((prev) => (prev > 0 ? prev - 1 : 0));
    }, 1000);
    return () => clearInterval(timer);
  }, [step, secondsLeft]);

  async function handleCredentialsSubmit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    setErrorMessage(null);
    setSubmitting(true);

    try {
      const res = await adminLoginRequest(email, password);
      setAuthSource(res.source);

      if (!res.data) {
        setErrorMessage(res.error ?? 'Thông tin đăng nhập không hợp lệ. Vui lòng kiểm tra lại.');
        return;
      }

      setChallenge(res.data);
      setSecondsLeft(res.data.expiresInSeconds > 0 ? res.data.expiresInSeconds : 300);
      setOtpCode('');
      setStep('OTP');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleOtpSubmit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (!challenge) return;
    if (secondsLeft <= 0) {
      setErrorMessage('Mã OTP 2FA đã hết hiệu lực. Vui lòng quay lại bước 1 để tạo mã mới.');
      return;
    }

    setErrorMessage(null);
    setSubmitting(true);

    try {
      const res = await adminVerifyTwoFactor(challenge.challengeId, otpCode);
      setAuthSource(res.source);

      if (!res.data) {
        setErrorMessage(res.error ?? 'Xác thực OTP 2FA thất bại. Vui lòng thử lại.');
        return;
      }

      loginWithSession(res.data);
      router.replace('/admin');
    } finally {
      setSubmitting(false);
    }
  }

  function handleQuickDevLogin(roleKey: AdminRole) {
    quickDevLogin(roleKey);
    router.replace('/admin');
  }

  function handleBackToStep1() {
    setStep('CREDENTIALS');
    setChallenge(null);
    setOtpCode('');
    setSecondsLeft(0);
    setErrorMessage(null);
  }

  if (authReady && isAuthenticated) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-[#F4F8FA] p-6">
        <div className="w-full max-w-sm rounded-2xl border border-[#E2E8F0] bg-white p-8 text-center shadow-sm">
          <div className="flex justify-center">
            <DrivoLogoSvg size={38} subtitle="Admin Portal · V2.0" />
          </div>
          <div className="mt-6 flex items-center justify-center gap-2 text-sm font-semibold text-[#0F2336]">
            <Loader2 className="h-4 w-4 animate-spin text-[#00A9C6]" />
            <span>Đã xác thực — đang vào Cổng Quản trị...</span>
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-[#F4F8FA] text-[#0F2336]">
      <div className="mx-auto flex min-h-screen max-w-6xl flex-col justify-between px-4 py-6 sm:px-6 lg:px-8">
        {/* Top bar */}
        <header className="flex flex-wrap items-center justify-between gap-3">
          <Link href="/" className="inline-flex items-center">
            <DrivoLogoSvg size={36} subtitle="Back-Office Operations · V2.0" />
          </Link>
          <Link
            href="/"
            className="inline-flex items-center gap-1.5 rounded-full border border-[#E2E8F0] bg-white px-4 py-2 text-xs font-semibold text-[#0F2336] shadow-sm transition hover:border-[#00A9C6] hover:text-[#008BA3]"
          >
            <Globe className="h-3.5 w-3.5 text-[#00A9C6]" />
            <span>Quay lại Marketplace Công khai (/)</span>
          </Link>
        </header>

        {/* Main split enterprise card */}
        <main className="my-8 grid gap-6 lg:grid-cols-12 lg:items-stretch">
          {/* Left Deep Navy Brand & Security Governance Panel */}
          <section className="flex flex-col justify-between rounded-3xl bg-[#0F2336] p-7 text-slate-100 shadow-lg lg:col-span-5 lg:p-9">
            <div>
              <span className="inline-flex items-center gap-1.5 rounded-full border border-[#00A9C6]/45 bg-[#00A9C6]/20 px-3 py-1 text-[11px] font-bold tracking-wide text-[#7CE7F8]">
                <ShieldCheck className="h-3.5 w-3.5" />
                <span>Cổng Quản trị Nội bộ · 2FA + RBAC</span>
              </span>

              <h1 className="mt-5 text-2xl font-bold tracking-tight text-white sm:text-3xl">
                Điều hành Hệ sinh thái DRIVO 5 Thành phố
              </h1>
              <p className="mt-3 text-sm leading-relaxed text-slate-300">
                Truy cập phân hệ hậu kiểm eKYC/VNeID, Sổ cái đối soát T+1 ↔ TGTT, Thuế NĐ 117/2025,
                Khuyến mãi CM2 Guard, B2B VAT &amp; Vận tải biển vàng NĐ 158/2024 và Trung tâm SOC
                24/7 Dual-GPS.
              </p>

              <ul className="mt-7 space-y-3.5 text-xs text-slate-200">
                <li className="flex items-start gap-2.5">
                  <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-[#10B981]" />
                  <span>
                    <strong className="text-white">Xác thực 2 lớp (2FA)</strong> bắt buộc cho toàn
                    bộ 4 vai trò RBAC nội bộ (<code className="font-mono text-[#7CE7F8]">@drivo.vn</code>).
                  </span>
                </li>
                <li className="flex items-start gap-2.5">
                  <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-[#10B981]" />
                  <span>
                    <strong className="text-white">Che PII mặc định &amp; JIT Reveal</strong> tuân
                    thủ Luật Bảo vệ Dữ liệu Cá nhân 91/2025/QH15 — mọi truy vấn lưu dấu vết bất biến.
                  </span>
                </li>
                <li className="flex items-start gap-2.5">
                  <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-[#10B981]" />
                  <span>
                    <strong className="text-white">Nguyên tắc tối thiểu đặc quyền</strong>: hệ thống
                    tự động khóa phân hệ ngoài phạm vi phân quyền của nhân sự vận hành.
                  </span>
                </li>
              </ul>
            </div>

            <div className="mt-8 rounded-2xl border border-white/10 bg-[#162D44] p-4">
              <div className="text-[11px] font-bold uppercase tracking-wider text-[#7CE7F8]">
                4 Vai trò RBAC được cấp phép
              </div>
              <div className="mt-2.5 grid grid-cols-2 gap-2 text-[11px]">
                {ROLE_ORDER.map((r) => (
                  <div
                    key={r}
                    className="rounded-lg border border-white/10 bg-[#0F2336]/75 px-2.5 py-2"
                  >
                    <div className="font-mono font-bold text-white">{r}</div>
                    <div className="mt-0.5 truncate font-mono text-[10px] text-slate-300">
                      {ADMIN_ROLE_DEFINITIONS[r].operatorEmail}
                    </div>
                  </div>
                ))}
              </div>
            </div>
          </section>

          {/* Right Elevated 2FA Login Card */}
          <section className="flex flex-col justify-between rounded-3xl border border-[#E2E8F0] bg-white p-7 shadow-lg lg:col-span-7 lg:p-9">
            <div>
              {/* Step Indicator */}
              <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[#E2E8F0] pb-4">
                <div>
                  <h2 className="text-xl font-bold text-[#0F2336]">
                    {step === 'CREDENTIALS'
                      ? 'Đăng nhập Quản trị viên (Bước 1/2)'
                      : 'Xác thực Mã OTP 2FA (Bước 2/2)'}
                  </h2>
                  <p className="mt-0.5 text-xs text-slate-500">
                    {step === 'CREDENTIALS'
                      ? 'Nhập email nội bộ @drivo.vn và mật khẩu quản trị.'
                      : 'Nhập mã xác thực 6 chữ số để hoàn tất cấp phiên làm việc.'}
                  </p>
                </div>

                <div className="flex items-center gap-1.5">
                  <span
                    className={`rounded-full px-2.5 py-1 text-[11px] font-bold ${
                      step === 'CREDENTIALS'
                        ? 'bg-[#00A9C6] text-white'
                        : 'bg-[#F2FBF7] text-[#059669]'
                    }`}
                  >
                    1. Mật khẩu
                  </span>
                  <span className="text-slate-300">→</span>
                  <span
                    className={`rounded-full px-2.5 py-1 text-[11px] font-bold ${
                      step === 'OTP'
                        ? 'bg-[#00A9C6] text-white'
                        : 'bg-slate-100 text-slate-500'
                    }`}
                  >
                    2. OTP 2FA
                  </span>
                </div>
              </div>

              {/* Error banner */}
              {errorMessage && (
                <div
                  role="alert"
                  className="mt-4 flex items-start gap-2.5 rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-xs text-red-800"
                >
                  <AlertCircle className="mt-0.5 h-4 w-4 shrink-0 text-red-600" />
                  <span>{errorMessage}</span>
                </div>
              )}

              {/* STEP 1: Credentials */}
              {step === 'CREDENTIALS' && (
                <form onSubmit={handleCredentialsSubmit} className="mt-6 space-y-4">
                  <div>
                    <label
                      htmlFor="admin-login-email"
                      className="block text-xs font-semibold text-[#0F2336]"
                    >
                      Email nội bộ (@drivo.vn)
                    </label>
                    <div className="relative mt-1.5">
                      <Mail className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
                      <input
                        id="admin-login-email"
                        type="email"
                        required
                        autoComplete="email"
                        value={email}
                        onChange={(e) => setEmail(e.target.value)}
                        placeholder="superadmin@drivo.vn"
                        className="w-full rounded-xl border border-[#CBD5E1] bg-white py-2.5 pl-10 pr-4 text-sm text-[#0F2336] placeholder:text-slate-400 focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
                      />
                    </div>
                  </div>

                  <div>
                    <label
                      htmlFor="admin-login-password"
                      className="block text-xs font-semibold text-[#0F2336]"
                    >
                      Mật khẩu quản trị
                    </label>
                    <div className="relative mt-1.5">
                      <Lock className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
                      <input
                        id="admin-login-password"
                        type={showPassword ? 'text' : 'password'}
                        required
                        minLength={8}
                        autoComplete="current-password"
                        value={password}
                        onChange={(e) => setPassword(e.target.value)}
                        placeholder="Nhập mật khẩu (tối thiểu 8 ký tự)"
                        className="w-full rounded-xl border border-[#CBD5E1] bg-white py-2.5 pl-10 pr-11 text-sm text-[#0F2336] placeholder:text-slate-400 focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
                      />
                      <button
                        type="button"
                        onClick={() => setShowPassword((prev) => !prev)}
                        aria-label={showPassword ? 'Ẩn mật khẩu' : 'Hiện mật khẩu'}
                        className="absolute right-3 top-1/2 -translate-y-1/2 rounded-lg p-1 text-slate-400 hover:bg-slate-100 hover:text-[#0F2336]"
                      >
                        {showPassword ? (
                          <EyeOff className="h-4 w-4" />
                        ) : (
                          <Eye className="h-4 w-4" />
                        )}
                      </button>
                    </div>
                  </div>

                  <button
                    type="submit"
                    disabled={submitting}
                    className="inline-flex w-full items-center justify-center gap-2 rounded-full bg-[#00A9C6] px-5 py-3 text-sm font-bold text-white shadow-sm transition hover:bg-[#008BA3] disabled:opacity-60"
                  >
                    {submitting ? (
                      <>
                        <Loader2 className="h-4 w-4 animate-spin" />
                        <span>Đang xác thực thông tin...</span>
                      </>
                    ) : (
                      <>
                        <span>Tiếp tục xác thực 2FA</span>
                        <ArrowRight className="h-4 w-4" />
                      </>
                    )}
                  </button>
                </form>
              )}

              {/* STEP 2: 6-digit OTP 2FA */}
              {step === 'OTP' && challenge && (
                <form onSubmit={handleOtpSubmit} className="mt-6 space-y-4">
                  <div className="rounded-2xl border border-[#E2E8F0] bg-[#F8FAFC] p-4 text-xs">
                    <div className="flex flex-wrap items-center justify-between gap-2">
                      <div>
                        <span className="text-slate-500">Tài khoản quản trị:</span>{' '}
                        <strong className="text-[#0F2336]">{challenge.operatorName}</strong>
                        <span className="ml-1.5 rounded bg-[#E0F4F8] px-1.5 py-0.5 font-mono text-[10px] font-bold text-[#008BA3]">
                          {challenge.role}
                        </span>
                      </div>
                      <span
                        className={`inline-flex items-center gap-1 rounded-full px-2.5 py-0.5 font-mono text-[11px] font-bold ${
                          secondsLeft > 30
                            ? 'bg-[#F2FBF7] text-[#059669]'
                            : 'bg-red-50 text-red-700'
                        }`}
                      >
                        <Clock className="h-3 w-3" />
                        <span>{formatCountdown(secondsLeft)}</span>
                      </span>
                    </div>
                    <p className="mt-1.5 text-slate-600">
                      Kênh nhận mã OTP 2FA:{' '}
                      <strong className="font-mono text-[#0F2336]">
                        {challenge.maskedDelivery}
                      </strong>
                    </p>
                    {authSource && (
                      <p className="mt-1 text-[11px] text-slate-500">
                        Nguồn xác thực:{' '}
                        <span className="font-semibold text-[#0F2336]">
                          {authSource === 'live' ? 'Backend API Live' : 'Offline Preview Fallback'}
                        </span>
                      </p>
                    )}
                  </div>

                  {challenge.devOtpPreview && (
                    <div className="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-[#C6EFE0] bg-[#F2FBF7] px-4 py-2.5 text-xs text-[#059669]">
                      <div className="flex items-center gap-2">
                        <Sparkles className="h-4 w-4 shrink-0" />
                        <span>
                          Mã OTP kiểm thử (Dev Preview):{' '}
                          <strong className="font-mono text-sm tracking-wider text-[#0F2336]">
                            {challenge.devOtpPreview}
                          </strong>
                        </span>
                      </div>
                      <button
                        type="button"
                        onClick={() => setOtpCode(challenge.devOtpPreview ?? '')}
                        className="rounded-lg border border-[#10B981]/40 bg-white px-2.5 py-1 text-[11px] font-semibold text-[#059669] transition hover:bg-[#10B981] hover:text-white"
                      >
                        Điền nhanh
                      </button>
                    </div>
                  )}

                  <div>
                    <label
                      htmlFor="admin-login-otp"
                      className="block text-xs font-semibold text-[#0F2336]"
                    >
                      Mã OTP 2FA (6 chữ số)
                    </label>
                    <div className="relative mt-1.5">
                      <KeyRound className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
                      <input
                        id="admin-login-otp"
                        type="text"
                        inputMode="numeric"
                        pattern="[0-9]{6}"
                        maxLength={6}
                        required
                        autoComplete="one-time-code"
                        value={otpCode}
                        onChange={(e) => setOtpCode(e.target.value.replace(/\D/g, '').slice(0, 6))}
                        placeholder="000000"
                        className="w-full rounded-xl border border-[#CBD5E1] bg-white py-3 pl-10 pr-4 font-mono text-lg font-bold tracking-[0.35em] text-[#0F2336] placeholder:tracking-[0.35em] placeholder:text-slate-300 focus:border-[#00A9C6] focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
                      />
                    </div>
                  </div>

                  <div className="flex flex-wrap items-center gap-2.5">
                    <button
                      type="button"
                      onClick={handleBackToStep1}
                      className="inline-flex items-center gap-1.5 rounded-full border border-[#CBD5E1] bg-white px-4 py-2.5 text-xs font-semibold text-slate-700 transition hover:bg-[#F8FAFC]"
                    >
                      <ArrowLeft className="h-3.5 w-3.5" />
                      <span>Quay lại bước 1</span>
                    </button>

                    <button
                      type="submit"
                      disabled={submitting || otpCode.length !== 6 || secondsLeft <= 0}
                      className="inline-flex flex-1 items-center justify-center gap-2 rounded-full bg-[#00A9C6] px-5 py-2.5 text-sm font-bold text-white shadow-sm transition hover:bg-[#008BA3] disabled:opacity-60"
                    >
                      {submitting ? (
                        <>
                          <Loader2 className="h-4 w-4 animate-spin" />
                          <span>Đang xác minh 2FA...</span>
                        </>
                      ) : (
                        <>
                          <ShieldCheck className="h-4 w-4" />
                          <span>Xác nhận &amp; Vào Admin Portal</span>
                        </>
                      )}
                    </button>
                  </div>
                </form>
              )}

              {/* Compliance Banner (Law 91/2025 JIT PII Audit Logging) */}
              <div className="mt-6 rounded-2xl border border-[#00A9C6]/25 bg-[#E0F4F8]/55 p-4 text-xs text-[#0F2336]">
                <div className="flex items-start gap-2.5">
                  <ShieldCheck className="mt-0.5 h-4 w-4 shrink-0 text-[#008BA3]" />
                  <div>
                    <p className="font-bold">
                      Cảnh báo Tuân thủ Luật Bảo vệ Dữ liệu Cá nhân 91/2025/QH15
                    </p>
                    <p className="mt-1 leading-relaxed text-slate-700">
                      Mọi phiên đăng nhập 2FA, thao tác chuyển ngữ cảnh RBAC và yêu cầu Mở xem PII
                      tạm thời (JIT) có mã vụ việc đều được ghi vào nhật ký kiểm toán bất biến
                      (Append-Only) phục vụ thanh tra an toàn thông tin.
                    </p>
                  </div>
                </div>
              </div>
            </div>

            {/* Dev / Offline Preview Quick Login Panel */}
            {allowDevQuickLogin && (
              <div className="mt-6 rounded-2xl border border-dashed border-amber-300 bg-amber-50/70 p-4">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <span className="text-xs font-bold text-amber-950">
                    Đăng nhập nhanh kiểm thử (Dev / Offline Preview)
                  </span>
                  <span className="rounded-full bg-amber-200/80 px-2 py-0.5 font-mono text-[10px] font-bold text-amber-900">
                    1-Click RBAC
                  </span>
                </div>
                <p className="mt-1 text-[11px] text-amber-900/85">
                  Chỉ khả dụng trong môi trường phát triển hoặc xem trước cục bộ để kiểm thử nhanh
                  phân quyền 4 vai trò RBAC.
                </p>

                <div className="mt-3 grid gap-2 sm:grid-cols-2">
                  {ROLE_ORDER.map((roleKey) => {
                    const def = ADMIN_ROLE_DEFINITIONS[roleKey];
                    return (
                      <button
                        key={roleKey}
                        type="button"
                        onClick={() => handleQuickDevLogin(roleKey)}
                        className="flex flex-col items-start rounded-xl border border-[#E2E8F0] bg-white px-3.5 py-2.5 text-left transition hover:border-[#00A9C6] hover:bg-[#E0F4F8]/40"
                      >
                        <span className="font-mono text-[11px] font-bold text-[#0F2336]">
                          {roleKey}
                        </span>
                        <span className="mt-0.5 text-xs font-medium text-slate-700">
                          {def.operatorName}
                        </span>
                        <span className="font-mono text-[10px] text-[#008BA3]">
                          {def.operatorEmail}
                        </span>
                      </button>
                    );
                  })}
                </div>
              </div>
            )}
          </section>
        </main>

        {/* Footer */}
        <footer className="flex flex-wrap items-center justify-between gap-2 border-t border-[#E2E8F0] pt-4 text-xs text-slate-500">
          <span>© 2026 DRIVO Vietnam · Hệ thống Quản trị Vận hành Ô tô Tự lái &amp; B2B</span>
          <div className="flex items-center gap-4">
            <Link href="/" className="font-semibold text-[#008BA3] hover:underline">
              Trang chủ Marketplace (/)
            </Link>
            <Link href="/b2b" className="font-semibold text-[#008BA3] hover:underline">
              Cổng Doanh nghiệp B2B
            </Link>
          </div>
        </footer>
      </div>
    </div>
  );
}
