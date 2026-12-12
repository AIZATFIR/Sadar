import 'dart:js_interop';

@JS('sadarFloatingPiP.supported')
external JSBoolean get _supported;

@JS('sadarFloatingPiP.isOpen')
external JSBoolean get _isOpen;

@JS('sadarFloatingPiP.open')
external JSPromise<JSBoolean> _open(JSString snapshot);

@JS('sadarFloatingPiP.update')
external void _update(JSString snapshot);

@JS('sadarFloatingPiP.close')
external void _close();

bool get sadarFloatingPipSupported => _supported.toDart;
bool get sadarFloatingPipIsOpen => _isOpen.toDart;

Future<bool> openSadarFloatingPip(String snapshot) async =>
    (await _open(snapshot.toJS).toDart).toDart;

void updateSadarFloatingPip(String snapshot) => _update(snapshot.toJS);

void closeSadarFloatingPip() => _close();
