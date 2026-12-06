import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/file_picker_helper.dart';
import '../models/biometrics.dart';
import '../models/client.dart';
import '../models/meal_plan.dart';
import '../services/excel_export_import_service.dart';
import '../services/firestore_service.dart';
import '../widgets/gym_nutrition_widgets.dart';

class MealPlanScreen extends StatefulWidget {
  final Client client;
  final bool readOnly;
  final MealPlan? overrideMealPlan;
  final Biometrics? overrideLatestBiometrics;

  const MealPlanScreen({
    super.key,
    required this.client,
    this.readOnly = false,
    this.overrideMealPlan,
    this.overrideLatestBiometrics,
  });

  @override
  State<MealPlanScreen> createState() => _MealPlanScreenState();
}

class _MealPlanScreenState extends State<MealPlanScreen> {
  static const List<({String value, String label})> _mealCategories = [
    (value: 'breakfast', label: 'Sáng (Breakfast)'),
    (value: 'pre_workout', label: 'Trước tập (Pre-Workout)'),
    (value: 'post_workout', label: 'Sau tập (Post-Workout)'),
    (value: 'lunch', label: 'Bữa chính / Trưa (Lunch)'),
    (value: 'dinner', label: 'Tối (Dinner)'),
    (value: 'snack', label: 'Bữa phụ (Snack)'),
  ];

  late MealPlan _plan;
  bool _isLoading = true;
  StreamSubscription<String>? _mealPlanSub;

  @override
  void initState() {
    super.initState();
    if (!widget.readOnly) {
      final firestore = Provider.of<FirestoreService>(context, listen: false);
      _subscribeMealPlanStream(firestore);
    }
    _loadMealPlan();
  }

