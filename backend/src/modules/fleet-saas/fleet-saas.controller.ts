import { Body, Controller, Get, Headers, HttpCode, Param, Post, Query } from '@nestjs/common';
import { FleetRbacRole, FleetSaasService } from './fleet-saas.service';

@Controller('fleet')
export class FleetSaasController {
  constructor(private readonly fleetSaasService: FleetSaasService) {}

  @Get(':orgId/branches')
  listBranches(
    @Param('orgId') orgId: string,
    @Headers('x-user-id') actorUserId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    this.fleetSaasService.assertMemberAccess(orgId, actorUserId, adminRole);
    return this.fleetSaasService.listBranches(orgId);
  }

  @Post(':orgId/branches')
  createBranch(
    @Param('orgId') orgId: string,
    @Headers('x-user-id') actorUserId: string | undefined,
    @Body() body: { name: string; cityCode: 'SGN' | 'HAN'; address: string },
  ) {
    return this.fleetSaasService.createBranch(orgId, actorUserId ?? 'user-owner-001', body);
  }

  @Post(':orgId/rbac-members')
  assignRbacMember(
    @Param('orgId') orgId: string,
    @Headers('x-user-id') actorUserId: string | undefined,
    @Body() body: { userId: string; branchId?: string | null; role: FleetRbacRole },
  ) {
    return this.fleetSaasService.assignRbacMember(orgId, actorUserId ?? 'user-owner-001', body);
  }

  @Get(':orgId/audit-logs')
  listAuditLogs(
    @Param('orgId') orgId: string,
    @Headers('x-user-id') actorUserId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    this.fleetSaasService.assertMemberAccess(orgId, actorUserId, adminRole);
    return this.fleetSaasService.listAuditLogs(orgId);
  }

  @Get(':orgId/assignments')
  listAssignments(
    @Param('orgId') orgId: string,
    @Headers('x-user-id') actorUserId?: string,
    @Headers('x-admin-role') adminRole?: string,
  ) {
    this.fleetSaasService.assertMemberAccess(orgId, actorUserId, adminRole);
    return this.fleetSaasService.listStaffAssignments(orgId);
  }

  @Post(':orgId/assignments')
  createAssignment(
    @Param('orgId') orgId: string,
    @Headers('x-user-id') actorUserId: string | undefined,
    @Body()
    body: {
      staffUserId: string;
      vehicleId: string;
      bookingId?: string | null;
      taskType: 'DELIVERY_CHECKIN' | 'PICKUP_CHECKOUT' | 'MAINTENANCE_MOVE';
      scheduledAt: string;
    },
  ) {
    return this.fleetSaasService.createStaffAssignment(
      orgId,
      actorUserId ?? 'user-owner-001',
      body,
    );
  }

  @Post('assignments/:assignmentId/checkin-gps')
  @HttpCode(200)
  recordGpsCheckin(
    @Param('assignmentId') assignmentId: string,
    @Headers('x-user-id') actorUserId: string | undefined,
    @Body() body: { stage: 'ACCEPTED' | 'COMPLETED'; latitude: number; longitude: number },
  ) {
    return this.fleetSaasService.recordStaffGpsCheckin(
      assignmentId,
      actorUserId ?? 'user-staff-001',
      body,
    );
  }

  @Get(':orgId/pnl')
  getPnl(
    @Param('orgId') orgId: string,
    @Headers('x-user-id') actorUserId: string | undefined,
    @Query('period') period?: string,
  ) {
    return this.fleetSaasService.getVehiclePnlReport(
      orgId,
      actorUserId ?? 'user-owner-001',
      period,
    );
  }

  @Post(':orgId/dpa/sign')
  @HttpCode(200)
  signDpa(
    @Param('orgId') orgId: string,
    @Headers('x-user-id') actorUserId: string | undefined,
    @Body() body: { dpaVersion: string; signerFullName: string; otpCode: string },
  ) {
    return this.fleetSaasService.signDpa(orgId, actorUserId ?? 'user-owner-001', body);
  }

  @Post(':orgId/private-orders')
  createPrivateOrder(
    @Param('orgId') orgId: string,
    @Headers('x-user-id') actorUserId: string | undefined,
    @Body()
    body: {
      vehicleId: string;
      customerName: string;
      customerPhone: string;
      customerDataConsentGranted: boolean;
      startAt: string;
      endAt: string;
      totalRevenueVnd: number;
    },
  ) {
    return this.fleetSaasService.createPrivateOrder(
      orgId,
      actorUserId ?? 'user-owner-001',
      body,
    );
  }
}
