import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RingLightApp());
}

@pragma('vm:entry-point')
void overlayMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const OverlayRingLightApp());
}

class RingLightApp extends StatelessWidget {
  const RingLightApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RingLightScreen(),
    );
  }
}

class RingLightScreen extends StatefulWidget {
  const RingLightScreen({super.key});

  @override
  State<RingLightScreen> createState() => _RingLightScreenState();
}

class _RingLightScreenState extends State<RingLightScreen>
    with WidgetsBindingObserver {
  static const MethodChannel _appControlChannel = MethodChannel(
    'ring_light/app_control',
  );

  double _brightness = 0.85;
  double _ringWidth = 32;
  double _topWidth = 96;
  double _rightWidth = 32;
  double _bottomWidth = 96;
  double _leftWidth = 32;
  Color _ringColor = const Color(0xFFFFFFFF);
  bool _overlayActive = false;

  static const List<Color> _naturalColors = [
    Color(0xFFFFFFFF), // white
    Color(0xFFB0C4DE), // Moon (soft moonlight blue-gray)
    Color(0xFFFFE0BD), // Light Skin
    Color(0xFFFF0000), // Red
    Color(0xFF00FF00), // Green
    Color(0xFF0000FF), // Blue
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _resetOverlayOnLaunch();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _closeOverlayIfRunning();
    }
  }

  Future<void> _resetOverlayOnLaunch() async {
    await _closeOverlayIfRunning();
  }

  Future<void> _closeOverlayIfRunning() async {
    final isActive = await FlutterOverlayWindow.isActive();
    if (isActive) {
      await FlutterOverlayWindow.closeOverlay();
    }
    if (!mounted) return;
    setState(() => _overlayActive = false);
  }

  Future<void> _ensureOverlayPermission() async {
    final granted = await FlutterOverlayWindow.isPermissionGranted();
    if (!granted) {
      await FlutterOverlayWindow.requestPermission();
    }
  }

  Future<void> _showOverlay() async {
    await _ensureOverlayPermission();

    final granted = await FlutterOverlayWindow.isPermissionGranted();
    if (!granted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Overlay permission is required.')),
      );
      return;
    }

    await FlutterOverlayWindow.showOverlay(
      enableDrag: false,
      height: WindowSize.fullCover,
      width: WindowSize.fullCover,
      alignment: OverlayAlignment.center,
      startPosition: const OverlayPosition(0, 0),
      flag: OverlayFlag.clickThrough,
      visibility: NotificationVisibility.visibilityPublic,
      overlayTitle: 'Ring Light',
      overlayContent: 'Ring light is active',
    );

    await FlutterOverlayWindow.moveOverlay(const OverlayPosition(0, 0));
    await _syncOverlay();
    if (!mounted) return;
    setState(() => _overlayActive = true);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    await _sendAppToBackground();
  }

  Future<void> _syncOverlay() async {
    final payload = jsonEncode({
      'brightness': _brightness,
      'ringWidth': _ringWidth,
      'topWidth': _topWidth,
      'rightWidth': _rightWidth,
      'bottomWidth': _bottomWidth,
      'leftWidth': _leftWidth,
      'ringColor': _ringColor.toARGB32(),
    });
    await FlutterOverlayWindow.shareData(payload);
  }

  Future<void> _hideOverlay() async {
    await FlutterOverlayWindow.closeOverlay();
    if (!mounted) return;
    setState(() => _overlayActive = false);
  }

  Future<void> _toggleOverlay() async {
    if (_overlayActive) {
      await _hideOverlay();
      return;
    }
    await _showOverlay();
  }

  Future<void> _sendAppToBackground() async {
    try {
      await _appControlChannel.invokeMethod<void>('moveTaskToBack');
    } catch (_) {
      // Ignore on unsupported platforms.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: RingLightView(
              brightness: _brightness,
              topWidth: _topWidth,
              rightWidth: _rightWidth,
              bottomWidth: _bottomWidth,
              leftWidth: _leftWidth,
              ringColor: _ringColor,
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(16),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Align(
                      alignment: Alignment.center,
                      child: IconButton.filled(
                        onPressed: _toggleOverlay,
                        iconSize: 56,
                        style: IconButton.styleFrom(
                          minimumSize: const Size(84, 84),
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black,
                        ),
                        icon: Icon(
                          _overlayActive
                              ? Icons.stop_rounded
                              : Icons.play_arrow_rounded,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _SliderTile(
                      label: 'Brightness',
                      value: _brightness,
                      min: 0.1,
                      max: 1.0,
                      onChanged: (value) async {
                        setState(() => _brightness = value);
                        await _syncOverlay();
                      },
                    ),
                    const SizedBox(height: 8),
                    _SliderTile(
                      label: 'Ring Width',
                      value: _ringWidth,
                      min: 0,
                      max: 160,
                      onChanged: (value) async {
                        setState(() {
                          _ringWidth = value;
                          _leftWidth = value;
                          _rightWidth = value;
                          _topWidth = (value * 3).clamp(0.0, 160.0);
                          _bottomWidth = (value * 3).clamp(0.0, 160.0);
                        });
                        await _syncOverlay();
                      },
                    ),
                    const SizedBox(height: 6),
                    _MiniSliderTile(
                      label: 'Top',
                      value: _topWidth,
                      min: 0,
                      max: 160,
                      onChanged: (value) async {
                        setState(() => _topWidth = value);
                        await _syncOverlay();
                      },
                    ),
                    _MiniSliderTile(
                      label: 'Right',
                      value: _rightWidth,
                      min: 0,
                      max: 160,
                      onChanged: (value) async {
                        setState(() => _rightWidth = value);
                        await _syncOverlay();
                      },
                    ),
                    _MiniSliderTile(
                      label: 'Bottom',
                      value: _bottomWidth,
                      min: 0,
                      max: 160,
                      onChanged: (value) async {
                        setState(() => _bottomWidth = value);
                        await _syncOverlay();
                      },
                    ),
                    _MiniSliderTile(
                      label: 'Left',
                      value: _leftWidth,
                      min: 0,
                      max: 160,
                      onChanged: (value) async {
                        setState(() => _leftWidth = value);
                        await _syncOverlay();
                      },
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _naturalColors.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (context, index) {
                          final color = _naturalColors[index];
                          final selected =
                              color.toARGB32() == _ringColor.toARGB32();
                          return GestureDetector(
                            onTap: () async {
                              setState(() => _ringColor = color);
                              await _syncOverlay();
                            },
                            child: Container(
                              width: 36,
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: selected
                                      ? Colors.white
                                      : Colors.white54,
                                  width: selected ? 2.5 : 1,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class OverlayRingLightApp extends StatefulWidget {
  const OverlayRingLightApp({super.key});

  @override
  State<OverlayRingLightApp> createState() => _OverlayRingLightAppState();
}

class _OverlayRingLightAppState extends State<OverlayRingLightApp> {
  double _brightness = 0.85;
  double _topWidth = 32;
  double _rightWidth = 32;
  double _bottomWidth = 32;
  double _leftWidth = 32;
  Color _ringColor = const Color(0xFFFFFFFF);

  @override
  void initState() {
    super.initState();
    FlutterOverlayWindow.overlayListener.listen((dynamic data) {
      final raw = data?.toString();
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final brightness = (decoded['brightness'] as num?)?.toDouble();
      final topWidth = (decoded['topWidth'] as num?)?.toDouble();
      final rightWidth = (decoded['rightWidth'] as num?)?.toDouble();
      final bottomWidth = (decoded['bottomWidth'] as num?)?.toDouble();
      final leftWidth = (decoded['leftWidth'] as num?)?.toDouble();
      final ringColorValue = (decoded['ringColor'] as num?)?.toInt();
      if (brightness == null ||
          topWidth == null ||
          rightWidth == null ||
          bottomWidth == null ||
          leftWidth == null ||
          ringColorValue == null) {
        return;
      }
      if (!mounted) return;
      setState(() {
        _brightness = brightness;
        _topWidth = topWidth;
        _rightWidth = rightWidth;
        _bottomWidth = bottomWidth;
        _leftWidth = leftWidth;
        _ringColor = Color(ringColorValue);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MediaQuery.removePadding(
        context: context,
        removeLeft: true,
        removeTop: true,
        removeRight: true,
        removeBottom: true,
        child: ColoredBox(
          color: Colors.transparent,
          child: SizedBox.expand(
            child: IgnorePointer(
              child: RingLightView(
                brightness: _brightness,
                topWidth: _topWidth,
                rightWidth: _rightWidth,
                bottomWidth: _bottomWidth,
                leftWidth: _leftWidth,
                ringColor: _ringColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RingLightView extends StatelessWidget {
  const RingLightView({
    super.key,
    required this.brightness,
    required this.topWidth,
    required this.rightWidth,
    required this.bottomWidth,
    required this.leftWidth,
    required this.ringColor,
  });

  final double brightness;
  final double topWidth;
  final double rightWidth;
  final double bottomWidth;
  final double leftWidth;
  final Color ringColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: RingLightPainter(
        topWidth: topWidth,
        rightWidth: rightWidth,
        bottomWidth: bottomWidth,
        leftWidth: leftWidth,
        color: ringColor.withValues(alpha: brightness.clamp(0.0, 1.0)),
      ),
      child: const SizedBox.expand(),
    );
  }
}

class RingLightPainter extends CustomPainter {
  RingLightPainter({
    required this.topWidth,
    required this.rightWidth,
    required this.bottomWidth,
    required this.leftWidth,
    required this.color,
  });

  final double topWidth;
  final double rightWidth;
  final double bottomWidth;
  final double leftWidth;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final t = topWidth.clamp(0.0, size.height / 2);
    final r = rightWidth.clamp(0.0, size.width / 2);
    final b = bottomWidth.clamp(0.0, size.height / 2);
    final l = leftWidth.clamp(0.0, size.width / 2);
    final paint = Paint()..color = color;

    if (t > 0) {
      final topRect = Rect.fromLTWH(0, 0, size.width, t);
      canvas.drawRect(topRect, paint);
    }

    if (b > 0) {
      final bottomRect = Rect.fromLTWH(0, size.height - b, size.width, b);
      canvas.drawRect(bottomRect, paint);
    }

    if (l > 0) {
      final leftRect = Rect.fromLTWH(0, 0, l, size.height);
      canvas.drawRect(leftRect, paint);
    }

    if (r > 0) {
      final rightRect = Rect.fromLTWH(size.width - r, 0, r, size.height);
      canvas.drawRect(rightRect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant RingLightPainter oldDelegate) {
    return oldDelegate.topWidth != topWidth ||
        oldDelegate.rightWidth != rightWidth ||
        oldDelegate.bottomWidth != bottomWidth ||
        oldDelegate.leftWidth != leftWidth ||
        oldDelegate.color != color;
  }
}

class _MiniSliderTile extends StatelessWidget {
  const _MiniSliderTile({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 56,
          child: Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

class _SliderTile extends StatelessWidget {
  const _SliderTile({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label: ${value.toStringAsFixed(2)}',
          style: const TextStyle(color: Colors.white),
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
