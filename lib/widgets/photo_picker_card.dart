import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/inspection_model.dart';
import '../services/offline_storage_service.dart';

class PhotoPickerCard extends StatefulWidget {
  final String title;
  final String categoryKey;
  final PhotoMetadata? initialData;
  final String surveyorName;
  final Function(PhotoMetadata metadata) onPhotoCaptured;
  final Function() onPhotoRemoved;

  const PhotoPickerCard({
    super.key,
    required this.title,
    required this.categoryKey,
    this.initialData,
    required this.surveyorName,
    required this.onPhotoCaptured,
    required this.onPhotoRemoved,
  });

  @override
  State<PhotoPickerCard> createState() => _PhotoPickerCardState();
}

class _PhotoPickerCardState extends State<PhotoPickerCard> {
  PhotoMetadata? _metadata;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _metadata = widget.initialData;
  }

  @override
  void didUpdateWidget(covariant PhotoPickerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialData != oldWidget.initialData) {
      _metadata = widget.initialData;
    }
  }

  Future<void> _takePhotoFromCamera() async {
    setState(() => _isLoading = true);

    try {
      final picker = ImagePicker();
      final XFile? photo = await picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );

      if (photo == null) {
        setState(() => _isLoading = false);
        return;
      }

      final processedMeta = await OfflineStorageService.processAndSavePhoto(
        originalPath: photo.path,
        categoryKey: widget.categoryKey,
        latitude: 0,
        longitude: 0,
        surveyorName: widget.surveyorName,
      );

      setState(() {
        _metadata = processedMeta;
        _isLoading = false;
      });

      widget.onPhotoCaptured(processedMeta);
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengambil foto: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _removePhoto() {
    setState(() {
      _metadata = null;
    });
    widget.onPhotoRemoved();
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = _metadata != null && File(_metadata!.path).existsSync();

    return Container(
      width: 145,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasPhoto ? Colors.green.shade400 : Colors.blueGrey.shade200,
          width: hasPhoto ? 1.8 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header title
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
            decoration: BoxDecoration(
              color: hasPhoto ? Colors.green.shade50 : Colors.grey.shade100,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(11),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: hasPhoto
                          ? Colors.green.shade900
                          : Colors.blueGrey.shade800,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(
                  hasPhoto ? Icons.check_circle : Icons.camera_alt,
                  size: 14,
                  color: hasPhoto ? Colors.green : Colors.grey,
                ),
              ],
            ),
          ),

          // Content body
          Expanded(
            child: _isLoading
                ? const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : hasPhoto
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        child: Image.file(
                          File(_metadata!.path),
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: InkWell(
                          onTap: _removePhoto,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 4,
                        left: 4,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          color: Colors.black.withValues(alpha: 0.7),
                          child: Text(
                            '${_metadata!.latitude.toStringAsFixed(4)}, ${_metadata!.longitude.toStringAsFixed(4)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                          ),
                        ),
                      ),
                    ],
                  )
                : InkWell(
                    onTap: _takePhotoFromCamera,
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(11),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_a_photo,
                          color: Colors.indigo.shade400,
                          size: 28,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Ambil Kamera',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.indigo,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          '(Wajib)',
                          style: TextStyle(
                            fontSize: 9,
                            color: Colors.redAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
