import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/fitness_calculators.dart';
import '../models/client.dart';
import '../models/exercise.dart';
import '../services/firestore_service.dart';
import '../core/utils/exercise_classifier.dart';

/// Dữ liệu thống kê thực chiến tổng hợp cho từng bài tập
class _ExerciseAggregatedStats {
  double maxWeightKg = 0.0;
  double peak1Rm = 0.0;
  int totalCompletedSets = 0;
  int totalSessionsCount = 0;
  final Set<String> trainedClientNames = {};
  final List<String> coachNotes = [];
  final List<_RecentSetEntry> recentSets = [];
  DateTime? latestDate;
}

class _RecentSetEntry {
  final String sessionLabel;
  final String clientName;
  final double weightKg;
  final int reps;
  final String rpe;
  final DateTime? date;

  _RecentSetEntry({
    required this.sessionLabel,
    required this.clientName,
    required this.weightKg,
    required this.reps,
    required this.rpe,
    this.date,
  });
}

class ExerciseLibraryScreen extends StatefulWidget {
  final Client? filterClient; // Nếu lọc theo học viên cụ thể, null = toàn bộ hệ thống

  const ExerciseLibraryScreen({
    super.key,
    this.filterClient,
  });

  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  String _selectedMuscle = 'Tất cả';
  bool _onlyTrained = false;
  String _searchQuery = '';
  String _sortOption = 'sets'; // 'sets' | 'pr' | 'name'

  final TextEditingController _searchCtrl = TextEditingController();

