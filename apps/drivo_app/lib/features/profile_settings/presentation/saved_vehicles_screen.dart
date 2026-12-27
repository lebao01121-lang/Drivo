import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../renter/discovery/application/renter_home_notifier.dart';
import '../../renter/discovery/domain/discovery_entities.dart';

/// Màn hình Xe đã lưu (`/r/saved`) hiển thị danh mục xe yêu thích của Khách thuê
/// lấy trực tiếp từ `renterHomeNotifierProvider` (giá nguyên VNĐ từ `Money`,
/// minh họa vector offline-first `DrivoVehicleGalleryArtwork` kích thước `96x64`).
class SavedVehiclesScreen extends ConsumerStatefulWidget {
  const SavedVehiclesScreen({super.key});

  @override
  ConsumerState<SavedVehiclesScreen> createState() =>
      _SavedVehiclesScreenState();
}

class _SavedVehiclesScreenState extends ConsumerState<SavedVehiclesScreen> {
  final Set<String> _savedVehicleIds = <String>{
    'veh_hcmc_vf6_01',
    'veh_hcmc_vf3_02',
    'veh_hcmc_cx5_03',
  };

  DrivoCarIllustrationKind _mapCarKind(VehicleIllustrationKey key) {
    return switch (key) {
      VehicleIllustrationKey.vf6BlueSuv => DrivoCarIllustrationKind.vf6BlueSuv,
      VehicleIllustrationKey.vf3YellowMiniSuv =>
        DrivoCarIllustrationKind.vf3YellowMiniSuv,
      VehicleIllustrationKey.cx5WhiteCrossover =>
        DrivoCarIllustrationKind.cx5WhiteCrossover,
    };
  }

  void _removeSaved(String vehicleId) {
    setState(() {
      _savedVehicleIds.remove(vehicleId);
    });
  }

  void _openVehicleDetail(String vehicleId) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push('/r/vehicles/$vehicleId'));
    }
  }

  void _goExplore() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/r/explore');
    }
  }

  @override
  Widget build(BuildContext context) {
    final homeState = ref.watch(renterHomeNotifierProvider);
    final savedVehicles = homeState.allVehicles
        .where((v) => _savedVehicleIds.contains(v.id))
        .toList(growable: false);

    return Scaffold(
      backgroundColor: DrivoCheckoutTokens.surfaceWhite,
      appBar: AppBar(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        surfaceTintColor: Colors.transparent,
        foregroundColor: DrivoCheckoutTokens.deepNavy,
        elevation: 0,
        scrolledUnderElevation: 0,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: DrivoCheckoutTokens.cardBorder,
          ),
        ),
        title: const Text(
          'Xe đã lưu',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: DrivoCheckoutTokens.deepNavy,
            letterSpacing: -0.2,
          ),
        ),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: DrivoTripStatusPill(
                key: const Key('saved_vehicles_count_pill'),
                label: '${savedVehicles.length} xe',
                tone: DrivoNoticeTone.info,
                icon: Icons.favorite_rounded,
              ),
            ),
          ),
        ],
      ),
      body: savedVehicles.isEmpty
          ? SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: DrivoEmptyStateCard(
                key: const Key('saved_vehicles_empty_state'),
                icon: Icons.favorite_border_rounded,
                title: 'Chưa có xe nào được lưu',
                message:
                    'Hãy đánh dấu những mẫu xe tự lái hoặc xe điện bạn quan tâm '
                    'để dễ dàng so sánh giá minh bạch và đặt nhanh cho chuyến kế tiếp.',
                actionLabel: 'Khám phá xe ngay',
                actionKey: const Key('saved_empty_explore_btn'),
                onAction: _goExplore,
              ),
            )
          : ListView.separated(
              key: const Key('saved_vehicles_list_view'),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              itemCount: savedVehicles.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final vehicle = savedVehicles[index];
                return _SavedVehicleCard(
                  vehicle: vehicle,
                  carKind: _mapCarKind(vehicle.illustrationKey),
                  onTap: () => _openVehicleDetail(vehicle.id),
                  onUnfavorite: () => _removeSaved(vehicle.id),
                );
              },
            ),
    );
  }
}

class _SavedVehicleCard extends StatelessWidget {
  const _SavedVehicleCard({
    required this.vehicle,
    required this.carKind,
    required this.onTap,
    required this.onUnfavorite,
  });

  final VehicleSummaryCard vehicle;
  final DrivoCarIllustrationKind carKind;
  final VoidCallback onTap;
  final VoidCallback onUnfavorite;

  @override
  Widget build(BuildContext context) {
    return DrivoSectionCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        key: Key('saved_vehicle_card_${vehicle.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              DrivoVehicleGalleryArtwork(
                carKind: carKind,
                angle: DrivoVehicleGalleryAngle.frontThreeQuarter,
                imageUrl: vehicle.imageUrl,
                width: 96,
                height: 64,
                borderRadius: BorderRadius.circular(10),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '${vehicle.name} (${vehicle.modelYear})',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: DrivoCheckoutTokens.deepNavy,
                              height: 1.25,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          key: Key('saved_unfavorite_btn_${vehicle.id}'),
                          onPressed: onUnfavorite,
                          tooltip: 'Bỏ lưu xe',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          icon: const Icon(
                            Icons.favorite_rounded,
                            size: 20,
                            color: DrivoCheckoutTokens.dangerRed,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: <Widget>[
                        _SpecChip(label: '${vehicle.seats} chỗ'),
                        _SpecChip(
                          label: vehicle.isEv ? 'Xe điện EV' : 'Xe xăng',
                          highlightEmerald: vehicle.isEv,
                        ),
                        if (vehicle.isZeroDepositEligible)
                          const _SpecChip(
                            label: 'Zero Cọc',
                            highlightEmerald: true,
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        const Icon(
                          Icons.location_on_outlined,
                          size: 13.5,
                          color: DrivoCheckoutTokens.mutedGray,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            vehicle.district,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.8,
                              color: DrivoCheckoutTokens.bodySlate,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: <InlineSpan>[
                                TextSpan(
                                  text: vehicle.dailyPrice.format(),
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: DrivoCheckoutTokens.electricTealDark,
                                  ),
                                ),
                                const TextSpan(
                                  text: ' / ngày',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: DrivoCheckoutTokens.mutedGray,
                                  ),
                                ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'Xem xe →',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: DrivoCheckoutTokens.electricTealDark,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpecChip extends StatelessWidget {
  const _SpecChip({required this.label, this.highlightEmerald = false});

  final String label;
  final bool highlightEmerald;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: highlightEmerald
            ? DrivoCheckoutTokens.emeraldSoftBg
            : DrivoCheckoutTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: highlightEmerald
              ? DrivoCheckoutTokens.emeraldSoftBorder
              : DrivoCheckoutTokens.cardBorder,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: highlightEmerald
              ? DrivoCheckoutTokens.emeraldDark
              : DrivoCheckoutTokens.bodySlate,
        ),
      ),
    );
  }
}
