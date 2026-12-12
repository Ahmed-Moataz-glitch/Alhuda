import 'package:alhuda/features/tajweed_mutun/data/datasources/tajweed_mutun_data.dart';
import 'package:alhuda/features/tajweed_mutun/domain/entities/tajweed_mutun_entities.dart';

abstract class TajweedMutunDataSource {
  List<MatnBook> getBooks();
}

class TajweedMutunLocalDataSource implements TajweedMutunDataSource {
  @override
  List<MatnBook> getBooks() => TajweedMutunData.getBooks();
}
