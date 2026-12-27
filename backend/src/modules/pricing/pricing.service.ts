import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { VehicleSegment } from '../../common/domain.enums';
import { SystemConfigService } from '../system-config/system-config.service';
import { VehiclesService } from '../vehicles/vehicles.service';

export interface PriceQuoteInput {
  vehicleId: string;
  startAt: Date;
  endAt: Date;
  deliveryFeeVnd?: number;
  voucherDiscountVnd?: number;
  ownerIsTrusted?: boolean;
  overrideDailyBaseRateVnd?: number;
  now?: Date;
}

export interface PriceQuoteResult {
  priceQuoteId: string;
  vehicleId: string;
  rentalDays: number;
  dailyBaseRateVnd: number;
  dailyAllInVnd: number;
  rentalBaseVnd: number;
  deliveryFeeVnd: number;
  renterServiceFeeVnd: number;
  insuranceFeeVnd: number;
  voucherDiscountVnd: number;
  totalCustomerVnd: number;
  securityDepositVnd: number;
  bookingDeposit30Vnd: number;
  remainingRental70Vnd: number;
  isShortNoticeFullPayment: boolean;
  fineHold30dVnd: number;
  ownerGrossVnd: number;
  taxWithheldVnd: number;
  vatWithheldVnd: number;
  pitWithheldVnd: number;
  taxRateApplied: number;
  ownerCommissionVnd: number;
  rollingReserveHoldVnd: number;
  ownerEstimatedNetVnd: number;
  surchargeCaps: Record<string, number>;
  insuranceExclusions: string[];
  expiresAt: string;
}

