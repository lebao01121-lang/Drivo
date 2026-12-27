export type Locale = 'vi' | 'en';

export interface MarketplaceTranslations {
  brandSubtitle: string;
  nav: {
    searchWeb: string;
    chauffeur: string;
    emptyLeg: string;
    rfqEvents: string;
    evHub: string;
    b2bPortal: string;
    adminPortal: string;
    cities: string;
  };
  cityStrip: {
    chooseCity: string;
    openApp: string;
    universalLink: string;
  };
  hero: {
    badge: string;
    title: string;
    legalLabel: string;
    description: string;
    ctaSearch: string;
    ctaChauffeur: string;
    ctaB2b: string;
    ctaEv: string;
    statCitiesLabel: string;
    statCitiesVal: string;
    statPaymentLabel: string;
    statPaymentVal: string;
    statHandoverLabel: string;
    statHandoverVal: string;
    statTransportLabel: string;
    statTransportVal: string;
  };
  pricingCard: {
    badge: string;
    days3: string;
    layer1Title: string;
    perDayAllIn: string;
    standard3dPrefix: string;
    standard3dSuffix: string;
    layer2Title: string;
    baseRental: string;
    platformFee: string;
    insurance: string;
    totalTrip: string;
    guarantee: string;
    tryBook: string;
  };
  transportShowcase: {
    eyebrow: string;
    title: string;
    subtitle: string;
    chauffeurTitle: string;
    chauffeurDesc: string;
    chauffeurCta: string;
    emptyLegTitle: string;
    emptyLegDesc: string;
    emptyLegCta: string;
    rfqTitle: string;
    rfqDesc: string;
    rfqCta: string;
  };
  citiesShowcase: {
    eyebrow: string;
    title: string;
    subtitle: string;
    viewCity: string;
  };
  b2bBanner: {
    badge: string;
    title: string;
    desc: string;
    ctaPortal: string;
    ctaLongTerm: string;
    ctaAdmin: string;
  };
  footer: {
    about: string;
    exploreTitle: string;
    complianceTitle: string;
    copyright: string;
    b2bLink: string;
    adminLink: string;
  };
  b2b: {
    portalName: string;
    portalSubtitle: string;
    navOverview: string;
    navEmployees: string;
    navBookings: string;
    navBilling: string;
    roleLabel: string;
    creditLimitLabel: string;
    postpaidUsedLabel: string;
    availableHeadroom: string;
    guaranteeLabel: string;
    backMarketplace: string;
    openAdmin: string;
  };
}

