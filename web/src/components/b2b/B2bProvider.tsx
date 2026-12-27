'use client';

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
} from 'react';
import {
  createB2bCorporateBooking,
  decideB2bBookingApproval,
  fetchB2bPortalBundle,
  inviteB2bAuthorizedDriver,
  reconcileB2bStatementPayment,
} from '@/lib/v20-api';
import {
  OFFLINE_PREVIEW_B2B_ACCOUNT,
  OFFLINE_PREVIEW_B2B_BOOKINGS,
  OFFLINE_PREVIEW_B2B_EMPLOYEES,
  OFFLINE_PREVIEW_B2B_STATEMENTS,
  OFFLINE_PREVIEW_B2B_VAT_INVOICES,
} from '@/lib/v20-preview';
import type {
  CityCode,
  CorporateAccountProfile,
  CorporateBillingStatement,
  CorporateBookingItem,
  CorporateEmployeeDriver,
  CorporateRole,
  CorporateVatInvoiceItem,
  DataSourceMode,
} from '@/lib/types';

interface B2bContextValue {
  role: CorporateRole;
  setRole: (role: CorporateRole) => void;
  source: DataSourceMode;
  account: CorporateAccountProfile;
  employees: CorporateEmployeeDriver[];
  bookings: CorporateBookingItem[];
  statements: CorporateBillingStatement[];
  vatInvoices: CorporateVatInvoiceItem[];
  availableCreditVnd: number;
  inviteDriver: (payload: {
    fullName: string;
    email: string;
    role: CorporateRole;
    costCenterId: string;
  }) => Promise<CorporateEmployeeDriver>;
  submitBooking: (payload: {
    vehicleId: string;
    costCenterId: string;
    authorizedDriverUserId: string;
    driverName: string;
    serviceMode: CorporateBookingItem['serviceMode'];
    cityCode: CityCode;
    vehicleTitle: string;
    supplierName: string;
    b2bSupplierType: CorporateBookingItem['b2bSupplierType'];
    isB2bVatReady: boolean;
    startDate: string;
    endDate: string;
    durationLabel: string;
    requireVatInvoice: boolean;
    totalAllInVnd: number;
    vehicleQuantity: number;
  }) => Promise<{ ok: boolean; message: string; booking?: CorporateBookingItem }>;
  approveOrRejectBooking: (
    bookingId: string,
    decision: 'APPROVED' | 'REJECTED',
  ) => Promise<void>;
  markStatementReconciled: (statementId: string, bankTransferRef: string) => Promise<void>;
}

const B2bContext = createContext<B2bContextValue | null>(null);