@Injectable()
export class PricingService {
  private readonly quotes = new Map<string, PriceQuoteResult>();

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly vehiclesService: VehiclesService,
  ) {}

  createQuote(input: PriceQuoteInput): PriceQuoteResult {
    const now = input.now ?? new Date();
    if (input.endAt.getTime() <= input.startAt.getTime()) {
      throw new BadRequestException({
        code: 'INVALID_RENTAL_RANGE',
        message: 'endAt must be strictly after startAt.',
      });
    }

    const vehicle = this.vehiclesService.getVehicleById(input.vehicleId);
    const rentalDays = Math.max(
      1,
      Math.ceil((input.endAt.getTime() - input.startAt.getTime()) / (24 * 3600 * 1000)),
    );

    const deliveryFeeVnd = Math.max(0, Math.round(input.deliveryFeeVnd ?? 0));
    const voucherDiscountVnd = Math.max(0, Math.round(input.voucherDiscountVnd ?? 0));

    // Read ALL rates, caps, deposits, TTLs dynamically from system_configs
    const cR = this.systemConfigService.getNumber('pricing.commission.renter_rate');
    const cO = this.systemConfigService.getNumber('pricing.commission.owner_rate');
    const dailyInsuranceVnd = this.systemConfigService.getInteger(
      'pricing.insurance.daily_rate_vnd',
    );
    const vatRate = this.systemConfigService.getNumber('tax.self_drive.vat_rate');
    const pitRate = this.systemConfigService.getNumber('tax.self_drive.pit_rate');
    const totalTaxRate = Number((vatRate + pitRate).toFixed(6));

    const securityDepositVnd =
      vehicle.segment === VehicleSegment.LUXURY
        ? this.systemConfigService.getInteger('pricing.deposit.luxury_vnd')
        : this.systemConfigService.getInteger('pricing.deposit.standard_vnd');

    const bookingDepositRatio = this.systemConfigService.getNumber('pricing.booking_deposit_ratio');
    const shortNoticeHours = this.systemConfigService.getInteger(
      'pricing.short_notice_full_payment_hours',
    );
    const fineHold30dVnd = this.systemConfigService.getInteger('fines.deposit_hold_amount_vnd');

    const reserveRate = input.ownerIsTrusted
      ? this.systemConfigService.getNumber('reserve.trusted_owner_rate')
      : this.systemConfigService.getNumber('reserve.new_owner_rate');
    const reserveCapVnd = this.systemConfigService.getInteger('reserve.cap_vnd');

    const quoteTtlMinutes = this.systemConfigService.getInteger('ttl.price_quote_minutes');
    const insuranceDeductibleVnd = this.systemConfigService.getInteger(
      'pricing.insurance.deductible_vnd',
    );

    // [1] Customer All-in 2-layer waterfall (integer VND)
    const effectiveDailyRateVnd =
      input.overrideDailyBaseRateVnd !== undefined
        ? Math.round(input.overrideDailyBaseRateVnd)
        : vehicle.dailyBaseRateVnd;
    const rentalBaseVnd = Math.round(effectiveDailyRateVnd * rentalDays);
    const renterServiceFeeVnd = Math.round(rentalBaseVnd * cR);
    const insuranceFeeVnd = Math.round(dailyInsuranceVnd * rentalDays);
    const totalCustomerVnd = Math.max(
      0,
      rentalBaseVnd + renterServiceFeeVnd + insuranceFeeVnd + deliveryFeeVnd - voucherDiscountVnd,
    );
    const dailyAllInVnd = Math.round(
      (rentalBaseVnd + renterServiceFeeVnd + insuranceFeeVnd) / rentalDays,
    );

    const hoursUntilPickup = (input.startAt.getTime() - now.getTime()) / (3600 * 1000);
    const isShortNoticeFullPayment = hoursUntilPickup < shortNoticeHours;
    const bookingDeposit30Vnd = isShortNoticeFullPayment
      ? totalCustomerVnd
      : Math.round(totalCustomerVnd * bookingDepositRatio);
    const remainingRental70Vnd = totalCustomerVnd - bookingDeposit30Vnd;

    // [2] Owner gross, ND 117/2025 tax withholding, commission, rolling reserve (integer VND)
    const ownerGrossVnd = rentalBaseVnd + deliveryFeeVnd;
    const taxWithheldVnd = Math.round(ownerGrossVnd * totalTaxRate);
    const vatWithheldVnd = Math.round(ownerGrossVnd * vatRate);
    const pitWithheldVnd = taxWithheldVnd - vatWithheldVnd;
    const ownerCommissionVnd = Math.round(rentalBaseVnd * cO);
    const rollingReserveHoldVnd = Math.min(Math.round(ownerGrossVnd * reserveRate), reserveCapVnd);
    const ownerEstimatedNetVnd =
      ownerGrossVnd - taxWithheldVnd - ownerCommissionVnd - rollingReserveHoldVnd;

    const surchargeCaps: Record<string, number> = {
      lateHourlyCapVnd: this.systemConfigService.getInteger('surcharge.late_hourly_cap_vnd'),
      overKmRateCapVnd: this.systemConfigService.getInteger('surcharge.over_km_rate_cap_vnd'),
      cleaningFeeCapVnd: this.systemConfigService.getInteger('surcharge.cleaning_fee_cap_vnd'),
      evKwhUnitPriceVnd: this.systemConfigService.getInteger('ev.kwh_unit_price_vnd'),
      kmLimitPerDay: vehicle.kmLimitPerDay,
    };

    const insuranceExclusions = [
      'Người điều khiển có nồng độ cồn hoặc chất kích thích trái phép',
      'Người điều khiển không có GPLX hợp lệ theo hạng xe hoặc chưa eKYC trên hợp đồng',
      'Hành vi cố ý gây thiệt hại, đua xe, chở quá tải hoặc lạm dụng tín nhiệm chiếm đoạt tài sản',
      `Mức khấu trừ tối đa ${insuranceDeductibleVnd.toLocaleString('vi-VN')}đ/vụ chỉ áp dụng với sự kiện được DNBH chấp nhận bồi thường; trường hợp loại trừ khách bồi thường theo hợp đồng`,
    ];

    const quote: PriceQuoteResult = {
      priceQuoteId: randomUUID(),
      vehicleId: vehicle.id,
      rentalDays,
      dailyBaseRateVnd: effectiveDailyRateVnd,
      dailyAllInVnd,
      rentalBaseVnd,
      deliveryFeeVnd,
      renterServiceFeeVnd,
      insuranceFeeVnd,
      voucherDiscountVnd,
      totalCustomerVnd,
      securityDepositVnd,
      bookingDeposit30Vnd,
      remainingRental70Vnd,
      isShortNoticeFullPayment,
      fineHold30dVnd,
      ownerGrossVnd,
      taxWithheldVnd,
      vatWithheldVnd,
      pitWithheldVnd,
      taxRateApplied: totalTaxRate,
      ownerCommissionVnd,
      rollingReserveHoldVnd,
      ownerEstimatedNetVnd,
      surchargeCaps,
      insuranceExclusions,
      expiresAt: new Date(now.getTime() + quoteTtlMinutes * 60 * 1000).toISOString(),
    };

    this.quotes.set(quote.priceQuoteId, quote);
    return quote;
  }

  getValidQuote(priceQuoteId: string, now: Date = new Date()): PriceQuoteResult {
    const quote = this.quotes.get(priceQuoteId);
    if (!quote) {
      throw new NotFoundException({
        code: 'PRICE_QUOTE_NOT_FOUND',
        message: `Price quote ${priceQuoteId} not found.`,
      });
    }
    if (new Date(quote.expiresAt).getTime() <= now.getTime()) {
      throw new BadRequestException({
        code: 'PRICE_QUOTE_EXPIRED',
        message: `Price quote ${priceQuoteId} has expired. Request a new server quote.`,
      });
    }
    return quote;
  }
}
