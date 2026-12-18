// Report Screen — Client-Only (All AI via Flask Backend)
// Flutter sends image (multipart/form-data) + GPS (lat/lng) to backend.
// Backend handles: image classification, routing, severity, department.
// NO AI logic, NO API keys in this file or anywhere in Flutter.
// Upgrade: Professional Camera Package with Live Viewfinder & Permission handling.
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:confetti/confetti.dart';
import '../services/auth_service.dart';
import '../services/api_service.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  // Camera state
  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  bool _isCameraInitialized = false;
  bool _isCameraError = false;

  // Image state
  XFile? _pickedFile;
  Uint8List? _imageBytes;
  bool _isCameraMode = true;

  // Location state
  String? _latitude;
  String? _longitude;
  String? _address;
  bool _isCapturingLocation = false;

  // Voice state
  bool _isListening = false;
  final stt.SpeechToText _speech = stt.SpeechToText();

  // Submit state
  bool _isSubmitting = false;

  int _step = 0;
  final ConfettiController _confettiController =
      ConfettiController(duration: const Duration(seconds: 2));

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _captureLocation();
    _initCameras();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _cameraController?.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  // ==================== CAMERA ====================

  Future<void> _initCameras() async {
    try {
      // 1. Check Permissions First
      final status = await Permission.camera.request();
      if (status.isDenied || status.isPermanentlyDenied) {
        _showError('Camera permission required');
        setState(() => _isCameraError = true);
        return;
      }

      _cameras = await availableCameras();
      if (_cameras.isNotEmpty) {
        // Try to find the back camera first
        CameraDescription? selectedCamera;
        try {
          selectedCamera = _cameras.firstWhere(
            (camera) => camera.lensDirection == CameraLensDirection.back,
          );
        } catch (_) {
          selectedCamera = _cameras.first;
        }

        _cameraController = CameraController(
          selectedCamera,
          ResolutionPreset.high,
          enableAudio: false,
        );

        await _cameraController!.initialize();
        if (mounted) {
          setState(() {
            _isCameraInitialized = true;
          });
        }
      } else {
        setState(() => _isCameraError = true);
      }
    } catch (e) {
      debugPrint('Camera initialization error: $e');
      if (mounted) {
        setState(() {
          _isCameraError = true;
        });
      }
    }
  }

  Future<void> _captureFromCameraController() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      _showError('Camera not ready');
      return;
    }

    try {
      final XFile photo = await _cameraController!.takePicture();
      final bytes = await photo.readAsBytes();
      setState(() {
        _pickedFile = photo;
        _imageBytes = bytes;
      });
    } catch (e) {
      _showError('Capture error: $e');
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (photo != null) await _handlePickedFile(photo);
    } catch (e) {
      _showError('Gallery error: $e');
    }
  }

  Future<void> _handlePickedFile(XFile file) async {
    final bytes = await file.readAsBytes();
    setState(() {
      _pickedFile = file;
      _imageBytes = bytes;
    });
  }

  // ==================== GPS ====================

  Future<void> _captureLocation() async {
    setState(() => _isCapturingLocation = true);
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied) {
          throw Exception('Location permission denied');
        }
      }
      if (perm == LocationPermission.deniedForever) {
        throw Exception('Location permanently denied. Enable in settings.');
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      String addressStr =
          '${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';

      setState(() {
        _latitude = position.latitude.toStringAsFixed(6);
        _longitude = position.longitude.toStringAsFixed(6);
        _address = addressStr;
        _isCapturingLocation = false;
      });
    } catch (e) {
      _showError('Location error: $e');
      setState(() => _isCapturingLocation = false);
    }
  }

  // ==================== VOICE ====================

  Future<void> _toggleVoiceInput() async {
    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      return;
    }

    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            if (mounted) setState(() => _isListening = false);
          }
        },
        onError: (error) {
          if (mounted) {
            _showError('Speech error: ${error.errorMsg}');
            setState(() => _isListening = false);
          }
        },
      );

      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          onResult: (result) {
            if (mounted) {
              setState(() {
                _descriptionController.text = result.recognizedWords;
              });
            }
          },
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 5),
        );
      } else {
        _showError('Speech recognition not available');
      }
    } catch (e) {
      _showError('Voice not available: $e');
      setState(() => _isListening = false);
    }
  }

  // ==================== SUBMIT ====================

  Future<void> _submitReport() async {
    if (_pickedFile == null || _imageBytes == null) {
      _showError('Please capture or upload an image');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final auth = Provider.of<AuthService>(context, listen: false);

      final result = await ApiService.reportIssueBytes(
        imageBytes: _imageBytes!,
        fileName: _pickedFile!.name,
        title: _titleController.text.trim().isEmpty
            ? 'Issue Report'
            : _titleController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? 'Photo evidence attached'
            : _descriptionController.text.trim(),
        latitude: _latitude ?? '0',
        longitude: _longitude ?? '0',
        address: _address,
        reportedBy: auth.userName,
        reporterEmail: auth.userEmail,
      );

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      if (result['message'] != null || result['issue_type'] != null) {
        _confettiController.play();
        _showAIInsightDialog(result);
      } else {
        _showError(result['error'] ?? 'Failed to submit report');
      }
    } catch (e) {
      setState(() => _isSubmitting = false);
      _showError('Network error: $e');
    }
  }

  /// Pretty-print a backend issue_type like "water_leak" -> "Water Leak".
