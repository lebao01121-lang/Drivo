import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/role_switch_policy.dart';

final class RolePreferenceRepositoryImpl implements RolePreferenceRepository {
  RoleTarget _lastRole = RoleTarget.renter;

  @override
  Future<void> persistLastActiveRole(RoleTarget role) async {
    _lastRole = role;
  }

  @override
  Future<RoleTarget> readLastActiveRole() async => _lastRole;
}

final rolePreferenceRepositoryProvider = Provider<RolePreferenceRepository>(
  (ref) => RolePreferenceRepositoryImpl(),
);
