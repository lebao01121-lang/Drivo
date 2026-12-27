import 'package:drivo_core/drivo_core.dart';

import 'earnings_entities.dart';

/// Hợp đồng truy xuất Thu nhập chờ thanh toán, Số dư đối soát, Chứng từ thuế & Hóa đơn phí sàn.
abstract interface class OwnerEarningsRepository {
  Future<Result<OwnerEarningsSummary>> fetchEarningsSummary({
    required OwnerEarningsPolicy policy,
  });

  Future<Result<List<TaxCertificateDocument>>> fetchTaxCertificates();

  Future<Result<List<PlatformFeeInvoiceDocument>>> fetchPlatformInvoices();

  Future<Result<String>> preparePdfDownload({
    required String documentId,
    required String documentType,
  });
}