export const TRANSLATIONS: Record<Locale, MarketplaceTranslations> = {
  vi: {
    brandSubtitle: '5 Thành phố · Tự lái · Biển vàng · B2B',
    nav: {
      searchWeb: 'Tự lái (5 TP)',
      chauffeur: 'Có tài xế',
      emptyLeg: 'Empty-Leg',
      rfqEvents: 'RFQ Sự kiện',
      evHub: 'Xe điện EV',
      b2bPortal: 'Cổng B2B',
      adminPortal: 'Admin',
      cities: '5 Thành phố',
    },
    cityStrip: {
      chooseCity: '5 Thành phố hoạt động:',
      openApp: 'Mở App (drivo://)',
      universalLink: 'Universal Link',
    },
    hero: {
      badge: 'SGN · HAN · DAD · CXR · PQC · Song ngữ VI/EN · Web Marketplace, B2B & App Dual-Role',
      title: 'Thuê ô tô tự lái, xe có tài xế biển vàng & giải pháp B2B minh bạch trên 5 thành phố',
      legalLabel: 'Thông điệp minh bạch giá chuẩn pháp lý',
      description:
        'Đặt xe tự lái theo ngày, theo giờ 4h–8h (Tier-2 Keyless), gói 12h hoặc thuê tháng tại TP.HCM, Hà Nội, Đà Nẵng, Nha Trang, Phú Quốc. Tách biệt pháp lý với dịch vụ Có tài xế biển vàng NĐ 158/2024, Empty-Leg nguyên chuyến, RFQ sự kiện và Cổng Doanh nghiệp B2B xuất hóa đơn GTGT.',
      ctaSearch: 'Tìm xe tự lái (/tim-xe)',
      ctaChauffeur: 'Xe có tài xế biển vàng',
      ctaB2b: 'Cổng Doanh nghiệp (/b2b)',
      ctaEv: 'Thuê xe điện EV',
      statCitiesLabel: 'Mạng lưới phủ sóng',
      statCitiesVal: '5 Thành phố lớn',
      statPaymentLabel: 'Bảo đảm thanh toán',
      statPaymentVal: 'TGTT & 3DS2 ≤ 7d',
      statHandoverLabel: 'Bàn giao chứng cứ',
      statHandoverVal: '16+ điểm WORM',
      statTransportLabel: 'Vận tải NĐ 158',
      statTransportVal: 'Biển vàng tách biệt',
    },
    pricingCard: {
      badge: 'Minh họa Thẻ Giá All-in 2 Lớp',
      days3: '3 ngày',
      layer1Title: 'Lớp 1 — Hiển thị trên thẻ tìm kiếm',
      perDayAllIn: '/ngày All-in',
      standard3dPrefix: 'Tổng chuyến tiêu chuẩn 3 ngày:',
      standard3dSuffix: '(đã gồm phí sàn & bảo hiểm vật chất cơ bản)',
      layer2Title: 'Lớp 2 — Bảng kê minh bạch trước khi đặt',
      baseRental: 'Tiền thuê xe cơ bản (R × 3 ngày)',
      platformFee: 'Phí dịch vụ sàn (tham số động)',
      insurance: 'Bảo hiểm vật chất theo chuyến (I)',
      totalTrip: 'Tổng thanh toán chuyến tiêu chuẩn',
      guarantee: 'Bảo đảm chuyến (TGTT hoặc Pre-auth 3DS2 ≤ 7d)',
      tryBook: 'Đặt thử →',
    },
    transportShowcase: {
      eyebrow: 'Vận tải Hành khách Biển Vàng (NĐ 158/2024/NĐ-CP) — Tách biệt với Tự lái',
      title: 'Dịch vụ Có tài xế, Empty-Leg nguyên chuyến & Đấu giá Sự kiện (RFQ)',
      subtitle:
        'Chỉ hợp tác với Doanh nghiệp / HTX vận tải có GPKD, xe biển vàng, Phù hiệu xe hợp đồng còn hạn và kiểm soát giờ lái 4h/10h theo Luật TTATGTĐB 2024.',
      chauffeurTitle: 'Xe có tài xế biển vàng (/co-tai-xe)',
      chauffeurDesc:
        'Hiển thị GPKD vận tải, biển số vàng, hạn Phù hiệu hợp đồng, đồng hồ tuân thủ 4h liên tục / 10h ngày của tài xế, Danh sách hành khách bắt buộc & Hợp đồng điện tử NĐ 158.',
      chauffeurCta: 'Đặt xe có tài xế →',
      emptyLegTitle: 'Empty-Leg Nguyên Chuyến (/empty-leg)',
      emptyLegDesc:
        'Ưu đãi chiều rỗng liên tỉnh xuyên 5 khu vực. Tuân thủ nghiêm WHOLE_VEHICLE_CHARTER_ONLY — chỉ thuê nguyên chuyến xe kèm tài xế, cấm bán ghế lẻ.',
      emptyLegCta: 'Xem tuyến Empty-Leg →',
      rfqTitle: 'RFQ Sự kiện & Đám cưới (/rfq-su-kien)',
      rfqDesc:
        'Gửi yêu cầu hành trình đa điểm, đoàn xe cưới hoặc hội nghị để các đối tác vận tải biển vàng đấu giá All-in có TTL và chuyển sang đặt TGTT chỉ 1 chạm.',
      rfqCta: 'Tạo yêu cầu RFQ →',
    },
    citiesShowcase: {
      eyebrow: 'Mở rộng quy mô 5 Thành phố (Gate 3 Multi-City Scale)',
      title: 'Trung tâm Ô tô Tự lái & Cứu hộ 24/7 tại 5 Điểm đến Trọng điểm',
      subtitle:
        'Hỗ trợ định danh CCCD chip NFC trong nước và Hộ chiếu điện tử ICAO 9303 + IDP Vienna 1968 cho khách quốc tế.',
      viewCity: 'Khám phá thành phố →',
    },
    b2bBanner: {
      badge: 'Cổng Doanh nghiệp B2B (/b2b) & Điều hành V2.0 (/admin)',
      title: 'Quản trị công tác doanh nghiệp, Hạn mức công nợ B2B & Kho Hóa đơn GTGT (PDF/XML)',
      desc: 'Phân quyền theo Trung tâm chi phí (Cost Center), lọc tự động xe đạt chuẩn xuất hóa đơn GTGT (is_b2b_vat_ready), mời tài xế nhân viên định danh NFC trên App và đối soát bảng kê trả sau qua TGTT/Ngân hàng.',
      ctaPortal: 'Mở Cổng B2B (/b2b)',
      ctaLongTerm: 'Thuê xe dài hạn',
      ctaAdmin: 'Mở Admin V2.0 (/admin)',
    },
    footer: {
      about:
        'Nền tảng công nghệ kết nối thuê ô tô tự lái, vận tải hợp đồng biển vàng và quản trị đội xe doanh nghiệp B2B tại 5 thành phố Việt Nam. Toàn bộ dòng tiền quản lý tại đối tác TGTT / Ngân hàng được NHNN cấp phép.',
      exploreTitle: 'Hệ sinh thái Web V2.0',
      complianceTitle: 'Khung tuân thủ pháp lý & an toàn',
      copyright: '© 2026 Drivo Vietnam · 5-City Mobility, Yellow-Plate Transport & B2B Platform',
      b2bLink: 'Cổng Doanh nghiệp (/b2b)',
      adminLink: 'Cổng Quản trị Vận hành (/admin)',
    },
    b2b: {
      portalName: 'Drivo B2B Corporate Portal',
      portalSubtitle: 'Quản trị công tác · Hạn mức công nợ · Hóa đơn GTGT',
      navOverview: 'Tổng quan & Cost Center',
      navEmployees: 'Nhân sự & Tài xế ủy quyền',
      navBookings: 'Đặt xe B2B & Duyệt đơn',
      navBilling: 'Bảng kê trả sau & Kho VAT',
      roleLabel: 'Vai trò B2B:',
      creditLimitLabel: 'Hạn mức công nợ B2B',
      postpaidUsedLabel: 'Công nợ trả sau đang dùng',
      availableHeadroom: 'Hạn mức khả dụng',
      guaranteeLabel: 'Ký quỹ bảo lãnh tại TGTT/NH',
      backMarketplace: 'Marketplace (/)',
      openAdmin: 'Admin (/admin)',
    },
  },
  en: {
    brandSubtitle: '5 Cities · Self-Drive · Yellow-Plate · B2B',
    nav: {
      searchWeb: 'Self-Drive (5 Cities)',
      chauffeur: 'Chauffeur',
      emptyLeg: 'Empty-Leg',
      rfqEvents: 'Event RFQ',
      evHub: 'EV Fleet',
      b2bPortal: 'B2B Portal',
      adminPortal: 'Admin',
      cities: '5 Cities',
    },
    cityStrip: {
      chooseCity: '5 Active Cities:',
      openApp: 'Open App (drivo://)',
      universalLink: 'Universal Link',
    },
    hero: {
      badge: 'SGN · HAN · DAD · CXR · PQC · Bilingual VI/EN · Web Marketplace, B2B & Dual-Role App',
      title: 'Transparent Self-Drive, Licensed Yellow-Plate Chauffeur & B2B Mobility Across 5 Vietnam Cities',
      legalLabel: 'Standardized Legal Price Transparency',
      description:
        'Book daily, hourly 4h–8h (Tier-2 Keyless), 12h staffed-fleet, or monthly self-drive cars across Ho Chi Minh City, Hanoi, Da Nang, Nha Trang, and Phu Quoc. Strictly separated by law from Decree 158/2024 yellow-plate Chauffeur, whole-vehicle Empty-Leg charters, Event RFQ bidding, and B2B Corporate VAT Portal.',
      ctaSearch: 'Find Self-Drive Cars (/tim-xe)',
      ctaChauffeur: 'Yellow-Plate Chauffeur',
      ctaB2b: 'B2B Corporate Portal (/b2b)',
      ctaEv: 'EV Self-Drive Hub',
      statCitiesLabel: 'National Coverage',
      statCitiesVal: '5 Major Cities',
      statPaymentLabel: 'Licensed Custody',
      statPaymentVal: 'TGTT & 3DS2 ≤ 7d',
      statHandoverLabel: 'Immutable Evidence',
      statHandoverVal: '16+ pt WORM',
      statTransportLabel: 'Decree 158 Transport',
      statTransportVal: 'Isolated Yellow-Plate',
    },
    pricingCard: {
      badge: '2-Layer All-in Pricing Example',
      days3: '3 days',
      layer1Title: 'Layer 1 — Search Card Display Price',
      perDayAllIn: '/day All-in',
      standard3dPrefix: '3-day standard trip total:',
      standard3dSuffix: '(includes platform fee & basic trip insurance)',
      layer2Title: 'Layer 2 — Transparent Pre-Booking Breakdown',
      baseRental: 'Base vehicle rental (R × 3 days)',
      platformFee: 'Platform service fee (dynamic config)',
      insurance: 'Trip material insurance (I)',
      totalTrip: 'Total standard trip payment',
      guarantee: 'Trip guarantee (TGTT transfer or Hosted 3DS2 ≤ 7d)',
      tryBook: 'Book Now →',
    },
    transportShowcase: {
      eyebrow: 'Yellow-Plate Passenger Transport (Decree 158/2024/ND-CP) — Isolated from Self-Drive',
      title: 'Chauffeur Service, Whole-Vehicle Empty-Leg & Event RFQ Bidding',
      subtitle:
        'Exclusively operated by licensed Transport Enterprises with yellow commercial plates, valid Contract Badges, and 4h continuous / 10h daily driving-hour enforcement under Law 2024.',
      chauffeurTitle: 'Yellow-Plate Chauffeur (/co-tai-xe)',
      chauffeurDesc:
        'Displays Transport Enterprise GPKD, yellow plate, Contract Badge expiry, 4h/10h driving-hours compliance badge, mandatory Passenger Manifest & Decree 158 Electronic Contract.',
      chauffeurCta: 'Book Chauffeur →',
      emptyLegTitle: 'Whole-Vehicle Empty-Leg (/empty-leg)',
      emptyLegDesc:
        'Discounted intercity return corridors across 5 hubs. Strictly WHOLE_VEHICLE_CHARTER_ONLY — single-seat sales, pooling, and self-drive drop-off are forbidden.',
      emptyLegCta: 'Browse Empty-Leg →',
      rfqTitle: 'Event & Wedding RFQ (/rfq-su-kien)',
      rfqDesc:
        'Submit multi-stop, wedding convoy, or corporate summit RFQs to compare side-by-side yellow-plate All-in bids with live TTL countdown and 1-click TGTT conversion.',
      rfqCta: 'Submit Event RFQ →',
    },
    citiesShowcase: {
      eyebrow: '5-City National Scale (Gate 3 Multi-City Network)',
      title: 'Self-Drive & 24/7 Rescue Hubs Across 5 Key Vietnam Destinations',
      subtitle:
        'Supports domestic NFC CCCD eKYC and international ICAO 9303 e-Passport + Vienna 1968 IDP (Geneva 1949 IDP automatically redirected to Chauffeur).',
      viewCity: 'Explore City Hub →',
    },
    b2bBanner: {
      badge: 'B2B Corporate Portal (/b2b) & V2.0 Ops Governance (/admin)',
      title: 'Corporate Travel Spend, Postpaid Credit Limits & VAT e-Invoice Vault (PDF/XML)',
      desc: 'Control spend by Cost Center, auto-filter VAT-ready fleet (is_b2b_vat_ready), invite Authorized Corporate Drivers with mobile NFC eKYC + GPLX checks, and reconcile postpaid billing via TGTT/Bank.',
      ctaPortal: 'Open B2B Portal (/b2b)',
      ctaLongTerm: 'Long-Term Leasing',
      ctaAdmin: 'Open Admin V2.0 (/admin)',
    },
    footer: {
      about:
        'Technology platform for self-drive cars, Decree 158 yellow-plate passenger transport, and B2B corporate mobility across 5 Vietnam cities. All payment flows are custodied by SBV-licensed TGTT / Banks.',
      exploreTitle: 'Drivo Web Ecosystem V2.0',
      complianceTitle: 'Legal & Safety Compliance',
      copyright: '© 2026 Drivo Vietnam · 5-City Mobility, Yellow-Plate Transport & B2B Platform',
      b2bLink: 'Corporate Portal (/b2b)',
      adminLink: 'Operations Admin (/admin)',
    },
    b2b: {
      portalName: 'Drivo B2B Corporate Portal',
      portalSubtitle: 'Cost Centers · Postpaid Credit Limit · VAT e-Invoice Vault',
      navOverview: 'Dashboard & Cost Centers',
      navEmployees: 'Employees & Drivers',
      navBookings: 'B2B Bookings & Approvals',
      navBilling: 'Postpaid Billing & VAT Vault',
      roleLabel: 'B2B Role:',
      creditLimitLabel: 'B2B Postpaid Credit Limit',
      postpaidUsedLabel: 'Postpaid Balance Used',
      availableHeadroom: 'Available Headroom',
      guaranteeLabel: 'Bank/TGTT Guarantee Deposit',
      backMarketplace: 'Marketplace (/)',
      openAdmin: 'Admin (/admin)',
    },
  },
};
