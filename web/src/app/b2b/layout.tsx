import type { Metadata } from 'next';
import type { ReactNode } from 'react';
import { B2bProvider } from '@/components/b2b/B2bProvider';
import { B2bShell } from '@/components/b2b/B2bShell';

export const metadata: Metadata = {
  title: 'Drivo B2B Corporate Portal — Quản trị Công tác, Hạn mức Công nợ & Hóa đơn GTGT',
  description:
    'Cổng Doanh nghiệp B2B Drivo: quản trị chi phí theo Cost Center, mời tài xế nhân viên eKYC NFC, lọc xe is_b2b_vat_ready, duyệt đơn phòng ban và Kho Hóa đơn GTGT điện tử (PDF & XML).',
};

export default function B2bLayout({ children }: { children: ReactNode }) {
  return (
    <B2bProvider>
      <B2bShell>{children}</B2bShell>
    </B2bProvider>
  );
}
