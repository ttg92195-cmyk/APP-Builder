/// The sandboxed mini-app runtime: isolated state, safe actions, no eval.
///
/// Rules enforced here:
///  * State is a deep clone of `package.state` - the stored package is
///    never mutated by playing.
///  * Navigation is capped at [kMaxNavDepth] entries.
///  * Unknown screens / unknown actions degrade to friendly messages.
///  * `open_url` only ever launches https:// links.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants.dart';
import '../core/json_utils.dart';
import '../models/models.dart';

enum RuntimeTone { info, success, error }

class RuntimeMessage {
  const RuntimeMessage(this.text, this.tone);

  final String text;
  final RuntimeTone tone;
}

/// Drives one play session of one mini-app package.
class MiniAppRuntimeEngine extends ChangeNotifier {
  MiniAppRuntimeEngine({required this.package})
      : initialState = asStringKeyedMap(deepCopyJson(package.state)),
        _state = asStringKeyedMap(deepCopyJson(package.state)) {
    navigationStack.add(package.resolvedEntryScreen);
  }

  final MiniAppPackage package;

  /// The pristine state the app starts from (used by reset).
  final Map<String, dynamic> initialState;

  Map<String, dynamic> _state;
  final List<String> navigationStack = <String>[];
  RuntimeMessage? message;

  Map<String, dynamic> get state => _state;
  String get currentScreenId => navigationStack.last;
  ScreenDef? get currentScreen => package.screen(currentScreenId);

  dynamic stateValue(String? key) {
    if (key == null || !_state.containsKey(key)) return null;
    return _state[key];
  }

  // -- navigation ------------------------------------------------------------

  bool navigateTo(String screenId) {
    if (!package.screens.containsKey(screenId)) {
      _fail('Screen "$screenId" does not exist in this mini-app.');
      return false;
    }
    if (navigationStack.length >= kMaxNavDepth) {
      _fail('Navigation limit reached ($kMaxNavDepth screens).');
      return false;
    }
    navigationStack.add(screenId);
    _notify();
    return true;
  }

  bool goBack() {
    if (navigationStack.length <= 1) return false;
    navigationStack.removeLast();
    _notify();
    return true;
  }

  /// Back to the entry screen with pristine state.
  void resetState() {
    navigationStack
      ..clear()
      ..add(package.resolvedEntryScreen);
    _state = asStringKeyedMap(deepCopyJson(initialState));
    message = null;
    _notify();
  }

  // -- actions ---------------------------------------------------------------

  /// Dispatches a block action. Never throws - failures become messages.
  Future<void> dispatch(ActionDef action, {String? copyFallback}) async {
    switch (action.type) {
      case ActionType.navigate:
        final target = action.target;
        if (target == null || target.isEmpty) {
          _fail('This button has no destination screen.');
          return;
        }
        navigateTo(target);
        return;
      case ActionType.incState:
        final key = action.key;
        if (key == null || key.isEmpty) {
          _fail('This button is missing a state key.');
          return;
        }
        _state[key] = toNum(_state[key]) + action.by;
        _notify();
        return;
      case ActionType.setState:
        final key = action.key;
        if (key == null || key.isEmpty) {
          _fail('This button is missing a state key.');
          return;
        }
        _state[key] = deepCopyJson(action.value);
        _notify();
        return;
      case ActionType.resetState:
        resetState();
        _message(const RuntimeMessage('State reset.', RuntimeTone.info));
        return;
      case ActionType.copyText:
        final text = (action.value?.toString() ?? copyFallback ?? '').trim();
        if (text.isEmpty) {
          _fail('There is nothing to copy.');
          return;
        }
        try {
          await Clipboard.setData(ClipboardData(text: text));
          _message(const RuntimeMessage('Copied to clipboard.', RuntimeTone.success));
        } catch (_) {
          _fail('Clipboard is not available right now.');
        }
        return;
      case ActionType.openUrl:
        final raw = (action.target ?? '').trim();
        if (!raw.startsWith('https://')) {
          _fail('Only https:// links are allowed in mini-apps.');
          return;
        }
        final uri = Uri.tryParse(raw);
        if (uri == null) {
          _fail('That link could not be parsed.');
          return;
        }
        try {
          final launched =
              await launchUrl(uri, mode: LaunchMode.externalApplication);
          if (!launched) _fail('Could not open that link.');
        } catch (_) {
          _fail('Could not open that link.');
        }
        return;
      case ActionType.unknown:
        _fail('This action is not supported by the runtime.');
        return;
    }
  }

  /// Checklist rows toggle the boolean at [key].
  void toggleBool(String key) {
    if (key.isEmpty) return;
    _state[key] = !boolOr(_state[key]);
    _notify();
  }

  // -- messages --------------------------------------------------------------

  void clearMessage({bool notify = true}) {
    message = null;
    if (notify) _notify();
  }

  // -- internals -------------------------------------------------------------

  void _fail(String text) => _message(RuntimeMessage(text, RuntimeTone.error));

  void _message(RuntimeMessage msg) {
    message = msg;
    _notify();
  }

  void _notify() => notifyListeners();
}
