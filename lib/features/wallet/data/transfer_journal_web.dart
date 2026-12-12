import 'dart:js_interop';

@JS('sarfiyatiTransfers.reserve')
external JSPromise<JSString> _reserve(JSString actor, JSString payload);
@JS('sarfiyatiTransfers.finish')
external JSPromise<JSAny?> _finish(JSString actor, JSString id);

Future<String> reserve(String actor, String payload) async =>
    (await _reserve(actor.toJS, payload.toJS).toDart).toDart;
Future<void> finish(String actor, String id) async {
  await _finish(actor.toJS, id.toJS).toDart;
}
