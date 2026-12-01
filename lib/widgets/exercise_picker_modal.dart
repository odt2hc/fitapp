import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/exercise_classifier.dart';
import '../models/exercise.dart';
import '../services/firestore_service.dart';

class ExercisePickerModal extends StatefulWidget {
  final Function(Exercise) onExerciseSelected;

  const ExercisePickerModal({
    super.key,
    required this.onExerciseSelected,
  });

  @override
  State<ExercisePickerModal> createState() => _ExercisePickerModalState();
}

class _ExercisePickerModalState extends State<ExercisePickerModal> {
  String _selectedMuscle = 'Tất cả';
  String _searchQuery = '';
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

  final List<String> _primaryMuscleOptions = [
    'Chân',
    'Ngực',
    'Lưng',
    'Vai',
    'Tay',
    'Bụng',
    'Toàn thân',
  ];

  final List<String> _equipmentOptions = [
    'Barbell',
    'Dumbbell',
    'Machine',
    'Cable',
    'Bodyweight',
    'Kettlebell',
    'Smith Machine',
    'Barbell / Dumbbell',
    'Machine / Dumbbell',
    'Khác',
  ];

  final List<String> _categoryOptions = [
    'Compound',
    'Isolation',
    'Unilateral',
    'Core',
    'Conditioning',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final firestore = Provider.of<FirestoreService>(context, listen: false);

    return Material(
      color: AppColors.bgPrimary,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.88,
        child: Column(
          children: [
            // Drag handle
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.textMuted.withOpacity(0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Header: Title + Add New Exercise Button + Close Button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'THƯ VIỆN BÀI TẬP',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: AppColors.accentPrimary,
                        letterSpacing: 1,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.accentPrimary.withOpacity(0.15),
                      foregroundColor: AppColors.accentPrimary,
                      side: BorderSide(color: AppColors.accentPrimary.withOpacity(0.5)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text(
                      'Thêm bài mới',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    onPressed: () => _openExerciseFormModal(context),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppColors.textMuted),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Search bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (val) => setState(() => _searchQuery = val.toLowerCase().trim()),
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Tìm bài tập (VD: Squat, Bench, RDL...)',
                  prefixIcon: const Icon(Icons.search, color: AppColors.textMuted),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, color: AppColors.textMuted),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                ),
              ),
            ),

            // Quick Create Banner when typing search
            if (_searchQuery.isNotEmpty) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: InkWell(
                  onTap: () => _openExerciseFormModal(context, initialName: _searchCtrl.text.trim()),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.bgInput,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.accentPrimary.withOpacity(0.4)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.add_circle_outline, color: AppColors.accentPrimary, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Chưa có bài này? Thêm "$_searchQuery" vào thư viện',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Text(
                          'Tạo ngay',
                          style: TextStyle(
                            color: AppColors.accentPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 12),

            // Muscle Chips Filter
            SizedBox(
              height: 40,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _muscleFilters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final muscle = _muscleFilters[index];
                  final isSelected = _selectedMuscle == muscle;
                  return ChoiceChip(
                    label: Text(muscle),
                    selected: isSelected,
                    selectedColor: AppColors.accentPrimary,
                    backgroundColor: AppColors.bgCard,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.black : AppColors.textMuted,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                    side: BorderSide(
                      color: isSelected ? AppColors.accentPrimary : AppColors.borderCard,
                    ),
                    onSelected: (selected) {
                      if (selected) {
                        setState(() => _selectedMuscle = muscle);
                      }
                    },
                  );
                },
              ),
            ),

            const SizedBox(height: 12),

            // Exercise List Stream
            Expanded(
              child: StreamBuilder<List<Exercise>>(
                initialData: FirestoreService.cachedExercises.isNotEmpty
                    ? FirestoreService.cachedExercises
                    : null,
                stream: firestore.getExercisesStream(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      (snapshot.data == null || snapshot.data!.isEmpty)) {
                    return const Center(
                      child: CircularProgressIndicator(color: AppColors.accentPrimary),
                    );
                  }

                  var exercises = ExerciseClassifier.deduplicateExercises(
                    snapshot.data ?? [],
                  );

                  // Filter by muscle
                  if (_selectedMuscle != 'Tất cả') {
                    exercises = exercises.where((e) => e.primaryMuscle == _selectedMuscle).toList();
                  }

                  // Filter by search query (hỗ trợ cả tìm bằng viết tắt)
                  if (_searchQuery.isNotEmpty) {
                    final expandedQuery =
                        ExerciseClassifier.cleanExerciseName(_searchQuery).toLowerCase();
                    exercises = exercises.where((e) {
                      final nameMatch = e.name.toLowerCase().contains(_searchQuery) ||
                          (expandedQuery.isNotEmpty &&
                              e.name.toLowerCase().contains(expandedQuery));
                      final vnMatch = (e.vietnameseName ?? '').toLowerCase().contains(_searchQuery);
                      final equipMatch = e.equipment.toLowerCase().contains(_searchQuery);
                      final catMatch = e.category.toLowerCase().contains(_searchQuery);
                      return nameMatch || vnMatch || equipMatch || catMatch;
                    }).toList();
                  }

                  if (exercises.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.fitness_center, size: 48, color: AppColors.textMuted),
                            const SizedBox(height: 12),
                            Text(
                              _searchQuery.isNotEmpty
                                  ? 'Không tìm thấy bài tập "$_searchQuery"'
                                  : 'Không có bài tập nào cho nhóm cơ "$_selectedMuscle"',
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.accentPrimary,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              icon: const Icon(Icons.add, size: 18),
                              label: Text(
                                _searchCtrl.text.trim().isNotEmpty
                                    ? 'THÊM "${_searchCtrl.text.trim()}" VÀO THƯ VIỆN'
                                    : 'THÊM BÀI TẬP MỚI VÀO THƯ VIỆN',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              onPressed: () => _openExerciseFormModal(
                                context,
                                initialName: _searchCtrl.text.trim(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: exercises.length,
                    separatorBuilder: (_, __) => const Divider(color: AppColors.borderCard, height: 1),
                    itemBuilder: (context, index) {
                      final ex = exercises[index];
                      return Material(
                        color: Colors.transparent,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          title: Text(
                            ex.name,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${ex.vietnameseName != null && ex.vietnameseName!.isNotEmpty ? "${ex.vietnameseName} • " : ""}${ex.equipment} • ${ex.category}',
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.bgInput,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppColors.borderCard),
                                ),
                                child: Text(
                                  ex.primaryMuscle,
                                  style: const TextStyle(
                                    color: AppColors.accentSecondary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.textMuted),
                                tooltip: 'Chỉnh sửa bài tập trong thư viện',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                onPressed: () => _openExerciseFormModal(context, existingExercise: ex),
                              ),
                            ],
                          ),
                          onTap: () {
                            widget.onExerciseSelected(ex);
                            Navigator.pop(context);
                          },
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // MODAL: TẠO MỚI / CHỈNH SỬA BÀI TẬP VÀO THƯ VIỆN
  // ==========================================
  void _openExerciseFormModal(BuildContext context, {Exercise? existingExercise, String? initialName}) {
    final isEditing = existingExercise != null;
    final nameCtrl = TextEditingController(text: existingExercise?.name ?? initialName ?? '');
    final vnNameCtrl = TextEditingController(text: existingExercise?.vietnameseName ?? '');
    final secMusclesCtrl = TextEditingController(
      text: existingExercise != null ? existingExercise.secondaryMuscles.join(', ') : '',
    );

    String selectedMuscle = existingExercise?.primaryMuscle ??
        (_selectedMuscle != 'Tất cả' ? _selectedMuscle : 'Chân');
    String selectedEquipment = existingExercise?.equipment ?? 'Barbell';
    String selectedCategory = existingExercise?.category ?? 'Compound';
    bool autoSelectForSession = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (formCtx) {
        return StatefulBuilder(
          builder: (context, setFormState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Material(
                color: AppColors.bgPrimary,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                clipBehavior: Clip.antiAlias,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Handle
                      Center(
                        child: Container(
                          width: 44,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: AppColors.textMuted.withOpacity(0.4),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),

                      // Title
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Icon(
                                  isEditing ? Icons.edit_note : Icons.add_circle,
                                  color: AppColors.accentPrimary,
                                  size: 22,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    isEditing ? 'CẬP NHẬT BÀI TẬP' : 'THÊM BÀI TẬP MỚI VÀO THƯ VIỆN',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.textPrimary,
                                      letterSpacing: 0.5,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: AppColors.textMuted),
                            onPressed: () => Navigator.pop(formCtx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isEditing
                            ? 'Chỉnh sửa thông số bài tập để đồng bộ chuẩn hoá thư viện.'
                            : 'Bài tập mới sẽ được lưu vào Thư Viện để dùng chung cho mọi giáo án & học viên.',
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),

                      const SizedBox(height: 18),

                      // 1. Tên bài tập tiếng Anh / Quốc tế
                      TextField(
                        controller: nameCtrl,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        decoration: const InputDecoration(
                          labelText: 'Tên bài tập (Tiếng Anh / Quốc tế) *',
                          hintText: 'VD: Incline Dumbbell Curl, Belt Squat...',
                        ),
                      ),

                      const SizedBox(height: 14),

                      // 2. Tên tiếng Việt / Chú thích
                      TextField(
                        controller: vnNameCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Tên tiếng Việt / Diễn giải',
                          hintText: 'VD: Cuốn tay trước ghế dốc, Squat đeo tạ...',
                        ),
                      ),

                      const SizedBox(height: 14),

                      // 3. Nhóm cơ chính & Thiết bị
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedMuscle,
                              dropdownColor: AppColors.bgCard,
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: const InputDecoration(
                                labelText: 'Nhóm cơ chính *',
                              ),
                              items: _primaryMuscleOptions.map((m) {
                                return DropdownMenuItem(value: m, child: Text(m));
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setFormState(() => selectedMuscle = val);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedEquipment,
                              dropdownColor: AppColors.bgCard,
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: const InputDecoration(
                                labelText: 'Thiết bị tập *',
                              ),
                              items: _equipmentOptions.map((eq) {
                                return DropdownMenuItem(value: eq, child: Text(eq));
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setFormState(() => selectedEquipment = val);
                              },
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 14),

                      // 4. Phân loại bài tập & Nhóm cơ phụ
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedCategory,
                              dropdownColor: AppColors.bgCard,
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: const InputDecoration(
                                labelText: 'Phân loại động tác *',
                              ),
                              items: _categoryOptions.map((c) {
                                return DropdownMenuItem(value: c, child: Text(c));
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setFormState(() => selectedCategory = val);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: secMusclesCtrl,
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: const InputDecoration(
                                labelText: 'Cơ phụ trợ',
                                hintText: 'VD: Tay trước, Core',
                              ),
                            ),
                          ),
                        ],
                      ),

                      if (!isEditing) ...[
                        const SizedBox(height: 12),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          activeColor: AppColors.accentPrimary,
                          checkColor: Colors.black,
                          value: autoSelectForSession,
                          onChanged: (val) {
                            setFormState(() => autoSelectForSession = val ?? true);
                          },
                          title: const Text(
                            'Thêm ngay bài tập này vào buổi tập hiện tại',
                            style: TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],

                      const SizedBox(height: 20),

                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.textMuted,
                                side: const BorderSide(color: AppColors.borderCard),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () => Navigator.pop(formCtx),
                              child: const Text('HỦY', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.accentPrimary,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              icon: const Icon(Icons.check, size: 18),
                              label: Text(
                                isEditing ? 'CẬP NHẬT THƯ VIỆN' : 'LƯU VÀO THƯ VIỆN',
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                              ),
                              onPressed: () async {
                                final rawName = nameCtrl.text.trim();
                                if (rawName.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Vui lòng nhập tên bài tập!'),
                                      backgroundColor: AppColors.statusWarning,
                                    ),
                                  );
                                  return;
                                }

                                final name = ExerciseClassifier.cleanExerciseName(rawName);
                                HapticFeedback.mediumImpact();

                                final secMuscles = secMusclesCtrl.text
                                    .split(',')
                                    .map((s) => s.trim())
                                    .where((s) => s.isNotEmpty)
                                    .toList();

                                final exerciseId = existingExercise?.id ??
                                    'custom_ex_${DateTime.now().millisecondsSinceEpoch}_${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_')}';

                                final exercise = Exercise(
                                  id: exerciseId,
                                  name: name,
                                  vietnameseName: vnNameCtrl.text.trim().isNotEmpty
                                      ? vnNameCtrl.text.trim()
                                      : ExerciseClassifier.inferVietnameseName(name),
                                  primaryMuscle: selectedMuscle,
                                  secondaryMuscles: secMuscles,
                                  equipment: selectedEquipment,
                                  category: selectedCategory,
                                );

                                final firestore = Provider.of<FirestoreService>(context, listen: false);

                                if (isEditing) {
                                  await firestore.updateExercise(exercise);
                                } else {
                                  await firestore.addExercise(exercise);
                                }

                                Navigator.pop(formCtx);

                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: AppColors.bgCard,
                                      content: Row(
                                        children: [
                                          const Icon(Icons.check_circle, color: AppColors.accentPrimary),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              isEditing
                                                  ? 'Đã cập nhật bài tập "$name" trong thư viện!'
                                                  : 'Đã thêm bài tập "$name" vào thư viện thành công!',
                                              style: const TextStyle(
                                                color: AppColors.textPrimary,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );

                                  if (!isEditing && autoSelectForSession) {
                                    widget.onExerciseSelected(exercise);
                                    Navigator.pop(context);
                                  }
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
