import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../data/images/medicine_image_storage.dart';
import '../../data/repositories/catalog_repository.dart';
import '../../data/repositories/treatment_repository.dart';
import '../../domain/models/medicine_catalog_item.dart';
import '../../domain/models/medicine_group.dart';
import '../../l10n/app_strings.dart';
import '../widgets/adheraly_page_route.dart';
import '../widgets/medication_image.dart';
import 'add_catalog_treatment_screen.dart';

class MedicineDetailsScreen extends StatefulWidget {
  const MedicineDetailsScreen({
    required this.medicine,
    required this.group,
    required this.catalogRepository,
    required this.treatmentRepository,
    this.onImageChanged,
    super.key,
  });

  final MedicineCatalogItem medicine;
  final MedicineGroup group;
  final CatalogRepository catalogRepository;
  final TreatmentRepository treatmentRepository;
  final VoidCallback? onImageChanged;

  @override
  State<MedicineDetailsScreen> createState() => _MedicineDetailsScreenState();
}

class _MedicineDetailsScreenState extends State<MedicineDetailsScreen> {
  final MedicineImageStorage _imageStorage = MedicineImageStorage();
  late MedicineCatalogItem _medicine;
  bool _updatingImage = false;

  @override
  void initState() {
    super.initState();
    _medicine = widget.medicine;
  }