export function B2bProvider({ children }: { children: ReactNode }) {
  const [role, setRole] = useState<CorporateRole>('COMPANY_ADMIN');
  const [source, setSource] = useState<DataSourceMode>('offline_preview');
  const [account, setAccount] = useState<CorporateAccountProfile>(OFFLINE_PREVIEW_B2B_ACCOUNT);
  const [employees, setEmployees] = useState<CorporateEmployeeDriver[]>(
    OFFLINE_PREVIEW_B2B_EMPLOYEES,
  );
  const [bookings, setBookings] = useState<CorporateBookingItem[]>(OFFLINE_PREVIEW_B2B_BOOKINGS);
  const [statements, setStatements] = useState<CorporateBillingStatement[]>(
    OFFLINE_PREVIEW_B2B_STATEMENTS,
  );
  const [vatInvoices, setVatInvoices] = useState<CorporateVatInvoiceItem[]>(
    OFFLINE_PREVIEW_B2B_VAT_INVOICES,
  );

  useEffect(() => {
    void fetchB2bPortalBundle().then((res) => {
      setSource(res.source);
      setAccount(res.data.account);
      setEmployees(res.data.employees);
      setBookings(res.data.bookings);
      setStatements(res.data.statements);
      setVatInvoices(res.data.vatInvoices);
    });
  }, []);

  const availableCreditVnd = Math.max(
    0,
    account.creditLimitVnd - account.postpaidBalanceUsedVnd,
  );

  const inviteDriver = useCallback(
    async (payload: {
      fullName: string;
      email: string;
      role: CorporateRole;
      costCenterId: string;
    }) => {
      const cc =
        account.costCenters.find((c) => c.costCenterId === payload.costCenterId) ??
        account.costCenters[0] ?? {
          costCenterId: payload.costCenterId,
          code: 'CC-DEFAULT',
          name: 'Default Cost Center',
          approverName: account.legalRepresentative,
          monthlyBudgetVnd: 0,
          spentMtdVnd: 0,
          activeTripsCount: 0,
        };
      const res = await inviteB2bAuthorizedDriver({
        corporateId: account.accountId,
        fullName: payload.fullName,
        email: payload.email,
        role: payload.role,
        costCenterId: cc.costCenterId,
        costCenterCode: cc.code,
        costCenterName: cc.name,
      });
      setEmployees((prev) => [res.data, ...prev]);
      return res.data;
    },
    [account],
  );

  const submitBooking = useCallback(
    async (payload: {
      vehicleId: string;
      costCenterId: string;
      authorizedDriverUserId: string;
      driverName: string;
      serviceMode: CorporateBookingItem['serviceMode'];
      cityCode: CityCode;
      vehicleTitle: string;
      supplierName: string;
      b2bSupplierType: CorporateBookingItem['b2bSupplierType'];
      isB2bVatReady: boolean;
      startDate: string;
      endDate: string;
      durationLabel: string;
      requireVatInvoice: boolean;
      totalAllInVnd: number;
      vehicleQuantity: number;
    }) => {
      if (payload.requireVatInvoice && !payload.isB2bVatReady) {
        return {
          ok: false,
          message:
            'Xe cá nhân P2P không thuộc diện xuất hóa đơn GTGT B2B. Chỉ chọn xe is_b2b_vat_ready = true.',
        };
      }
      if (account.postpaidBalanceUsedVnd + payload.totalAllInVnd > account.creditLimitVnd) {
        return {
          ok: false,
          message:
            'Vượt Hạn mức công nợ B2B khả dụng! Vui lòng thanh toán bảng kê qua TGTT/Ngân hàng hoặc nâng bảo lãnh công nợ.',
        };
      }
      const cc =
        account.costCenters.find((c) => c.costCenterId === payload.costCenterId) ??
        account.costCenters[0] ?? {
          costCenterId: payload.costCenterId,
          code: 'CC-DEFAULT',
          name: 'Default Cost Center',
          approverName: account.legalRepresentative,
          monthlyBudgetVnd: 0,
          spentMtdVnd: 0,
          activeTripsCount: 0,
        };

      const res = await createB2bCorporateBooking({
        corporateId: account.accountId,
        vehicleId: payload.vehicleId,
        costCenterId: cc.costCenterId,
        costCenterCode: cc.code,
        authorizedDriverUserId: payload.authorizedDriverUserId,
        driverName: payload.driverName,
        serviceMode: payload.serviceMode,
        cityCode: payload.cityCode,
        vehicleTitle: payload.vehicleTitle,
        supplierName: payload.supplierName,
        b2bSupplierType: payload.b2bSupplierType,
        isB2bVatReady: payload.isB2bVatReady,
        startDate: payload.startDate,
        endDate: payload.endDate,
        durationLabel: payload.durationLabel,
        requireVatInvoice: payload.requireVatInvoice,
        totalAllInVnd: payload.totalAllInVnd,
        vehicleQuantity: payload.vehicleQuantity,
      });

      setBookings((prev) => [res.data, ...prev]);
      setAccount((prev) => ({
        ...prev,
        postpaidBalanceUsedVnd: prev.postpaidBalanceUsedVnd + payload.totalAllInVnd,
        costCenters: prev.costCenters.map((c) =>
          c.costCenterId === cc.costCenterId
            ? {
                ...c,
                spentMtdVnd: c.spentMtdVnd + payload.totalAllInVnd,
                activeTripsCount: c.activeTripsCount + 1,
              }
            : c,
        ),
      }));

      return {
        ok: true,
        message: `Đã khởi tạo đơn doanh nghiệp ${res.data.bookingId} (chờ duyệt phòng ban / Cost Center ${cc.code}).`,
        booking: res.data,
      };
    },
    [account],
  );

  const approveOrRejectBooking = useCallback(
    async (bookingId: string, decision: 'APPROVED' | 'REJECTED') => {
      await decideB2bBookingApproval(bookingId, decision);
      setBookings((prev) =>
        prev.map((b) => (b.bookingId === bookingId ? { ...b, approvalStatus: decision } : b)),
      );
    },
    [],
  );

  const markStatementReconciled = useCallback(
    async (statementId: string, bankTransferRef: string) => {
      const target = statements.find((s) => s.statementId === statementId);
      if (!target) return;
      const res = await reconcileB2bStatementPayment({
        statementId,
        bankTransferRef,
        paidAmountVnd: target.totalPayableVnd,
      });
      setStatements((prev) =>
        prev.map((s) =>
          s.statementId === statementId
            ? {
                ...s,
                reconciliationStatus: 'PAID_RECONCILED',
                paidAt: res.data.paidAt,
                tgttTransferRef: bankTransferRef,
              }
            : s,
        ),
      );
      setAccount((prev) => ({
        ...prev,
        postpaidBalanceUsedVnd: Math.max(0, prev.postpaidBalanceUsedVnd - target.totalPayableVnd),
      }));
    },
    [statements],
  );

  const value = useMemo<B2bContextValue>(
    () => ({
      role,
      setRole,
      source,
      account,
      employees,
      bookings,
      statements,
      vatInvoices,
      availableCreditVnd,
      inviteDriver,
      submitBooking,
      approveOrRejectBooking,
      markStatementReconciled,
    }),
    [
      role,
      source,
      account,
      employees,
      bookings,
      statements,
      vatInvoices,
      availableCreditVnd,
      inviteDriver,
      submitBooking,
      approveOrRejectBooking,
      markStatementReconciled,
    ],
  );

  return <B2bContext.Provider value={value}>{children}</B2bContext.Provider>;
}

export function useB2bContext(): B2bContextValue {
  const ctx = useContext(B2bContext);
  if (!ctx) {
    throw new Error('useB2bContext must be used inside B2bProvider');
  }
  return ctx;
}
