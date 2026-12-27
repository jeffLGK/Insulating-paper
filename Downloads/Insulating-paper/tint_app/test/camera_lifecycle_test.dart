// 相機畫面的生命週期測試（假相機，不需實機）。
//
// 背景：App 失去焦點時會釋放相機；恢復時必須重新開啟，
// 否則畫面會永遠停在轉圈（2026-12-27 於 iPad TestFlight 版發現）。

import 'dart:async';

// ignore: depend_on_referenced_packages
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tint_app/features/image_match/camera_capture_screen.dart';

class _FakeCamera extends CameraPlatform {
  int created = 0;
  final disposed = <int>[];

  /// 為 true 時，相機永遠不回報啟動完成。
  bool hang = false;

  @override
  Future<List<CameraDescription>> availableCameras() async => const [
        CameraDescription(
          name: 'back',
          lensDirection: CameraLensDirection.back,
          sensorOrientation: 90,
        ),
      ];

  @override
  Future<int> createCameraWithSettings(
          CameraDescription d, MediaSettings? s) async =>
      ++created;

  @override
  Future<void> initializeCamera(int id,
          {ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown}) =>
      hang ? Completer<void>().future : Future.value();

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int id) => hang
      ? StreamController<CameraInitializedEvent>.broadcast().stream
      : Stream.value(CameraInitializedEvent(
          id, 640, 480, ExposureMode.auto, false, FocusMode.auto, false));

  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      const Stream.empty();

  @override
  Widget buildPreview(int id) => SizedBox(key: ValueKey('preview-$id'));

  @override
  Future<void> dispose(int id) async => disposed.add(id);
}

void main() {
  late _FakeCamera cam;

  setUp(() {
    cam = _FakeCamera();
    CameraPlatform.instance = cam;
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> open(WidgetTester t) async {
    await t.pumpWidget(const MaterialApp(home: CameraCaptureScreen()));
    await settle(t);
  }

  final spinner = find.byType(CircularProgressIndicator);

  testWidgets('開啟後顯示預覽', (t) async {
    await open(t);
    expect(spinner, findsNothing);
    expect(find.byKey(const ValueKey('preview-1')), findsOneWidget);
  });

  testWidgets('失去焦點再恢復，會重新開啟相機', (t) async {
    await open(t);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await settle(t);
    expect(cam.disposed, [1]);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(t);
    expect(spinner, findsNothing);
    expect(find.byKey(const ValueKey('preview-2')), findsOneWidget);
  });

  testWidgets('啟動期間失去焦點，恢復後仍會開啟', (t) async {
    await t.pumpWidget(const MaterialApp(home: CameraCaptureScreen()));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await settle(t);
    expect(spinner, findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(t);
    expect(find.byKey(const ValueKey('preview-2')), findsOneWidget);
    expect(cam.disposed, [1]);
  });

  testWidgets('相機沒有回應時顯示錯誤，可重試', (t) async {
    cam.hang = true;
    await open(t);
    expect(spinner, findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    await t.pump(const Duration(seconds: 10));
    await settle(t);
    expect(find.text('相機沒有回應，請重試'), findsOneWidget);

    cam.hang = false;
    await t.tap(find.text('重試'));
    await settle(t);
    expect(spinner, findsNothing);
    expect(find.byKey(const ValueKey('preview-2')), findsOneWidget);
  });
}
