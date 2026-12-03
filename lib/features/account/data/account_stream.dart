import 'dart:async';

/// Flux qui émet d'abord [current] puis chaque valeur de [changes], sans
/// perdre de changement entre les deux : l'abonnement à [changes] se fait
/// dans le même tour que l'écoute (un `async*` avec `yield` puis `yield*`
/// laisserait une fenêtre où un changement serait manqué).
Stream<T> currentThenChanges<T>(T Function() current, Stream<T> changes) {
  late final StreamController<T> controller;
  StreamSubscription<T>? subscription;
  controller = StreamController<T>(
    onListen: () {
      controller.add(current());
      subscription = changes.listen(
        controller.add,
        onError: controller.addError,
      );
    },
    onCancel: () => subscription?.cancel(),
  );
  return controller.stream;
}
