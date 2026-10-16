import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/review/data/review_dto.dart';
import 'package:learnflex/features/review/domain/repositories/review_repository.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';

/// [ReviewRepository] over the sidecar's HTTP API.
class ReviewApiRepository implements ReviewRepository {
  ReviewApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Future<Result<({int count, List<VocabEntry> entries})>> due({
    required int limit,
  }) => attempt(() async {
    final res = await _sidecar.send('GET', '/review/due?limit=$limit');
    final due = DueReviewsDto.fromJson(res);
    return (count: due.count, entries: due.entries);
  });

  @override
  Future<Result<Map<String, int>>> preview(int entryId) => attempt(() async {
    final res = await _sidecar.send('GET', '/review/$entryId/preview');
    return ReviewPreviewDto.fromJson(res).intervals;
  });

  @override
  Future<Result<Unit>> grade(int entryId, String rating) => attempt(() async {
    await _sidecar.send('POST', '/review/$entryId', {'rating': rating});
    return unit;
  });
}
