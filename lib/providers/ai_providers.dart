import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../services/ai_client.dart';
import '../services/ai_store.dart';

final aiStoreProvider = Provider((_) => AiStore());

/// Tests replace this so no real network call is made.
final aiClientFactoryProvider = Provider<AiClient Function(AiConfig)>((_) => (c) => AiClient(c, client: http.Client()));

final aiConfigProvider = FutureProvider.autoDispose<AiConfig>((ref) => ref.read(aiStoreProvider).load());
