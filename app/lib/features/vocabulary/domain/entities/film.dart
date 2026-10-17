/// A film the learner has words from: how many were saved, how many are still
/// being learned, and how many are due now.
typedef Film = ({
  String mediaId,
  String title,
  int count,
  int learning,
  int due,
});