String _prettyIssueName(dynamic value) {
  if (value == null || (value is String && value.trim().isEmpty)) {
    return 'Not recognized';
  }
  final text = value.toString().trim();
  if (text.isEmpty || text.toLowerCase() == 'unknown') {
    return 'Not recognized';
  }
  return text
      .replaceAll('_', ' ')
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
      .join(' ');
}

void _showAIInsightDialog(Map<String, dynamic> result) {
    final rawConfidence = result['confidence'];
    final confidence = rawConfidence is num ? rawConfidence.toDouble() : null;
    final verified = confidence != null && confidence >= 0.60;
    final rawType = result['issue_type'];
    final hasType = rawType is String &&
        rawType.trim().isNotEmpty &&
        rawType.toLowerCase() != 'unknown';
    final detected = verified && hasType
        ? _prettyIssueName(rawType)
        : 'Awaiting verification';
    final rawStatus = result['status'];
    final status = rawStatus is String && rawStatus.isNotEmpty
        ? _prettyIssueName(rawStatus)
        : 'Pending';
    final isDuplicate = status.toLowerCase() == 'duplicate';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1a1a2e), Color(0xFF16213e)],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.cyanAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(LucideIcons.bot,
                        color: Colors.cyanAccent, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('SYSTEM ANALYSIS',
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.cyanAccent,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.4)),
                        const SizedBox(height: 2),
                        Text('AI review of your photo',
                            style: GoogleFonts.plusJakartaSans(
                                color: Colors.white54, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(16),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.10)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('DETECTED',
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white54,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2)),
                    const SizedBox(height: 6),
                    Text(detected,
                        style: GoogleFonts.plusJakartaSans(
                          color:
                              verified ? Colors.cyanAccent : Colors.amberAccent,
                          fontSize: 24,
                          fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: verified
                            ? confidence.clamp(0.0, 1.0).toDouble()
                            : 0.0,
                        minHeight: 6,
                        backgroundColor: Colors.white12,
                        color:
                            verified ? Colors.cyanAccent : Colors.amberAccent,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      verified
                          ? '${(confidence * 100).toStringAsFixed(1)}% match · verified by trained classifier'
                          : 'No confident match yet · a reviewer will confirm',
                      style: GoogleFonts.plusJakartaSans(
                          color: Colors.white54, fontSize: 11)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _InsightRow(
                  label: 'DEPARTMENT',
                  value: result['assigned_department'] ?? 'Assigning…'),
              _InsightRow(
                  label: 'PRIORITY', value: result['priority'] ?? 'Not set'),
              _InsightRow(label: 'STATUS', value: status),
              if (result['issue_id'] != null)
                _InsightRow(label: 'CASE ID', value: '${result['issue_id']}'),
              const SizedBox(height: 12),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: (verified ? Colors.greenAccent : Colors.amberAccent)
                        .withValues(alpha: 0.10),
                    border: Border.all(
                        color: (verified
                                ? Colors.greenAccent
                                : Colors.amberAccent)
                            .withValues(alpha: 0.45)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        verified ? LucideIcons.shieldCheck : LucideIcons.clock3,
                        size: 16,
                        color:
                            verified ? Colors.greenAccent : Colors.amberAccent,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        verified
                            ? 'REPORT FILED'
                            : isDuplicate
                                ? 'LINKED TO EXISTING REPORT'
                                : 'UNDER REVIEW',
                        style: GoogleFonts.plusJakartaSans(
                          color:
                              verified ? Colors.greenAccent : Colors.amberAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        )),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.pop(context);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: const BorderSide(color: Colors.white24),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text('Done'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _resetForm();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.cyanAccent,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text('Report Another'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _resetForm() {
    _titleController.clear();
    _descriptionController.clear();
    setState(() {
      _pickedFile = null;
      _imageBytes = null;
    });
    _captureLocation();
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // ==================== BUILD ====================

  @override
  Widget build(BuildContext context) {
    const labels = ['Location', 'Photo', 'Details'];
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Report an Issue'),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Column(
              children: [
                _buildStepProgress(labels[_step]),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_step == 0) _buildMapContainer(),
                          if (_step == 1) ...[
                            _buildToggleSwitch(),
                            const SizedBox(height: 16),
                            _buildCameraOrPreviewArea(),
                          ],
                          if (_step == 2) ...[
                            _buildTextField(
                              controller: _titleController,
                              hint: 'Issue title (auto-generated if empty)',
                              icon: LucideIcons.heading,
                            ),
                            const SizedBox(height: 12),
                            _buildDescriptionArea(),
                            if (_isListening)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Row(
                                  children: [
                                    const Icon(LucideIcons.mic,
                                        size: 16, color: Colors.red),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Listening… speak now',
                                      style: GoogleFonts.plusJakartaSans(
                                          color: Colors.red, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                ),
                _buildStepActions(),
              ],
            ),
          ),
          Align(
            alignment: Alignment.center,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
              numberOfParticles: 30,
              gravity: 0.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepProgress(String label) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      color: Colors.white,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Step ${_step + 1} of 3',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: const Color(0xFF6B7280),
                    fontWeight: FontWeight.w600),
              ),
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    color: const Color(0xFF1565C0),
                    fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: (_step + 1) / 3,
            minHeight: 4,
            color: const Color(0xFF1565C0),
            backgroundColor: const Color(0xFFE8EEF7),
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      ),
    );
  }

  bool get _canAdvance =>
      (_step == 0 && _latitude != null) ||
      (_step == 1 && _imageBytes != null);

  Widget _buildStepActions() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          if (_step > 0)
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _step--),
                icon: const Icon(LucideIcons.arrowLeft, size: 18),
                label: const Text('Back'),
              ),
            ),
          if (_step > 0) const SizedBox(width: 12),
          Expanded(
            child: _step < 2
                ? ElevatedButton.icon(
                    onPressed: _canAdvance ? () => setState(() => _step++) : null,
                    icon: const Icon(LucideIcons.arrowRight, size: 18),
                    label: const Text('Next'),
                  )
                : _buildSubmitButton(),
          ),
        ],
      ),
    );
  }

  Widget _buildMapContainer() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF1565C0), width: 2),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Icon(LucideIcons.mapPin, color: Colors.red, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: _isCapturingLocation
                      ? const Text('Acquiring GPS...',
                          style: TextStyle(fontSize: 13, color: Colors.grey))
                      : Text(_address ?? 'Tap to capture location',
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w500),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                ),
                IconButton(
                    onPressed: _captureLocation,
                    icon: const Icon(LucideIcons.locateFixed, size: 18)),
              ],
            ),
          ),
          ClipRRect(
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(14)),
            child: SizedBox(
              height: 200,
              child: (_latitude != null && _longitude != null)
                  ? FlutterMap(
                      options: MapOptions(
                        initialCenter: LatLng(
                          double.tryParse(_latitude!) ?? 0,
                          double.tryParse(_longitude!) ?? 0,
                        ),
                        initialZoom: 16,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.urbaneye.mobile',
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: LatLng(
                                double.tryParse(_latitude!) ?? 0,
                                double.tryParse(_longitude!) ?? 0,
                              ),
                              width: 40,
                              height: 40,
                              child: const Icon(LucideIcons.mapPin,
                                  color: Colors.blue, size: 40),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Container(color: Colors.grey.shade200),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleSwitch() {
    return Container(
      decoration: BoxDecoration(
          color: Colors.grey.shade200, borderRadius: BorderRadius.circular(12)),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          _toggleItem('Camera', LucideIcons.video, _isCameraMode,
              () => setState(() => _isCameraMode = true)),
          _toggleItem('Upload', LucideIcons.folderOpen, !_isCameraMode,
              () => setState(() => _isCameraMode = false)),
        ],
      ),
    );
  }

  Widget _toggleItem(
      String label, IconData icon, bool active, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: active
                ? [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 4)
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 18, color: active ? Colors.blue.shade700 : Colors.grey),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: active ? Colors.blue.shade700 : Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCameraOrPreviewArea() {
    if (_imageBytes != null) {
      return _buildImagePreview();
    }

    if (_isCameraMode) {
      return _buildCameraViewfinder();
    }

    return _buildUploadPlaceholder();
  }

  Widget _buildCameraViewfinder() {
    if (_isCameraInitialized && _cameraController != null) {
      return Container(
        height: 350,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 15,
                offset: const Offset(0, 5))
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CameraPreview(_cameraController!),
              Positioned(
                bottom: 20,
                left: 0,
                right: 0,
                child: Center(
                  child: FloatingActionButton(
                    onPressed: _captureFromCameraController,
                    backgroundColor: Colors.white,
                    child: const Icon(LucideIcons.camera, color: Colors.blue),
                  ),
                ),
              ),
              const Positioned(
                top: 15,
                left: 15,
                child: Row(
                  children: [
                    Icon(Icons.circle, color: Colors.red, size: 12),
                    SizedBox(width: 8),
                    Text('LIVE FEED',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            letterSpacing: 1)),
                  ],
                ),
              )
            ],
          ),
        ),
      );
    }

    return Container(
      height: 260,
      decoration: BoxDecoration(
        color: const Color(0xFF2D2D44),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: _isCameraError
            ? const Text('Camera error. Try uploading instead.',
                style: TextStyle(color: Colors.white70))
            : const CircularProgressIndicator(color: Colors.white),
      ),
    );
  }

  Widget _buildImagePreview() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 16,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              alignment: Alignment.bottomLeft,
              children: [
                Image.memory(_imageBytes!,
                    width: double.infinity, fit: BoxFit.contain),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.6)
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(LucideIcons.circleCheck,
                          color: Colors.greenAccent, size: 18),
                      SizedBox(width: 8),
                      Text('High Quality Capture ✓',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _pickedFile = null;
                    _imageBytes = null;
                  }),
                  icon: const Icon(LucideIcons.refreshCw),
                  label: const Text('Retake Photo'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _pickFromGallery,
                  icon: const Icon(LucideIcons.image),
                  label: const Text('Change File'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUploadPlaceholder() {
    return GestureDetector(
      onTap: _pickFromGallery,
      child: Container(
        height: 220,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: Colors.grey.shade300, width: 2, style: BorderStyle.solid),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.images,
                size: 64, color: Colors.blue.shade300),
            const SizedBox(height: 12),
            const Text('Upload Evidence',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Text('Tap to browse photos or videos',
                style: TextStyle(color: Colors.grey, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _buildDescriptionArea() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextFormField(
              controller: _descriptionController,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Detailed description (Optional)',
                border: InputBorder.none,
                contentPadding: EdgeInsets.all(16),
              ),
            ),
          ),
          IconButton(
            onPressed: _toggleVoiceInput,
            icon: Icon(_isListening ? LucideIcons.circleStop : LucideIcons.mic,
                color: _isListening ? Colors.red : Colors.grey, size: 28),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(
      {required TextEditingController controller,
      required String hint,
      required IconData icon}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6),
        ],
      ),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(icon, size: 20),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
      ),
    );
  }

  Widget _buildSubmitButton() {
    return ElevatedButton(
      onPressed: (_isSubmitting || _imageBytes == null || _latitude == null)
          ? null
          : _submitReport,
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: _isSubmitting
          ? const CircularProgressIndicator(color: Colors.white)
          : Text(_latitude == null ? 'Waiting for GPS...' : 'Submit Evidence'),
    );
  }
}

class _InsightRow extends StatelessWidget {
  final String label;
  final String value;
  const _InsightRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        SizedBox(
          width: 100,
          child: Text(label,
              style: const TextStyle(
                  color: Colors.white38,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1)),
        ),
        Expanded(
          child: Text(value,
              style: const TextStyle(
                color: Colors.white, fontSize: 14)),
        ),
      ]),
    );
  }
}
