import 'package:flutter_bloc/flutter_bloc.dart';

/// A cubit that drops emissions once it is closed: an answer arriving after
/// its screen has gone is set aside, not thrown.
abstract class AppCubit<State> extends Cubit<State> {
  AppCubit(super.initialState);

  @override
  void emit(State state) {
    if (isClosed) return;
    super.emit(state);
  }
}
