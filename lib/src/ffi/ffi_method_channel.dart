import 'dart:async';
import 'dart:convert';
import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

/// Windows: native plugin (C++) байхгүй — core-ийг `openim_sdk_ffi.dll`-ээс (openim-sdk-core/ffi,
/// `scripts/build_windows.ps1`) Dart FFI-аар шууд дуудна. Manager-ууд `MethodChannel`-тэй ажилладаг хэвээр
/// үлдэхийн тулд энэ класс channel-ийн `invokeMethod` / `setMethodCallHandler`-ийг DLL рүү чиглүүлнэ.
///
/// Протокол (JSON): `OpenIMInvoke({"id","method","args"})` → callback `{"id","data"}` эсвэл
/// `{"id","errCode","errMsg"}`; listener event нь `{"method","type","data"}`.
class FfiMethodChannel extends MethodChannel {
  FfiMethodChannel() : super('flutter_openim_sdk');

  /// DLL-ийн зам. Апп дотор exe-ийн хажууд багцлагддаг тул нэр нь хангалттай; тест өөр зам зааж болно.
  static String libraryPath = 'openim_sdk_ffi.dll';

  void Function(Pointer<Utf8>)? _invoke;
  late void Function(Pointer<Utf8>) _free;
  // ignore: unused_field — GC-д цуглуулагдвал native callback хүчингүй болно.
  NativeCallable<Void Function(Pointer<Utf8>)>? _callable;

  int _nextId = 0;
  final _pending = <int, Completer<dynamic>>{};
  Future<dynamic> Function(MethodCall call)? _handler;

  void _ensureLoaded() {
    if (_invoke != null) return;
    final lib = _hidingStdHandles(() {
      final lib = DynamicLibrary.open(libraryPath);
      final callable = NativeCallable<Void Function(Pointer<Utf8>)>.listener(_onNative)..keepIsolateAlive = false;
      _callable = callable;
      // Экспортолсон эхний дуудлага нь Go runtime бүрэн эхэлж (package init) дуустал хүлээдэг.
      lib.lookupFunction<Void Function(Pointer<NativeFunction<Void Function(Pointer<Utf8>)>>),
          void Function(Pointer<NativeFunction<Void Function(Pointer<Utf8>)>>)>('OpenIMSetCallback')(
        callable.nativeFunction,
      );
      return lib;
    });
    _free = lib.lookupFunction<Void Function(Pointer<Utf8>), void Function(Pointer<Utf8>)>('OpenIMFree');
    _invoke = lib.lookupFunction<Void Function(Pointer<Utf8>), void Function(Pointer<Utf8>)>('OpenIMInvoke');
  }

  /// [load]-ийн туршид (DLL ачаалж, Go runtime эхэлж дуустал) процессын stdout / stderr-ийг түр `NUL` болгоно.
  ///
  /// Go (1.25+) runtime эхлэхдээ `GetStdHandle`-ээр авсан stdout / stderr нь overlapped pipe байвал
  /// (`flutter run`, эсвэл гаралтыг нь уншдаг аливаа эцэг процесс) өөрийн I/O completion port-д бүртгэж
  /// `FILE_SKIP_SET_EVENT_ON_HANDLE` тавьдаг. Түүний дараа Flutter-ийн `print` (overlapped-гүй `WriteFile`)
  /// нэг л удаа хүлээлтэд орвол handle-д дохио ирэхгүй тул UI thread үүрд гацна (нэвтэрсний дараа апп
  /// "Not Responding" болж байсан, 2026-12-18). Go handle-ийг зөвхөн эхлэхдээ авдаг тул тэр хугацаанд NUL
  /// харуулаад буцааж сэргээнэ — core-ийн stdout лог алга болно (файл руу бичигдсээр байна).
  ///
  /// Go runtime нь `LoadLibrary` буцсаны дараа тусдаа thread дээр эхэлдэг тул [load] дотор экспортолсон
  /// функц дуудаж (тэр нь init дуустал хүлээнэ) байж л сэргээнэ.
  T _hidingStdHandles<T>(T Function() load) {
    const stdOutput = -11, stdError = -12;
    final kernel32 = DynamicLibrary.open('kernel32.dll');
    final getStdHandle = kernel32.lookupFunction<IntPtr Function(Int32), int Function(int)>('GetStdHandle');
    final setStdHandle =
        kernel32.lookupFunction<Int32 Function(Int32, IntPtr), int Function(int, int)>('SetStdHandle');
    final createFile = kernel32.lookupFunction<
        IntPtr Function(Pointer<Utf16>, Uint32, Uint32, Pointer<Void>, Uint32, Uint32, IntPtr),
        int Function(Pointer<Utf16>, int, int, Pointer<Void>, int, int, int)>('CreateFileW');
    final name = 'NUL'.toNativeUtf16();
    // GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, OPEN_EXISTING. Go энэ handle-ийг хадгалдаг тул хаахгүй.
    final nul = createFile(name, 0x40000000, 0x3, nullptr, 3, 0, 0);
    malloc.free(name);
    if (nul == -1) return load();
    final out = getStdHandle(stdOutput), err = getStdHandle(stdError);
    setStdHandle(stdOutput, nul);
    setStdHandle(stdError, nul);
    try {
      return load();
    } finally {
      setStdHandle(stdOutput, out);
      setStdHandle(stdError, err);
    }
  }

  /// Go-ийн аль ч thread-ээс ирнэ; `NativeCallable.listener` үүнийг энэ isolate-ийн event loop руу дамжуулна.
  void _onNative(Pointer<Utf8> p) {
    final Map<String, dynamic> msg;
    try {
      msg = jsonDecode(p.toDartString());
    } finally {
      _free(p);
    }
    final id = msg['id'];
    if (id == null) {
      _handler?.call(MethodCall(msg['method'], msg));
      return;
    }
    final completer = _pending.remove(id);
    if (completer == null) return;
    final errCode = msg['errCode'];
    if (errCode == null) {
      completer.complete(msg['data']);
    } else if (errCode == 'notImplemented') {
      completer.completeError(MissingPluginException('flutter_openim_sdk (windows): ${msg['errMsg']}'));
    } else {
      completer.completeError(PlatformException(code: '$errCode', message: msg['errMsg']));
    }
  }

  @override
  Future<T?> invokeMethod<T>(String method, [dynamic arguments]) async {
    _ensureLoaded();
    final id = ++_nextId;
    final completer = Completer<dynamic>();
    _pending[id] = completer;
    final request = jsonEncode({'id': id, 'method': method, 'args': arguments}).toNativeUtf8();
    try {
      _invoke!(request);
    } finally {
      malloc.free(request);
    }
    return await completer.future as T?;
  }

  @override
  void setMethodCallHandler(Future<dynamic> Function(MethodCall call)? handler) {
    _handler = handler;
  }
}
