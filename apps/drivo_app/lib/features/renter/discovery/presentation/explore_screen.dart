import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/env/app_env.dart';
import '../../../../core/config/feature_flags_provider.dart';
import '../../../../shared/domain/session_state.dart';
import '../../../dev_poc_lab/poc2_map/poc2_map_tab.dart';
import '../../../growth/domain/growth_entities.dart';
import '../application/discovery_notifier.dart';
import '../domain/discovery_entities.dart';

/// Màn hình Khám phá của Khách thuê (`/r/explore`, Sprint 3):
/// - Khung giá All-in 2 lớp chuẩn pháp lý (NO "giá cuối"),
/// - Bộ lọc cơ bản (AT/MT, EV, 7 chỗ, Instant Book),
/// - Chuyển đổi tức thì Danh sách ⇄ Bản đồ Vietmap (`MapAdapter` >= 55 FPS, làm mờ P2P),
/// - Giữ nguyên Banner Phase 0 PoC Lab chỉ hiển thị ở `env == dev`.
class ExploreScreen extends ConsumerWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = DrivoL10n.of(context);
    final theme = Theme.of(context);
    final env = ref.watch(appEnvProvider);
    final flags = ref.watch(featureFlagsProvider);
    final locale = ref.watch(sessionProvider.select((s) => s.locale));
    final discovery = ref.watch(discoveryNotifierProvider);
    final notifier = ref.read(discoveryNotifierProvider.notifier);
    final filter = discovery.filter;
    final activeScaleCity = DrivoCityCatalog.byCode(filter.cityCode);
    final isHanoi = filter.cityCode == DrivoCityCode.han.apiCode;

    if (filter.viewMode == DiscoveryViewMode.map) {
      return Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Bản đồ xe tự lái TP.HCM · ${filter.rentalDays24hBlock} ngày',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                FilledButton.tonalIcon(
                  key: const Key('explore_toggle_list_btn'),
                  onPressed: notifier.toggleViewMode,
                  icon: const Icon(Icons.view_list_outlined),
                  label: const Text('Danh sách'),
                ),
              ],
            ),
          ),
          const Expanded(child: Poc2MapTab()),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      children: <Widget>[
        DrivoRoleBanner(
          activeRole: DrivoUiRole.renter,
          onSwitchRole: () {
            ref.read(sessionProvider.notifier).switchRole(UserRole.owner);
          },
        ),
        if (env.isDev) ...<Widget>[
          const SizedBox(height: 8),
          Card(
            key: const Key('dev_poc_lab_banner'),
            color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.5),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.science_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Phase 0 PoC Lab (Chỉ hiển thị ở DEV)',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Kiểm thử 4 PoC: eKYC NFC, Bản đồ 2.000 pin >=55 FPS, Bàn giao 16 điểm offline & TGTT IPN.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('open_poc_lab_button'),
                    onPressed: () => context.push('/dev/poc-lab'),
                    child: const Text('Mở PoC Lab'),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l10n.isEnglish
                    ? 'Self-Drive Cars in ${activeScaleCity.nameEn}'
                    : 'Thuê xe tự lái tại ${activeScaleCity.code == 'SGN' ? 'TP.HCM' : activeScaleCity.nameVi}',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            OutlinedButton.icon(
              key: const Key('explore_locale_toggle_btn'),
              onPressed: () {
                final nextLocale = locale.languageCode == 'en'
                    ? DrivoLocales.vi
                    : DrivoLocales.en;
                ref.read(sessionProvider.notifier).setLocale(nextLocale);
              },
              icon: const Icon(Icons.translate, size: 16),
              label: Text(
                locale.languageCode == 'en' ? 'EN -> VI' : 'VI -> EN',
              ),
            ),
            const SizedBox(width: 6),
            FilledButton.tonalIcon(
              key: const Key('explore_toggle_map_btn'),
              onPressed: notifier.toggleViewMode,
              icon: const Icon(Icons.map_outlined),
              label: Text(l10n.isEnglish ? 'Map' : 'Bản đồ'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          l10n.transparentPricingNote,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        // Thanh chuyển đổi 5 thành phố V2.0 (SGN, HAN, DAD, CXR, PQC)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              ChoiceChip(
                key: const Key('explore_city_sgn'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: Text(l10n.isEnglish ? 'Ho Chi Minh City' : 'TP.HCM'),
                selected: filter.cityCode == 'SGN',
                onSelected: (_) => notifier.switchCity(DrivoCityCode.sgn),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                key: const Key('explore_city_han'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: Text(
                  flags.isHanoiExpansionEnabled
                      ? (l10n.isEnglish ? 'Hanoi' : 'Hà Nội')
                      : 'Hà Nội (Gate 1)',
                ),
                selected: isHanoi,
                onSelected: flags.isHanoiExpansionEnabled
                    ? (_) => notifier.switchCity(DrivoCityCode.han)
                    : null,
              ),
              for (final city in const <DrivoScaleCity>[
                DrivoCityCatalog.dad,
                DrivoCityCatalog.cxr,
                DrivoCityCatalog.pqc,
              ]) ...<Widget>[
                const SizedBox(width: 6),
                ChoiceChip(
                  key: Key('explore_city_${city.code.toLowerCase()}'),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  label: Text(city.displayNameForLocale(locale.languageCode)),
                  selected: filter.cityCode == city.code,
                  onSelected: (_) => notifier.switchScaleCity(city),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 4),
        // Lối vào dịch vụ V2.0 (Chauffeur, Empty-Leg, RFQ, B2B Driver, Passport KYC)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              if (flags.isChauffeurYellowPlateEnabled) ...<Widget>[
                ActionChip(
                  key: const Key('explore_open_chauffeur_btn'),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  avatar: const Icon(Icons.local_taxi_outlined, size: 16),
                  label: Text(l10n.chauffeurServiceTitle),
                  onPressed: () => context.push('/r/chauffeur'),
                ),
                const SizedBox(width: 6),
              ],
              if (flags.isEmptyLegCharterEnabled) ...<Widget>[
                ActionChip(
                  key: const Key('explore_open_empty_leg_btn'),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  avatar: const Icon(Icons.alt_route_outlined, size: 16),
                  label: Text(l10n.emptyLegServiceTitle),
                  onPressed: () => context.push('/r/empty-leg'),
                ),
                const SizedBox(width: 6),
              ],
              if (flags.isRfqEventsEnabled) ...<Widget>[
                ActionChip(
                  key: const Key('explore_open_rfq_btn'),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  avatar: const Icon(Icons.event_note_outlined, size: 16),
                  label: Text(l10n.rfqEventsServiceTitle),
                  onPressed: () => context.push('/r/rfq'),
                ),
                const SizedBox(width: 6),
              ],
              if (flags.isB2bPortalEnabled) ...<Widget>[
                ActionChip(
                  key: const Key('explore_open_b2b_driver_btn'),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  avatar: const Icon(Icons.business_center_outlined, size: 16),
                  label: Text(l10n.b2bDriverPortalTitle),
                  onPressed: () => context.push('/b2b/driver'),
                ),
                const SizedBox(width: 6),
              ],
              if (flags.isPassportIcao9303Enabled) ...<Widget>[
                ActionChip(
                  key: const Key('explore_open_passport_kyc_btn'),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  avatar: const Icon(Icons.travel_explore_outlined, size: 16),
                  label: Text(l10n.isEnglish ? 'Passport NFC' : 'Hộ chiếu NFC'),
                  onPressed: () => context.push('/ekyc/passport'),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 4),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              ActionChip(
                key: const Key('explore_open_growth_btn'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                avatar: const Icon(Icons.local_offer_outlined, size: 16),
                label: Text(l10n.promoVaultTitle),
                onPressed: () => context.push('/r/growth'),
              ),
              const SizedBox(width: 6),
              ActionChip(
                key: const Key('explore_open_trust_btn'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                avatar: const Icon(Icons.verified_user_outlined, size: 16),
                label: const Text('Tín nhiệm'),
                onPressed: () => context.push('/r/trust'),
              ),
              const SizedBox(width: 6),
              FilterChip(
                key: const Key('filter_chip_at'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: const Text('Số tự động (AT)'),
                selected: filter.transmission == VehicleTransmission.at,
                onSelected: (selected) {
                  notifier.updateFilter(
                    selected
                        ? filter.copyWith(transmission: VehicleTransmission.at)
                        : filter.copyWith(clearTransmission: true),
                  );
                },
              ),
              const SizedBox(width: 6),
              FilterChip(
                key: const Key('filter_chip_mt'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: const Text('Số sàn (MT)'),
                selected: filter.transmission == VehicleTransmission.mt,
                onSelected: (selected) {
                  notifier.updateFilter(
                    selected
                        ? filter.copyWith(transmission: VehicleTransmission.mt)
                        : filter.copyWith(clearTransmission: true),
                  );
                },
              ),
              const SizedBox(width: 6),
              FilterChip(
                key: const Key('filter_chip_ev'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: const Text('Xe điện (EV)'),
                selected: filter.fuelType == VehicleFuelType.ev,
                onSelected: (selected) {
                  notifier.updateFilter(
                    selected
                        ? filter.copyWith(fuelType: VehicleFuelType.ev)
                        : filter.copyWith(clearFuelType: true),
                  );
                },
              ),
              const SizedBox(width: 6),
              FilterChip(
                key: const Key('filter_chip_7seats'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: const Text('7 chỗ'),
                selected: filter.minSeats == 7,
                onSelected: (selected) {
                  notifier.updateFilter(
                    selected
                        ? filter.copyWith(minSeats: 7)
                        : filter.copyWith(clearMinSeats: true),
                  );
                },
              ),
              const SizedBox(width: 6),
              FilterChip(
                key: const Key('filter_chip_instant'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: const Text('Đặt ngay (Instant Book)'),
                selected: filter.instantBookOnly,
                onSelected: (selected) {
                  notifier.updateFilter(
                    filter.copyWith(instantBookOnly: selected),
                  );
                },
              ),
            ],
          ),
        ),
        if (filter.fuelType == VehicleFuelType.ev) ...<Widget>[
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                FilterChip(
                  key: const Key('filter_ev_range_350'),
                  label: const Text('Tầm chạy >= 350 km'),
                  selected: filter.minEvRangeKm == 350,
                  onSelected: (selected) {
                    notifier.updateFilter(
                      selected
                          ? filter.copyWith(minEvRangeKm: 350)
                          : filter.copyWith(clearMinEvRange: true),
                    );
                  },
                ),
                const SizedBox(width: 6),
                FilterChip(
                  key: const Key('filter_ev_port_ccs2'),
                  label: const Text('Cổng sạc CCS2 DC/AC'),
                  selected: filter.chargingPort == 'CCS2_DC_AC',
                  onSelected: (selected) {
                    notifier.updateFilter(
                      selected
                          ? filter.copyWith(chargingPort: 'CCS2_DC_AC')
                          : filter.copyWith(clearChargingPort: true),
                    );
                  },
                ),
                const SizedBox(width: 6),
                FilterChip(
                  key: const Key('filter_ev_battery_70'),
                  label: const Text('Pin >= 70 kWh'),
                  selected: filter.minBatteryKwh == 70,
                  onSelected: (selected) {
                    notifier.updateFilter(
                      selected
                          ? filter.copyWith(minBatteryKwh: 70)
                          : filter.copyWith(clearMinBattery: true),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        for (final vehicle in discovery.filteredVehicles)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: RepaintBoundary(
              child: Card(
                key: Key('vehicle_card_${vehicle.id}'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => context.push('/r/vehicle/${vehicle.id}'),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                vehicle.title,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Chip(
                              label: Text(
                                vehicle.instantBookEnabled
                                    ? 'Instant Book'
                                    : env.environment.name.toUpperCase(),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          vehicle.isP2pBlurred
                              ? '${vehicle.district} · Vị trí chính xác mở sau khi đặt cọc (làm mờ ${vehicle.blurRadiusMeters}m)'
                              : '${vehicle.district} · Bãi xe đối tác · ${vehicle.seats} chỗ · ${vehicle.transmission.name.toUpperCase()}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        DrivoPriceBadge(
                          dailyAllInPrice: Money.vnd(vehicle.dailyAllInVnd),
                          tripTotalPrice: Money.vnd(
                            vehicle.standardTripTotalVnd,
                          ),
                          days: vehicle.standardTripDays,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                'Bảo hiểm vật chất theo chuyến · Phụ phí vượt km/quá giờ có trần công bố trước',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Màn hình Danh mục đầy đủ toàn bộ xe mở từ nút `Xem tất cả →` trên Trang chủ.
class RenterCatalogScreen extends StatelessWidget {
  const RenterCatalogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tất cả xe trống')),
      body: const ExploreScreen(),
    );
  }
}
