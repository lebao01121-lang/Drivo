import type { Metadata } from 'next';
import type { ReactNode } from 'react';
import { AdminProvider } from '@/components/admin/AdminProvider';
import { AdminShell } from '@/components/admin/AdminShell';

export const metadata: Metadata = {
  title: 'Admin Portal — Quản trị Vận hành, Đối soát & Tuân thủ',
  description:
    'Cổng quản trị nội bộ Drivo: Hậu kiểm eKYC NFC/GPLX (BR-01), duyệt hồ sơ xe, đối soát Sổ cái kép T+1 ↔ TGTT, Tax Engine NĐ 117/2025, Dispute WORM 16+ điểm & system_configs.',
  robots: {
    index: false,
    follow: false,
  },
};

export default function AdminLayout({ children }: { children: ReactNode }) {
  return (
    <AdminProvider>
      <AdminShell>{children}</AdminShell>
    </AdminProvider>
  );
}
