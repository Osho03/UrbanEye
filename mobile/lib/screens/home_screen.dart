import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:confetti/confetti.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../services/auth_service.dart';
import '../services/feature_flag_service.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';
import '../services/fcm_service.dart';
import '../widgets/ai_scan_animation.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic> _stats = {};
  Map<String, dynamic> _modelHealth = {};
  bool _benchmarkRunning = false;
  Map<String, dynamic> _userImpact = {'total_impact': 0, 'rank': 'Bronze Citizen'};
  bool _isBackendConnected = false;
  bool _isLoading = true;
  int _navIndex = 0;
  String? _previousRank;
  final ConfettiController _confettiController =
      ConfettiController(duration: const Duration(seconds: 2));

  @override
  void initState() {
    super.initState();
    _loadData();
    // Real-time report updates + Firebase push registration once logged in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = Provider.of<AuthService>(context, listen: false);
      if (auth.currentUser != null) {
        if (auth.currentUser!.notificationsEnabled) {
          NotificationService.instance.start(userId: auth.currentUser!.userId);
        }
        FcmService.instance.registerToken(auth.currentUser!.userId);
      }
    });
  }

  @override
  void dispose() {
    NotificationService.instance.stop();
    _confettiController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      final featureFlags = Provider.of<FeatureFlagService>(context, listen: false);
      final results = await Future.wait([
        ApiService.healthCheck(),
        featureFlags.fetchFlags(),
      ]);

      final connected = results[0] as bool;
      Map<String, dynamic> stats = {};
      Map<String, dynamic> modelHealth = {};
      if (connected) {
        final statsAndHealth = await Future.wait([
          ApiService.getAnalyticsStats(),
          ApiService.getModelHealth(),
        ]);
        stats = statsAndHealth[0];
        modelHealth = statsAndHealth[1];
      }

      if (mounted) {
        final auth = Provider.of<AuthService>(context, listen: false);
        Map<String, dynamic> impact = {'total_impact': 0, 'rank': 'Bronze Citizen'};
        if (connected && auth.currentUser != null) {
          impact = await ApiService.getUserImpact(auth.currentUser!.userId);
        }

        final String newRank = impact['rank']?.toString() ?? 'Bronze Citizen';
        if (_previousRank != null && _previousRank != newRank) {
          _confettiController.play();
        }
        _previousRank = newRank;
        setState(() {
          _isLoading = false;
          _isBackendConnected = connected;
          _stats = stats;
          _modelHealth = modelHealth;
          _benchmarkRunning = _readBenchmarkRunning(modelHealth);
          _userImpact = impact;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  double _num(dynamic value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0.0;

  bool _readBenchmarkRunning(Map<String, dynamic> health) {
    final b = health['benchmark'];
    if (b is Map<String, dynamic>) {
      return b['running'] == true;
    }
    return false;
  }

  Future<void> _runBenchmarkNow() async {
    if (_benchmarkRunning) return;
    final started = await ApiService.startBenchmark();
    if (!mounted || !started) return;
    setState(() => _benchmarkRunning = true);

    // Poll the backend until the async benchmark job finishes (~2 min).
    for (int attempt = 0; attempt < 70 && mounted; attempt++) {
      await Future.delayed(const Duration(seconds: 5));
      Map<String, dynamic> health = {'error': 'Network error'};
      try {
        health = await ApiService.getModelHealth();
      } catch (_) {}
      if (!mounted) return;
      final stillRunning = _readBenchmarkRunning(health);
      setState(() {
        _modelHealth = health['error'] == null ? health : _modelHealth;
        _benchmarkRunning = stillRunning;
      });
      if (!stillRunning) break;
    }
    if (mounted && _benchmarkRunning) {
      setState(() => _benchmarkRunning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthService>(context);

    return Scaffold(
      backgroundColor: const Color(0xFFFFFFFF),
      body: Stack(
        children: [
          // Background Gradient Blobs
          Positioned(
            top: -50,
            left: -50,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1565C0).withValues(alpha: 0.05),
              ),
            ),
          ),

          RefreshIndicator(
            onRefresh: _loadData,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Premium Header
                SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(24, 64, 24, 24),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pushNamed(context, '/profile'),
                          child: Hero(
                            tag: 'profile_photo',
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [Color(0xFFF9CE34), Color(0xFFEE2A7B), Color(0xFF6228D7)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: CircleAvatar(
                                  radius: 24,
                                  backgroundColor: const Color(0xFFF3F4F6),
                                  child: auth.currentUser?.profilePhoto != null
                                      ? ClipOval(
                                          child: CachedNetworkImage(
                                            imageUrl: auth.currentUser!.profilePhoto!.startsWith('http')
                                                ? auth.currentUser!.profilePhoto!
                                                : ApiService.getImageUrl(auth.currentUser!.profilePhoto),
                                            width: 48,
                                            height: 48,
                                            fit: BoxFit.cover,
                                            placeholder: (context, url) => const Center(
                                              child: SizedBox(
                                                width: 18,
                                                height: 18,
                                                child: CircularProgressIndicator(strokeWidth: 2),
                                              ),
                                            ),
                                            errorWidget: (context, url, error) => const Icon(
                                              LucideIcons.circleUserRound,
                                              color: Color(0xFF1565C0),
                                            ),
                                          ),
                                        )
                                      : const Icon(LucideIcons.circleUserRound,
                                          color: Color(0xFF1565C0)),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'WELCOME BACK',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  color: const Color(0xFF1565C0),
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.6,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                auth.userName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF202124),
                                  height: 1.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Material(
                          color: Colors.white,
                          shape: const CircleBorder(),
                          elevation: 0,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => Navigator.pushNamed(context, '/notifications'),
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: const Color(0xFFE5E7EB)),
                              ),
                              child: const Icon(
                                LucideIcons.bell,
                                color: Color(0xFF202124),
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.05, end: 0),
                ),

                // Glassmorphism Stats Section
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildGlassCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'City Health Metrics',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16,
                                      color: const Color(0xFF202124),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: _isBackendConnected ? Colors.green[50] : Colors.red[50],
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.circle, size: 8, color: _isBackendConnected ? Colors.green : Colors.red),
                                        const SizedBox(width: 4),
                                        Text(
                                          _isBackendConnected ? 'Online' : 'Offline',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: _isBackendConnected ? Colors.green : Colors.red,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              if (_isLoading)
                                _buildStatsShimmer()
                              else
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                  children: [
                                    _buildStatRing('Total', _num(_stats['total']).toStringAsFixed(0), const Color(0xFF1565C0), 1.0),
                                    _buildStatRing('Pending', _num(_stats['pending']).toStringAsFixed(0), const Color(0xFFFBBC04),
                                        _num(_stats['total']) > 0 ? (_num(_stats['pending']) / _num(_stats['total'])).clamp(0.0, 1.0) : 0.0),
                                    _buildStatRing('Resolved', _num(_stats['resolved']).toStringAsFixed(0), const Color(0xFF34A853),
                                        _num(_stats['total']) > 0 ? (_num(_stats['resolved']) / _num(_stats['total'])).clamp(0.0, 1.0) : 0.0),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // User Impact Card (New Enhancement)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                    child: (_isLoading ? _buildCardShimmer() : _buildImpactCard())
                        .animate()
                        .fadeIn(delay: 240.ms)
                        .slideY(begin: 0.08, end: 0),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
                    child: Text(
                      'Citizen Services',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF202124),
                      ),
                    ),
                  ),
                ),

                // Grid Actions
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  sliver: SliverGrid.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    children: [
                      _buildActionTile(
                        icon: LucideIcons.camera,
                        title: 'Quick Report',
                        color: const Color(0xFF1565C0),
                        onTap: () => Navigator.pushNamed(context, '/report'),
                      ).animate().fadeIn(delay: 120.ms).slideY(begin: 0.12, end: 0),
                      _buildActionTile(
                        icon: LucideIcons.sparkles,
                        title: 'AI Assistant',
                        color: const Color(0xFF7B1FA2),
                        onTap: () => Navigator.pushNamed(context, '/chatbot'),
                      ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.12, end: 0),
                      _buildActionTile(
                        icon: Icons.radar,
                        title: 'Nearby Issues',
                        color: const Color(0xFFEA4335),
                        onTap: _showNearbyIssues,
                      ).animate().fadeIn(delay: 280.ms).slideY(begin: 0.12, end: 0),
                      _buildActionTile(
                        icon: LucideIcons.trophy,
                        title: 'My Impact',
                        color: const Color(0xFFF9A825),
                        onTap: _showMyImpact,
                      ).animate().fadeIn(delay: 360.ms).slideY(begin: 0.12, end: 0),
                    ],
                  ),
                ),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                    child: _isLoading ? _buildAiDetectSkeleton() : _buildAiDetectCard(),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            ),
          ),
          Align(
            alignment: Alignment.center,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
              numberOfParticles: 25,
              gravity: 0.2,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: 'Open AI assistant',
        onPressed: () => Navigator.pushNamed(context, '/chatbot'),
        backgroundColor: const Color(0xFF202124),
        icon: const Icon(Icons.bolt_rounded, color: Colors.amber),
        label: Text('Ask AI', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold, color: Colors.white)),
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  // ============ AI Model Health Card ============

  Widget _buildModelHealthCard() {
    final bool hasData = _isBackendConnected &&
        _modelHealth.isNotEmpty &&
        _modelHealth['error'] == null &&
        _modelHealth['eval'] != null;

    final Map<String, dynamic> evalModels =
        (hasData && _modelHealth['eval'] is Map<String, dynamic>)
            ? ((_modelHealth['eval'] as Map<String, dynamic>)['models']
                    as Map<String, dynamic>?)
                ?? {}
            : {};

    return _buildGlassCard(
      pad: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF1565C0).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.monitor_heart_rounded,
                    color: Color(0xFF1565C0), size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'AI Model Health',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: const Color(0xFF202124),
                  ),
                ),
              ),
              _buildRetrainPill(hasData),
            ],
          ),
          const SizedBox(height: 16),

          if (!hasData)
            Column(
              children: [
                Semantics(
                  label: 'Offline illustration',
                  child: SizedBox(
                    width: 72,
                    height: 72,
                    child: SvgPicture.asset('assets/images/offline.svg'),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Model benchmarks unavailable right now.\nPull down to refresh.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: const Color(0xFF5F6368),
                    height: 1.4,
                  ),
                ),
              ],
            )
          else ...[
            _buildAccuracyBar(
              label: 'Object Detector (YOLOv8)',
              accuracy: _readAccuracy(evalModels, 'yolov8_onnx'),
              color: const Color(0xFFFBBC04),
            ),
            const SizedBox(height: 12),
            _buildAccuracyBar(
              label: 'Image Classifier (MobileNet)',
              accuracy: _readAccuracy(evalModels, 'mobilenetv2'),
              color: const Color(0xFF1565C0),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.photo_library_outlined,
                    size: 14, color: Color(0xFF5F6368)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Tested on ${_modelHealth['eval']?['n_samples'] ?? '-'} '
                    'real citizen photos (held-out set)',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: const Color(0xFF5F6368),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildRetrainStatusLine(),
            const SizedBox(height: 6),
            if (_benchmarkRunning)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Re-testing every model against ${_modelHealth['eval']?['n_samples'] ?? 'the'} real photos now…',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: const Color(0xFF1565C0),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: TextButton.icon(
                      onPressed: _runBenchmarkNow,
                      icon: const Icon(Icons.play_circle_outline,
                          size: 16, color: Color(0xFF34A853)),
                      label: Text(
                        'Run benchmark now',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: _showModelHealthCharts,
                      icon: const Icon(Icons.search_rounded, size: 16),
                      label: Text(
                        'Accuracy charts',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  double? _readAccuracy(Map<String, dynamic> evalModels, String key) {
    final m = evalModels[key];
    if (m is Map<String, dynamic> && m['metrics'] is Map<String, dynamic>) {
      final acc = (m['metrics'] as Map<String, dynamic>)['accuracy'];
      if (acc is num) return acc.toDouble();
    }
    return null;
  }

  Widget _buildRetrainPill(bool hasData) {
    final bool on = hasData && (_modelHealth['auto_retrain_enabled'] ?? false) == true;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: on ? Colors.green[50] : Colors.grey[200],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.autorenew, size: 11,
              color: on ? Colors.green.shade700 : Colors.grey[600]),
          const SizedBox(width: 4),
          Text(
            on ? 'Self-training' : 'Retrain off',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.bold,
              color: on ? Colors.green.shade800 : Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccuracyBar({required String label, double? accuracy, required Color color}) {
    final double frac = accuracy != null ? accuracy.clamp(0.0, 1.0) : 0.0;
    final String txt = accuracy != null
        ? '${(accuracy * 100).toStringAsFixed(1)}%'
        : '--';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(fontSize: 12, color: const Color(0xFF5F6368),
                  fontWeight: FontWeight.w500),
            ),
            Text(
              txt,
              style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w800,
                  color: color),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Container(
            height: 8,
            color: color.withValues(alpha: 0.12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: accuracy != null ? frac : 0.0,
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(6),
                    gradient: LinearGradient(
                      colors: [color.withValues(alpha: 0.7), color],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRetrainStatusLine() {
    final dyn = _modelHealth['last_decision'];
    final String dataset = (_modelHealth['dataset_images'] ?? 0).toString();
    String text;
    IconData icon;
    Color color;

    if (dyn is Map<String, dynamic>) {
      final verdict = dyn['verdict']?.toString() ?? '';
      final double? cand = dyn['candidate_acc'] is num
          ? (dyn['candidate_acc'] as num).toDouble()
          : null;
      final double? live = dyn['live_acc'] is num
          ? (dyn['live_acc'] as num).toDouble()
          : null;
      final String c = cand != null ? '${(cand * 100).toStringAsFixed(1)}%' : '--';
      final String l = live != null ? '${(live * 100).toStringAsFixed(1)}%' : '--';
      if (verdict == 'promoted') {
        text = 'Last retrain: model improved to $c and was promoted';
        icon = Icons.check_circle; color = Colors.green;
      } else if (verdict == 'rejected') {
        text = 'Last retrain: weaker model ($c < $l) was safely blocked';
        icon = Icons.shield_rounded; color = Colors.orange;
      } else {
        text = 'Auto-retrain loop checked; no new data yet';
        icon = Icons.info_outline; color = Colors.grey;
      }
    } else {
      text = 'Learning from $dataset verified citizen photos so far';
      icon = Icons.school_outlined; color = const Color(0xFF1565C0);
    }
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              color: const Color(0xFF5F6368),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  void _showModelHealthCharts() {
    final charts = _modelHealth['charts'];
    final List<String> urls = <String>[];
    if (charts is Map<String, dynamic>) {
      final shown = <String>{
        'yolov8_onnx/confusion',
        'yolov8_onnx/performance',
        'mobilenetv2/confusion',
        'mobilenetv2/performance',
      };
      for (final key in shown) {
        final v = charts[key];
        if (v is String && v.isNotEmpty) urls.add(v);
      }
    }

    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: const Color(0xFFFFFFFF),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'AI Model Benchmark',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF202124),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Every model is evaluated on the same set of real citizen '
                'photos. Yellow = detector, Blue = classifier.',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: const Color(0xFF5F6368),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: urls.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('No benchmark charts available yet.'),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: urls.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 12),
                        itemBuilder: (context, i) => ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: InteractiveViewer(
                            maxScale: 4,
                            child: Image.network(
                              urls[i],
                              fit: BoxFit.cover,
                              loadingBuilder: (context, child, progress) =>
                                  progress == null
                                      ? child
                                      : Container(
                                          height: 180,
                                          color: const Color(0xFFE8F0FE),
                                          alignment: Alignment.center,
                                          child: const CircularProgressIndicator(),
                                        ),
                              errorBuilder: (context, error, stack) => Container(
                                height: 120,
                                alignment: Alignment.center,
                                color: const Color(0xFFF1F3F4),
                                child: const Text('Chart unavailable'),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('Close',
                    style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============ Shared building blocks ============

  Widget _buildGlassCard({required Widget child, double pad = 24}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: EdgeInsets.all(pad),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  void _showNearbyIssues() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.85,
        expand: false,
        builder: (context, controller) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: FutureBuilder<List<dynamic>>(
            future: ApiService.getHotspots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: Color(0xFF1565C0)),
                );
              }
              final items = snapshot.data ?? [];
              if (items.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'No hotspot clusters yet. Report issues near you to help map problem areas.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF5F6368), fontSize: 14),
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(24, 20, 24, 8),
                    child: Text(
                      'Nearby Issue Hotspots',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF202124),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: controller,
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final hotspot = items[index] as Map;
                        final count = hotspot['count'] ?? 0;
                        final type = (hotspot['dominant_type'] ?? 'issue')
                            .toString()
                            .replaceAll('_', ' ');
                        final advice =
                            (hotspot['recommendation'] ?? 'Inspect Area').toString();
                        final center = hotspot['center'] as Map?;
                        final lat = center == null ? '' : '${center['lat']}';
                        final lon = center == null ? '' : '${center['lon']}';
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFF),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE5E7EB)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.radar,
                                      color: Color(0xFFEA4335), size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '$count reports  •  $type',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF202124),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                advice,
                                style: const TextStyle(
                                    fontSize: 13, color: Color(0xFF5F6368)),
                              ),
                              if (lat.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    'Location: $lat, $lon',
                                    style: const TextStyle(
                                        fontSize: 11, color: Color(0xFF9AA0A6)),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _showMyImpact() {
    final rank = (_userImpact['rank'] ?? 'Bronze Citizen').toString();
    final total = _num(_userImpact['total_impact']).round();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9A825).withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(LucideIcons.trophy,
                      color: Color(0xFFF9A825), size: 24),
                ),
                const SizedBox(width: 12),
                const Text(
                  'My Civic Impact',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF202124)),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              rank,
              style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1565C0)),
            ),
            const SizedBox(height: 6),
            Text(
              '$total reported issues resolved or in progress in your area.',
              style: const TextStyle(fontSize: 14, color: Color(0xFF5F6368)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAiDetectCard() {
    const classes = [
      ('Garbage', Color(0xFF34A853)),
      ('Pothole', Color(0xFFEA4335)),
      ('Water Leak', Color(0xFF1565C0)),
      ('Streetlight', Color(0xFFF9A825)),
      ('Drainage', Color(0xFF00897B)),
      ('Sidewalk', Color(0xFF8E24AA)),
    ];
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFB76D1).withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.sparkles,
                  color: Color(0xFFFB76D1), size: 20),
              const SizedBox(width: 8),
              const Text(
                'How AI detects it',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF202124)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'AI recognizes 6 civic issue types. Take a clear, well-lit photo for the best result.',
            style: TextStyle(fontSize: 13, color: Color(0xFF5F6368)),
          ),
          AiScanAnimation(height: 54),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: classes.map((entry) {
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: entry.$2.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 7, color: entry.$2),
                    const SizedBox(width: 6),
                    Text(
                      entry.$1,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: entry.$2),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildAiDetectSkeleton() {
    return Shimmer.fromColors(
      baseColor: const Color(0xFFEEF0F4),
      highlightColor: const Color(0xFFF9FAFC),
      child: Container(
        height: 200,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
                width: 140,
                height: 16,
                decoration: BoxDecoration(
                    color: Colors.white, borderRadius: BorderRadius.circular(8))),
            const SizedBox(height: 12),
            Container(
                width: double.infinity,
                height: 12,
                decoration: BoxDecoration(
                    color: Colors.white, borderRadius: BorderRadius.circular(8))),
            const SizedBox(height: 40),
            Row(
              children: [
                Container(
                    width: 80,
                    height: 28,
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20))),
                const SizedBox(width: 8),
                Container(
                    width: 80,
                    height: 28,
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20))),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionTile({required IconData icon, required String title, required Color color, required VoidCallback onTap}) {
    return Semantics(
      button: true,
      label: title,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.08),
                blurRadius: 15,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF202124),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNav() {
    return NavigationBar(
      selectedIndex: _navIndex.clamp(0, 3),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      indicatorColor: const Color(0xFFEFF4FF),
      indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 0,
      height: 68,
      onDestinationSelected: (index) {
        if (index == 0) setState(() => _navIndex = 0);
        switch (index) {
          case 0: break;
          case 1: Navigator.pushNamed(context, '/report'); break;
          case 2: Navigator.pushNamed(context, '/my-reports'); break;
          case 3: Navigator.pushNamed(context, '/map'); break;
        }
      },
      destinations: const [
        NavigationDestination(
          icon: Icon(LucideIcons.layoutGrid),
          selectedIcon: Icon(LucideIcons.layoutGrid),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(LucideIcons.mapPin),
          selectedIcon: Icon(LucideIcons.mapPinned),
          label: 'Report',
        ),
        NavigationDestination(
          icon: Icon(LucideIcons.list),
          selectedIcon: Icon(LucideIcons.list),
          label: 'Reports',
        ),
        NavigationDestination(
          icon: Icon(LucideIcons.compass),
          selectedIcon: Icon(LucideIcons.map),
          label: 'Map',
        ),
      ],
    );
  }

  Widget _buildStatRing(String label, String value, Color color, double percent) {
    return Column(
      children: [
        CircularPercentIndicator(
          radius: 32,
          lineWidth: 6,
          percent: percent.clamp(0.0, 1.0),
          animation: true,
          animationDuration: 800,
          center: Text(
            value,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 16, fontWeight: FontWeight.w800, color: color),
          ),
          progressColor: color,
          backgroundColor: color.withValues(alpha: 0.15),
          circularStrokeCap: CircularStrokeCap.round,
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 11, color: const Color(0xFF5F6368), fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildStatsShimmer() {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade200,
      highlightColor: Colors.grey.shade100,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(
          3,
          (_) => Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              ),
              const SizedBox(height: 8),
              Container(
                width: 44,
                height: 10,
                decoration: BoxDecoration(
                    color: Colors.white, borderRadius: BorderRadius.circular(5)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardShimmer() {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade200,
      highlightColor: Colors.grey.shade100,
      child: Container(
        height: 120,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(24)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(width: 140, height: 14,
                decoration: BoxDecoration(color: Colors.grey, borderRadius: BorderRadius.circular(7))),
            const SizedBox(height: 18),
            Container(width: double.infinity, height: 10,
                decoration: BoxDecoration(color: Colors.grey, borderRadius: BorderRadius.circular(5))),
            const SizedBox(height: 10),
            Container(width: 180, height: 10,
                decoration: BoxDecoration(color: Colors.grey, borderRadius: BorderRadius.circular(5))),
          ],
        ),
      ),
    );
  }

  Widget _buildImpactCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF202124), Color(0xFF3C4043)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF202124).withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(LucideIcons.trophy, color: Colors.amber, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Community Impact',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_userImpact['total_impact']} points',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
              Text(
                'Current Rank',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  color: Colors.white70,
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _userImpact['rank'] ?? 'Citizen',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    color: Colors.amber,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}