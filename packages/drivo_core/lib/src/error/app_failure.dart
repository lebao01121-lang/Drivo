/// Biểu diễn lỗi nghiệp vụ/hạ tầng thống nhất trên toàn bộ ứng dụng.
sealed class AppFailure {
  const AppFailure({required this.message, this.code, this.cause});

  final String message;
  final String? code;
  final Object? cause;
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure({
    super.message = 'Không thể kết nối máy chủ. Vui lòng kiểm tra mạng.',
    super.code,
    super.cause,
  });
}

final class UnauthorizedFailure extends AppFailure {
  const UnauthorizedFailure({
    super.message = 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
    super.code,
    super.cause,
  });
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure({required super.message, super.code, super.cause});
}

final class ServerFailure extends AppFailure {
  const ServerFailure({
    required super.message,
    this.statusCode,
    super.code,
    super.cause,
  });

  final int? statusCode;
}

final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure({
    super.message = 'Đã xảy ra lỗi không mong muốn. Vui lòng thử lại.',
    super.code,
    super.cause,
  });
}
