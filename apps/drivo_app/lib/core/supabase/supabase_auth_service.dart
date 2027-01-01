import 'package:drivo_core/drivo_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_config.dart';

/// Hồ sơ tài khoản lưu trong bảng `public.profiles` trên Supabase.
@immutable
final class SupabaseAccountProfile {
  const SupabaseAccountProfile({
    required this.userId,
    required this.email,
    required this.phone,
    required this.fullName,
    required this.roles,
    required this.activeRole,
    required this.kycLevel,
    required this.ownerStatus,
  });

  factory SupabaseAccountProfile.fromJson(Map<String, Object?> json) {
    final rawRoles = json['roles'];
    final roles = <String>[
      if (rawRoles is List)
        for (final item in rawRoles) item.toString().toLowerCase(),
    ];
    if (roles.isEmpty) {
      roles.add('renter');
    }
    return SupabaseAccountProfile(
      userId: (json['id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      roles: List<String>.unmodifiable(roles),
      activeRole: (json['active_role'] ?? roles.first).toString().toLowerCase(),
      kycLevel: (json['kyc_level'] ?? 'none').toString().toLowerCase(),
      ownerStatus: (json['owner_status'] ?? 'not_registered')
          .toString()
          .toLowerCase(),
    );
  }

  final String userId;
  final String email;
  final String phone;
  final String fullName;
  final List<String> roles;
  final String activeRole;
  final String kycLevel;
  final String ownerStatus;

  bool get hasOwnerRole => roles.contains('owner');
  bool get isOwnerApproved => hasOwnerRole && ownerStatus == 'approved';

  String get displayLabel {
    if (fullName.trim().isNotEmpty) {
      return fullName.trim();
    }
    final localPart = email.split('@').first;
    return localPart.isNotEmpty ? localPart : 'Người dùng Drivo';
  }

  String get maskedContact {
    final trimmedPhone = phone.replaceAll(RegExp(r'\s+'), '');
    if (trimmedPhone.length >= 7) {
      final head = trimmedPhone.substring(0, 3);
      final tail = trimmedPhone.substring(trimmedPhone.length - 3);
      return '$head***$tail';
    }
    return email;
  }
}

/// Dịch vụ xác thực & quản lý hồ sơ vai trò trên Supabase Auth + `public.profiles`.
final class SupabaseAuthService {
  const SupabaseAuthService();

  SupabaseClient? get _client => SupabaseRuntime.clientOrNull;

  bool get isAvailable => _client != null;

  User? get currentUser => _client?.auth.currentUser;

  /// Khôi phục phiên Supabase hiện có (nếu người dùng đã đăng nhập trước đó).
  Future<SupabaseAccountProfile?> restoreCurrentProfile() async {
    final client = _client;
    if (client == null) {
      return null;
    }
    final session = client.auth.currentSession;
    final user = session?.user ?? client.auth.currentUser;
    if (user == null) {
      return null;
    }
    return _fetchOrCreateProfile(
      client: client,
      user: user,
      fallbackName: _metaString(user, 'full_name'),
      fallbackPhone: _metaString(user, 'phone'),
    );
  }

  /// Đăng ký tài khoản mới bằng Email + Mật khẩu + Vai trò (`renter` / `owner` / cả hai).
  Future<Result<SupabaseAccountProfile>> registerWithEmail({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required List<String> roles,
    required String activeRole,
  }) async {
    final client = _client;
    if (client == null) {
      return const FailureResult<SupabaseAccountProfile>(
        NetworkFailure(
          code: 'SUPABASE_UNAVAILABLE',
          message: 'Chưa kết nối được Supabase. Vui lòng thử lại sau.',
        ),
      );
    }

    final cleanEmail = email.trim().toLowerCase();
    final cleanName = fullName.trim();
    final cleanPhone = phone.trim();
    final normalizedRoles = roles.isEmpty ? const <String>['renter'] : roles;
    final hasOwner = normalizedRoles.contains('owner');
    final safeActiveRole = normalizedRoles.contains(activeRole)
        ? activeRole
        : normalizedRoles.first;

    try {
      final res = await client.auth.signUp(
        email: cleanEmail,
        password: password,
        data: <String, Object?>{'full_name': cleanName, 'phone': cleanPhone},
      );
      final user = res.user;
      if (user == null) {
        return const FailureResult<SupabaseAccountProfile>(
          ValidationFailure(
            code: 'SIGNUP_NO_USER',
            message: 'Không thể tạo tài khoản. Vui lòng thử lại.',
          ),
        );
      }

      if (res.session == null) {
        // Thử đăng nhập ngay trong trường hợp project vừa tắt Confirm email nhưng chưa cấp session.
        try {
          final signInRes = await client.auth.signInWithPassword(
            email: cleanEmail,
            password: password,
          );
          if (signInRes.session != null && signInRes.user != null) {
            final payload = <String, Object?>{
              'id': signInRes.user!.id,
              'email': cleanEmail,
              'phone': cleanPhone,
              'full_name': cleanName,
              'roles': normalizedRoles,
              'active_role': safeActiveRole,
              'kyc_level': 'nfc_verified',
              'owner_status': hasOwner ? 'approved' : 'not_registered',
            };
            final row = await client
                .from('profiles')
                .upsert(payload)
                .select()
                .single();
            return Success<SupabaseAccountProfile>(
              SupabaseAccountProfile.fromJson(row),
            );
          }
        } catch (_) {
          // Bỏ qua nếu thực sự đang yêu cầu xác nhận email.
        }

        return const FailureResult<SupabaseAccountProfile>(
          ValidationFailure(
            code: 'EMAIL_CONFIRMATION_REQUIRED',
            message:
                'Tài khoản đã được tạo nhưng Supabase đang bật "Confirm email".\n'
                'Vui lòng mở hộp thư xác nhận, HOẶC vào Supabase Dashboard → Authentication → Providers → Email → tắt "Confirm email" để đăng ký vào app ngay.',
          ),
        );
      }

      final payload = <String, Object?>{
        'id': user.id,
        'email': cleanEmail,
        'phone': cleanPhone,
        'full_name': cleanName,
        'roles': normalizedRoles,
        'active_role': safeActiveRole,
        'kyc_level': 'nfc_verified',
        'owner_status': hasOwner ? 'approved' : 'not_registered',
      };

      final row = await client
          .from('profiles')
          .upsert(payload)
          .select()
          .single();

      return Success<SupabaseAccountProfile>(
        SupabaseAccountProfile.fromJson(row),
      );
    } on AuthException catch (err) {
      return FailureResult<SupabaseAccountProfile>(
        ValidationFailure(
          code: err.statusCode ?? 'AUTH_ERROR',
          message: _translateAuthError(err.message),
        ),
      );
    } catch (err) {
      return FailureResult<SupabaseAccountProfile>(
        NetworkFailure(
          code: 'SUPABASE_REGISTER_ERROR',
          message: 'Đăng ký thất bại: $err',
        ),
      );
    }
  }

  /// Đăng nhập bằng Email + Mật khẩu thông qua Supabase Auth.
  Future<Result<SupabaseAccountProfile>> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final client = _client;
    if (client == null) {
      return const FailureResult<SupabaseAccountProfile>(
        NetworkFailure(
          code: 'SUPABASE_UNAVAILABLE',
          message: 'Chưa kết nối được Supabase. Vui lòng thử lại sau.',
        ),
      );
    }

    final cleanEmail = email.trim().toLowerCase();
    try {
      final res = await client.auth.signInWithPassword(
        email: cleanEmail,
        password: password,
      );
      final user = res.user;
      if (user == null) {
        return const FailureResult<SupabaseAccountProfile>(
          ValidationFailure(
            code: 'LOGIN_FAILED',
            message: 'Email hoặc mật khẩu không đúng.',
          ),
        );
      }

      final profile = await _fetchOrCreateProfile(
        client: client,
        user: user,
        fallbackName: _metaString(user, 'full_name'),
        fallbackPhone: _metaString(user, 'phone'),
      );
      return Success<SupabaseAccountProfile>(profile);
    } on AuthException catch (err) {
      return FailureResult<SupabaseAccountProfile>(
        ValidationFailure(
          code: err.statusCode ?? 'AUTH_ERROR',
          message: _translateAuthError(err.message),
        ),
      );
    } catch (err) {
      return FailureResult<SupabaseAccountProfile>(
        NetworkFailure(
          code: 'SUPABASE_LOGIN_ERROR',
          message: 'Đăng nhập thất bại: $err',
        ),
      );
    }
  }

  Future<void> updateActiveRole(String role) async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return;
    }
    try {
      await client
          .from('profiles')
          .update(<String, Object?>{'active_role': role})
          .eq('id', user.id);
    } catch (_) {
      // Giữ trải nghiệm mượt nếu tạm mất mạng.
    }
  }

  Future<void> enableOwnerRole() async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return;
    }
    try {
      await client
          .from('profiles')
          .update(<String, Object?>{
            'roles': const <String>['renter', 'owner'],
            'owner_status': 'approved',
          })
          .eq('id', user.id);
    } catch (_) {
      // Giữ trải nghiệm mượt nếu tạm mất mạng.
    }
  }

  Future<void> signOut() async {
    final client = _client;
    if (client == null) {
      return;
    }
    try {
      await client.auth.signOut();
    } catch (_) {
      // Không chặn đăng xuất cục bộ.
    }
  }

  Future<SupabaseAccountProfile> _fetchOrCreateProfile({
    required SupabaseClient client,
    required User user,
    String fallbackName = '',
    String fallbackPhone = '',
  }) async {
    final existing = await client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (existing != null) {
      return SupabaseAccountProfile.fromJson(existing);
    }

    final payload = <String, Object?>{
      'id': user.id,
      'email': user.email ?? '',
      'phone': fallbackPhone,
      'full_name': fallbackName.isNotEmpty
          ? fallbackName
          : (user.email?.split('@').first ?? 'Người dùng Drivo'),
      'roles': const <String>['renter'],
      'active_role': 'renter',
      'kyc_level': 'nfc_verified',
      'owner_status': 'not_registered',
    };
    final created = await client
        .from('profiles')
        .upsert(payload)
        .select()
        .single();
    return SupabaseAccountProfile.fromJson(created);
  }

  String _metaString(User user, String key) {
    final value = user.userMetadata?[key];
    return value == null ? '' : value.toString();
  }

  String _translateAuthError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Email hoặc mật khẩu không đúng.';
    }
    if (lower.contains('user already registered') ||
        lower.contains('already been registered')) {
      return 'Email này đã được đăng ký. Hãy chuyển sang tab Đăng nhập.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email chưa được xác nhận trong hộp thư (hoặc tắt Confirm email trong Supabase Auth).';
    }
    if (lower.contains('password should be at least')) {
      return 'Mật khẩu cần tối thiểu 6 ký tự.';
    }
    if (lower.contains('rate limit') || lower.contains('too many requests')) {
      return 'Bạn gửi yêu cầu đăng ký quá nhanh (giới hạn email của Supabase Free). '
          'Hãy vào Supabase Dashboard → Authentication → Providers → Email → tắt "Confirm email", '
          'hoặc chờ ít phút rồi thử lại.';
    }
    if (lower.contains('invalid email') ||
        lower.contains('unable to validate email')) {
      return 'Địa chỉ email chưa hợp lệ.';
    }
    return raw;
  }
}

final supabaseAuthServiceProvider = Provider<SupabaseAuthService>(
  (ref) => const SupabaseAuthService(),
);
