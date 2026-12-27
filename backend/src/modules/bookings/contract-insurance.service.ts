import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { createHash, randomUUID } from 'node:crypto';
import { SystemConfigService } from '../system-config/system-config.service';

export interface ElectronicContractRecord {
  contractId: string;
  bookingId: string;
  contractNumber: string;
  caProvider: string;
  renterSigned: boolean;
  ownerSigned: boolean;
  addendaCount: number;
  addenda: Array<{ addendumId: string; newEndAt: string; extraCustomerVnd: number; createdAt: string }>;
  documentHashSha256: string;
  createdAt: string;
}

export interface TripInsurancePolicyRecord {
  policyId: string;
  bookingId: string;
  policyNumber: string;
  insurerCode: string;
  issuanceMode: 'REALTIME_API' | 'ADMIN_BATCH_MANUAL';
  usageDeclared: 'SELF_DRIVE_RENTAL';
  coverageStartAt: string;
  coverageEndAt: string;
  authorizedDriverIds: string[];
  status: 'PENDING_BATCH' | 'ACTIVE' | 'EXTENDED' | 'CANCELLED';
  deductibleMaxVnd: number;
  batchReference: string | null;
}

@Injectable()
export class ContractInsuranceService {
  private readonly contracts = new Map<string, ElectronicContractRecord>();
  private readonly policies = new Map<string, TripInsurancePolicyRecord>();

  constructor(private readonly systemConfigService: SystemConfigService) {}

  ensureContractAndInsurance(input: {
    bookingId: string;
    startAt: string;
    endAt: string;
    authorizedDriverIds: string[];
    useBatchFallbackMode?: boolean;
  }) {
    let contract = this.contracts.get(input.bookingId);
    if (!contract) {
      const createdAt = new Date().toISOString();
      const contractNumber = `DRIVO-EC-${input.bookingId.slice(0, 8).toUpperCase()}`;
      const hash = createHash('sha256')
        .update(`${contractNumber}|${input.bookingId}|${input.startAt}|${input.endAt}`)
        .digest('hex');

      contract = {
        contractId: randomUUID(),
        bookingId: input.bookingId,
        contractNumber,
        caProvider: 'VNPT_ECONTRACT_CA_2023',
        renterSigned: false,
        ownerSigned: false,
        addendaCount: 0,
        addenda: [],
        documentHashSha256: hash,
        createdAt,
      };
      this.contracts.set(input.bookingId, contract);
    }

    let policy = this.policies.get(input.bookingId);
    if (!policy) {
      const deductibleMaxVnd = this.systemConfigService.getInteger(
        'pricing.insurance.deductible_vnd',
      );
      const batchMode = Boolean(input.useBatchFallbackMode);
      policy = {
        policyId: randomUUID(),
        bookingId: input.bookingId,
        policyNumber: `DRIVO-INS-${input.bookingId.slice(0, 8).toUpperCase()}`,
        insurerCode: 'MIC',
        issuanceMode: batchMode ? 'ADMIN_BATCH_MANUAL' : 'REALTIME_API',
        usageDeclared: 'SELF_DRIVE_RENTAL',
        coverageStartAt: input.startAt,
        coverageEndAt: input.endAt,
        authorizedDriverIds: [...input.authorizedDriverIds],
        status: batchMode ? 'PENDING_BATCH' : 'ACTIVE',
        deductibleMaxVnd,
        batchReference: null,
      };
      this.policies.set(input.bookingId, policy);
    }

    return { contract, policy };
  }

  getContract(bookingId: string): ElectronicContractRecord {
    const rec = this.contracts.get(bookingId);
    if (!rec) {
      throw new NotFoundException({
        code: 'CONTRACT_NOT_FOUND',
        message: `Electronic contract for booking ${bookingId} has not been issued yet.`,
      });
    }
    return rec;
  }

  signContract(
    bookingId: string,
    signerRole: 'RENTER' | 'OWNER',
    otpCode: string,
  ): ElectronicContractRecord {
    if (!otpCode || otpCode.trim().length < 4) {
      throw new BadRequestException({
        code: 'INVALID_CONTRACT_OTP',
        message: 'Valid CA OTP signature code is required to sign electronic rental contract.',
      });
    }
    const contract = this.getContract(bookingId);
    if (signerRole === 'RENTER') {
      contract.renterSigned = true;
    } else {
      contract.ownerSigned = true;
    }
    return contract;
  }

  appendExtensionAddendum(
    bookingId: string,
    newEndAt: string,
    extraCustomerVnd: number,
  ): { addendumId: string; insuranceExtended: boolean } {
    const contract = this.getContract(bookingId);
    const addendumId = randomUUID();
    contract.addenda.push({
      addendumId,
      newEndAt,
      extraCustomerVnd,
      createdAt: new Date().toISOString(),
    });
    contract.addendaCount = contract.addenda.length;

    const policy = this.policies.get(bookingId);
    let insuranceExtended = false;
    if (policy) {
      policy.coverageEndAt = newEndAt;
      policy.status = 'EXTENDED';
      insuranceExtended = true;
    }
    return { addendumId, insuranceExtended };
  }

  getPolicy(bookingId: string): TripInsurancePolicyRecord {
    const policy = this.policies.get(bookingId);
    if (!policy) {
      throw new NotFoundException({
        code: 'INSURANCE_POLICY_NOT_FOUND',
        message: `Trip insurance policy for booking ${bookingId} not found.`,
      });
    }
    return policy;
  }

  getOptionalPolicy(bookingId: string): TripInsurancePolicyRecord | undefined {
    return this.policies.get(bookingId);
  }

  getOptionalContract(bookingId: string): ElectronicContractRecord | undefined {
    return this.contracts.get(bookingId);
  }

  batchIssuePolicies(
    bookingWindows: Array<{
      bookingId: string;
      startAt: string;
      endAt: string;
      authorizedDriverIds: string[];
    }>,
    insurerCode: string,
    batchReference?: string,
  ): TripInsurancePolicyRecord[] {
    const deductibleMaxVnd = this.systemConfigService.getInteger(
      'pricing.insurance.deductible_vnd',
    );
    const ref = batchReference ?? `BATCH-${Date.now()}`;
    return bookingWindows.map((item) => {
      const existing = this.policies.get(item.bookingId);
      const policy: TripInsurancePolicyRecord = existing ?? {
        policyId: randomUUID(),
        bookingId: item.bookingId,
        policyNumber: `DRIVO-INS-BATCH-${item.bookingId.slice(0, 8).toUpperCase()}`,
        insurerCode,
        issuanceMode: 'ADMIN_BATCH_MANUAL',
        usageDeclared: 'SELF_DRIVE_RENTAL',
        coverageStartAt: item.startAt,
        coverageEndAt: item.endAt,
        authorizedDriverIds: item.authorizedDriverIds,
        status: 'ACTIVE',
        deductibleMaxVnd,
        batchReference: ref,
      };
      policy.insurerCode = insurerCode;
      policy.issuanceMode = 'ADMIN_BATCH_MANUAL';
      policy.status = 'ACTIVE';
      policy.batchReference = ref;
      this.policies.set(item.bookingId, policy);
      return policy;
    });
  }
}
