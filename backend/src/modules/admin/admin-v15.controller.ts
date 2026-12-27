import { Body, Controller, Get, HttpCode, Param, Post, Put } from '@nestjs/common';
import { TrustScoreOperatingMode } from '../feature-flags/feature-flags.service';
import { AdminV15Service } from './admin-v15.service';

@Controller('admin')
export class AdminV15Controller {
  constructor(private readonly adminV15Service: AdminV15Service) {}

  @Get('unit-economics')
  getUnitEconomics() {
    return this.adminV15Service.getUnitEconomics();
  }

  @Get('antifraud/clusters')
  listAntiFraudClusters() {
    return this.adminV15Service.listAntiFraudClusters();
  }

  @Post('antifraud/referrals/:referralId/clawback')
  @HttpCode(200)
  clawbackReferral(@Param('referralId') referralId: string) {
    return this.adminV15Service.clawbackReferral(referralId);
  }

  @Get('trust-score/governance')
  getTrustScoreGovernance() {
    return this.adminV15Service.getTrustScoreGovernance();
  }

  @Put('trust-score/mode')
  setTrustScoreMode(
    @Body() body: { mode: TrustScoreOperatingMode; operatingDaysVerified?: number },
  ) {
    return this.adminV15Service.setTrustScoreMode(body.mode, body.operatingDaysVerified);
  }

  @Post('trust-score/appeals/:appealId/decide')
  @HttpCode(200)
  decideTrustAppeal(
    @Param('appealId') appealId: string,
    @Body() body: { decision: 'APPROVED' | 'REJECTED'; note?: string },
  ) {
    return this.adminV15Service.decideTrustAppeal(appealId, body.decision, body.note);
  }

  @Get('security-gps/alerts')
  getSecurityGpsAlerts() {
    return this.adminV15Service.getSecurityGpsAlerts();
  }

  @Post('jobs/disputes-sla-scan')
  @HttpCode(200)
  runDisputesSlaScan() {
    return this.adminV15Service.runDisputesSlaScan();
  }
}
