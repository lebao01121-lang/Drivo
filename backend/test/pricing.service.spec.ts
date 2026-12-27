import { PricingService } from '../src/modules/pricing/pricing.service';
import { SystemConfigService } from '../src/modules/system-config/system-config.service';
import { VehiclesService } from '../src/modules/vehicles/vehicles.service';

describe('PricingService (All-in 2-layer waterfall & dynamic system_configs)', () => {
  let systemConfig: SystemConfigService;
  let vehiclesService: VehiclesService;
  let pricingService: PricingService;

  beforeEach(() => {
    systemConfig = new SystemConfigService();
    vehiclesService = new VehiclesService(systemConfig);
    pricingService = new PricingService(systemConfig, vehiclesService);
  });

  it('computes exact integer VND All-in waterfall matching lotrinh §7.1 & BRS §5.1', () => {
    const now = new Date('2026-12-10T08:00:00Z');
    const startAt = new Date('2026-12-15T08:00:00Z'); // > 24h lead time
    const endAt = new Date('2026-12-18T08:00:00Z'); // 3 days

    // veh-hcm-001: dailyBaseRateVnd = 900,000 VND, STANDARD segment
    const quote = pricingService.createQuote({
      vehicleId: 'veh-hcm-001',
      startAt,
      endAt,
      deliveryFeeVnd: 100000,
      ownerIsTrusted: false,
      now,
    });

    expect(quote.rentalDays).toBe(3);
    expect(quote.rentalBaseVnd).toBe(2700000); // R
    expect(quote.renterServiceFeeVnd).toBe(162000); // 6% of 2,700,000
    expect(quote.insuranceFeeVnd).toBe(270000); // 90,000 x 3
    expect(quote.deliveryFeeVnd).toBe(100000); // D
    expect(quote.totalCustomerVnd).toBe(3232000); // R + c_r*R + I + D
    expect(quote.dailyAllInVnd).toBe(1044000); // (2,700,000 + 162,000 + 270,000) / 3
    expect(quote.isShortNoticeFullPayment).toBe(false);
    expect(quote.bookingDeposit30Vnd).toBe(Math.round(3232000 * 0.3));
    expect(quote.remainingRental70Vnd).toBe(quote.totalCustomerVnd - quote.bookingDeposit30Vnd);
    expect(quote.securityDepositVnd).toBe(15000000);

    // Owner waterfall: Owner_Gross = R + D = 2,800,000
    expect(quote.ownerGrossVnd).toBe(2800000);
    expect(quote.taxWithheldVnd).toBe(280000); // 10% (5% GTGT + 5% TNCN)
    expect(quote.vatWithheldVnd).toBe(140000);
    expect(quote.pitWithheldVnd).toBe(140000);
    expect(quote.ownerCommissionVnd).toBe(162000); // 6% of R
    expect(quote.rollingReserveHoldVnd).toBe(280000); // 10% new owner
    expect(quote.ownerEstimatedNetVnd).toBe(2800000 - 280000 - 162000 - 280000);
    expect(Number.isInteger(quote.totalCustomerVnd)).toBe(true);
  });

  it('recalculates dynamically when system_configs change (zero hard-coding)', () => {
    systemConfig.updateConfig('tax.self_drive.vat_rate', 0.05);
    systemConfig.updateConfig('tax.self_drive.pit_rate', 0.02); // 7% service scenario
    systemConfig.updateConfig('pricing.commission.renter_rate', 0.08);
    systemConfig.updateConfig('reserve.trusted_owner_rate', 0.03);

    const now = new Date('2026-12-10T08:00:00Z');
    const quote = pricingService.createQuote({
      vehicleId: 'veh-hcm-001',
      startAt: new Date('2026-12-15T08:00:00Z'),
      endAt: new Date('2026-12-17T08:00:00Z'), // 2 days -> R = 1,800,000
      ownerIsTrusted: true,
      now,
    });

    expect(quote.renterServiceFeeVnd).toBe(144000); // 8% of 1,800,000
    expect(quote.taxRateApplied).toBe(0.07);
    expect(quote.taxWithheldVnd).toBe(126000); // 7% of 1,800,000
    expect(quote.rollingReserveHoldVnd).toBe(54000); // 3% trusted owner
  });

  it('requires 100% immediate payment when pickup is < 24h away and enforces 15m quote TTL', () => {
    const now = new Date('2026-12-10T08:00:00Z');
    const quote = pricingService.createQuote({
      vehicleId: 'veh-hcm-001',
      startAt: new Date('2026-12-10T20:00:00Z'), // 12h away
      endAt: new Date('2026-12-11T20:00:00Z'),
      now,
    });

    expect(quote.isShortNoticeFullPayment).toBe(true);
    expect(quote.bookingDeposit30Vnd).toBe(quote.totalCustomerVnd);
    expect(quote.remainingRental70Vnd).toBe(0);

    // Valid at +10m
    expect(
      pricingService.getValidQuote(quote.priceQuoteId, new Date(now.getTime() + 10 * 60_000)),
    ).toBeDefined();

    // Expired at +16m
    expect(() =>
      pricingService.getValidQuote(quote.priceQuoteId, new Date(now.getTime() + 16 * 60_000)),
    ).toThrow(/expired/i);
  });
});
