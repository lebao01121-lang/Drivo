import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { AdminRole } from '../../common/domain.enums';
import { maskFullName } from '../../common/pii-masker.util';
import { BookingsService } from '../bookings/bookings.service';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { VehiclesService } from '../vehicles/vehicles.service';

export type FleetRbacRole =
  | 'OWNER'
  | 'BRANCH_MANAGER'
  | 'DISPATCHER'
  | 'HANDOVER_STAFF'
  | 'ACCOUNTANT';

export interface FleetBranchRecord {
  branchId: string;
  organizationId: string;
  name: string;
  cityCode: 'SGN' | 'HAN';
  address: string;
  createdAt: string;
}

export interface FleetRbacMember {
  userId: string;
  branchId: string | null;
  role: FleetRbacRole;
  assignedAt: string;
}

export interface FleetAuditLogEntry {
  auditId: string;
  organizationId: string;
  actorUserId: string;
  action: string;
  targetId: string | null;
  metadata: Record<string, unknown>;
  createdAt: string;
}

export interface StaffAssignmentRecord {
  assignmentId: string;
  organizationId: string;
  staffUserId: string;
  vehicleId: string;
  bookingId: string | null;
  taskType: 'DELIVERY_CHECKIN' | 'PICKUP_CHECKOUT' | 'MAINTENANCE_MOVE';
  status: 'ASSIGNED' | 'ACCEPTED' | 'COMPLETED';
  acceptGps: { latitude: number; longitude: number; recordedAt: string } | null;
  completeGps: { latitude: number; longitude: number; recordedAt: string } | null;
  scheduledAt: string;
  createdAt: string;
}

export interface FleetDpaRecord {
  organizationId: string;
  dpaVersion: string;
  signerFullName: string;
  signedAt: string;
}

export interface PrivateOrderRecord {
  orderId: string;
  organizationId: string;
  vehicleId: string;
  customerNameMasked: string;
  customerDataConsentGranted: boolean;
  startAt: string;
  endAt: string;
  totalRevenueVnd: number;
  saasFeeVnd: number;
  createdAt: string;
}

const ROLE_PERMISSIONS: Record<FleetRbacRole, readonly string[]> = {
  OWNER: ['BRANCH', 'RBAC', 'DISPATCH', 'HANDOVER', 'PNL', 'DPA', 'PRIVATE_ORDER'],
  BRANCH_MANAGER: ['BRANCH', 'DISPATCH', 'HANDOVER', 'PNL', 'PRIVATE_ORDER'],
  DISPATCHER: ['DISPATCH', 'PRIVATE_ORDER'],
  HANDOVER_STAFF: ['HANDOVER'],
  ACCOUNTANT: ['PNL'],
};

