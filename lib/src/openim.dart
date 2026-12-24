import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';

import 'ffi/ffi_method_channel.dart';

class OpenIM {
  static const version = '3.8.1';

  /// Windows дээр native plugin байхгүй, core-ийн DLL-ийг FFI-аар дуудна ([FfiMethodChannel]).
  static final MethodChannel _channel =
      Platform.isWindows ? FfiMethodChannel() : const MethodChannel('flutter_openim_sdk');

  static final iMManager = IMManager(_channel);

  OpenIM._();
}
