import 'dart:io';

import 'package:flutter/material.dart';

import '../../l10n/app_strings.dart';

class MedicineImageEditor extends StatelessWidget {
  const MedicineImageEditor({
    required this.imagePath,
    required this.picking,
    required this.onPick,
    required this.onRemove,
    super.key,
  });

  final String? imagePath;
  final bool picking;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final String? path = imagePath;
    final bool reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          context.strings.text('medicineImageOptional'),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
          child: Container(
            key: ValueKey<String?>(path),
            height: 180,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(18),
            ),
            child: path == null
                ? Center(
                    child: Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 56,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  )
                : Image.file(
                    File(path),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Center(
                      child: Icon(Icons.broken_image_outlined, size: 56),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        if (picking)
          const Center(child: CircularProgressIndicator())
        else
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: onPick,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(
                  context.strings.text(
                    path == null
                        ? 'chooseMedicineImage'
                        : 'changeMedicineImage',
                  ),
                ),
              ),
              if (path != null)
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
    );
  }
}