@Injectable()
export class FleetSaasService {
  private readonly branches = new Map<string, FleetBranchRecord[]>();
  private readonly members = new Map<string, FleetRbacMember[]>();
  private readonly auditLogs = new Map<string, FleetAuditLogEntry[]>();
  private readonly assignments = new Map<string, StaffAssignmentRecord>();
  private readonly dpaAgreements = new Map<string, FleetDpaRecord>();
  private readonly privateOrders = new Map<string, PrivateOrderRecord[]>();

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly vehiclesService: VehiclesService,
    private readonly bookingsService: BookingsService,
  ) {
    this.seedDefaultFleet();
  }

  private seedDefaultFleet(): void {
    const orgId = 'org-fleet-001';
    const now = new Date().toISOString();
    this.branches.set(orgId, [
      {
        branchId: 'branch-sgn-q1',
        organizationId: orgId,
        name: 'Chi nhánh Quận 1 — TP.HCM',
        cityCode: 'SGN',
        address: '123 Lê Lợi, Quận 1, TP.HCM',
        createdAt: now,
      },
      {
        branchId: 'branch-han-cg',
        organizationId: orgId,
        name: 'Chi nhánh Cầu Giấy — Hà Nội',
        cityCode: 'HAN',
        address: '88 Duy Tân, Cầu Giấy, Hà Nội',
        createdAt: now,
      },
    ]);
    this.members.set(orgId, [
      { userId: 'user-owner-001', branchId: null, role: 'OWNER', assignedAt: now },
      { userId: 'user-staff-001', branchId: 'branch-sgn-q1', role: 'HANDOVER_STAFF', assignedAt: now },
    ]);
  }

  assertMemberAccess(orgId: string, actorUserId?: string, adminRole?: string): void {
    if (!actorUserId && !adminRole) {
      return;
    }
    if (adminRole && Object.values(AdminRole).includes(adminRole as AdminRole)) {
      return;
    }
    const orgMembers = this.members.get(orgId) ?? [];
    if (!actorUserId || !orgMembers.some((m) => m.userId === actorUserId)) {
      throw new ForbiddenException({
        code: 'IDOR_FORBIDDEN_RESOURCE_ACCESS',
        message: `Caller is not a member of fleet organization ${orgId}.`,
      });
    }
  }

  private assertPermission(orgId: string, actorUserId: string, permission: string): void {
    if (!this.featureFlagsService.isEnabled('flag_v15_minisaas_full')) {
      throw new ForbiddenException({
        code: 'MINISAAS_FLAG_DISABLED',
        message: 'Mini-SaaS Full module is disabled by feature flag.',
      });
    }
    const orgMembers = this.members.get(orgId) ?? [];
    const member = orgMembers.find((m) => m.userId === actorUserId);
    if (!member || !ROLE_PERMISSIONS[member.role].includes(permission)) {
      throw new ForbiddenException({
        code: 'FLEET_RBAC_FORBIDDEN',
        message: `Role ${member?.role ?? 'NONE'} lacks "${permission}" permission in organization ${orgId}.`,
      });
    }
  }

  private appendAudit(
    organizationId: string,
    actorUserId: string,
    action: string,
    targetId: string | null,
    metadata: Record<string, unknown>,
  ): void {
    const list = this.auditLogs.get(organizationId) ?? [];
    list.push(
      Object.freeze({
        auditId: randomUUID(),
        organizationId,
        actorUserId,
        action,
        targetId,
        metadata,
        createdAt: new Date().toISOString(),
      }),
    );
    this.auditLogs.set(organizationId, list);
  }

  listBranches(orgId: string) {
    return {
      organizationId: orgId,
      branches: this.branches.get(orgId) ?? [],
      members: this.members.get(orgId) ?? [],
      dpaSigned: this.dpaAgreements.has(orgId),
    };
  }

  createBranch(
    orgId: string,
    actorUserId: string,
    input: { name: string; cityCode: 'SGN' | 'HAN'; address: string },
  ): FleetBranchRecord {
    this.assertPermission(orgId, actorUserId, 'BRANCH');
    const branch: FleetBranchRecord = {
      branchId: randomUUID(),
      organizationId: orgId,
      name: input.name.trim(),
      cityCode: input.cityCode,
      address: input.address.trim(),
      createdAt: new Date().toISOString(),
    };
    const list = this.branches.get(orgId) ?? [];
    list.push(branch);
    this.branches.set(orgId, list);
    this.appendAudit(orgId, actorUserId, 'CREATE_BRANCH', branch.branchId, {
      cityCode: input.cityCode,
      name: branch.name,
    });
    return branch;
  }

  assignRbacMember(
    orgId: string,
    actorUserId: string,
    input: { userId: string; branchId?: string | null; role: FleetRbacRole },
  ): FleetRbacMember {
    this.assertPermission(orgId, actorUserId, 'RBAC');
    const list = this.members.get(orgId) ?? [];
    const idx = list.findIndex((m) => m.userId === input.userId);
    const member: FleetRbacMember = {
      userId: input.userId,
      branchId: input.branchId ?? null,
      role: input.role,
      assignedAt: new Date().toISOString(),
    };
    if (idx >= 0) {
      list[idx] = member;
    } else {
      list.push(member);
    }
    this.members.set(orgId, list);
    this.appendAudit(orgId, actorUserId, 'ASSIGN_RBAC_ROLE', input.userId, {
      role: input.role,
      branchId: member.branchId,
    });
    return member;
  }

  listAuditLogs(orgId: string): readonly FleetAuditLogEntry[] {
    return [...(this.auditLogs.get(orgId) ?? [])];
  }

  createStaffAssignment(
    orgId: string,
    actorUserId: string,
    input: {
      staffUserId: string;
      vehicleId: string;
      bookingId?: string | null;
      taskType: 'DELIVERY_CHECKIN' | 'PICKUP_CHECKOUT' | 'MAINTENANCE_MOVE';
      scheduledAt: string;
    },
  ): StaffAssignmentRecord {
    this.assertPermission(orgId, actorUserId, 'DISPATCH');
    this.vehiclesService.getVehicleById(input.vehicleId);
    const rec: StaffAssignmentRecord = {
      assignmentId: randomUUID(),
      organizationId: orgId,
      staffUserId: input.staffUserId,
      vehicleId: input.vehicleId,
      bookingId: input.bookingId ?? null,
      taskType: input.taskType,
      status: 'ASSIGNED',
      acceptGps: null,
      completeGps: null,
      scheduledAt: input.scheduledAt,
      createdAt: new Date().toISOString(),
    };
    this.assignments.set(rec.assignmentId, rec);
    this.appendAudit(orgId, actorUserId, 'DISPATCH_STAFF_TASK', rec.assignmentId, {
      staffUserId: input.staffUserId,
      taskType: input.taskType,
    });
    return rec;
  }

  listStaffAssignments(orgId: string): StaffAssignmentRecord[] {
    return Array.from(this.assignments.values()).filter((a) => a.organizationId === orgId);
  }

  recordStaffGpsCheckin(
    assignmentId: string,
    actorUserId: string,
    input: { stage: 'ACCEPTED' | 'COMPLETED'; latitude: number; longitude: number },
  ): StaffAssignmentRecord {
    const rec = this.assignments.get(assignmentId);
    if (!rec) {
      throw new NotFoundException({
        code: 'ASSIGNMENT_NOT_FOUND',
        message: `Staff assignment ${assignmentId} not found.`,
      });
    }
    this.assertPermission(rec.organizationId, actorUserId, 'HANDOVER');
    const point = {
      latitude: input.latitude,
      longitude: input.longitude,
      recordedAt: new Date().toISOString(),
    };
    if (input.stage === 'ACCEPTED') {
      rec.status = 'ACCEPTED';
      rec.acceptGps = point;
    } else {
      rec.status = 'COMPLETED';
      rec.completeGps = point;
    }
    this.appendAudit(rec.organizationId, actorUserId, `TASK_GPS_${input.stage}`, assignmentId, point);
    return rec;
  }

  signDpa(
    orgId: string,
    actorUserId: string,
    input: { dpaVersion: string; signerFullName: string; otpCode: string },
  ): FleetDpaRecord {
    this.assertPermission(orgId, actorUserId, 'DPA');
    if (!input.otpCode || input.otpCode.trim().length < 4) {
      throw new BadRequestException({
        code: 'INVALID_DPA_OTP',
        message: 'Valid OTP signature is required to execute Law 91/2025 DPA.',
      });
    }
    const dpa: FleetDpaRecord = {
      organizationId: orgId,
      dpaVersion: input.dpaVersion.trim(),
      signerFullName: input.signerFullName.trim(),
      signedAt: new Date().toISOString(),
    };
    this.dpaAgreements.set(orgId, dpa);
    this.appendAudit(orgId, actorUserId, 'SIGN_DPA_LAW_91_2025', orgId, {
      dpaVersion: dpa.dpaVersion,
    });
    return dpa;
  }

  createPrivateOrder(
    orgId: string,
    actorUserId: string,
    input: {
      vehicleId: string;
      customerName: string;
      customerPhone: string;
      customerDataConsentGranted: boolean;
      startAt: string;
      endAt: string;
      totalRevenueVnd: number;
    },
  ): PrivateOrderRecord {
    this.assertPermission(orgId, actorUserId, 'PRIVATE_ORDER');
    if (!this.dpaAgreements.has(orgId)) {
      throw new ForbiddenException({
        code: 'DPA_REQUIRED_LAW_91_2025',
        message:
          'Organization must sign electronic Data Processing Agreement (Law 91/2025) before storing off-platform customer data.',
      });
    }
    if (!input.customerDataConsentGranted) {
      throw new BadRequestException({
        code: 'CUSTOMER_DATA_CONSENT_REQUIRED',
        message: 'Private customer explicit data processing consent (Law 91/2025) is mandatory.',
      });
    }

    this.vehiclesService.getVehicleById(input.vehicleId);
    const saasFeeRate = this.systemConfigService.getNumber('fleet.private_order_saas_fee_rate');
    const revenue = Math.max(0, Math.round(input.totalRevenueVnd));
    const saasFeeVnd = Math.round(revenue * saasFeeRate);

    const order: PrivateOrderRecord = {
      orderId: randomUUID(),
      organizationId: orgId,
      vehicleId: input.vehicleId,
      customerNameMasked: maskFullName(input.customerName),
      customerDataConsentGranted: true,
      startAt: input.startAt,
      endAt: input.endAt,
      totalRevenueVnd: revenue,
      saasFeeVnd,
      createdAt: new Date().toISOString(),
    };
    const list = this.privateOrders.get(orgId) ?? [];
    list.push(order);
    this.privateOrders.set(orgId, list);
    this.appendAudit(orgId, actorUserId, 'CREATE_PRIVATE_ORDER', order.orderId, {
      vehicleId: input.vehicleId,
      saasFeeVnd,
    });
    return order;
  }

  getVehiclePnlReport(orgId: string, actorUserId: string, period?: string) {
    this.assertPermission(orgId, actorUserId, 'PNL');
    const cO = this.systemConfigService.getNumber('pricing.commission.owner_rate');
    const vatRate = this.systemConfigService.getNumber('tax.self_drive.vat_rate');
    const pitRate = this.systemConfigService.getNumber('tax.self_drive.pit_rate');
    const taxRate = vatRate + pitRate;
    const minOpenRatio = this.systemConfigService.getNumber(
      'fleet.freemium_min_open_calendar_ratio',
    );

    const orgVehicles = this.vehiclesService
      .listAllVehicles()
      .filter((v) => v.organizationId === orgId);
    const bookings = this.bookingsService.listBookings();
    const privates = this.privateOrders.get(orgId) ?? [];

    const vehicleReports = orgVehicles.map((vehicle) => {
      const vBookings = bookings.filter((b) => b.vehicleId === vehicle.id);
      const onPlatformRevenueVnd = vBookings.reduce(
        (sum, b) => sum + b.rentalBaseVnd + b.deliveryFeeVnd,
        0,
      );
      const offPlatformRevenueVnd = privates
        .filter((p) => p.vehicleId === vehicle.id)
        .reduce((sum, p) => sum + p.totalRevenueVnd, 0);

      const commissionVnd = Math.round(onPlatformRevenueVnd * cO);
      const taxWithheldVnd = Math.round(onPlatformRevenueVnd * taxRate);
      const operatingCostVnd = this.systemConfigService.getInteger(
        'fleet.default_monthly_operating_cost_vnd',
      );
      const rentedDays = vBookings.reduce((sum, b) => sum + b.rentalDays, 0);
      const utilizationRate = Number(Math.min(1, rentedDays / 30).toFixed(4));
      const netProfitVnd =
        onPlatformRevenueVnd +
        offPlatformRevenueVnd -
        commissionVnd -
        taxWithheldVnd -
        operatingCostVnd;

      return {
        vehicleId: vehicle.id,
        title: vehicle.title,
        cityCode: vehicle.cityCode,
        onPlatformRevenueVnd,
        offPlatformRevenueVnd,
        commissionVnd,
        taxWithheldVnd,
        operatingCostVnd,
        utilizationRate,
        netProfitVnd,
      };
    });

    return {
      organizationId: orgId,
      period: period ?? new Date().toISOString().slice(0, 7),
      freemiumQualified: true,
      minOpenCalendarRatioRequired: minOpenRatio,
      dpaSigned: this.dpaAgreements.has(orgId),
      vehicles: vehicleReports,
    };
  }
}
