import {
  Body,
  Controller,
  Delete,
  Get,
  Headers,
  HttpCode,
  Param,
  Post,
  Put,
  Query,
} from '@nestjs/common';
import { AdminRole, PiiAccessReasonCode } from '../../common/domain.enums';
import { PiiAccessEntityType, PiiAccessFieldName } from '../security/pii-access-audit.service';
import {
  AdminService,
  AdminUserStatusAction,
  CreateAdminPromotionInput,
  TransportPartnerDecision,
} from './admin.service';

@Controller('admin')
export class AdminController {
  constructor(private readonly adminService: AdminService) {}

  @Post('auth/login')
  @HttpCode(200)
  adminLogin(@Body() body: { email: string; password: string }) {
    return this.adminService.adminLogin(body);
  }

  @Post('auth/verify-2fa')
  @HttpCode(200)
  adminVerifyTwoFactor(@Body() body: { challengeId: string; otpCode: string }) {
    return this.adminService.adminVerifyTwoFactor(body);
  }

  @Post('auth/logout')
  @HttpCode(200)
  adminLogout(
    @Headers('x-operator-id') operatorId: string | undefined,
    @Headers('x-admin-role') adminRole: AdminRole | string | undefined,
    @Body() body?: { sessionToken?: string },
  ) {
    return this.adminService.adminLogout(operatorId, adminRole, body);
  }

  @Get('users')
  listUsers(
    @Query('role') role?: string,
    @Query('status') status?: string,
    @Query('city') city?: string,
    @Query('q') q?: string,
  ) {
    return this.adminService.listUsersDirectory({ role, status, city, q });
  }

  @Post('users/:userId/status')
  @HttpCode(200)
  updateUserStatus(
    @Param('userId') userId: string,
    @Headers('x-operator-id') operatorId: string | undefined,
    @Headers('x-admin-role') adminRole: AdminRole | string | undefined,
    @Body() body: { action: AdminUserStatusAction; reason: string },
  ) {
    return this.adminService.updateUserStatus(userId, operatorId, adminRole, body);
  }

  @Get('promotions')
  listPromotions() {
    return this.adminService.listPromotions();
  }

  @Post('promotions')
  @HttpCode(201)
  createPromotion(@Body() body: CreateAdminPromotionInput) {
    return this.adminService.createPromotion(body);
  }

  @Post('promotions/:code/toggle')
  @HttpCode(200)
  togglePromotion(
    @Param('code') code: string,
    @Headers('x-operator-id') operatorId: string | undefined,
    @Headers('x-admin-role') adminRole: AdminRole | string | undefined,
    @Body() body: { status: 'ACTIVE' | 'PAUSED'; reason: string },
  ) {
    return this.adminService.togglePromotionStatus(code, body, operatorId, adminRole);
  }

  @Get('b2b-transport/summary')
  getB2bTransportSummary() {
    return this.adminService.getB2bTransportSummary();
  }

  @Post('b2b-transport/partners/:partnerId/decision')
  @HttpCode(200)
  decideTransportPartner(
    @Param('partnerId') partnerId: string,
    @Headers('x-operator-id') operatorId: string | undefined,
    @Headers('x-admin-role') adminRole: AdminRole | string | undefined,
    @Body() body: { decision: TransportPartnerDecision; note: string },
  ) {
    return this.adminService.decideTransportPartner(partnerId, body, operatorId, adminRole);
  }

  @Get('system-configs')
  listSystemConfigs() {
    return this.adminService.listSystemConfigs();
  }

  @Put('system-configs/:key')
  updateSystemConfig(
    @Param('key') key: string,
    @Body() body: { value: unknown; description?: string },
  ) {
    return this.adminService.updateSystemConfig(key, body.value, body.description);
  }

  @Get('ekyc')
  listEkycQueue() {
    return this.adminService.listEkycQueue();
  }

  @Post('ekyc/:verificationId/decision')
  @HttpCode(200)
  decideEkyc(
    @Param('verificationId') verificationId: string,
    @Body() body: { decision: 'APPROVED' | 'REJECTED'; note?: string },
  ) {
    return this.adminService.decideEkyc(verificationId, body.decision, body.note);
  }

  @Get('vehicles')
  listVehicles() {
    return this.adminService.listVehicleQueue();
  }

  @Post('vehicles/:vehicleId/decision')
  @HttpCode(200)
  decideVehicle(
    @Param('vehicleId') vehicleId: string,
    @Body() body: { decision: 'APPROVED' | 'REJECTED' },
  ) {
    return this.adminService.decideVehicle(vehicleId, body.decision);
  }

