import { Body, Controller, Get, Headers, HttpCode, Param, Post, Query } from '@nestjs/common';
import { CityCodeV2 } from '../../common/domain.enums';
import { B2bCorporateService, B2bMemberRole } from './b2b-corporate.service';
import { VatInvoiceOrchestratorService } from './vat-invoice-orchestrator.service';

@Controller('b2b')
export class B2bCorporateController {
  constructor(
    private readonly b2bService: B2bCorporateService,
    private readonly vatOrchestrator: VatInvoiceOrchestratorService,
  ) {}

  @Get('accounts')
  listAccounts() {
    return this.b2bService.listAccounts();
  }

  @Post('accounts')
  createAccount(
    @Body()
    body: {
      companyName: string;
      taxCodeMst: string;
      gpkdNumber: string;
      legalRepresentative: string;
      frameworkContractRef: string;
      creditLimitVnd: number;
      guaranteeDepositVnd: number;
      billingCycle: 'MONTHLY' | 'QUARTERLY';
    },
  ) {
    return this.b2bService.createAccount(body);
  }

  @Get('accounts/:corporateId')
  getAccountDashboard(
    @Param('corporateId') corporateId: string,
    @Headers('x-user-id') actorUserId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    this.b2bService.assertCorporateMemberAccess(corporateId, actorUserId, adminRole);
    const account = this.b2bService.getAccountById(corporateId);
    const recentBookings = this.b2bService.listB2bBookings(corporateId);
    const invoices = this.vatOrchestrator.listInvoicesByCorporate(corporateId);
    return {
      account,
      activeTripsCount: recentBookings.filter((b) => b.approvalStatus === 'APPROVED').length,
      totalVatInvoicesIssued: invoices.length,
      recentBookings,
      settlementChannel: 'LICENSED_TGTT_BANK_POSTPAID' as const,
    };
  }

  @Post('accounts/:corporateId/cost-centers')
  createCostCenter(
    @Param('corporateId') corporateId: string,
    @Body() body: { code: string; name: string; monthlyBudgetVnd: number; approverUserId?: string },
  ) {
    return this.b2bService.createCostCenter(corporateId, body);
  }

  @Get('accounts/:corporateId/employees')
  listEmployees(
    @Param('corporateId') corporateId: string,
    @Headers('x-user-id') actorUserId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    this.b2bService.assertCorporateMemberAccess(corporateId, actorUserId, adminRole);
    return this.b2bService.listEmployees(corporateId);
  }

  @Post('accounts/:corporateId/employees/invite')
  inviteEmployee(
    @Param('corporateId') corporateId: string,
    @Body()
    body: { email: string; fullName: string; role: B2bMemberRole; costCenterId: string },
  ) {
    return this.b2bService.inviteEmployee(corporateId, body);
  }

  @Post('invitations/:invitationId/accept')
  @HttpCode(200)
  acceptInvitation(
    @Param('invitationId') invitationId: string,
    @Body() body: { userId: string },
  ) {
    return this.b2bService.acceptInvitation(invitationId, body.userId);
  }

  @Get('vehicles/vat-ready')
  listVatReadyVehicles(
    @Query('requireVatInvoice') requireVatInvoice?: string,
    @Query('cityCode') cityCode?: CityCodeV2,
  ) {
    const requireVat = requireVatInvoice === undefined ? true : requireVatInvoice !== 'false';
    return this.b2bService.listVatReadyVehicles(requireVat, cityCode);
  }

  @Get('accounts/:corporateId/bookings')
  listB2bBookings(
    @Param('corporateId') corporateId: string,
    @Headers('x-user-id') actorUserId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    this.b2bService.assertCorporateMemberAccess(corporateId, actorUserId, adminRole);
    return this.b2bService.listB2bBookings(corporateId);
  }

  @Post('accounts/:corporateId/bookings')
  createB2bBooking(
    @Param('corporateId') corporateId: string,
    @Body()
    body: {
      vehicleId: string;
      costCenterId: string;
      authorizedDriverUserId: string;
      serviceType: 'SELF_DRIVE' | 'YELLOW_PLATE_CHAUFFEUR';
      startAt: string;
      endAt: string;
      requireVatInvoice: boolean;
      vehicleQuantity?: number;
    },
  ) {
    return this.b2bService.createB2bBooking(corporateId, body);
  }

  @Post('bookings/:b2bBookingId/approve')
  @HttpCode(200)
  approveB2bBooking(
    @Param('b2bBookingId') b2bBookingId: string,
    @Body() body: { decision: 'APPROVED' | 'REJECTED' },
  ) {
    return this.b2bService.approveB2bBooking(b2bBookingId, body.decision);
  }

  @Get('accounts/:corporateId/statements')
  listStatements(
    @Param('corporateId') corporateId: string,
    @Headers('x-user-id') actorUserId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    this.b2bService.assertCorporateMemberAccess(corporateId, actorUserId, adminRole);
    return this.b2bService.listStatements(corporateId);
  }

  @Post('accounts/:corporateId/statements/generate')
  generateStatement(
    @Param('corporateId') corporateId: string,
    @Body() body: { periodLabel: string },
  ) {
    return this.b2bService.generateStatement(corporateId, body.periodLabel);
  }

  @Post('statements/:statementId/reconcile-payment')
  @HttpCode(200)
  reconcileStatementPayment(
    @Param('statementId') statementId: string,
    @Body() body: { bankTransferRef: string; paidAmountVnd: number },
  ) {
    return this.b2bService.reconcileStatementPayment(statementId, body);
  }

  @Post('invoices/vat/issue')
  issueVatInvoice(@Body() body: { corporateId: string; b2bBookingId: string }) {
    return this.vatOrchestrator.issueVatInvoice(body.corporateId, body.b2bBookingId);
  }

  @Get('accounts/:corporateId/invoices')
  listVatInvoices(
    @Param('corporateId') corporateId: string,
    @Headers('x-user-id') actorUserId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    this.b2bService.assertCorporateMemberAccess(corporateId, actorUserId, adminRole);
    return this.vatOrchestrator.listInvoicesByCorporate(corporateId);
  }
}
