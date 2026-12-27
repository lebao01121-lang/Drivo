import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/discovery_entities.dart';

/// Block 2 — Thẻ tìm kiếm trung tâm nổi bật (`#FFFFFF`, radius `20dp`) trên Trang chủ:
/// - Tiêu đề `Bạn muốn đi đâu hôm nay?` & phụ đề `Tìm xe tự lái & xe điện, không giữ cọc`,
/// - 4 chip chế độ dịch vụ (`Xe tự lái`, `Xe điện EV`, `Có tài xế`, `Tiện chuyến`),
/// - Ô chọn điểm nhận xe, ô chọn ngày giờ khối 24h, công tắc `Miễn thế chấp tiền mặt (Zero Cọc)`,
/// - Nút CTA viên thuốc `TÌM XE NGAY` toàn chiều rộng.
class HeroSearchCard extends StatelessWidget {
  const HeroSearchCard({
    required this.criteria,
    required this.onSelectServiceMode,
    required this.onTapPickupLocation,
    required this.onTapDateTimeRange,
    required this.onToggleZeroDeposit,
    required this.onTapSearch,
    super.key,
  });

  final SearchFilterCriteria criteria;
  final ValueChanged<ServiceMode> onSelectServiceMode;
  final VoidCallback onTapPickupLocation;
  final VoidCallback onTapDateTimeRange;
  final ValueChanged<bool> onToggleZeroDeposit;
  final VoidCallback onTapSearch;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        key: const Key('home_hero_search_card'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: DrivoHomeTokens.surfaceWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: DrivoHomeTokens.cardBorder, width: 1.0),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x140F2336),
              blurRadius: 20,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              'Bạn muốn đi đâu hôm nay?',
              style: TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
                color: DrivoHomeTokens.deepNavy,
              ),
            ),
            const SizedBox(height: 3),
            const Text(
              'Tìm xe tự lái & xe điện, không giữ cọc',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w400,
                color: DrivoHomeTokens.mutedGray,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 34,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (var i = 0; i < ServiceMode.values.length; i++)
                      Padding(
                        padding: EdgeInsets.only(
                          right: i == ServiceMode.values.length - 1 ? 0 : 8,
                        ),
                        child: _ServiceModeChip(
                          key: Key(
                            'home_service_mode_${ServiceMode.values[i].name}',
                          ),
                          mode: ServiceMode.values[i],
                          isSelected:
                              criteria.serviceMode == ServiceMode.values[i],
                          onTap: () =>
                              onSelectServiceMode(ServiceMode.values[i]),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _SearchFieldBox(
              key: const Key('home_pickup_location_box'),
              onTap: onTapPickupLocation,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.location_on_rounded,
                    size: 20,
                    color: DrivoHomeTokens.deepNavy,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          'Điểm nhận: ${criteria.pickupAddress}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.2,
                            fontWeight: FontWeight.w600,
                            color: DrivoHomeTokens.deepNavy,
                          ),
                        ),
                        const SizedBox(height: 1),
                        const Text(
                          'Hỗ trợ giao xe tận nơi',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w400,
                            color: DrivoHomeTokens.mutedGray,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _SearchFieldBox(
              key: const Key('home_datetime_box'),
              height: 46,
              onTap: onTapDateTimeRange,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: DrivoHomeTokens.deepNavy,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      criteria.formattedDateRangeVi,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.2,
                        fontWeight: FontWeight.w600,
                        color: DrivoHomeTokens.deepNavy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _SearchFieldBox(
              height: 46,
              padding: const EdgeInsets.only(left: 12, right: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'Miễn thế chấp tiền mặt (Zero Cọc)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: DrivoHomeTokens.deepNavy,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Transform.scale(
                    scale: 0.88,
                    child: Switch(
                      key: const Key('home_zero_deposit_switch'),
                      value: criteria.zeroDepositOnly,
                      onChanged: onToggleZeroDeposit,
                      activeThumbColor: DrivoHomeTokens.surfaceWhite,
                      activeTrackColor: DrivoHomeTokens.emeraldGreen,
                      inactiveThumbColor: DrivoHomeTokens.surfaceWhite,
                      inactiveTrackColor: DrivoHomeTokens.chipBorder,
                      trackOutlineColor: const WidgetStatePropertyAll<Color>(
                        Colors.transparent,
                      ),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 48,
              child: FilledButton(
                key: const Key('home_search_cta_btn'),
                style: FilledButton.styleFrom(
                  backgroundColor: DrivoHomeTokens.electricTeal,
                  foregroundColor: DrivoHomeTokens.surfaceWhite,
                  elevation: 0,
                  shadowColor: Colors.transparent,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                ),
                onPressed: onTapSearch,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: DrivoHomeTokens.surfaceWhite,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'TÌM XE NGAY',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceModeChip extends StatelessWidget {
  const _ServiceModeChip({
    required this.mode,
    required this.isSelected,
    required this.onTap,
    super.key,
  });

  final ServiceMode mode;
  final bool isSelected;
  final VoidCallback onTap;

  IconData get _icon => switch (mode) {
    ServiceMode.selfDrive => Icons.directions_car_outlined,
    ServiceMode.ev => Icons.ev_station_outlined,
    ServiceMode.chauffeur => Icons.person_pin_outlined,
    ServiceMode.emptyLeg => Icons.commute_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(17),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected
              ? DrivoHomeTokens.activeChipFill
              : DrivoHomeTokens.surfaceWhite,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: isSelected
                ? DrivoHomeTokens.electricTeal
                : DrivoHomeTokens.chipBorder,
            width: isSelected ? 1.2 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              _icon,
              size: 15,
              color: isSelected
                  ? DrivoHomeTokens.deepNavy
                  : DrivoHomeTokens.bodySlate,
            ),
            const SizedBox(width: 5),
            Text(
              mode.labelVi,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? DrivoHomeTokens.deepNavy
                    : DrivoHomeTokens.gasTagText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchFieldBox extends StatelessWidget {
  const _SearchFieldBox({
    required this.child,
    required this.padding,
    this.height,
    this.onTap,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double? height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final container = Container(
      height: height,
      padding: padding,
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: DrivoHomeTokens.surfaceWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DrivoHomeTokens.cardBorder, width: 1.0),
      ),
      child: child,
    );

    if (onTap == null) {
      return container;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: container,
      ),
    );
  }
}