  @Get('bookings')
  listBookings() {
    return this.adminService.listBookingsInspector();
  }

  @Post('insurance/batch-issue')
  @HttpCode(200)
  batchIssueInsurance(
    @Body() body: { bookingIds: string[]; insurerCode: string; batchReference?: string },
  ) {
    return this.adminService.batchIssueInsurance(
      body.bookingIds,
      body.insurerCode,
      body.batchReference,
    );
  }

  @Get('ledger/reconciliation')
  getLedgerReconciliation() {
    return this.adminService.getLedgerReconciliation();
  }

  @Get('ledger/reconciliation/export')
  exportLedgerReconciliation(@Query('format') format?: 'csv' | 'json') {
    return this.adminService.exportLedgerReconciliation(format ?? 'csv');
  }

  @Get('tax/reports')
  getTaxReports(@Query('period') period?: string) {
    return this.adminService.getTaxReports(period);
  }

  @Get('tax/certificates/:ownerId')
  getTaxCertificate(@Param('ownerId') ownerId: string, @Query('period') period?: string) {
    return this.adminService.getTaxCertificate(ownerId, period);
  }

  @Get('disputes')
  listDisputes() {
    return this.adminService.listDisputes();
  }

  @Post('disputes/:disputeId/resolve')
  @HttpCode(200)
  resolveDispute(
    @Param('disputeId') disputeId: string,
    @Body()
    body: { awardedOwnerVnd: number; lossOfUseDays?: number; resolutionNote: string },
  ) {
    return this.adminService.resolveDispute(
      disputeId,
      body.awardedOwnerVnd,
      body.resolutionNote,
      body.lossOfUseDays ?? 0,
    );
  }

  @Get('sos-alerts')
  listSosAlerts() {
    return this.adminService.listSosAlerts();
  }

  @Get('bookings/:bookingId/police-evidence-pack')
  getPoliceEvidencePack(@Param('bookingId') bookingId: string) {
    return this.adminService.getPoliceEvidencePack(bookingId);
  }

  @Get('blacklist')
  listBlacklist() {
    return this.adminService.listBlacklist();
  }

  @Post('blacklist')
  addBlacklist(
    @Body()
    body: {
      entityType: 'USER' | 'BANK_ACCOUNT' | 'DEVICE_FINGERPRINT' | 'PHONE';
      entityValue: string;
      reason: string;
    },
  ) {
    return this.adminService.addBlacklistEntry(body);
  }

  @Post('jobs/vehicle-docs-expiry-scan')
  @HttpCode(200)
  runVehicleExpiryScan() {
    return this.adminService.runVehicleExpiryScan();
  }

  @Post('jobs/settlement-24h-scan')
  @HttpCode(200)
  runSettlement24hScan() {
    return this.adminService.runSettlement24hScan();
  }

  @Post('jobs/overdue-sop-scan')
  @HttpCode(200)
  runOverdueSopScan() {
    return this.adminService.runOverdueSopScan();
  }

  @Post('pii-reveal')
  @HttpCode(200)
  revealPii(
    @Headers('x-operator-id') operatorId: string | undefined,
    @Headers('x-admin-role') adminRole: AdminRole | string | undefined,
    @Body()
    body: {
      entityType: PiiAccessEntityType;
      entityId: string;
      fieldName: PiiAccessFieldName;
      reasonCode?: PiiAccessReasonCode | string;
      ticketId?: string;
      reason: string;
    },
  ) {
    return this.adminService.revealPiiJit(operatorId ?? 'ops-admin-001', adminRole, body);
  }

  @Post('bookings/:bookingId/emergency-phone-reveal')
  @HttpCode(200)
  revealEmergencyPhone(
    @Param('bookingId') bookingId: string,
    @Headers('x-operator-id') operatorId: string | undefined,
    @Headers('x-admin-role') adminRole: AdminRole | string | undefined,
    @Body()
    body: {
      targetParty: 'RENTER' | 'OWNER';
      reasonCode?: PiiAccessReasonCode | string;
      ticketId?: string;
      reason: string;
    },
  ) {
    return this.adminService.revealEmergencyPhoneJit(
      operatorId ?? 'ops-admin-001',
      adminRole,
      bookingId,
      body,
    );
  }

  @Get('pii-reveal/audit-logs')
  listPiiAuditLogs() {
    return this.adminService.listPiiAuditLogs();
  }

  @Delete('pii-reveal/audit-logs/:auditId')
  deletePiiAuditLog(@Param('auditId') auditId: string) {
    return this.adminService.deletePiiAuditLog(auditId);
  }
}
