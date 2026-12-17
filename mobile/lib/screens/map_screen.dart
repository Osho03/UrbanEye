// Map Screen — Shows all reported issues on OpenStreetMap
// All data fetched from Flask Backend. No AI logic in Flutter.
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../services/api_service.dart';
import '../models/issue_model.dart';
import 'issue_detail_screen.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  List<Issue> _issues = [];
  List<dynamic> _hotspots = [];
  bool _isLoading = true;
  bool _showHotspots = false;
  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final issues = await ApiService.getAllIssues();
      final hotspots = await ApiService.getHotspots();
      if (mounted) {
        setState(() {
          _issues = issues
              .where((i) =>
                  i.latitude != null &&
                  i.longitude != null &&
                  i.latitude != '0' &&
                  i.longitude != '0')
              .toList();
          _hotspots = hotspots;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Issue Map'),
        actions: [
          // Hotspot toggle
          IconButton(
            onPressed: () {
              setState(() => _showHotspots = !_showHotspots);
            },
            icon: Icon(
              LucideIcons.flame,
              color: _showHotspots ? Colors.orange : null,
            ),
            tooltip: _showHotspots ? 'Hide Hotspots' : 'Show Hotspots',
          ),
          IconButton(
            onPressed: _loadData,
            icon: const Icon(LucideIcons.refreshCw),
          ),
          IconButton(
            onPressed: () {
              _mapController.move(const LatLng(20.5937, 78.9629), 5);
            },
            icon: const Icon(LucideIcons.maximize2),
            tooltip: 'Reset View',
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: const MapOptions(
              initialCenter: LatLng(20.5937, 78.9629),
              initialZoom: 5,
            ),
            children: [
              // OpenStreetMap Tile Layer
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.urbaneye.mobile',
              ),

              // Hotspot circles (backend-predicted clusters)
              if (_showHotspots && _hotspots.isNotEmpty)
                CircleLayer(
                  circles: _hotspots
                      .map((h) {
                        double lat = 0, lon = 0;
                        int count = 1;
                        try {
                          lat = (h['center_lat'] ?? h['latitude'] ?? 0)
                              .toDouble();
                          lon = (h['center_lon'] ?? h['longitude'] ?? 0)
                              .toDouble();
                          count = (h['count'] ?? h['issue_count'] ?? 1) as int;
                        } catch (_) {}
                        if (lat == 0 && lon == 0) return null;

                        return CircleMarker(
                          point: LatLng(lat, lon),
                          radius: (count * 8.0).clamp(20.0, 80.0),
                          color: Colors.red.withValues(alpha: 0.25),
                          borderColor: Colors.red.shade700,
                          borderStrokeWidth: 2,
                        );
                      })
                      .whereType<CircleMarker>()
                      .toList(),
                ),

              // Issue markers
              MarkerLayer(
                markers: _issues
                    .map((issue) {
                      double lat = 0, lon = 0;
                      try {
                        lat = double.parse(issue.latitude!);
                        lon = double.parse(issue.longitude!);
                      } catch (_) {
                        return null;
                      }

                      return Marker(
                        point: LatLng(lat, lon),
                        width: 40,
                        height: 40,
                        child: GestureDetector(
                          onTap: () => _showIssuePopup(context, issue),
                          child: Container(
                            decoration: BoxDecoration(
                              color: issue.statusColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: [
                                BoxShadow(
                                  color: issue.statusColor.withValues(alpha: 0.4),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Icon(
                              _getIssueIcon(issue.issueType),
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      );
                    })
                    .whereType<Marker>()
                    .toList(),
              ),
            ],
          ),

          // Legend
          Positioned(
            bottom: 16,
            left: 16,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE8ECF2)),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1), blurRadius: 8),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Legend',
                      style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: const Color(0xFF202124))),
                  const SizedBox(height: 6),
                  const _LegendItem(color: Color(0xFFFFA726), label: 'Pending'),
                  const _LegendItem(color: Color(0xFF42A5F5), label: 'Assigned'),
                  const _LegendItem(color: Color(0xFF66BB6A), label: 'Resolved'),
                  if (_showHotspots)
                    _LegendItem(
                        color: Colors.red.shade300, label: 'Hotspot Zone'),
                ],
              ),
            ),
          ),

          // Issue count badge
          Positioned(
            top: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1), blurRadius: 8),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(LucideIcons.mapPin,
                      size: 16, color: Color(0xFF1565C0)),
                  const SizedBox(width: 4),
                  Text(
                    '${_issues.length} Issues',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  if (_showHotspots && _hotspots.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Icon(LucideIcons.flame,
                        size: 14, color: Colors.orange.shade700),
                    const SizedBox(width: 2),
                    Text(
                      '${_hotspots.length}',
                      style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: Colors.orange.shade700),
                    ),
                  ],
                ],
              ),
            ),
          ),

          if (_isLoading) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }

  void _showIssuePopup(BuildContext context, Issue issue) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    issue.title ?? 'Untitled',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: issue.statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.circleDot,
                          size: 11, color: issue.statusColor),
                      const SizedBox(width: 5),
                      Text(
                        issue.status ?? '',
                        style: GoogleFonts.plusJakartaSans(
                            color: issue.statusColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(LucideIcons.tag, size: 16, color: Colors.grey.shade500),
                const SizedBox(width: 4),
                Text(issue.displayIssueType,
                    style: GoogleFonts.plusJakartaSans(color: Colors.grey.shade600)),
                const SizedBox(width: 16),
                Icon(LucideIcons.building2, size: 16, color: Colors.grey.shade500),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    issue.assignedDepartment ?? 'Unassigned',
                    style: GoogleFonts.plusJakartaSans(color: Colors.grey.shade600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            if (issue.address != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(LucideIcons.mapPin,
                      size: 16, color: Colors.grey.shade500),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      issue.address!,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13, color: Colors.grey.shade600),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => IssueDetailScreen(issue: issue)),
                  );
                },
                child: const Text('View Details'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getIssueIcon(String? issueType) {
    switch (issueType?.toLowerCase()) {
      case 'pothole':
        return LucideIcons.triangleAlert;
      case 'garbage':
        return LucideIcons.trash2;
      case 'water_leak':
      case 'water leak':
        return LucideIcons.droplet;
      case 'streetlight':
        return LucideIcons.lightbulb;
      case 'drainage':
        return LucideIcons.waves;
      case 'sidewalk_damage':
        return LucideIcons.footprints;
      default:
        return LucideIcons.circleAlert;
    }
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(label, style: GoogleFonts.plusJakartaSans(fontSize: 11)),
        ],
      ),
    );
  }
}
