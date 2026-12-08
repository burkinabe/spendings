import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/app_database.dart';
import '../../../data/database/database_providers.dart';
import '../../search/data/search_repository.dart';
import '../../search/domain/search_results.dart';

/// Lit les lignes à exporter (étape 7.3, D3) : les mêmes lignes actives que la
/// recherche, relues en **une seule transaction** pour ne jamais mélanger deux
/// états. Lecture seule ; ne journalise rien.
class ExportRepository {
  ExportRepository(this._db, this._search);

  final AppDatabase _db;
  final SearchRepository _search;

  Future<SearchData> load() => _db.transaction(_search.load);
}

final exportRepositoryProvider = Provider<ExportRepository>(
  (ref) => ExportRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(searchRepositoryProvider),
  ),
);
