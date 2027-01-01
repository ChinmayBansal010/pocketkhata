import 'dart:ui' as ui;
import 'package:universal_io/io.dart';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class GpsCameraScreen extends StatefulWidget {
  const GpsCameraScreen({super.key});
  @override
  State<GpsCameraScreen> createState() => _GpsCameraScreenState();
}

class _GpsCameraScreenState extends State<GpsCameraScreen> {
  static const MethodChannel _galleryChannel = MethodChannel('com.chinmay.khataapp/gallery');
  CameraController? _camera;
  List<CameraDescription> _cameras = [];
  Position? _position;
  String _address = 'Address unavailable';
  String _status = 'Initializing camera and GPS...';
  bool _loading = true, _gallery = false, _busy = false, _flash = false, _bottom = true;
  String _custom = '';
  final Set<String> _fields = {'date', 'time', 'address', 'latlong', 'accuracy', 'name'};
  List<File> _photos = [];
  Offset _watermarkPosition = const Offset(0.5, 0.82);
  Future<Uint8List?>? _mapPreviewFuture;

  @override
  void initState() { super.initState(); _init(); }

  Future<void> _init() async {
    if (kIsWeb) {
      setState(() { _loading = false; _status = 'Local GPS Camera gallery is supported on Android and iOS.'; });
      return;
    }
    try {
      await _loadSettings();
      _cameras = await availableCameras();
      if (_cameras.isNotEmpty) await _start(_cameras.first);
      await _getLocation();
      await _loadPhotos();
    } catch (e) { _status = 'Initialization failed: $e'; }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final savedFields = prefs.getStringList('gps_camera_watermark_fields');
    if (savedFields != null) {
      _fields
        ..clear()
        ..addAll(savedFields);
    }
    _custom = prefs.getString('gps_camera_watermark_custom') ?? '';
    _bottom = prefs.getBool('gps_camera_watermark_bottom') ?? true;
  }

  Future<void> _start(CameraDescription description) async {
    final old = _camera;
    final next = CameraController(description, ResolutionPreset.high, enableAudio: false);
    _camera = next;
    await old?.dispose();
    await next.initialize();
    if (mounted) setState(() {});
  }