  Future<void> _openTreatmentSchedule(BuildContext context) async {
    final bool? saved = await Navigator.of(context).push<bool>(
      AdheralyPageRoute<bool>(
        builder: (BuildContext context) => AddCatalogTreatmentScreen(
          medicine: _medicine,
          repository: widget.treatmentRepository,
        ),
      ),
    );
    if (saved == true && context.mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _pickImage() async {
    setState(() => _updatingImage = true);
    String? storedPath;
    try {
      final String? temporaryPath = await _imageStorage.pickTemporaryImage();
      if (temporaryPath == null) {
        return;
      }
      storedPath = await _imageStorage.storeImage(
        sourcePath: temporaryPath,
        storageKey: _medicine.id,
      );
      final String? previousPath = _medicine.userImagePath;
      await widget.catalogRepository.setUserImagePath(
        _medicine.id,
        storedPath,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _medicine = _medicine.copyWith(userImagePath: storedPath);
      });
      widget.onImageChanged?.call();
      await _imageStorage.deleteImage(previousPath);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.strings.text('medicineImageSaved'))),
        );
      }
    } on Object {
      await _imageStorage.deleteImage(storedPath);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.strings.text('medicineImageFailed'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _updatingImage = false);
      }
    }
  }

  Future<void> _removeImage() async {
    final String? previousPath = _medicine.userImagePath;
    if (previousPath == null || previousPath.isEmpty) {
      return;
    }
    setState(() => _updatingImage = true);
    try {
      await widget.catalogRepository.setUserImagePath(_medicine.id, null);
      if (!mounted) {
        return;
      }
      setState(() {
        _medicine = _medicine.copyWith(clearUserImage: true);
      });
      widget.onImageChanged?.call();
      await _imageStorage.deleteImage(previousPath);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.strings.text('medicineImageFailed'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _updatingImage = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final MedicineCatalogItem medicine = _medicine;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final AppStrings strings = context.strings;
    final String tradeName =
        isArabic ? medicine.tradeNameAr : medicine.tradeNameEn;
    final String scientificName =
        isArabic ? medicine.scientificNameAr : medicine.scientificNameEn;
    final String description =
        isArabic ? medicine.descriptionAr : medicine.descriptionEn;
    final String groupName =
        isArabic ? widget.group.nameAr : widget.group.nameEn;

    return Scaffold(
      appBar: AppBar(title: Text(strings.text('medicineDetails'))),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 10, 20, 18),
        child: FilledButton.icon(
          onPressed: () => _openTreatmentSchedule(context),
          icon: const Icon(Icons.add_alarm_outlined),
          label: Text(strings.text('addToTreatments')),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: <Widget>[
            _MedicineImage(
              medicine: medicine,
              updating: _updatingImage,
              onPick: _pickImage,
              onRemove: _removeImage,
            ),
            const SizedBox(height: 18),
            Text(
              tradeName,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              scientificName,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 14),
            _ReviewBadge(isApproved: medicine.isApproved),
            const SizedBox(height: 20),
            _InformationCard(
              children: <Widget>[
                _InformationRow(
                  icon: Icons.storefront_outlined,
                  label: strings.text('tradeName'),
                  value: tradeName,
                ),
                _InformationRow(
                  icon: Icons.science_outlined,
                  label: strings.text('scientificName'),
                  value: scientificName,
                ),
                _InformationRow(
                  icon: Icons.category_outlined,
                  label: strings.text('medicineGroup'),
                  value: groupName,
                  showDivider: false,
                ),
              ],
            ),
            const SizedBox(height: 20),
            _SectionTitle(text: strings.text('strengths')),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: medicine.strengths
                  .map(
                    (MedicineStrength strength) => Chip(
                      avatar: const Icon(Icons.medication, size: 17),
                      label: Text(strength.value),
                    ),
                  )
                  .toList(growable: false),
            ),
            const SizedBox(height: 22),
            _SectionTitle(text: strings.text('description')),
            const SizedBox(height: 8),
            Text(
              description,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    height: 1.55,
                  ),
            ),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.statusColors.warningContainer,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.statusColors.warning),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.health_and_safety_outlined,
                    color: context.statusColors.onWarningContainer,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      strings.text('medicalInformationWarning'),
                      style: TextStyle(
                        height: 1.5,
                        color: context.statusColors.onWarningContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MedicineImage extends StatelessWidget {
  const _MedicineImage({
    required this.medicine,
    required this.updating,
    required this.onPick,
    required this.onRemove,
  });

  final MedicineCatalogItem medicine;
  final bool updating;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final BorderRadius borderRadius = BorderRadius.circular(20);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          height: 210,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            borderRadius: borderRadius,
          ),
          clipBehavior: Clip.antiAlias,
          child: MedicationImage(
            imageFile: medicine.imageFile,
            userImagePath: medicine.userImagePath,
            placeholderBuilder: (_) => const _ImagePlaceholder(),
          ),
        ),
        if (!medicine.hasReadyImage) ...<Widget>[
          const SizedBox(height: 10),
          if (updating)
            const Center(child: CircularProgressIndicator())
          else
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: onPick,
                  icon: Icon(
                    medicine.hasUserImage
                        ? Icons.change_circle_outlined
                        : Icons.add_photo_alternate_outlined,
                  ),
                  label: Text(
                    context.strings.text(
                      medicine.hasUserImage
                          ? 'changeMedicineImage'
                          : 'addMedicineImage',
                    ),
                  ),
                ),
                if (medicine.hasUserImage)
                  TextButton.icon(
                    onPressed: onRemove,
                    icon: const Icon(Icons.delete_outline),
                    label: Text(context.strings.text('removeMedicineImage')),
                  ),
              ],
            ),
          const SizedBox(height: 4),
          Text(
            context.strings.text('medicineImagePrivate'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ],
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.medication_liquid_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 10),
            Text(
              context.strings.text('noMedicineImage'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewBadge extends StatelessWidget {
  const _ReviewBadge({required this.isApproved});

  final bool isApproved;

  @override
  Widget build(BuildContext context) {
    final Color background = isApproved
        ? context.statusColors.successContainer
        : context.statusColors.warningContainer;
    final Color foreground = isApproved
        ? context.statusColors.onSuccessContainer
        : context.statusColors.onWarningContainer;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              isApproved ? Icons.verified_outlined : Icons.pending_outlined,
              size: 18,
              color: foreground,
            ),
            const SizedBox(width: 7),
            Text(
              context.strings.text(
                isApproved ? 'pharmacistReviewed' : 'pendingPharmacistReview',
              ),
              style: TextStyle(
                color: foreground,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InformationCard extends StatelessWidget {
  const _InformationCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(children: children),
      ),
    );
  }
}

class _InformationRow extends StatelessWidget {
  const _InformationRow({
    required this.icon,
    required this.label,
    required this.value,
    this.showDivider = true,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      label,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      value,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
    );
  }
}
