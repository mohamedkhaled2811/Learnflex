import 'package:fpdart/fpdart.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/failure_mapper.dart';

/// Re-exported, because reading a `Result` needs the vocabulary that names it:
/// the two cases, and the [Unit] that answers a call returning nothing. The
/// rest of fpdart stays behind this file — its own `State`, for one, would
/// collide with Flutter's — so nothing else under `lib/` imports fpdart.
export 'package:fpdart/fpdart.dart' show Either, Left, Right, Unit, unit;

/// What a repository answers: the value it went to fetch on the right, or the
/// [Failure] that stopped it on the left. A caller cannot read one without
/// having answered the other.
typedef Result<T> = Either<Failure, T>;

/// Runs [request] and answers its value, or the [Failure] its error maps to.
///
/// The throw stops here. An error that matches no known kind is still a result
/// — an [UnexpectedFailure] carrying the error's own text — because a screen
/// has to say something either way, and a cubit has no other channel.
Future<Result<T>> attempt<T>(Future<T> Function() request) async {
  try {
    return Right<Failure, T>(await request());
  } catch (error) {
    return Left<Failure, T>(
      toFailure(error) ?? UnexpectedFailure(message: '$error'),
    );
  }
}
