import { Module } from '@nestjs/common';
import { HealthController } from './common/health.controller';
import { AdminModule } from './modules/admin/admin.module';
import { AuthModule } from './modules/auth/auth.module';
import { B2bCorporateModule } from './modules/b2b-corporate/b2b-corporate.module';
import { BookingsModule } from './modules/bookings/bookings.module';
import { ChatModule } from './modules/chat/chat.module';
import { EkycModule } from './modules/ekyc/ekyc.module';
import { FeatureFlagsModule } from './modules/feature-flags/feature-flags.module';
import { TrafficFinesModule } from './modules/fines/traffic-fines.module';
import { FleetSaasModule } from './modules/fleet-saas/fleet-saas.module';
import { GrowthModule } from './modules/growth/growth.module';
import { PaymentGuaranteeModule } from './modules/guarantee/payment-guarantee.module';
import { HandoverModule } from './modules/handover/handover.module';
import { IotSecurityModule } from './modules/iot-security/iot-security.module';
import { KeylessHourlyModule } from './modules/keyless-hourly/keyless-hourly.module';
import { LedgerModule } from './modules/ledger/ledger.module';
import { MediaModule } from './modules/media/media.module';
import { NotificationsModule } from './modules/notifications/notifications.module';
import { PaymentsModule } from './modules/payments/payments.module';
import { PricingModule } from './modules/pricing/pricing.module';
import { ReviewsModule } from './modules/reviews/reviews.module';
import { SecurityModule } from './modules/security/security.module';
import { SeoModule } from './modules/seo/seo.module';
import { SecurityOperationsCenterModule } from './modules/soc-security/soc-security.module';
import { SystemConfigModule } from './modules/system-config/system-config.module';
import { TrustScoreModule } from './modules/trust-score/trust-score.module';
import { V15ExperienceModule } from './modules/v15-experience/v15-experience.module';
import { V20GlobalModule } from './modules/v20-global/v20-global.module';
import { V20IntelligenceModule } from './modules/v20-intelligence/v20-intelligence.module';
import { VehiclesModule } from './modules/vehicles/vehicles.module';
import { YellowPlateTransportModule } from './modules/yellow-plate-transport/yellow-plate-transport.module';
import { ObservabilityModule } from './observability/observability.module';

@Module({
  imports: [
    SystemConfigModule,
    SecurityModule,
    FeatureFlagsModule,
    NotificationsModule,
    AuthModule,
    EkycModule,
    VehiclesModule,
    PricingModule,
    LedgerModule,
    BookingsModule,
    PaymentsModule,
    MediaModule,
    HandoverModule,
    ChatModule,
    TrafficFinesModule,
    ReviewsModule,
    SeoModule,
    // V1.5 Modules (Workstreams 1-7)
    TrustScoreModule,
    PaymentGuaranteeModule,
    GrowthModule,
    FleetSaasModule,
    V15ExperienceModule,
    IotSecurityModule,
    AdminModule,
    // V2.0 Modules (Workstreams 1-6)
    KeylessHourlyModule,
    SecurityOperationsCenterModule,
    YellowPlateTransportModule,
    B2bCorporateModule,
    V20IntelligenceModule,
    V20GlobalModule,
    // Phase 4 SRE Observability & Continuous Invariant Verifier
    ObservabilityModule,
  ],
  controllers: [HealthController],
})
export class AppModule {}