  final List<String> _muscleFilters = [
    'Tất cả',
    'Chân',
    'Ngực',
    'Lưng',
    'Vai',
    'Tay',
    'Bụng',
    'Toàn thân',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Provider.of<FirestoreService>(context, listen: false)
            .fetchAllSessionsAcrossAllClientsAsync()
            .then((_) {
          if (mounted) setState(() {});
        });
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Color _getMuscleColor(String muscle) {
    switch (muscle.toLowerCase()) {
      case 'chân':
      case 'chân / đùi':
        return AppColors.accentSecondary; // Hyper Cyan
      case 'ngực':
        return AppColors.accentPrimary; // Neon Lime
      case 'lưng':
      case 'lưng / xô':
        return const Color(0xFF10B981); // Emerald Green
      case 'vai':
        return const Color(0xFFFFB300); // Amber
      case 'tay':
        return const Color(0xFFBD00FF); // Purple
      case 'bụng':
      case 'core':
        return const Color(0xFFFF5722); // Orange
      default:
        return const Color(0xFF9CA3AF);
    }
  }

  @override
  Widget build(BuildContext context) {
    final firestore = Provider.of<FirestoreService>(context);

    return StreamBuilder<List<Exercise>>(
      stream: firestore.getExercisesStream(),
      builder: (context, exSnap) {
        final seedExercises = exSnap.data ?? FirestoreService.cachedExercises;
        final hiddenNames = firestore.getHiddenExerciseNames();

        // 1. Thu thập buổi tập cô lập theo học viên (nếu filterClient != null) hoặc toàn hệ thống
        final taggedSessions = widget.filterClient != null
            ? firestore
                .getCachedClientSessions(
                  widget.filterClient!.id,
                  'program_strength_phase3',
                )
                .map((s) => (clientId: widget.filterClient!.id, session: s))
                .toList()
            : firestore.getAllClientTaggedSessionsAcrossAllClients();
        final clients = firestore.getCachedClients();
        final clientMap = {for (final c in clients) c.id: c.fullName};

        // 2. Tổng hợp dữ liệu thực tế cho từng bài tập
        final Map<String, _ExerciseAggregatedStats> statsMap = {};
        final Map<String, Exercise> dynamicExerciseCatalog = {};

        // Đưa các bài tập seed vào danh mục trước (đã khử trùng lặp & bỏ qua các bài bị xoá)
        for (final ex in ExerciseClassifier.deduplicateExercises(seedExercises)) {
          final key = ExerciseClassifier.canonicalExerciseKey(ex.name);
          final rawLower = ex.name.toLowerCase().trim();
          if (key.isNotEmpty &&
              !hiddenNames.contains(key) &&
              !hiddenNames.contains(rawLower)) {
            dynamicExerciseCatalog[key] = ex;
          }
        }

        for (final entry in taggedSessions) {
          final s = entry.session;
          final cId = entry.clientId;
          final clientName = clientMap[cId] ?? '';

          final sLabel = 'W${s.weekNumber} B${s.sessionNumber}';
          final sDate = s.startTime;

          for (final ex in s.exercises) {
            final rawLower = ex.exerciseName.toLowerCase().trim();
            final key = ExerciseClassifier.canonicalExerciseKey(ex.exerciseName);
            if (key.isEmpty ||
                rawLower.contains('cardio') ||
                rawLower == 'bài tập' ||
                hiddenNames.contains(rawLower) ||
                hiddenNames.contains(key)) {
              continue;
            }

            // Nếu bài tập chưa có trong danh mục chuẩn, tự động học và phân loại qua ExerciseClassifier
            if (!dynamicExerciseCatalog.containsKey(key)) {
              dynamicExerciseCatalog[key] = ExerciseClassifier.classifyExercise(
                ex.exerciseName,
                fallbackMuscle: ex.primaryMuscle,
              );
            }

            final stats = statsMap.putIfAbsent(key, () => _ExerciseAggregatedStats());
            bool hasSessionSet = false;

            if (clientName.isNotEmpty) {
              stats.trainedClientNames.add(clientName);
            }

            // Ghi nhận ghi chú HLV nếu có
            if (s.coachNotes.trim().isNotEmpty && !stats.coachNotes.contains(s.coachNotes.trim())) {
              stats.coachNotes.add(s.coachNotes.trim());
            }

            for (final st in ex.sets) {
              if (st.weightKg <= 0 || st.weightKg > 350 || st.reps <= 0 || st.reps > 40) {
                continue;
              }
              hasSessionSet = true;
              stats.totalCompletedSets++;

              if (st.weightKg > stats.maxWeightKg) {
                stats.maxWeightKg = st.weightKg;
              }

              final e1rm = FitnessCalculators.calculateEstimated1RM(
                weightKg: st.weightKg,
                completedReps: st.reps,
                rpeNumeric: FitnessCalculators.parseRpe(st.rpe),
              );
              if (e1rm > stats.peak1Rm && e1rm <= 450) {
                stats.peak1Rm = e1rm;
              }

              if (stats.recentSets.length < 8) {
                stats.recentSets.add(_RecentSetEntry(
                  sessionLabel: sLabel,
                  clientName: clientName,
                  weightKg: st.weightKg,
                  reps: st.reps,
                  rpe: st.rpe,
                  date: sDate,
                ));
              }
            }

            if (hasSessionSet) {
              stats.totalSessionsCount++;
              if (sDate != null && (stats.latestDate == null || sDate.isAfter(stats.latestDate!))) {
                stats.latestDate = sDate;
              }
            }
          }
        }

        // 3. Lọc danh sách bài tập theo Search, Nhóm cơ và Tuỳ chọn Đã tập
        final allCatalogList = dynamicExerciseCatalog.values.toList();
        final expandedSearch = _searchQuery.isNotEmpty
            ? ExerciseClassifier.cleanExerciseName(_searchQuery).toLowerCase()
            : '';
        final filteredList = allCatalogList.where((ex) {
          final key = ExerciseClassifier.canonicalExerciseKey(ex.name);
          final stats = statsMap[key];

          // Lọc nhóm cơ
          if (_selectedMuscle != 'Tất cả') {
            final matchMuscle = ex.primaryMuscle.toLowerCase().contains(_selectedMuscle.toLowerCase()) ||
                ex.secondaryMuscles.any((m) => m.toLowerCase().contains(_selectedMuscle.toLowerCase()));
            if (!matchMuscle) return false;
          }

          // Lọc chỉ bài đã có data tập
          if (_onlyTrained) {
            if (stats == null || stats.totalCompletedSets == 0) return false;
          }

          // Lọc theo tìm kiếm (hỗ trợ cả tìm bằng chữ viết tắt như RDL, BSS, DB...)
          if (_searchQuery.isNotEmpty) {
            final q = _searchQuery.toLowerCase();
            final matchName = ex.name.toLowerCase().contains(q) ||
                (expandedSearch.isNotEmpty && ex.name.toLowerCase().contains(expandedSearch)) ||
                (ex.vietnameseName?.toLowerCase().contains(q) ?? false) ||
                ex.primaryMuscle.toLowerCase().contains(q) ||
                ex.equipment.toLowerCase().contains(q);
            if (!matchName) return false;
          }

          return true;
        }).toList();

        // 4. Sắp xếp danh sách
        filteredList.sort((a, b) {
          final statsA = statsMap[ExerciseClassifier.canonicalExerciseKey(a.name)];
          final statsB = statsMap[ExerciseClassifier.canonicalExerciseKey(b.name)];

          if (_sortOption == 'sets') {
            final setsA = statsA?.totalCompletedSets ?? 0;
            final setsB = statsB?.totalCompletedSets ?? 0;
            if (setsA != setsB) return setsB.compareTo(setsA);
          } else if (_sortOption == 'pr') {
            final prA = statsA?.maxWeightKg ?? 0.0;
            final prB = statsB?.maxWeightKg ?? 0.0;
            if (prA != prB) return prB.compareTo(prA);
          }
          return a.name.compareTo(b.name);
        });

        final totalExercisesCount = allCatalogList.length;
        final trainedExercisesCount = statsMap.values.where((s) => s.totalCompletedSets > 0).length;

        return Scaffold(
          backgroundColor: AppColors.bgPrimary,
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'THƯ VIỆN BÀI TẬP',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, letterSpacing: 0.5),
                ),
                Text(
                  widget.filterClient != null
                      ? 'Dữ liệu thực chiến của: ${widget.filterClient!.fullName}'
                      : 'Kho bài tập & Dữ liệu thực chiến HLV',
                  style: const TextStyle(fontSize: 11, color: AppColors.accentPrimary),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.sync_rounded, color: AppColors.accentPrimary),
                tooltip: 'Làm mới & Đồng bộ thư viện',
                onPressed: () async {
                  final firestore = Provider.of<FirestoreService>(context, listen: false);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Đang làm mới & đồng bộ thư viện bài tập...'),
                      duration: Duration(milliseconds: 800),
                      backgroundColor: AppColors.bgCard,
                    ),
                  );
                  await firestore.refreshExercises();
                  await firestore.fetchAllSessionsAcrossAllClientsAsync();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('✓ Đã đồng bộ thư viện bài tập mới nhất!'),
                        duration: Duration(seconds: 2),
                        backgroundColor: AppColors.bgCard,
                      ),
                    );
                  }
                },
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline, color: AppColors.accentPrimary),
                tooltip: 'Thêm bài tập mới',
                onPressed: () => _showAddCustomExerciseModal(context),
              ),
            ],
          ),
          body: Column(
            children: [
              // 1. THANH TỔNG HỢP NHANH (MINIMAL KPI ROW)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.bgCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderCard),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildMiniKpi(label: 'TỔNG BÀI', value: '$totalExercisesCount', color: AppColors.textPrimary),
                      Container(width: 1, height: 20, color: AppColors.borderCard),
                      _buildMiniKpi(label: 'ĐÃ TẬP', value: '$trainedExercisesCount', color: AppColors.accentPrimary),
                      Container(width: 1, height: 20, color: AppColors.borderCard),
                      _buildMiniKpi(label: 'KẾT QUẢ', value: '${filteredList.length}', color: AppColors.accentSecondary),
                    ],
                  ),
                ),
              ),

              // 2. Ô TÌM KIẾM
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: TextField(
                  controller: _searchCtrl,
                  style: const TextStyle(color: AppColors.textPrimary, fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'Tìm kiếm tên bài, tiếng Việt, thiết bị...',
                    hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                    prefixIcon: const Icon(Icons.search, color: AppColors.textMuted, size: 20),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, color: AppColors.textMuted, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: AppColors.bgCard,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.borderCard),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.borderCard),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.accentPrimary, width: 1.2),
                    ),
                  ),
                  onChanged: (val) {
                    setState(() => _searchQuery = val.trim());
                  },
                ),
              ),

              // 3. THANH FILTER CHIPS THEO NHÓM CƠ & TOGGLE ĐÃ TẬP
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    // Toggle chỉ xem bài đã tập
                    FilterChip(
                      selected: _onlyTrained,
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.local_fire_department,
                            size: 14,
                            color: _onlyTrained ? Colors.black : AppColors.accentPrimary,
                          ),
                          const SizedBox(width: 4),
                          const Text('Đã tập'),
                        ],
                      ),
                      selectedColor: AppColors.accentPrimary,
                      backgroundColor: AppColors.bgCard,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: _onlyTrained ? Colors.black : AppColors.textPrimary,
                      ),
                      side: BorderSide(
                        color: _onlyTrained ? AppColors.accentPrimary : AppColors.borderCard,
                      ),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      onSelected: (val) => setState(() => _onlyTrained = val),
                    ),
                    const SizedBox(width: 8),

                    // Filter nhóm cơ
                    ..._muscleFilters.map((m) {
                      final isSelected = _selectedMuscle == m;
                      final mColor = _getMuscleColor(m);
                      return Padding(
                        padding: const EdgeInsets.only(right: 6.0),
                        child: ChoiceChip(
                          selected: isSelected,
                          label: Text(m),
                          selectedColor: mColor,
                          backgroundColor: AppColors.bgCard,
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected ? FontWeight.w900 : FontWeight.normal,
                            color: isSelected ? Colors.black : AppColors.textPrimary,
                          ),
                          side: BorderSide(
                            color: isSelected ? mColor : AppColors.borderCard,
                          ),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          onSelected: (_) => setState(() => _selectedMuscle = m),
                        ),
                      );
                    }),
                  ],
                ),
              ),

              // 4. THANH TUỲ CHỌN SẮP XẾP
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    Text(
                      'Tìm thấy ${filteredList.length} bài tập',
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                    const Spacer(),
                    const Text('Sắp xếp: ', style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _sortOption,
                        dropdownColor: AppColors.bgCard,
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.accentPrimary),
                        icon: const Icon(Icons.arrow_drop_down, color: AppColors.accentPrimary, size: 18),
                        items: const [
                          DropdownMenuItem(value: 'sets', child: Text('Tập nhiều nhất')),
                          DropdownMenuItem(value: 'pr', child: Text('Mức tạ cao nhất (PR)')),
                          DropdownMenuItem(value: 'name', child: Text('Tên A-Z')),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _sortOption = val);
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // 5. DANH SÁCH BÀI TẬP
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.accentPrimary,
                  backgroundColor: AppColors.bgCard,
                  onRefresh: () async {
                    final firestore = Provider.of<FirestoreService>(context, listen: false);
                    await firestore.refreshExercises();
                    await firestore.fetchAllSessionsAcrossAllClientsAsync();
                  },
                  child: filteredList.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            SizedBox(
                              height: 300,
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.search_off, size: 48, color: AppColors.textMuted),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'Không tìm thấy bài tập phù hợp',
                                      style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'Thử đổi từ khoá tìm kiếm hoặc chọn nhóm cơ khác',
                                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                                    ),
                                    const SizedBox(height: 16),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.accentPrimary,
                                        foregroundColor: Colors.black,
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                      icon: const Icon(Icons.add, size: 16, color: Colors.black),
                                      label: const Text('Thêm bài tập này vào Thư viện', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                      onPressed: () => _showAddCustomExerciseModal(context, initialName: _searchQuery),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                          itemCount: filteredList.length,
                          itemBuilder: (context, idx) {
                            final ex = filteredList[idx];
                            final key = ex.name.toLowerCase().trim();
                            final stats = statsMap[key];
                            return _buildExerciseCard(context, ex, stats);
                          },
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMiniKpi({
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: color,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: const TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }

  Widget _buildExerciseCard(
    BuildContext context,
    Exercise ex,
    _ExerciseAggregatedStats? stats,
  ) {
    final hasRealData = stats != null && stats.totalCompletedSets > 0;
    final muscleColor = _getMuscleColor(ex.primaryMuscle);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: AppColors.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: hasRealData ? muscleColor.withOpacity(0.35) : AppColors.borderCard,
          width: hasRealData ? 1.2 : 1.0,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _showExerciseDetailModal(context, ex, stats),
        onLongPress: () => _confirmDeleteExercise(context, ex),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Icon đại diện nhóm cơ
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: muscleColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: muscleColor.withOpacity(0.35)),
                ),
                child: Icon(Icons.fitness_center, color: muscleColor, size: 18),
              ),
              const SizedBox(width: 12),
              // Thông tin bài tập
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ex.name,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        _badgePill(label: ex.primaryMuscle, color: muscleColor, isFilled: true),
                        const SizedBox(width: 6),
                        _badgePill(label: ex.equipment, color: AppColors.textMuted),
                        if (hasRealData && stats.coachNotes.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          const Icon(Icons.edit_note, size: 14, color: AppColors.accentPrimary),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Chỉ số tạ PR hoặc trạng thái
              if (hasRealData)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${stats.maxWeightKg % 1 == 0 ? stats.maxWeightKg.toInt() : stats.maxWeightKg.toStringAsFixed(1)} kg',
                      style: const TextStyle(
                        color: AppColors.accentPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${stats.totalCompletedSets} sets',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.bgInput,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'Chưa tập',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _badgePill({
    required String label,
    required Color color,
    bool isFilled = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: isFilled ? color.withOpacity(0.15) : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.6), width: 0.9),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: isFilled ? color : color.withOpacity(0.9),
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ===========================================================================
  // XÁC NHẬN XOÁ BÀI TẬP KHỎI THƯ VIỆN (LONG PRESS)
  // ===========================================================================
  Future<void> _confirmDeleteExercise(BuildContext context, Exercise ex) async {
    HapticFeedback.heavyImpact();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final muscleColor = _getMuscleColor(ex.primaryMuscle);
        return AlertDialog(
          backgroundColor: AppColors.bgCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.borderCard),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.error.withOpacity(0.3)),
                ),
                child: const Icon(Icons.delete_outline, color: AppColors.error, size: 22),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Xoá bài tập khỏi thư viện?',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.bgInput,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderCard),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ex.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (ex.vietnameseName != null && ex.vietnameseName!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        ex.vietnameseName!,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _badgePill(label: ex.primaryMuscle, color: muscleColor, isFilled: true),
                        const SizedBox(width: 6),
                        _badgePill(label: ex.equipment, color: AppColors.textMuted),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Bài tập này sẽ được gỡ bỏ khỏi Thư Viện Bài Tập. Lịch sử buổi tập trước đây của học viên vẫn được bảo lưu an toàn 100%.',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textMuted,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              child: const Text('HỦY', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              ),
              child: const Text('XOÁ BÀI TẬP', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );

    if (confirmed == true && context.mounted) {
      final firestore = Provider.of<FirestoreService>(context, listen: false);
      await firestore.deleteExercise(ex.id, exerciseName: ex.name);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.bgCard,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: AppColors.borderCard),
            ),
            content: Row(
              children: [
                const Icon(Icons.check_circle_outline, color: AppColors.accentPrimary, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Đã xoá "${ex.name}" khỏi thư viện',
                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 13.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        );
      }
    }
  }

  // ===========================================================================
  // MODAL CHI TIẾT BÀI TẬP THAM KHẢO
  // ===========================================================================
  void _showExerciseDetailModal(
    BuildContext context,
    Exercise ex,
    _ExerciseAggregatedStats? stats,
  ) {
    final hasRealData = stats != null && stats.totalCompletedSets > 0;
    final muscleColor = _getMuscleColor(ex.primaryMuscle);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          maxChildSize: 0.92,
          minChildSize: 0.5,
          builder: (context, scrollCtrl) {
            return SingleChildScrollView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle bar
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.borderCard,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Header chi tiết bài tập
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: muscleColor.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: muscleColor.withOpacity(0.5)),
                        ),
                        child: Icon(Icons.fitness_center, color: muscleColor, size: 28),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ex.name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            if (ex.vietnameseName != null && ex.vietnameseName!.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  ex.vietnameseName!,
                                  style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                                ),
                              ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                _badgePill(label: ex.primaryMuscle, color: muscleColor, isFilled: true),
                                _badgePill(label: ex.equipment, color: AppColors.textMuted),
                                _badgePill(label: ex.category, color: const Color(0xFF9CA3AF)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 22),
                        tooltip: 'Xoá khỏi thư viện',
                        onPressed: () {
                          Navigator.pop(ctx);
                          _confirmDeleteExercise(context, ex);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // KHỐI THỐNG KÊ THỰC CHIẾN
                  const Text(
                    'THỐNG KÊ THỰC CHIẾN TỪ CÁC BUỔI TẬP:',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      color: AppColors.accentPrimary,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 10),

                  if (hasRealData) ...[
                    Row(
                      children: [
                        _buildStatCard(
                          title: 'KỶ LỤC TẠ (PR)',
                          value: '${stats.maxWeightKg.toStringAsFixed(1)} kg',
                          color: AppColors.accentPrimary,
                          icon: Icons.local_fire_department,
                        ),
                        const SizedBox(width: 8),
                        _buildStatCard(
                          title: '1RM CAO NHẤT',
                          value: '~${stats.peak1Rm.toStringAsFixed(1)} kg',
                          color: AppColors.accentSecondary,
                          icon: Icons.speed,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildStatCard(
                          title: 'TỔNG HIỆP TẬP',
                          value: '${stats.totalCompletedSets} hiệp',
                          color: const Color(0xFF10B981),
                          icon: Icons.repeat,
                        ),
                        const SizedBox(width: 8),
                        _buildStatCard(
                          title: 'SỐ BUỔI ÁP DỤNG',
                          value: '${stats.totalSessionsCount} buổi',
                          color: const Color(0xFFFFB300),
                          icon: Icons.calendar_today,
                        ),
                      ],
                    ),
                  ] else ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.bgInput,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderCard),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline, color: AppColors.textMuted, size: 20),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Bài tập này chưa có dữ liệu ghi nhận trên sàn tập. Bạn có thể thêm bài vào giáo án bất kỳ lúc nào để bắt đầu đo lường 1RM và PR.',
                              style: TextStyle(fontSize: 12, color: AppColors.textMuted, height: 1.35),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // GHI CHÚ KỸ THUẬT HLV
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'GHI CHÚ KỸ THUẬT & FORM CUES:',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: AppColors.accentSecondary,
                          letterSpacing: 0.5,
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.add, size: 14, color: AppColors.accentPrimary),
                        label: const Text(
                          'Thêm ghi chú',
                          style: TextStyle(color: AppColors.accentPrimary, fontSize: 11.5, fontWeight: FontWeight.bold),
                        ),
                        onPressed: () => _showAddNoteDialog(context, ex, stats),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  if (stats != null && stats.coachNotes.isNotEmpty) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.bgInput,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderCard),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: stats.coachNotes.map((note) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('• ', style: TextStyle(color: AppColors.accentPrimary, fontWeight: FontWeight.bold)),
                                Expanded(
                                  child: Text(
                                    note,
                                    style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary, height: 1.35),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ] else ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.bgInput,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderCard),
                      ),
                      child: const Text(
                        'Chưa có ghi chú kỹ thuật nào. Huấn luyện viên có thể bấm "Thêm ghi chú" để ghi lại các lưu ý về form, chấn thương hoặc mẹo phát lực cho học viên.',
                        style: TextStyle(fontSize: 12, color: AppColors.textMuted, height: 1.35),
                      ),
                    ),
                  ],

                  // BẢNG CÁC HIỆP TẬP GẦN ĐÂY
                  if (stats != null && stats.recentSets.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const Text(
                      'LỊCH SỬ CÁC SET TẬP THỰC TẾ GẦN ĐÂY:',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF10B981),
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.bgInput,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderCard),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: const BoxDecoration(
                              color: AppColors.bgCard,
                              borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                            ),
                            child: const Row(
                              children: [
                                Expanded(flex: 3, child: Text('BUỔI TẬP', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted))),
                                Expanded(flex: 2, child: Text('MỨC TẠ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted))),
                                Expanded(flex: 2, child: Text('SỐ REPS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted))),
                                Expanded(flex: 2, child: Text('RPE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted))),
                              ],
                            ),
                          ),
                          ...stats.recentSets.map((s) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      s.sessionLabel,
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      '${s.weightKg.toStringAsFixed(1)} kg',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: AppColors.accentPrimary),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      '${s.reps} reps',
                                      style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      s.rpe,
                                      style: const TextStyle(fontSize: 12, color: AppColors.accentSecondary, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.bgInput,
                        foregroundColor: AppColors.textPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        side: const BorderSide(color: AppColors.borderCard),
                      ),
                      child: const Text('ĐÓNG', style: TextStyle(fontWeight: FontWeight.bold)),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.bgInput,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 4),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // HỘP THOẠI THÊM GHI CHÚ KỸ THUẬT HLV
  // ===========================================================================
  void _showAddNoteDialog(
    BuildContext context,
    Exercise ex,
    _ExerciseAggregatedStats? stats,
  ) {
    final noteCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppColors.bgCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.borderCard),
          ),
          title: Text(
            'Thêm ghi chú: ${ex.name}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
          ),
          content: TextField(
            controller: noteCtrl,
            maxLines: 3,
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'VD: Khóa bả vai, hít sâu gồng core, giữ gối mở đều theo mũi chân...',
              hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 12),
              filled: true,
              fillColor: AppColors.bgInput,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.borderCard)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('HỦY', style: TextStyle(color: AppColors.textMuted)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accentPrimary,
                foregroundColor: Colors.black,
              ),
              onPressed: () {
                final txt = noteCtrl.text.trim();
                if (txt.isNotEmpty && stats != null) {
                  setState(() {
                    stats.coachNotes.insert(0, txt);
                  });
                }
                Navigator.pop(ctx);
              },
              child: const Text('LƯU GHI CHÚ', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  // ===========================================================================
  // MODAL THÊM BÀI TẬP MỚI VÀO THƯ VIỆN
  // ===========================================================================
  void _showAddCustomExerciseModal(BuildContext context, {String? initialName}) {
    final nameCtrl = TextEditingController(text: initialName ?? '');
    final vnNameCtrl = TextEditingController();
    String selectedMuscle = _selectedMuscle != 'Tất cả' ? _selectedMuscle : 'Chân';
    String selectedEquipment = 'Barbell';
    String selectedCategory = 'Compound';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'THÊM BÀI TẬP VÀO THƯ VIỆN',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: nameCtrl,
                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                        labelText: 'Tên bài tập (Tiếng Anh)',
                        labelStyle: const TextStyle(color: AppColors.textMuted),
                        hintText: 'VD: Romanian Deadlift',
                        filled: true,
                        fillColor: AppColors.bgInput,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: vnNameCtrl,
                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                        labelText: 'Tên Tiếng Việt / Mô tả (Tuỳ chọn)',
                        labelStyle: const TextStyle(color: AppColors.textMuted),
                        hintText: 'VD: Kéo đùi sau Deadlift kiểu Romania',
                        filled: true,
                        fillColor: AppColors.bgInput,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: selectedMuscle,
                            dropdownColor: AppColors.bgCard,
                            decoration: InputDecoration(
                              labelText: 'Nhóm cơ chính',
                              labelStyle: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                              filled: true,
                              fillColor: AppColors.bgInput,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            items: _muscleFilters.where((m) => m != 'Tất cả').map((m) {
                              return DropdownMenuItem(value: m, child: Text(m, style: const TextStyle(color: AppColors.textPrimary, fontSize: 13)));
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) setModalState(() => selectedMuscle = val);
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: selectedEquipment,
                            dropdownColor: AppColors.bgCard,
                            decoration: InputDecoration(
                              labelText: 'Thiết bị',
                              labelStyle: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                              filled: true,
                              fillColor: AppColors.bgInput,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            items: const [
                              DropdownMenuItem(value: 'Barbell', child: Text('Barbell')),
                              DropdownMenuItem(value: 'Dumbbell', child: Text('Dumbbell')),
                              DropdownMenuItem(value: 'Machine', child: Text('Machine')),
                              DropdownMenuItem(value: 'Cable', child: Text('Cable')),
                              DropdownMenuItem(value: 'Bodyweight', child: Text('Bodyweight')),
                              DropdownMenuItem(value: 'Khác', child: Text('Khác')),
                            ],
                            onChanged: (val) {
                              if (val != null) setModalState(() => selectedEquipment = val);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accentPrimary,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('LƯU VÀO THƯ VIỆN', style: TextStyle(fontWeight: FontWeight.w900)),
                        onPressed: () async {
                          final name = nameCtrl.text.trim();
                          if (name.isEmpty) return;
                          final firestore = Provider.of<FirestoreService>(context, listen: false);
                          final newEx = Exercise(
                            id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                            name: name,
                            vietnameseName: vnNameCtrl.text.trim().isNotEmpty ? vnNameCtrl.text.trim() : null,
                            primaryMuscle: selectedMuscle,
                            equipment: selectedEquipment,
                            category: selectedCategory,
                          );
                          await firestore.addExercise(newEx);
                          if (context.mounted) {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Đã thêm "$name" vào Thư viện bài tập!'),
                                backgroundColor: const Color(0xFF10B981),
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