  Future<void> _getLocation() async {
    if (mounted) setState(() => _status = 'Getting GPS location...');
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (mounted) setState(() => _status = 'Location services are turned off.');
      return;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      if (mounted) setState(() => _status = 'Location permission not granted. Capture remains available.');
      return;
    }
    try {
      final p = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)));
      var address = 'Address unavailable';
      try {
        final list = await placemarkFromCoordinates(p.latitude, p.longitude);
        if (list.isNotEmpty) {
          final x = list.first;
          address = [x.name, x.street, x.subLocality, x.locality, x.subAdministrativeArea, x.administrativeArea, x.postalCode, x.country].whereType<String>().map((v) => v.trim()).where((v) => v.isNotEmpty).toSet().join(', ');
        }
      } catch (_) {}
      if (mounted) setState(() { _position = p; _address = address; _mapPreviewFuture = _loadMapTile(position: p); _status = 'GPS accuracy: ${p.accuracy.toStringAsFixed(1)} m'; });
    } catch (e) { if (mounted) setState(() => _status = 'GPS unavailable: $e'); }
  }

  Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/GPS_Camera');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<void> _loadPhotos() async {
    final d = await _dir();
    final list = d.listSync().whereType<File>().where((f) => f.path.toLowerCase().endsWith('.png')).toList();
    list.sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));
    if (mounted) setState(() => _photos = list);
  }

  Future<Uint8List?> _loadMapTile({Position? position}) async {
    final location = position ?? _position;
    if (location == null) return null;
    const zoom = 15;
    const tileSize = 256;
    const radius = 1;
    final latRad = location.latitude * math.pi / 180;
    final tileCount = math.pow(2, zoom);
    final centerX = ((location.longitude + 180) / 360 * tileCount).floor();
    final centerY = ((1 - math.log(math.tan(latRad) + 1 / math.cos(latRad)) / math.pi) / 2 * tileCount).floor();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const outputSize = tileSize * 3.0;
    canvas.drawRect(const Rect.fromLTWH(0, 0, outputSize, outputSize), Paint()..color = const Color(0xFFE2E8F0));
    final client = HttpClient();
    final requests = <Future<void>>[];
    for (var dy = -radius; dy <= radius; dy++) {
      for (var dx = -radius; dx <= radius; dx++) {
        final tileX = centerX + dx;
        final tileY = centerY + dy;
        requests.add(() async {
          try {
            final request = await client.getUrl(Uri.parse('https://tile.openstreetmap.org/$zoom/$tileX/$tileY.png'));
            request.headers.set(HttpHeaders.userAgentHeader, 'PocketKhata-GPSCamera/1.0');
            final response = await request.close().timeout(const Duration(seconds: 12));
            if (response.statusCode != HttpStatus.ok) return;
            final bytes = await response.fold<BytesBuilder>(BytesBuilder(), (builder, chunk) => builder..add(chunk)).then((builder) => builder.takeBytes());
            final codec = await ui.instantiateImageCodec(bytes);
            final frame = await codec.getNextFrame();
            canvas.drawImage(frame.image, Offset((dx + radius) * tileSize.toDouble(), (dy + radius) * tileSize.toDouble()), Paint()..filterQuality = FilterQuality.high);
            frame.image.dispose();
            codec.dispose();
          } catch (_) {}
        }());
      }
    }
    await Future.wait(requests);
    client.close(force: true);
    final mapImage = await recorder.endRecording().toImage(outputSize.toInt(), outputSize.toInt());
    final data = await mapImage.toByteData(format: ui.ImageByteFormat.png);
    mapImage.dispose();
    return data?.buffer.asUint8List();
  }

  Future<Uint8List> _stamp(Uint8List bytes) async {
    final formattedTime = DateFormat('hh:mm a').format(DateTime.now());
    final codec = await ui.instantiateImageCodec(bytes);
    final source = (await codec.getNextFrame()).image;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Size(source.width.toDouble(), source.height.toDouble());
    canvas.drawImage(source, Offset.zero, Paint());

    final scale = (source.width / 1080).clamp(0.75, 2.8).toDouble();
    final margin = 30.0 * scale;
    final padding = 24.0 * scale;
    final cardWidth = size.width - margin * 2;
    final bodySize = (source.width * 0.025).clamp(19, 42).toDouble();
    final smallSize = bodySize * 0.88;
    final gap = 12.0 * scale;
    final mapSize = (source.width * 0.19).clamp(145, 250).toDouble();
    final now = DateTime.now();
    final p = _position;
    final dateTime = [
      if (_fields.contains('date')) '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}',
      if (_fields.contains('time')) formattedTime,
    ].join('   •   ');
    final rows = <String>[
      if (dateTime.isNotEmpty) dateTime,
      if (_fields.contains('address')) _address,
      if (_fields.contains('latlong'))
        p == null ? 'Coordinates unavailable' : 'Lat: ${p.latitude.toStringAsFixed(6)}°   Long: ${p.longitude.toStringAsFixed(6)}°',
      if (_fields.contains('accuracy'))
        p == null ? 'GPS accuracy unavailable' : 'Accuracy: ±${p.accuracy.toStringAsFixed(1)} m',
      if (_fields.contains('name') && _custom.trim().isNotEmpty) _custom.trim(),
      if (p == null) 'Location unavailable',
    ];
    final textWidth = cardWidth - padding * 2 - mapSize - gap * 1.5;
    final detailPainters = rows.map((row) {
      final painter = TextPainter(
        text: TextSpan(
          text: row,
          style: TextStyle(
            color: const Color(0xFFF8FAFC),
            fontSize: row == dateTime ? smallSize : bodySize,
            fontWeight: row == dateTime ? FontWeight.w700 : FontWeight.w500,
            height: 1.35,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
        maxLines: row == _address ? 3 : 2,
        ellipsis: '…',
      )..layout(maxWidth: textWidth);
      return painter;
    }).toList();
    final detailsHeight = detailPainters.fold<double>(0, (sum, painter) => sum + painter.height) +
        gap * (detailPainters.length > 1 ? detailPainters.length - 1 : 0);
    final cardHeight = math.max(mapSize, detailsHeight) + padding * 2;
    final left = (_watermarkPosition.dx * size.width - cardWidth / 2).clamp(margin, size.width - cardWidth - margin).toDouble();
    final top = (_watermarkPosition.dy * size.height - cardHeight / 2).clamp(margin, size.height - cardHeight - margin).toDouble();
    final rect = Rect.fromLTWH(left, top, cardWidth, cardHeight);
    final radius = Radius.circular(30 * scale);

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.shift(Offset(0, 9 * scale)), radius),
      Paint()
        ..color = const Color(0x88000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 16 * scale),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, radius),
      Paint()
        ..shader = ui.Gradient.linear(
          rect.topLeft,
          rect.bottomRight,
          const [Color(0x9912171D), Color(0x8C0A1820), Color(0x99162028)],
          const [0.0, 0.5, 1.0],
        ),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, radius),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * scale
        ..color = const Color(0x6686E8D2),
    );

    final mapRect = Rect.fromLTWH(
      rect.left + padding,
      rect.top + (cardHeight - mapSize) / 2,
      mapSize,
      mapSize,
    );
    final mapRRect = RRect.fromRectAndRadius(mapRect, Radius.circular(20 * scale));
    canvas.save();
    canvas.clipRRect(mapRRect);
    canvas.drawRect(mapRect, Paint()..color = const Color(0xFFE2E8F0));
    final mapBytes = await (_mapPreviewFuture ??= _loadMapTile(position: p));
    if (mapBytes != null) {
      final mapCodec = await ui.instantiateImageCodec(mapBytes);
      final mapFrame = await mapCodec.getNextFrame();
      canvas.drawImageRect(
        mapFrame.image,
        Rect.fromLTWH(0, 0, mapFrame.image.width.toDouble(), mapFrame.image.height.toDouble()),
        mapRect,
        Paint()..filterQuality = FilterQuality.high,
      );
      mapFrame.image.dispose();
      mapCodec.dispose();
    } else {
      final fallback = TextPainter(
        text: const TextSpan(text: 'Map unavailable', style: TextStyle(color: Colors.black87, fontSize: 14)),
        textDirection: ui.TextDirection.ltr,
      )..layout(maxWidth: mapSize - 12);
      fallback.paint(canvas, Offset(mapRect.left + 6, mapRect.center.dy - fallback.height / 2));
    }
    final pin = mapRect.center;
    canvas.drawCircle(pin, 17 * scale, Paint()..color = const Color(0xFFE53945));
    canvas.drawCircle(pin, 7 * scale, Paint()..color = Colors.white);
    final attribution = TextPainter(
      text: TextSpan(text: '© OpenStreetMap contributors', style: TextStyle(color: Colors.white, fontSize: 7 * scale, shadows: const [Shadow(blurRadius: 3, color: Colors.black)])),
      textDirection: ui.TextDirection.ltr,
    )..layout(maxWidth: mapSize - 8 * scale);
    attribution.paint(canvas, Offset(mapRect.left + 4 * scale, mapRect.bottom - attribution.height - 3 * scale));
    canvas.restore();
    canvas.drawRRect(
      mapRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * scale
        ..color = const Color(0xFFFFFFFF),
    );

    final contentLeft = mapRect.right + gap;
    final totalTextHeight = detailsHeight;
    var textTop = rect.top + (cardHeight - totalTextHeight) / 2;
    for (final painter in detailPainters) {
      painter.paint(canvas, Offset(contentLeft, textTop));
      textTop += painter.height + gap;
    }

    final image = await recorder.endRecording().toImage(source.width, source.height);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    source.dispose();
    image.dispose();
    return data!.buffer.asUint8List();
  }

  Future<void> _capture() async {
    final c = _camera;
    if (c == null || !c.value.isInitialized || _busy) return;
    setState(() => _busy = true);
    try {
      final shot = await c.takePicture();
      final originalBytes = await shot.readAsBytes();
      final bytes = await _stamp(originalBytes);
      final d = await _dir();
      await File('${d.path}/GPS_${DateTime.now().millisecondsSinceEpoch}.png').writeAsBytes(bytes, flush: true);
      await _loadPhotos();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Photo saved locally with watermark.')),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Capture failed: $e')));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    final current = _camera?.description;
    final next = _cameras.firstWhere((c) => c.lensDirection != current?.lensDirection, orElse: () => _cameras.first);
    await _start(next);
  }

  Future<void> _saveToPhone(File file) async {
    try {
      final bytes = await file.readAsBytes();
      final savedPath = await _galleryChannel.invokeMethod<String>(
        'saveImage',
        {
          'bytes': bytes,
          'fileName': file.uri.pathSegments.last,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(savedPath == null ? 'Photo saved to phone gallery.' : 'Saved to Pictures/GPS_Camera.')),
      );
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save photo: ${e.message ?? e.code}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save photo: $e')),
      );
    }
  }

  Future<void> _delete(File f) async { await f.delete(); await _loadPhotos(); }

  @override
  void dispose() { _camera?.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(title: const Text('GPS Camera'), actions: [
        IconButton(tooltip: 'Gallery', onPressed: () => setState(() => _gallery = !_gallery), icon: Icon(_gallery ? Icons.camera_alt : Icons.photo_library_outlined)),
        if (!_gallery) IconButton(tooltip: 'Watermark settings', onPressed: _settings, icon: const Icon(Icons.tune)),
      ]),
      body: kIsWeb ? Center(child: Text(_status)) : _gallery ? _galleryView() : _cameraView(),
    );
  }

  Widget _watermarkPreview() {
    final position = _position;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth * 0.9;
        const cardHeight = 100.0;
        final left = (_watermarkPosition.dx * constraints.maxWidth - width / 2).clamp(6.0, constraints.maxWidth - width - 6.0);
        final top = (_watermarkPosition.dy * constraints.maxHeight - cardHeight / 2).clamp(6.0, constraints.maxHeight - cardHeight - 6.0);
        return Stack(children: [
          Positioned(
            left: left,
            top: top,
            width: width,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (details) {
                setState(() {
                  _watermarkPosition = Offset(
                    (_watermarkPosition.dx + details.delta.dx / constraints.maxWidth).clamp(0.0, 1.0),
                    (_watermarkPosition.dy + details.delta.dy / constraints.maxHeight).clamp(0.0, 1.0),
                  );
                });
              },
              child: Material(
                color: const Color(0xCC101820),
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.all(9),
                  child: Row(children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: SizedBox(
                        width: 78,
                        height: 78,
                        child: Stack(fit: StackFit.expand, children: [
                          if (position == null)
                            const ColoredBox(color: Color(0xFFE2E8F0), child: Icon(Icons.map))
                          else
                            FutureBuilder<Uint8List?>(
                              future: _mapPreviewFuture ??= _loadMapTile(position: position),
                              builder: (context, snapshot) => snapshot.data == null
                                  ? const ColoredBox(color: Color(0xFFE2E8F0), child: Center(child: Icon(Icons.map_outlined)))
                                  : Image.memory(snapshot.data!, fit: BoxFit.cover, gaplessPlayback: true),
                            ),
                          const Center(child: Icon(Icons.location_pin, color: Color(0xFFE53945), size: 25)),
                          const Positioned(left: 1, right: 1, bottom: 1, child: Text('© OpenStreetMap', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 6, shadows: [Shadow(blurRadius: 3)]))),
                        ]),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        '${_address}\n${position == null ? 'GPS unavailable' : '${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)}'}',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 11),
                      ),
                    ),
                    const Icon(Icons.drag_indicator, color: Colors.white70),
                  ]),
                ),
              ),
            ),
          ),
        ]);
      },
    );
  }

  Widget _cameraView() {
    final c = _camera;
    return Column(children: [
      Expanded(child: Container(color: Colors.black, width: double.infinity, child: c != null && c.value.isInitialized ? Stack(fit: StackFit.expand, children: [Center(child: CameraPreview(c)), _watermarkPreview()]) : const Center(child: Text('Camera unavailable', style: TextStyle(color: Colors.white))))),
      Container(
        width: double.infinity,
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Icon(Icons.location_on, color: _position == null ? Colors.orange : Colors.teal),
                Expanded(child: Text(_status, maxLines: 2, overflow: TextOverflow.ellipsis)),
                IconButton(tooltip: 'Refresh GPS', onPressed: _getLocation, icon: const Icon(Icons.my_location)),
              ]),
              Text(_address, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                IconButton(tooltip: 'Flash', onPressed: () async { final v = !_flash; await c?.setFlashMode(v ? FlashMode.torch : FlashMode.off); if (mounted) setState(() => _flash = v); }, icon: Icon(_flash ? Icons.flash_on : Icons.flash_off)),
                FilledButton.icon(onPressed: _busy ? null : _capture, icon: const Icon(Icons.camera_alt), label: Text(_busy ? 'Saving...' : 'Capture')),
                IconButton(tooltip: 'Switch camera', onPressed: _switchCamera, icon: const Icon(Icons.flip_camera_android)),
              ]),
            ]),
          ),
        ),
      ),
    ]);
  }

  Widget _galleryView() {
    if (_photos.isEmpty) return const Center(child: Text('No GPS photos saved yet.'));
    return GridView.builder(padding: const EdgeInsets.all(10), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 8, mainAxisSpacing: 8), itemCount: _photos.length, itemBuilder: (context, i) {
      final f = _photos[i];
      return GestureDetector(onTap: () => showDialog<void>(context: context, builder: (_) => Dialog(child: InteractiveViewer(child: Image.file(f)))), child: Stack(fit: StackFit.expand, children: [Image.file(f, fit: BoxFit.cover), Positioned(
          right: 3,
          top: 3,
          child: Column(
            children: [
              IconButton.filled(
                tooltip: 'Save to phone',
                onPressed: () => _saveToPhone(f),
                icon: const Icon(Icons.download),
              ),
              IconButton.filled(
                tooltip: 'Delete',
                onPressed: () => _delete(f),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        )]));
    });
  }

  void _settings() {
    const options = {
      'date': 'Date',
      'time': 'Time',
      'address': 'Full address',
      'latlong': 'Latitude / Longitude',
      'accuracy': 'GPS accuracy',
      'name': 'Custom name / text',
    };
    final selectedFields = Set<String>.from(_fields);
    var customText = _custom;
    var bottomPosition = _bottom;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => StatefulBuilder(
        builder: (context, refresh) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              16,
              18,
              MediaQuery.viewInsetsOf(context).bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Watermark settings', style: Theme.of(context).textTheme.titleLarge),
                  ...options.entries.map((e) => CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(e.value),
                    value: selectedFields.contains(e.key),
                    onChanged: (value) => refresh(() {
                      if (value == true) {
                        selectedFields.add(e.key);
                      } else {
                        selectedFields.remove(e.key);
                      }
                    }),
                  )),
                  TextFormField(
                    initialValue: customText,
                    decoration: const InputDecoration(
                      labelText: 'Custom name / text',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) => customText = value,
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Top')),
                      ButtonSegment(value: true, label: Text('Bottom')),
                    ],
                    selected: {bottomPosition},
                    onSelectionChanged: (value) => refresh(() => bottomPosition = value.first),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () async {
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setStringList('gps_camera_watermark_fields', selectedFields.toList());
                        await prefs.setString('gps_camera_watermark_custom', customText);
                        await prefs.setBool('gps_camera_watermark_bottom', bottomPosition);
                        if (!mounted) return;
                        setState(() {
                          _fields
                            ..clear()
                            ..addAll(selectedFields);
                          _custom = customText;
                          _bottom = bottomPosition;
                        });
                        if (sheet.mounted) Navigator.pop(sheet);
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          const SnackBar(content: Text('Watermark settings saved.')),
                        );
                      },
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Save settings'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
