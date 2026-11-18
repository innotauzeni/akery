import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../services/pin_service.dart';

final authServiceProvider = Provider((_) => AuthService());

/// The logged-in user (null = logged out). Drives role-based navigation.
final currentUserProvider = StateProvider<AppUser?>((_) => null);

final pinServiceProvider = Provider((_) => PinService());
