import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Source de l'heure courante, remplaçable dans les tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