  @override
  void didUpdateWidget(MealPlanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client.id != widget.client.id ||
        oldWidget.readOnly != widget.readOnly ||
        oldWidget.overrideMealPlan != widget.overrideMealPlan) {
      if (!widget.readOnly) {
        final firestore = Provider.of<FirestoreService>(context, listen: false);
        _subscribeMealPlanStream(firestore);
      } else {
        _mealPlanSub?.cancel();
      }
      setState(() => _isLoading = true);
      _loadMealPlan();
    }
  }

  @override
  void dispose() {
    _mealPlanSub?.cancel();
    super.dispose();
  }

  void _subscribeMealPlanStream(FirestoreService firestore) {
    _mealPlanSub?.cancel();
    _mealPlanSub = firestore.mealPlanChangeStream
        .where((id) => id == widget.client.id)
        .listen((_) {
      if (mounted) {
        _loadMealPlan();
      }
    });
  }

  Future<void> _loadMealPlan() async {
    if (widget.readOnly || widget.overrideMealPlan != null) {
      _plan = widget.overrideMealPlan ?? _generateDefaultMealPlan(widget.client);
      if (mounted) {
        setState(() => _isLoading = false);
      }
      return;
    }

    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final plan = await firestore.getMealPlan(widget.client.id, 'default_plan');
    if (plan != null) {
      _plan = plan;
    } else {
      _plan = _generateDefaultMealPlan(widget.client);
      await firestore.saveMealPlan(widget.client.id, _plan);
    }
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _saveUpdatedPlan(MealPlan updated) async {
    if (widget.readOnly) return;
    if (mounted) {
      setState(() => _plan = updated);
    }
    await Provider.of<FirestoreService>(context, listen: false)
        .saveMealPlan(widget.client.id, updated);
  }

  MealPlan _generateDefaultMealPlan(Client client) {
    int targetKcal = 2200;
    if (client.primaryGoal == 'Giảm mỡ') {
      targetKcal = 1800;
    } else if (client.primaryGoal == 'Tăng cân') {
      targetKcal = 2600;
    }

    // Tỷ lệ chuẩn: Protein 2g/kg, Fat 25%, còn lại là Carbs
    final weight = client.weight ?? 70.0;
    final proteinG = (weight * 2.0).toInt();
    final fatG = ((targetKcal * 0.25) / 9).toInt();
    final remainingKcal = targetKcal - (proteinG * 4) - (fatG * 9);
    final carbsG = (remainingKcal / 4).toInt();

    return MealPlan(
      id: 'default_plan',
      targetKcal: targetKcal,
      carbsG: carbsG,
      proteinG: proteinG,
      fatG: fatG,
      meals: const [
        MealItem(
          name: 'Bữa Sáng',
          timeLabel: '07:30',
          category: 'breakfast',
          menu: '3 quả trứng ốp la + 2 lát bánh mì đen + 1 ly sữa hạt hạnh nhân không đường.',
        ),
        MealItem(
          name: 'Bữa Trưa',
          timeLabel: '12:00',
          category: 'lunch',
          menu: '150g ức gà áp chảo + 1 chén cơm gạo lứt + 200g bông cải xanh luộc + dầu oliu.',
        ),
        MealItem(
          name: 'Bữa Trước Tập',
          timeLabel: '16:30',
          category: 'pre_workout',
          menu: '1 quả chuối tiêu chín + 1 muỗng Whey Protein hoặc 1 củ khoai lang vàng luộc.',
        ),
        MealItem(
          name: 'Bữa Sau Tập',
          timeLabel: '18:30',
          category: 'post_workout',
          menu: '1 muỗng Isolate Whey + 1 hộp sữa chua Hy Lạp + 30g yến mạch cán dẹt.',
        ),
        MealItem(
          name: 'Bữa Tối',
          timeLabel: '20:00',
          category: 'dinner',
          menu: '150g cá hồi / thịt bò nạc + đĩa salad xà lách sốt mè rang + canh rong biển.',
        ),
      ],
    );
  }

  Future<void> _handleImportMealPlanFromExcel(BuildContext context) async {
    try {
      final picked = await pickFileFromDevice(
        allowedExtensions: ['xlsx', 'xls'],
      );
      if (picked == null || picked.bytes.isEmpty) return;

      final parsed = ExcelExportImportService.parseMealPlanFromExcelBytes(picked.bytes);
      if (!context.mounted) return;

      if (parsed == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.bgCard,
            content: Text(
              'Không tìm thấy sheet Meal/Thực đơn hợp lệ trong file Excel.',
              style: TextStyle(color: AppColors.statusWarning, fontWeight: FontWeight.w600),
            ),
          ),
        );
        return;
      }

      final toSave = parsed.copyWith(id: 'default_plan');
      await _saveUpdatedPlan(toSave);

      if (!context.mounted) return;
      final sheetLabel = toSave.sourceSheetName ?? 'Meal';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.bgCard,
          duration: const Duration(seconds: 3),
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: AppColors.statusSuccess, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Đã nạp thực đơn ${toSave.meals.length} bữa (${toSave.targetKcal} kcal) từ sheet "$sheetLabel"!',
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
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.bgCard,
          content: Text(
            'Lỗi đọc thực đơn Excel: $e',
            style: const TextStyle(color: AppColors.statusWarning),
          ),
        ),
      );
    }
  }

  Future<void> _toggleMealCompleted(int index) async {
    if (index < 0 || index >= _plan.meals.length) return;
    final newMeals = List<MealItem>.from(_plan.meals);
    final current = newMeals[index];
    newMeals[index] = current.copyWith(isCompleted: !current.isCompleted);
    await _saveUpdatedPlan(_plan.copyWith(meals: newMeals));
  }

  void _showEditMacroDialog() {
    final kcalCtrl = TextEditingController(text: _plan.targetKcal.toString());
    final proteinCtrl = TextEditingController(text: _plan.proteinG.toString());
    final carbsCtrl = TextEditingController(text: _plan.carbsG.toString());
    final fatCtrl = TextEditingController(text: _plan.fatG.toString());
    final goalNoteCtrl = TextEditingController(text: _plan.goalNote ?? '');

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppColors.bgCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.borderCard),
          ),
          title: const Text(
            'CHỈNH SỬA MỤC TIÊU MACRO & CALO',
            style: TextStyle(
              color: AppColors.accentPrimary,
              fontSize: 15.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: kcalCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Tổng Calo mục tiêu (kcal)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: proteinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Protein (g)', suffixText: 'g'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: carbsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Carbohydrate (g)', suffixText: 'g'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: fatCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Chất béo / Fat (g)', suffixText: 'g'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: goalNoteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú mục tiêu (tuỳ chọn)',
                    hintText: 'VD: Mục tiêu 1% trọng lượng mỗi 10 ngày',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('HỦY', style: TextStyle(color: AppColors.textMuted)),
            ),
            ElevatedButton(
              onPressed: () async {
                final newKcal = int.tryParse(kcalCtrl.text.trim()) ?? _plan.targetKcal;
                final newP = int.tryParse(proteinCtrl.text.trim()) ?? _plan.proteinG;
                final newC = int.tryParse(carbsCtrl.text.trim()) ?? _plan.carbsG;
                final newF = int.tryParse(fatCtrl.text.trim()) ?? _plan.fatG;

                final updated = _plan.copyWith(
                  targetKcal: newKcal,
                  proteinG: newP,
                  carbsG: newC,
                  fatG: newF,
                  goalNote: goalNoteCtrl.text.trim(),
                );

                Navigator.pop(ctx);
                await _saveUpdatedPlan(updated);
              },
              child: const Text('LƯU MACRO'),
            ),
          ],
        );
      },
    ).whenComplete(() {
      Future.delayed(const Duration(milliseconds: 300), () {
        kcalCtrl.dispose();
        proteinCtrl.dispose();
        carbsCtrl.dispose();
        fatCtrl.dispose();
        goalNoteCtrl.dispose();
      });
    });
  }

  void _showAddMealDialog() {
    _showMealEditorDialog();
  }

  void _showEditMealDialog(int index) {
    _showMealEditorDialog(editIndex: index);
  }

  void _showMealEditorDialog({int? editIndex}) {
    final bool isEditing = editIndex != null;
    final MealItem? existing = isEditing ? _plan.meals[editIndex] : null;

    final titleCtrl = TextEditingController(text: existing?.name ?? '');
    final timeCtrl = TextEditingController(text: existing?.timeLabel ?? '');
    final menuCtrl = TextEditingController(text: existing?.menu ?? '');
    String selectedCategory = existing?.category ??
        (existing != null
            ? MealItem.inferCategory(existing.name, existing.menu)
            : 'lunch');

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.bgCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppColors.borderCard),
              ),
              title: Text(
                isEditing
                    ? 'CHỈNH SỬA ${existing!.name.toUpperCase()}'
                    : 'THÊM BỮA ĂN MỚI',
                style: const TextStyle(
                  color: AppColors.accentSecondary,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tên bữa ăn',
                        hintText: 'VD: Bữa sáng, Pre-workout...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: timeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Giờ ăn (tuỳ chọn)',
                        hintText: 'VD: 07:30, 16:30...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _mealCategories.any((c) => c.value == selectedCategory)
                          ? selectedCategory
                          : 'lunch',
                      isExpanded: true,
                      dropdownColor: AppColors.bgCard,
                      decoration: const InputDecoration(labelText: 'Vai trò bữa ăn'),
                      items: _mealCategories
                          .map(
                            (cat) => DropdownMenuItem(
                              value: cat.value,
                              child: Text(
                                cat.label,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedCategory = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: menuCtrl,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Thực đơn chi tiết (mỗi món 1 dòng)',
                        alignLabelWithHint: true,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('HỦY', style: TextStyle(color: AppColors.textMuted)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final rawName = titleCtrl.text.trim();
                    final cleanName = rawName.isNotEmpty
                        ? rawName
                        : 'Bữa ${_plan.meals.length + 1}';
                    final rawTime = timeCtrl.text.trim();
                    final newItem = MealItem(
                      name: cleanName,
                      menu: menuCtrl.text.trim(),
                      timeLabel: rawTime.isNotEmpty ? rawTime : null,
                      category: selectedCategory,
                      isCompleted: existing?.isCompleted ?? false,
                    );

                    final newMeals = List<MealItem>.from(_plan.meals);
                    if (isEditing) {
                      newMeals[editIndex] = newItem;
                    } else {
                      newMeals.add(newItem);
                    }

                    Navigator.pop(ctx);
                    await _saveUpdatedPlan(_plan.copyWith(meals: newMeals));
                  },
                  child: const Text('LƯU'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(() {
      Future.delayed(const Duration(milliseconds: 300), () {
        titleCtrl.dispose();
        timeCtrl.dispose();
        menuCtrl.dispose();
      });
    });
  }

  Future<void> _confirmDeleteMeal(int index) async {
    if (index < 0 || index >= _plan.meals.length) return;
    final meal = _plan.meals[index];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borderCard),
        ),
        title: const Text(
          'Xoá bữa ăn?',
          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Bạn có chắc muốn xoá "${meal.name}" khỏi thực đơn của ${widget.client.fullName}?',
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('HỦY', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.statusWarning,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('XOÁ'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final newMeals = List<MealItem>.from(_plan.meals)..removeAt(index);
      await _saveUpdatedPlan(_plan.copyWith(meals: newMeals));
    }
  }

  Widget _buildEmptyMealsPrompt(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderCard),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.accentPrimary.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.restaurant_menu_rounded,
              size: 30,
              color: AppColors.accentPrimary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Chưa có bữa ăn nào trong thực đơn',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.readOnly
                ? 'Hồ sơ được chia sẻ hiện chưa có thực đơn chi tiết.'
                : 'Thêm từng bữa thủ công hoặc nhập trực tiếp từ tab Meal trong file Excel.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          if (!widget.readOnly) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentPrimary,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: _showAddMealDialog,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text(
                    'THÊM BỮA ĐẦU TIÊN',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accentSecondary,
                    side: BorderSide(
                      color: AppColors.accentSecondary.withOpacity(0.5),
                    ),
                  ),
                  onPressed: () => _handleImportMealPlanFromExcel(context),
                  icon: const Icon(Icons.file_upload_outlined, size: 18),
                  label: const Text(
                    'NHẬP TỪ EXCEL',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.accentPrimary)),
      );
    }

    final latestBio = widget.overrideLatestBiometrics ??
        (widget.readOnly
            ? null
            : Provider.of<FirestoreService>(context).getLatestBiometrics(widget.client.id));
    final completedMeals = _plan.meals.where((m) => m.isCompleted).length;

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.client.fullName} - DINH DƯỠNG',
              maxLines: 1,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              'Mục tiêu: ${widget.client.primaryGoal} • ${widget.client.height.toInt()} cm',
              maxLines: 1,
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: widget.readOnly
            ? null
            : [
                IconButton(
                  icon: const Icon(Icons.file_upload_outlined, color: AppColors.accentPrimary),
                  tooltip: 'Nhập thực đơn từ Excel (.xlsx)',
                  onPressed: () => _handleImportMealPlanFromExcel(context),
                ),
                IconButton(
                  icon: const Icon(Icons.tune, color: AppColors.accentPrimary),
                  tooltip: 'Chỉnh Macro',
                  onPressed: _showEditMacroDialog,
                ),
              ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GymMacroRingCard(
              plan: _plan,
              clientWeightKg: latestBio?.weight ?? widget.client.weight,
              fallbackBmr: latestBio?.bmr,
              fallbackTdee: latestBio?.tdee,
              onEditMacro: widget.readOnly ? null : _showEditMacroDialog,
              onImportExcel: widget.readOnly ? null : () => _handleImportMealPlanFromExcel(context),
            ),
            const SizedBox(height: 18),
            GymDailyFuelHeader(
              completedMeals: completedMeals,
              totalMeals: _plan.meals.length,
              onAddMeal: widget.readOnly ? null : _showAddMealDialog,
            ),
            const SizedBox(height: 12),
            if (_plan.meals.isEmpty)
              _buildEmptyMealsPrompt(context)
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _plan.meals.length,
                itemBuilder: (context, index) {
                  return GymMealTimelineCard(
                    meal: _plan.meals[index],
                    index: index,
                    isLast: index == _plan.meals.length - 1,
                    onToggleComplete: widget.readOnly ? null : () => _toggleMealCompleted(index),
                    onEdit: widget.readOnly ? null : () => _showEditMealDialog(index),
                    onDelete: widget.readOnly ? null : () => _confirmDeleteMeal(index),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
