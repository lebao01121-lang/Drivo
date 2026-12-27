'use client';

import { useState } from 'react';
import { CheckCircle2, Send, ShieldCheck } from 'lucide-react';
import { submitLongTermRentalLead } from '@/lib/api-client';
import { FALLBACK_SEO_DISTRICTS, FALLBACK_SEO_MODELS } from '@/lib/seo-catalog';
import type { DataSourceMode, LongTermRentalLeadResponse } from '@/lib/types';

export function LongTermLeadForm() {
  const [fullName, setFullName] = useState('');
  const [phoneNumber, setPhoneNumber] = useState('');
  const [email, setEmail] = useState('');
  const [district, setDistrict] = useState(FALLBACK_SEO_DISTRICTS[0]?.name ?? 'Quận 1, TP.HCM');
  const [preferredModel, setPreferredModel] = useState(
    FALLBACK_SEO_MODELS[2]?.name ?? 'Mitsubishi Xpander',
  );
  const [durationMonths, setDurationMonths] = useState('3-6');
  const [customerType, setCustomerType] = useState<'INDIVIDUAL' | 'CORPORATE_VAT'>('INDIVIDUAL');
  const [notes, setNotes] = useState('');
  const [consentBasicContact, setConsentBasicContact] = useState(false);

  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [submitted, setSubmitted] = useState<{
    data: LongTermRentalLeadResponse;
    source: DataSourceMode;
  } | null>(null);

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (fullName.trim().length < 2) {
      setError('Vui lòng nhập họ và tên liên hệ.');
      return;
    }
    const cleanPhone = phoneNumber.replace(/\s+/g, '');
    if (!/^(\+84|0)[35789]\d{8}$/.test(cleanPhone)) {
      setError('Vui lòng nhập số điện thoại Việt Nam hợp lệ (VD: 0909123456).');
      return;
    }
    if (!consentBasicContact) {
      setError(
        'Vui lòng xác nhận đồng ý xử lý dữ liệu liên hệ cơ bản theo Luật BVDLCN 91/2025/QH15.',
      );
      return;
    }

    setError(null);
    setSubmitting(true);

    const res = await submitLongTermRentalLead({
      fullName: fullName.trim(),
      phoneNumber: cleanPhone,
      email: email.trim() || undefined,
      district,
      preferredModel,
      durationMonths,
      customerType,
      notes: notes.trim() || undefined,
      consentBasicContact,
    });

    setSubmitted({ data: res.data, source: res.source });
    setSubmitting(false);
  }

  if (submitted) {
    return (
      <div className="rounded-2xl border border-[#10B981]/40 bg-[#F2FBF7] p-6 shadow-sm">
        <div className="flex items-start gap-3">
          <CheckCircle2 className="mt-0.5 h-6 w-6 shrink-0 text-[#059669]" />
          <div>
            <h2 className="text-lg font-extrabold text-[#0F2336]">
              Đã tiếp nhận yêu cầu tư vấn thuê xe tự lái dài hạn
            </h2>
            <p className="mt-1 text-sm text-[#0F2336]">
              Mã hồ sơ tư vấn:{' '}
              <strong className="font-mono text-[#008BA3]">{submitted.data.leadId}</strong> · Trạng
              thái: <strong className="font-mono">{submitted.data.status}</strong>
            </p>
            <p className="mt-2 text-xs leading-relaxed text-slate-600">
              Đội ngũ tư vấn nguồn cung TP.HCM sẽ liên hệ trong vòng{' '}
              <strong>{submitted.data.estimatedCallbackHours} giờ hành chính</strong> để đề xuất xe
              phù hợp định mức km, bảo hiểm vật chất và cấu trúc thanh toán minh bạch qua TGTT.
            </p>
            <div className="mt-3 inline-flex rounded-full bg-white px-3 py-1 text-[11px] font-semibold text-[#0F2336] ring-1 ring-[#E2E8F0]">
              {submitted.source === 'live'
                ? 'Đã lưu trực tiếp qua POST /v1/leads/long-term-rental'
                : 'Xác nhận chế độ xem trước cục bộ (Backend cục bộ đang tắt)'}
            </div>
            <div className="mt-4">
              <button
                type="button"
                onClick={() => {
                  setSubmitted(null);
                  setFullName('');
                  setPhoneNumber('');
                  setEmail('');
                  setNotes('');
                }}
                className="rounded-full border border-[#E2E8F0] bg-white px-4 py-2 text-xs font-bold text-[#0F2336] transition hover:border-[#00A9C6] hover:text-[#008BA3]"
              >
                Gửi yêu cầu khác
              </button>
            </div>
          </div>
        </div>
      </div>
    );
  }

  return (
    <form
      onSubmit={handleSubmit}
      className="rounded-2xl border border-[#E2E8F0] bg-white p-6 shadow-sm"
    >
      <div className="border-b border-[#E2E8F0] pb-4">
        <span className="inline-flex rounded-full bg-[#E0F4F8] px-3 py-0.5 text-[11px] font-bold text-[#008BA3]">
          DRIVO Long-Term Leasing
        </span>
        <h2 className="mt-2 text-lg font-extrabold text-[#0F2336]">
          Đăng ký tư vấn thuê ô tô tự lái theo tháng / năm tại TP.HCM
        </h2>
        <p className="mt-1 text-xs text-slate-500">
          Gửi tới <code className="font-mono">POST /v1/leads/long-term-rental</code> · Dữ liệu chỉ
          dùng phục vụ tư vấn báo giá dài hạn.
        </p>
      </div>

      <div className="mt-5 grid gap-4 sm:grid-cols-2">
        <div>
          <label htmlFor="lead-fullname" className="block text-xs font-bold text-[#0F2336]">
            Họ và tên liên hệ *
          </label>
          <input
            id="lead-fullname"
            type="text"
            required
            value={fullName}
            onChange={(e) => setFullName(e.target.value)}
            placeholder="Nguyễn Văn Minh"
            className="mt-1.5 w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-3.5 py-2.5 text-sm text-[#0F2336] focus:border-[#00A9C6] focus:bg-white focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
          />
        </div>

        <div>
          <label htmlFor="lead-phone" className="block text-xs font-bold text-[#0F2336]">
            Số điện thoại *
          </label>
          <input
            id="lead-phone"
            type="tel"
            required
            value={phoneNumber}
            onChange={(e) => setPhoneNumber(e.target.value)}
            placeholder="0909123456"
            className="mt-1.5 w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-3.5 py-2.5 text-sm text-[#0F2336] focus:border-[#00A9C6] focus:bg-white focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
          />
        </div>

        <div>
          <label htmlFor="lead-email" className="block text-xs font-bold text-[#0F2336]">
            Email nhận báo giá (tùy chọn)
          </label>
          <input
            id="lead-email"
            type="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            placeholder="minh.nguyen@company.vn"
            className="mt-1.5 w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-3.5 py-2.5 text-sm text-[#0F2336] focus:border-[#00A9C6] focus:bg-white focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
          />
        </div>

        <div>
          <label htmlFor="lead-district" className="block text-xs font-bold text-[#0F2336]">
            Khu vực nhận xe tại TP.HCM
          </label>
          <select
            id="lead-district"
            value={district}
            onChange={(e) => setDistrict(e.target.value)}
            className="mt-1.5 w-full rounded-xl border border-[#E2E8F0] bg-white px-3.5 py-2.5 text-sm text-[#0F2336] focus:border-[#00A9C6] focus:outline-none"
          >
            {FALLBACK_SEO_DISTRICTS.map((d) => (
              <option key={d.slug} value={d.name}>
                {d.name}
              </option>
            ))}
          </select>
        </div>

        <div>
          <label htmlFor="lead-model" className="block text-xs font-bold text-[#0F2336]">
            Dòng xe mong muốn
          </label>
          <select
            id="lead-model"
            value={preferredModel}
            onChange={(e) => setPreferredModel(e.target.value)}
            className="mt-1.5 w-full rounded-xl border border-[#E2E8F0] bg-white px-3.5 py-2.5 text-sm text-[#0F2336] focus:border-[#00A9C6] focus:outline-none"
          >
            {FALLBACK_SEO_MODELS.map((m) => (
              <option key={m.slug} value={m.name}>
                {m.name} ({m.segment})
              </option>
            ))}
          </select>
        </div>

        <div>
          <label htmlFor="lead-duration" className="block text-xs font-bold text-[#0F2336]">
            Thời hạn thuê dự kiến
          </label>
          <select
            id="lead-duration"
            value={durationMonths}
            onChange={(e) => setDurationMonths(e.target.value)}
            className="mt-1.5 w-full rounded-xl border border-[#E2E8F0] bg-white px-3.5 py-2.5 text-sm text-[#0F2336] focus:border-[#00A9C6] focus:outline-none"
          >
            <option value="1-3">1 – 3 tháng</option>
            <option value="3-6">3 – 6 tháng</option>
            <option value="6-12">6 – 12 tháng</option>
            <option value="12+">Trên 12 tháng</option>
          </select>
        </div>
      </div>

      <div className="mt-4">
        <span className="block text-xs font-bold text-[#0F2336]">Nhóm nhu cầu</span>
        <div className="mt-2 grid gap-3 sm:grid-cols-2">
          <label
            className={`flex cursor-pointer items-start gap-2.5 rounded-xl border p-3 text-xs transition ${
              customerType === 'INDIVIDUAL'
                ? 'border-[#00A9C6] bg-[#E0F4F8]/70'
                : 'border-[#E2E8F0] bg-white hover:bg-[#F8FAFC]'
            }`}
          >
            <input
              type="radio"
              name="customerType"
              checked={customerType === 'INDIVIDUAL'}
              onChange={() => setCustomerType('INDIVIDUAL')}
              className="mt-0.5 accent-[#00A9C6]"
            />
            <div>
              <strong className="block text-[#0F2336]">Cá nhân / Gia đình</strong>
              <span className="text-slate-600">
                Đi làm hằng ngày, đưa đón gia đình hoặc công tác ngắn hạn tại TP.HCM.
              </span>
            </div>
          </label>

          <label
            className={`flex cursor-pointer items-start gap-2.5 rounded-xl border p-3 text-xs transition ${
              customerType === 'CORPORATE_VAT'
                ? 'border-[#00A9C6] bg-[#E0F4F8]/70'
                : 'border-[#E2E8F0] bg-white hover:bg-[#F8FAFC]'
            }`}
          >
            <input
              type="radio"
              name="customerType"
              checked={customerType === 'CORPORATE_VAT'}
              onChange={() => setCustomerType('CORPORATE_VAT')}
              className="mt-0.5 accent-[#00A9C6]"
            />
            <div>
              <strong className="block text-[#0F2336]">
                Cần nguồn xe pháp nhân (Hóa đơn VAT)
              </strong>
              <span className="text-slate-600">
                Chỉ ghép với chủ xe doanh nghiệp / hộ KD đủ điều kiện xuất hóa đơn GTGT.
              </span>
            </div>
          </label>
        </div>
      </div>

      <div className="mt-4">
        <label htmlFor="lead-notes" className="block text-xs font-bold text-[#0F2336]">
          Ghi chú thêm (định mức km/tháng, số người lái phụ dự kiến...)
        </label>
        <textarea
          id="lead-notes"
          rows={3}
          value={notes}
          onChange={(e) => setNotes(e.target.value)}
          placeholder="Chẳng hạn: Dự kiến đi 2.500 km/tháng, nhận xe từ đầu tháng sau tại Quận 7..."
          className="mt-1.5 w-full rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] px-3.5 py-2.5 text-sm text-[#0F2336] focus:border-[#00A9C6] focus:bg-white focus:outline-none focus:ring-2 focus:ring-[#00A9C6]/20"
        />
      </div>

      <label className="mt-4 flex cursor-pointer items-start gap-2.5 rounded-xl border border-[#E2E8F0] bg-[#F8FAFC] p-3.5 text-xs text-slate-700">
        <input
          type="checkbox"
          checked={consentBasicContact}
          onChange={(e) => setConsentBasicContact(e.target.checked)}
          className="mt-0.5 h-4 w-4 rounded border-slate-300 accent-[#00A9C6]"
        />
        <span>
          <strong className="text-[#0F2336]">
            Đồng ý dữ liệu liên hệ cơ bản (Luật BVDLCN 91/2025/QH15):
          </strong>{' '}
          Tôi đồng ý để Drivo sử dụng họ tên và số điện thoại trên để liên hệ tư vấn thuê xe dài hạn
          (không gộp đồng ý quảng cáo/tiếp thị).
        </span>
      </label>

      {error && (
        <p className="mt-3 rounded-xl border border-red-200 bg-red-50 px-3 py-2 text-xs font-semibold text-red-700">
          {error}
        </p>
      )}

      <div className="mt-5 flex flex-wrap items-center justify-between gap-3">
        <span className="inline-flex items-center gap-1.5 text-xs font-medium text-slate-600">
          <ShieldCheck className="h-4 w-4 text-[#10B981]" />
          <span>Phản hồi trong 2 giờ làm việc</span>
        </span>
        <button
          type="submit"
          disabled={submitting}
          className="drivo-cta-gradient inline-flex items-center gap-2 rounded-full px-6 py-3 text-sm font-bold text-white shadow-md disabled:opacity-60"
        >
          <Send className="h-4 w-4" />
          <span>{submitting ? 'Đang gửi yêu cầu...' : 'Gửi yêu cầu tư vấn dài hạn'}</span>
        </button>
      </div>
    </form>
  );
}
