@TestOn('windows')
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:flutter_openim_sdk/src/ffi/ffi_method_channel.dart';
import 'package:flutter_test/flutter_test.dart';

/// Windows-ийн DLL (windows/libs/openim_sdk_ffi.dll) ба FFI channel-ийн утаа тест: сервергүйгээр
/// шалгаж болох хэсэг — ачаалах, sync хариу, алдааны зам, async callback.
void main() {
  FfiMethodChannel.libraryPath = '${Directory.current.path}\\windows\\libs\\openim_sdk_ffi.dll';
  final im = OpenIM.iMManager;
  final dataDir = Directory.systemTemp.createTempSync('openim_ffi_test').path;

  test('initSDK, sync дуудлага', () async {
    final ok = await im.initSDK(
      platformID: IMPlatform.windows,
      apiAddr: 'http://127.0.0.1:1',
      wsAddr: 'ws://127.0.0.1:1',
      dataDir: dataDir,
      logLevel: 1,
      isLogStandardOutput: false,
      listener: OnConnectListener(),
    );
    expect(ok, true);
    expect(await im.getLoginStatus(), 1); // logout
    expect(await im.conversationManager.getAtAllTag(), isA<String>()); // sync, мөр буцаана
  });

  test('async алдаа PlatformException болно', () async {
    // Нэвтрээгүй үед core алдааг callback-аар (өөр thread-ээс) буцаана.
    await expectLater(
      im.conversationManager.getAllConversationList(),
      throwsA(isA<PlatformException>().having((e) => int.tryParse(e.code), 'code', isNotNull)),
    );
  });

  test('үл мэдэгдэх method', () async {
    await expectLater(FfiMethodChannel().invokeMethod('noSuchMethod', {}), throwsA(isA<MissingPluginException>()));
  });
}
