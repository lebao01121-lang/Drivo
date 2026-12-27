import { Injectable } from '@nestjs/common';
import { SystemConfigService } from '../system-config/system-config.service';

const HANDOVER_CHECKPOINTS_BILINGUAL = [
  { code: 'FRONT_BUMPER', labelVi: 'Cản trước & lưới tản nhiệt', labelEn: 'Front bumper & grille' },
  { code: 'REAR_BUMPER', labelVi: 'Cản sau & cảm biến lùi', labelEn: 'Rear bumper & parking sensors' },
  { code: 'LEFT_FRONT_DOOR', labelVi: 'Cửa trước bên trái', labelEn: 'Front-left door & fender' },
  { code: 'LEFT_REAR_DOOR', labelVi: 'Cửa sau bên trái', labelEn: 'Rear-left door & quarter panel' },
  { code: 'RIGHT_FRONT_DOOR', labelVi: 'Cửa trước bên phải', labelEn: 'Front-right door & fender' },
  { code: 'RIGHT_REAR_DOOR', labelVi: 'Cửa sau bên phải', labelEn: 'Rear-right door & quarter panel' },
  { code: 'ROOF_GLASS', labelVi: 'Nóc xe & cửa sổ trời', labelEn: 'Roof & sunroof glass' },
  { code: 'WINDSHIELD', labelVi: 'Kính chắn gió trước & sau', labelEn: 'Front & rear windshield' },
  { code: 'WHEELS_TIRES', labelVi: '4 mâm lốp & độ mòn gai', labelEn: 'All 4 wheels & tire tread' },
  { code: 'DASHBOARD_ODO', labelVi: 'Bảng đồng hồ ODO thực tế', labelEn: 'Instrument cluster & ODO km' },
  { code: 'FUEL_SOC_GAUGE', labelVi: 'Mức nhiên liệu / %Pin EV (SoC)', labelEn: 'Fuel level / EV %SoC gauge' },
  { code: 'INTERIOR_FRONT', labelVi: 'Khoang lái & màn hình trung tâm', labelEn: 'Front cabin & infotainment' },
  { code: 'INTERIOR_REAR', labelVi: 'Hàng ghế sau & trần xe', labelEn: 'Rear seats & headliner' },
  { code: 'TRUNK_SPARE', labelVi: 'Cốp sau, lốp dự phòng & bộ sạc', labelEn: 'Trunk, spare kit & EV charger' },
  { code: 'DOCUMENTS_REG', labelVi: 'Giấy tờ xe, đăng kiểm & TNDS', labelEn: 'Registration, inspection & TPL' },
  { code: 'KEYS_IOT_BOX', labelVi: 'Chìa khóa vật lý / Hộp khóa IoT', labelEn: 'Physical key / IoT Key-box' },
];

@Injectable()
export class BilingualDocumentsService {
  constructor(private readonly systemConfigService: SystemConfigService) {}

  getBilingualDocuments(bookingId: string, locale: 'vi' | 'en' | 'both' = 'both') {
    const minCheckpoints = this.systemConfigService.getInteger('handover.min_required_points');
    const deductibleVnd = this.systemConfigService.getInteger('pricing.insurance.deductible_vnd');
    const lateGraceMinutes = this.systemConfigService.getInteger('surcharge.late_grace_minutes');
    const socTolerance = this.systemConfigService.getNumber('ev.soc_tolerance_percent');

    const contractNumber = `DRIVO-EC-${bookingId.slice(0, 8).toUpperCase()}`;

    return {
      bookingId,
      locale,
      electronicContract: {
        contractNumber,
        titleVi: 'HỢP ĐỒNG THUÊ XE Ô TÔ ĐIỆN TỬ SONG NGỮ (DRIVO)',
        titleEn: 'BILINGUAL ELECTRONIC CAR RENTAL AGREEMENT (DRIVO)',
        clausesVi: [
          'Điều 1: Phạm vi thuê xe ô tô hợp pháp tại Việt Nam; tuyệt đối không sử dụng xe cho mục đích trái pháp luật hoặc sang nhượng bên thứ ba.',
          'Điều 2: Thanh toán All-in 100% qua cổng TGTT/Ngân hàng được cấp phép; minh bạch thuế theo NĐ 117/2025.',
          `Điều 3: Phụ phí trả trễ miễn phí ${lateGraceMinutes} phút đầu; đối soát pin EV theo dung sai ±${socTolerance}% SoC.`,
          'Điều 4: Bàn giao xe bằng biên bản ảnh/video tối thiểu 16 điểm lưu trữ bất biến (WORM) làm cơ sở giải quyết tranh chấp.',
        ],
        clausesEn: [
          'Article 1: Legal car rental scope in Vietnam; strictly prohibited from unlawful use or unauthorized sub-leasing to third parties.',
          'Article 2: 100% transparent All-in payment routed via licensed Payment Intermediary / Bank with statutory tax compliance.',
          `Article 3: Late return includes a ${lateGraceMinutes}-minute free grace window; EV battery reconciled within ±${socTolerance}% SoC tolerance.`,
          'Article 4: Handover documented via 16+ checkpoint photos/video stored in immutable WORM storage for transparent dispute resolution.',
        ],
      },
      handoverReportTemplate: {
        minCheckpoints,
        checkpoints: HANDOVER_CHECKPOINTS_BILINGUAL,
      },
      insuranceExclusions: {
        deductibleVnd,
        itemsVi: [
          `Mức miễn thường bảo hiểm vật chất chuyến đi tối đa ${deductibleVnd.toLocaleString('vi-VN')} VND/vụ được DNBH chấp thuận.`,
          'Loại trừ bảo hiểm: Lái xe có nồng độ cồn (> 0) hoặc chất kích thích.',
          'Loại trừ bảo hiểm: Người cầm lái không có tên trong Danh sách tài xế ủy quyền hoặc không đủ GPLX hợp lệ tại Việt Nam.',
          'Loại trừ bảo hiểm: Cố tình đi vào vùng ngập nước gây thủy kích động cơ hoặc vi phạm giao thông cố ý.',
        ],
        itemsEn: [
          `Maximum trip comprehensive insurance deductible is ${deductibleVnd.toLocaleString('en-US')} VND per insurer-approved claim.`,
          'Exclusion: Driving with any blood alcohol concentration (> 0) or under the influence of narcotics.',
          'Exclusion: Operating the vehicle by an unauthorized driver or without a legally valid driving license in Vietnam.',
          'Exclusion: Deliberately driving into flooded roads causing hydro-lock engine damage or willful traffic violations.',
        ],
      },
    };
  }
}
