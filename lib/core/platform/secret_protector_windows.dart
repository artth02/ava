import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'secret_protector.dart';

/// `DATA_BLOB` from `wincrypt.h`.
final class _Blob extends Struct {
  @Uint32()
  external int length;
  external Pointer<Uint8> data;
}

typedef _CryptC = Int32 Function(Pointer<_Blob> input, Pointer<Void> description, Pointer<_Blob> entropy,
    Pointer<Void> reserved, Pointer<Void> prompt, Uint32 flags, Pointer<_Blob> output);
typedef _CryptDart = int Function(Pointer<_Blob> input, Pointer<Void> description, Pointer<_Blob> entropy,
    Pointer<Void> reserved, Pointer<Void> prompt, int flags, Pointer<_Blob> output);
typedef _FreeC = Pointer<Void> Function(Pointer<Void> memory);

/// Never show a dialog.
const int _kNoUi = 0x1;

/// Windows Data Protection (`CryptProtectData`): only this Windows user can
/// read the value back.
class WindowsSecretProtector implements SecretProtector {
  WindowsSecretProtector() {
    if (!Platform.isWindows) {
      throw UnsupportedError('WindowsSecretProtector requires Windows');
    }
    final crypt = DynamicLibrary.open('crypt32.dll');
    _protect = crypt.lookupFunction<_CryptC, _CryptDart>('CryptProtectData');
    _unprotect = crypt.lookupFunction<_CryptC, _CryptDart>('CryptUnprotectData');
    _free = DynamicLibrary.open('kernel32.dll').lookupFunction<_FreeC, _FreeC>('LocalFree');
  }

  late final _CryptDart _protect;
  late final _CryptDart _unprotect;
  late final _FreeC _free;

  @override
  String protect(String secret) => base64.encode(_run(_protect, utf8.encode(secret)));

  @override
  String unprotect(String stored) => utf8.decode(_run(_unprotect, base64.decode(stored)));

  Uint8List _run(_CryptDart call, List<int> bytes) => using((arena) {
        final input = arena<_Blob>();
        final output = arena<_Blob>();
        final data = arena<Uint8>(bytes.length);
        data.asTypedList(bytes.length).setAll(0, bytes);
        input.ref
          ..length = bytes.length
          ..data = data;
        final ok = call(input, nullptr, nullptr, nullptr, nullptr, _kNoUi, output);
        if (ok == 0) throw const FormatException('Windows could not read the protected value');
        try {
          return Uint8List.fromList(output.ref.data.asTypedList(output.ref.length));
        } finally {
          _free(output.ref.data.cast());
        }
      });
}
