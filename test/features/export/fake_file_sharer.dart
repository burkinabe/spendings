import 'dart:io';

import 'package:spendings/features/export/data/file_sharer.dart';

/// Partage de test : garde en mémoire ce qui serait partagé.
class FakeFileSharer implements FileSharer {
  FakeFileSharer({this.outcome = ShareOutcome.shared, this.error});

  ShareOutcome outcome;

  /// Si non nul, le partage lève cette erreur.
  Object? error;

  final List<List<String>> sharedNames = [];
  final List<List<String>> sharedContents = [];

  @override
  Future<ShareOutcome> share(List<File> files) async {
    if (error case final error?) throw error;
    sharedNames.add([for (final f in files) f.uri.pathSegments.last]);
    sharedContents.add([for (final f in files) f.readAsStringSync()]);
    return outcome;
  }
}
