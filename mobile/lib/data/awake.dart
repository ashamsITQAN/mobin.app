// «إبقاء الشاشة مضاءة»: the device is asked to keep its screen lit while the app is in front of the reader (Android's
// FLAG_KEEP_SCREEN_ON on the app's window, the iPhone's isIdleTimerDisabled), or to let it go dark as it is set to.
import 'package:flutter/services.dart';

const _screen = MethodChannel('mobin.app/screen');

Future<void> keepScreenAwake(bool on) => _screen.invokeMethod<void>('awake', on);
