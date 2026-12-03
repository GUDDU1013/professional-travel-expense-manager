import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/premium_widgets.dart';

Future<void> showReceiptManagerSheet(
  BuildContext context, {
  required String ownerType,
  required String ownerId,
  required String title,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => ReceiptManagerSheet(
      ownerType: ownerType,
      ownerId: ownerId,
      title: title,
    ),
  );
}

class ReceiptManagerSheet extends ConsumerStatefulWidget {
  const ReceiptManagerSheet({
    super.key,
    required this.ownerType,
    required this.ownerId,
    required this.title,
  });

  final String ownerType;
  final String ownerId;
  final String title;

  @override
  ConsumerState<ReceiptManagerSheet> createState() =>
      _ReceiptManagerSheetState();
}

class _ReceiptManagerSheetState extends ConsumerState<ReceiptManagerSheet> {
  bool _busy = false;

  Future<String> _copyToReceiptsDir(String sourcePath) async {
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(appDir.path, 'receipts'));
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    final ext = p.extension(sourcePath).isNotEmpty
        ? p.extension(sourcePath)
        : '.dat';
    final dest = p.join(
      dir.path,
      'receipt_${DateTime.now().millisecondsSinceEpoch}$ext',
    );
    await File(sourcePath).copy(dest);
    return dest;
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1800,
        imageQuality: 85,
      );
      if (picked == null) return;

      final savedPath = await _copyToReceiptsDir(picked.path);
      final ocrParser = ref.read(ocrReceiptParserProvider);
      String? ocrJson;
      if (ocrParser.isAvailable) {
        final parsed = await ocrParser.parseImage(savedPath);
        if (parsed != null && parsed.rawText != null) {
          ocrJson = parsed.rawText;
        }
      }

      await ref.read(appDatabaseProvider).addAttachment(
            ownerType: widget.ownerType,
            ownerId: widget.ownerId,
            filePath: savedPath,
            fileType: 'image',
            ocrExtractedJson: ocrJson,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not attach image: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickPdf() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      final path = result?.files.single.path;
      if (path == null) return;

      final savedPath = await _copyToReceiptsDir(path);
      await ref.read(appDatabaseProvider).addAttachment(
            ownerType: widget.ownerType,
            ownerId: widget.ownerId,
            filePath: savedPath,
            fileType: 'pdf',
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not attach PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openImagePreview(Attachment att) {
    final file = File(att.filePath);
    if (!file.existsSync()) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                child: Image.file(file),
              ),
            ),
            Positioned(
              top: 16,
              right: 16,
              child: IconButton.filled(
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final attachmentsAsync = ref.watch(
      ownerAttachmentsProvider(
        (ownerType: widget.ownerType, ownerId: widget.ownerId),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Receipts & Bills',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            widget.title,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _busy ? null : () => _pickImage(ImageSource.camera),
                icon: const Icon(Icons.camera_alt_rounded, size: 18),
                label: const Text('Camera'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _pickImage(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_rounded, size: 18),
                label: const Text('Gallery'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _pickPdf,
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                label: const Text('PDF Bill'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Flexible(
            child: attachmentsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (items) {
                if (items.isEmpty) {
                  return const PremiumEmptyState(
                    icon: Icons.receipt_rounded,
                    title: 'No Receipts Attached',
                    subtitle:
                        'Capture a bill photo or upload a PDF ticket/invoice. Stored offline & OCR-ready.',
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final att = items[index];
                    final isPdf = att.fileType == 'pdf';
                    return PremiumCard(
                      padding: const EdgeInsets.all(10),
                      onTap: isPdf
                          ? () => Share.shareXFiles([XFile(att.filePath)])
                          : () => _openImagePreview(att),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: AppColors.royalBlue.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: isPdf
                                ? const Icon(
                                    Icons.picture_as_pdf_rounded,
                                    color: AppColors.expenseCoral,
                                  )
                                : Image.file(
                                    File(att.filePath),
                                    width: 48,
                                    height: 48,
                                    cacheWidth: 160,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const Icon(
                                      Icons.broken_image_rounded,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isPdf ? 'PDF Receipt' : 'Receipt Image',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  AppFormatters.formatDateTime(att.createdAt),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Share',
                            onPressed: () async {
                              if (await File(att.filePath).exists()) {
                                await Share.shareXFiles([XFile(att.filePath)]);
                              } else if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Receipt file not found on device'),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.share_rounded, size: 19),
                          ),
                          IconButton(
                            tooltip: 'Delete',
                            onPressed: () => ref
                                .read(appDatabaseProvider)
                                .deleteAttachment(att.id),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: AppColors.expenseCoral,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
