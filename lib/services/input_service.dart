import 'package:get/get.dart';
import 'package:grpc/grpc.dart';
import 'package:remotecontrol_lib/client.dart';
import 'package:remotecontrol_lib/keyboard.dart';
import 'package:remotecontrol_lib/logger.dart';
import 'package:remotecontrol_lib/proto/input.pbgrpc.dart' as pb;
import 'package:remotecontrol_lib/virtualkeys.dart';
import 'package:remotecontrol/win32vk.dart';

import 'input_config.dart';
import 'win32_input_service.dart';

/// Provides implementation for protobuf [pb.InputMethodsServiceBase] methods
/// Delegates handling to [Win32InputService] using settings from [KeyboardInputConfig]
/// DI Dependencies: [KeyboardInputConfig]
class InputMethodsService extends pb.InputMethodsServiceBase {
  final Logger _logger;
  final KeyboardInputService keyboardInputService = Get.find<KeyboardInputService>();
  final KeyboardInputConfig config = Get.find<KeyboardInputConfig>();

  // TODO: implement modifiers
  final activeModifiers = <int>[];

  InputMethodsService(this._logger);

  /* region Behavior */
  @override
  Future<pb.Response> pressKey(ServiceCall call, pb.Key request) async {
    try {
      final actionType = pbToKeyActionType(request.type);
      final virtualKey = keyToVk(request.id);
      final options = request.hasOptions() ? KeyOptions.fromPb(request.options) : null;

      final result = await keyboardInputService.pressKey(virtualKey, actionType, options);
      _logger.info('Key ${keyToString(request.id)} ${request.type} ${options?.toString()}');

      return pb.Response()..message = result.toString();
    } catch (e) {
      _logger.error('Error pressing key '
          'kId: ${request.id} '
          'type: ${request.type} '
          'error: ${e.toString()}');
      rethrow;
    }
  }

  @override
  Future<pb.Response> pressHotkey(ServiceCall call, pb.Hotkey request) async {
    final actionType = pbToKeyActionType(request.type);

    final hotkey = request.hotkey;
    final options = request.hasOptions() ? HotkeyOptions.fromPb(request.options) : null;

    final hotkeySteps = stepsFromString(hotkey, stringToVk);

    final result =
        await keyboardInputService.pressHotkey(hotkey, actionType, hotkeySteps, options);

    _logger.info('Hotkey ${request.type} $hotkey ${options?.toString()}');

    return pb.Response()..message = result.toString();
  }

  @override
  Future<pb.Response> moveMouse(ServiceCall call, pb.MouseMove request) async {
    var result = await keyboardInputService.moveMouse(request.x, request.y);

    return pb.Response()..message = result.toString();
  }

  @override
  Future<pb.Response> scrollMouse(ServiceCall call, pb.MouseScroll request) async {
    final result = await keyboardInputService.scrollMouse(request.x, request.y);
    return pb.Response()..message = result.toString();
  }

  @override
  Future<pb.Response> pressMouseKey(ServiceCall call, pb.MouseKey request) async {
    final buttonType = Button.values[request.id];
    final button = ButtonFlags.fromMouseButton(buttonType);
    final actionType = pbToButtonActionType(request.type);

    final result = await keyboardInputService.pressMouseButton(button, actionType);

    return pb.Response()..message = result.toString();
  }
  /* endregion Behavior */

  /* region Configuration */
  @override
  Future<pb.Config> getConfig(ServiceCall call, pb.Empty request) {
    return Future.value(
      pb.Config()
        ..cursorAcceleration = config.cursorAcceleration
        ..cursorSpeed = config.cursorSpeed
        ..scrollSpeed = config.scrollSpeed
        ..scrollAcceleration = config.scrollAcceleration,
    );
  }

  /// Applies each field present in [request]. The response holds the resulting
  /// value of each requested field, which is the old value when a set failed.
  @override
  Future<pb.Config> setConfig(ServiceCall call, pb.Config request) async {
    final response = pb.Config();

    if (request.hasCursorAcceleration()) {
      await _applyConfigValue('Mouse acceleration', config.cursorAcceleration,
          request.cursorAcceleration, config.setCursorAcceleration);
      response.cursorAcceleration = config.cursorAcceleration;
    }

    if (request.hasCursorSpeed()) {
      await _applyConfigValue(
          'Mouse speed', config.cursorSpeed, request.cursorSpeed, config.setCursorSpeed);
      response.cursorSpeed = config.cursorSpeed;
    }

    if (request.hasScrollSpeed()) {
      await _applyConfigValue(
          'Scroll speed', config.scrollSpeed, request.scrollSpeed, config.setScrollSpeed);
      response.scrollSpeed = config.scrollSpeed;
    }

    if (request.hasScrollAcceleration()) {
      await _applyConfigValue('Scroll acceleration', config.scrollAcceleration,
          request.scrollAcceleration, config.setScrollAcceleration);
      response.scrollAcceleration = config.scrollAcceleration;
    }

    if (!request.hasCursorAcceleration() &&
        !request.hasCursorSpeed() &&
        !request.hasScrollSpeed() &&
        !request.hasScrollAcceleration()) {
      _logger.error('setConfig: Unhandled config request: $request');
    }

    return response;
  }

  Future<void> _applyConfigValue(String name, double current, double requested,
      Future<bool> Function(double) setValue) async {
    if (current == requested) {
      _logger.trace('$name already set to $requested');
    } else if (await setValue(requested)) {
      _logger.trace('$name set to $requested');
    } else {
      _logger.error('Failed to set $name to $requested');
    }
  }
  /* endregion Configuration */

  @override
  Future<pb.Response> ping(ServiceCall call, pb.Empty request) async {
    return pb.Response()..message = 'Ok';
  }
}
