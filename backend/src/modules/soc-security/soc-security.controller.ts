import { Body, Controller, Get, Headers, HttpCode, Param, Post } from '@nestjs/common';
import {
  DualGpsCorrelationEngine,
  DualGpsDeviceRole,
  DualGpsTelemetryInput,
} from './dual-gps-correlation.service';

@Controller()
export class SocSecurityController {
  constructor(private readonly dualGpsEngine: DualGpsCorrelationEngine) {}

  @Post('iot/dual-gps/devices')
  registerDualGpsDevice(
    @Body()
    body: {
      vehicleId: string;
      deviceId: string;
      deviceRole: DualGpsDeviceRole;
      installLocationEncryptedNote?: string;
      batteryPercent?: number;
    },
  ) {
    return this.dualGpsEngine.registerDevice(body);
  }

  @Post('iot/dual-gps/correlate')
  @HttpCode(200)
  correlateTelemetry(@Body() body: DualGpsTelemetryInput) {
    return this.dualGpsEngine.correlateTelemetry(body);
  }

  @Get('vehicles/:vehicleId/dual-gps/health')
  getVehicleDualGpsHealth(
    @Param('vehicleId') vehicleId: string,
    @Headers('x-user-role') actorRole?: string,
    @Headers('x-user-id') actorUserId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    return this.dualGpsEngine.getVehicleDualGpsHealth(
      vehicleId,
      actorRole,
      actorUserId,
      adminRole,
    );
  }

  @Get('admin/soc/incidents')
  listSocIncidents() {
    return this.dualGpsEngine.listSocDashboard();
  }

  @Post('admin/soc/incidents/:ticketId/acknowledge')
  @HttpCode(200)
  acknowledgeIncident(
    @Param('ticketId') ticketId: string,
    @Body() body: { operatorId: string; note?: string },
  ) {
    return this.dualGpsEngine.acknowledgeIncident(ticketId, body);
  }

  @Get('admin/soc/incidents/:ticketId/police-pack')
  exportPoliceLegalPack(@Param('ticketId') ticketId: string) {
    return this.dualGpsEngine.exportPoliceLegalPack(ticketId);
  }
}
