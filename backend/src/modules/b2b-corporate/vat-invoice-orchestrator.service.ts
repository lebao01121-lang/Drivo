import { BadRequestException, Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { VatEligibilityModel } from '../../common/domain.enums';
import { SystemConfigService } from '../system-config/system-config.service';
import { B2bCorporateService } from './b2b-corporate.service';

export interface VatInvoiceRecord {
  invoiceId: string;
  invoiceSerial: string;
  invoiceNumber: string;
  corporateId: string;
  b2bBookingId: string;
  buyerTaxCodeMst: string;
  sellerTaxCodeMst: string;
  vatEligibilityModel: VatEligibilityModel;
  subtotalVnd: number;
  vatRate: number;
  vatAmountVnd: number;
  totalVnd: number;
  pdfDownloadUrl: string;
  xmlPayload: string;
  issuedAt: string;
}

@Injectable()
export class VatInvoiceOrchestratorService {
  private readonly invoices = new Map<string, VatInvoiceRecord>();
  private invoiceSeq = 100001;

  constructor(
    private readonly b2bCorporateService: B2bCorporateService,
    private readonly systemConfigService: SystemConfigService,
  ) {}

  issueVatInvoice(corporateId: string, b2bBookingId: string): VatInvoiceRecord {
    const account = this.b2bCorporateService.getAccountById(corporateId);
    const booking = this.b2bCorporateService.getB2bBookingById(b2bBookingId);

    if (booking.corporateId !== account.corporateId) {
      throw new BadRequestException({
        code: 'VAT_BOOKING_CORPORATE_MISMATCH',
        message: 'B2B booking does not belong to the specified CorporateAccount.',
      });
    }
    if (
      !booking.requireVatInvoice ||
      booking.vatEligibilityModel === VatEligibilityModel.PERSONAL_NO_VAT
    ) {
      throw new BadRequestException({
        code: 'VAT_INVOICE_NOT_ELIGIBLE',
        message: 'Booking is not eligible for VAT e-Invoice issuance.',
      });
    }

    const vatRate = this.systemConfigService.getNumber('b2b.vat_standard_rate');
    const invoiceId = `vat-${randomUUID().slice(0, 8)}`;
    const invoiceSerial = '1C26TDR';
    const invoiceNumber = String(this.invoiceSeq++).padStart(8, '0');
    const sellerTaxCodeMst = '0319001122';
    const issuedAt = new Date().toISOString();

    const xmlPayload = [
      '<?xml version="1.0" encoding="UTF-8"?>',
      '<HDon>',
      '  <DLHDon Id="ID1">',
      `    <TTChung><SHDon>${invoiceNumber}</SHDon><KHHDon>${invoiceSerial}</KHHDon><NLap>${issuedAt.slice(0, 10)}</NLap><DVTTe>VND</DVTTe></TTChung>`,
      '    <NDHDon>',
      `      <NBan><MST>${sellerTaxCodeMst}</MST><Ten>DRIVO MOBILITY VIETNAM JSC (${booking.vatEligibilityModel})</Ten></NBan>`,
      `      <NMua><MST>${account.taxCodeMst}</MST><Ten>${account.companyName}</Ten></NMua>`,
      `      <TToan><TgTCThue>${booking.subtotalVnd}</TgTCThue><TSuat>${Math.round(vatRate * 100)}%</TSuat><TgTThue>${booking.vatAmountVnd}</TgTThue><TgTTTBSo>${booking.totalAmountVnd}</TgTTTBSo></TToan>`,
      '    </NDHDon>',
      '  </DLHDon>',
      '</HDon>',
    ].join('\n');

    const record: VatInvoiceRecord = {
      invoiceId,
      invoiceSerial,
      invoiceNumber,
      corporateId: account.corporateId,
      b2bBookingId: booking.b2bBookingId,
      buyerTaxCodeMst: account.taxCodeMst,
      sellerTaxCodeMst,
      vatEligibilityModel: booking.vatEligibilityModel,
      subtotalVnd: booking.subtotalVnd,
      vatRate,
      vatAmountVnd: booking.vatAmountVnd,
      totalVnd: booking.totalAmountVnd,
      pdfDownloadUrl: `https://einvoice.drivo.vn/vault/${invoiceSerial}-${invoiceNumber}.pdf`,
      xmlPayload,
      issuedAt,
    };
    this.invoices.set(record.invoiceId, record);
    return record;
  }

  listAllInvoices(): VatInvoiceRecord[] {
    return Array.from(this.invoices.values());
  }

  listInvoicesByCorporate(corporateId: string): VatInvoiceRecord[] {
    this.b2bCorporateService.getAccountById(corporateId);
    return Array.from(this.invoices.values()).filter((inv) => inv.corporateId === corporateId);
  }
}
