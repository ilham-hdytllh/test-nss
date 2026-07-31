import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/inspection_model.dart';
import '../services/offline_storage_service.dart';
import '../widgets/photo_picker_card.dart';

class InspeksiKendaraanPage extends StatefulWidget {
  const InspeksiKendaraanPage({super.key});

  @override
  State<InspeksiKendaraanPage> createState() => _InspeksiKendaraanPageState();
}

class _InspeksiKendaraanPageState extends State<InspeksiKendaraanPage> {
  final _formKey = GlobalKey<FormState>();

  late InspectionFormModel _model;
  final OfflineStorageService _storageService = OfflineStorageService();

  final TextEditingController _noPolisiController = TextEditingController();
  final TextEditingController _kilometerController = TextEditingController();
  final TextEditingController _alamatController = TextEditingController();
  final TextEditingController _alasanController = TextEditingController();
  final TextEditingController _catatanController = TextEditingController();

  bool _isAutosaving = false;
  bool _isLoadingLocation = false;
  bool _isSubmitting = false;
  int _pendingOfflineCount = 0;
  final String _surveyorName = "Joko Surveyor (ID: SRV-1111)";

  final RegExp _platRegex = RegExp(
    r'^[A-Z]{1,2}\s[1-9][0-9]{0,3}\s[A-Z]{1,3}$',
  );

  @override
  void initState() {
    super.initState();
    _model = InspectionFormModel();
    _initControllers();
    _loadDraftAndOfflineCount();
  }

  void _initControllers() {
    _noPolisiController.addListener(() {
      _model.nomorPolisi = _noPolisiController.text.toUpperCase();
      _triggerAutosave();
    });
    _kilometerController.addListener(() {
      _model.kilometer = int.tryParse(_kilometerController.text) ?? 0;
      _triggerAutosave();
    });
    _alamatController.addListener(() {
      _model.alamat = _alamatController.text;
      _triggerAutosave();
    });
    _alasanController.addListener(() {
      _model.alasanTidakBisaDipindahkan = _alasanController.text;
      _triggerAutosave();
    });
    _catatanController.addListener(() {
      _model.catatanTambahan = _catatanController.text;
      _triggerAutosave();
    });
  }

  Future<void> _loadDraftAndOfflineCount() async {
    final draft = await OfflineStorageService.loadDraft();
    final offlineCount = await OfflineStorageService.getPendingQueueCount();

    if (draft != null) {
      setState(() {
        _model = draft;
        _noPolisiController.text = draft.nomorPolisi;
        _kilometerController.text = draft.kilometer > 0
            ? draft.kilometer.toString()
            : '';
        _alamatController.text = draft.alamat;
        _alasanController.text = draft.alasanTidakBisaDipindahkan;
        _catatanController.text = draft.catatanTambahan;
      });
    }

    setState(() {
      _pendingOfflineCount = offlineCount;
    });

    if (_model.latitude == null || _model.longitude == null) {
      _fetchLocation();
    }
  }

  void _triggerAutosave() {
    _storageService.scheduleAutosave(
      _model,
      onSaveStarted: () {
        if (mounted) setState(() => _isAutosaving = true);
      },
      onSaveCompleted: () {
        if (mounted) setState(() => _isAutosaving = false);
      },
    );
  }

  Future<void> _fetchLocation() async {
    setState(() => _isLoadingLocation = true);
    setState(() {
      _isLoadingLocation = false;
      _model.latitude = 0;
      _model.longitude = 0;
    });
    _triggerAutosave();
  }

  Future<void> _syncOfflineQueue() async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Memulai sinkronisasi data offline...')),
    );
    int synced = await OfflineStorageService.syncOfflineQueue();
    final remaining = await OfflineStorageService.getPendingQueueCount();
    setState(() {
      _pendingOfflineCount = remaining;
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Berhasil menyinkronkan $synced formulir terpending.'),
        ),
      );
    }
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) {
      _showSnackbar('Silakan lengkapi semua isian formulir yang bertanda *');
      return;
    }

    final requiredPhotoKeys = [
      'depan',
      'belakang',
      'kiri',
      'kanan',
      'speedometer',
    ];
    final missingPhotos = requiredPhotoKeys
        .where((k) => !_model.photos.containsKey(k))
        .toList();

    if (missingPhotos.isNotEmpty) {
      _showSnackbar(
        'Semua 5 foto (Depan, Belakang, Kiri, Kanan, Speedometer) WAJIB diambil!',
      );
      return;
    }

    if (_model.kilometer <= 0) {
      _showSnackbar('Kilometer saat ini harus lebih besar dari 0!');
      return;
    }

    if (!_model.bisaDipindahkan &&
        _model.alasanTidakBisaDipindahkan.trim().length < 30) {
      _showSnackbar(
        'Alasan kendaraan tidak bisa dipindahkan wajib diisi minimal 30 karakter!',
      );
      return;
    }

    if (_model.signaturePath == null || _model.signaturePath!.isEmpty) {
      _showSnackbar('Tanda tangan digital debitur WAJIB diisi dan dikunci!');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      bool online = await OfflineStorageService.isOnline();

      if (online) {
        await Future.delayed(const Duration(seconds: 2));
        await OfflineStorageService.clearDraft();
        if (mounted) {
          _showSuccessDialog('Formulir Inspeksi Berhasil Terkirim ke Server!');
        }
      } else {
        await OfflineStorageService.enqueueOfflineSubmission(_model);
        await OfflineStorageService.clearDraft();
        final count = await OfflineStorageService.getPendingQueueCount();
        setState(() => _pendingOfflineCount = count);

        if (mounted) {
          _showSuccessDialog(
            'Koneksi Internet Offline. Data formulir & foto berhasil tersimpan secara LOKAL dan siap dikirim otomatis saat online.',
          );
        }
      }

      _resetForm();
    } catch (e) {
      _showSnackbar('Gagal mengirim data: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _resetForm() {
    setState(() {
      _model = InspectionFormModel();
      _noPolisiController.clear();
      _kilometerController.clear();
      _alamatController.clear();
      _alasanController.clear();
      _catatanController.clear();
    });
  }

  void _showSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showSuccessDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Column(
          children: [
            Icon(Icons.check_circle_outline, color: Colors.green, size: 54),
            SizedBox(height: 8),
            Text(
              'Inspeksi Selesai',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(message, textAlign: TextAlign.center),
        actions: [
          Center(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK', style: TextStyle(color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFA6AFB8),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Form Inspeksi Kendaraan',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Text(
              _surveyorName,
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
        elevation: 2,
        actions: [
          // Autosave status indicator
          Center(
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _isAutosaving
                    ? Colors.orange.shade800
                    : Colors.green.shade800,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    _isAutosaving ? Icons.sync : Icons.cloud_done,
                    size: 12,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _isAutosaving ? 'Saving...' : 'Autosaved',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_pendingOfflineCount > 0)
            IconButton(
              icon: Badge(
                label: Text('$_pendingOfflineCount'),
                child: const Icon(Icons.cloud_upload_outlined),
              ),
              tooltip: 'Sync Data Offline',
              onPressed: _syncOfflineQueue,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildLocationHeaderCard(),

              const SizedBox(height: 16),

              _buildSectionCard(
                title: 'Data Identitas Kendaraan',
                icon: Icons.directions_car,
                children: [
                  // Nomor Polisi
                  TextFormField(
                    controller: _noPolisiController,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        RegExp(r'[A-Za-z0-9\s]'),
                      ),
                      LengthLimitingTextInputFormatter(11),
                    ],
                    decoration: InputDecoration(
                      labelText: 'Nomor Polisi *',
                      hintText: 'Contoh: B 1234 ABC',
                      prefixIcon: const Icon(Icons.pin),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Nomor Polisi wajib diisi';
                      }
                      if (!_platRegex.hasMatch(value.trim().toUpperCase())) {
                        return 'Format plat nomor tidak valid! (Contoh: B 1234 ABC)';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Kilometer
                  TextFormField(
                    controller: _kilometerController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Kilometer Saat Ini (Odometer) *',
                      hintText: 'Masukkan angka kilometer',
                      prefixIcon: const Icon(Icons.speed),
                      suffixText: 'KM',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Kilometer wajib diisi';
                      }
                      final km = int.tryParse(value);
                      if (km == null || km <= 0) {
                        return 'Kilometer tidak boleh 0 atau negatif';
                      }
                      return null;
                    },
                  ),
                ],
              ),

              const SizedBox(height: 16),

              _buildSectionCard(
                title: 'Dokumentasi Foto Kendaraan (Wajib Kamera)',
                subtitle: 'Pastikan foto terang dan tidak buram',
                icon: Icons.camera_alt,
                children: [
                  SizedBox(
                    height: 160,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        PhotoPickerCard(
                          title: 'Foto Depan',
                          categoryKey: 'depan',
                          initialData: _model.photos['depan'],
                          surveyorName: _surveyorName,
                          onPhotoCaptured: (meta) {
                            setState(() => _model.photos['depan'] = meta);
                            _triggerAutosave();
                          },
                          onPhotoRemoved: () {
                            setState(() => _model.photos.remove('depan'));
                            _triggerAutosave();
                          },
                        ),
                        PhotoPickerCard(
                          title: 'Foto Belakang',
                          categoryKey: 'belakang',
                          initialData: _model.photos['belakang'],
                          surveyorName: _surveyorName,
                          onPhotoCaptured: (meta) {
                            setState(() => _model.photos['belakang'] = meta);
                            _triggerAutosave();
                          },
                          onPhotoRemoved: () {
                            setState(() => _model.photos.remove('belakang'));
                            _triggerAutosave();
                          },
                        ),
                        PhotoPickerCard(
                          title: 'Foto Kiri',
                          categoryKey: 'kiri',
                          initialData: _model.photos['kiri'],
                          surveyorName: _surveyorName,
                          onPhotoCaptured: (meta) {
                            setState(() => _model.photos['kiri'] = meta);
                            _triggerAutosave();
                          },
                          onPhotoRemoved: () {
                            setState(() => _model.photos.remove('kiri'));
                            _triggerAutosave();
                          },
                        ),
                        PhotoPickerCard(
                          title: 'Foto Kanan',
                          categoryKey: 'kanan',
                          initialData: _model.photos['kanan'],
                          surveyorName: _surveyorName,
                          onPhotoCaptured: (meta) {
                            setState(() => _model.photos['kanan'] = meta);
                            _triggerAutosave();
                          },
                          onPhotoRemoved: () {
                            setState(() => _model.photos.remove('kanan'));
                            _triggerAutosave();
                          },
                        ),
                        PhotoPickerCard(
                          title: 'Foto Speedometer',
                          categoryKey: 'speedometer',
                          initialData: _model.photos['speedometer'],
                          surveyorName: _surveyorName,
                          onPhotoCaptured: (meta) {
                            setState(() => _model.photos['speedometer'] = meta);
                            _triggerAutosave();
                          },
                          onPhotoRemoved: () {
                            setState(() => _model.photos.remove('speedometer'));
                            _triggerAutosave();
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Progres Foto: ${_model.photos.length}/5 Terkumpul',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _model.photos.length == 5
                          ? Colors.green.shade800
                          : Colors.red.shade700,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              _buildSectionCard(
                title: 'Kondisi Kendaraan & Fisik',
                icon: Icons.car_repair,
                children: [
                  // Kondisi Eksterior
                  const Text(
                    'Kondisi Eksterior *',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: ['Baik', 'Lecet Ringan', 'Rusak', 'Sangat Rusak']
                        .map((option) {
                          final selected = _model.kondisiEksterior == option;
                          return ChoiceChip(
                            label: Text(option),
                            selected: selected,
                            selectedColor: Colors.indigo.shade100,
                            labelStyle: TextStyle(
                              color: selected
                                  ? Colors.indigo.shade900
                                  : Colors.black87,
                              fontWeight: selected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                            onSelected: (val) {
                              if (val) {
                                setState(
                                  () => _model.kondisiEksterior = option,
                                );
                                _triggerAutosave();
                              }
                            },
                          );
                        })
                        .toList(),
                  ),

                  const SizedBox(height: 14),

                  // Kondisi Mesin
                  const Text(
                    'Kondisi Mesin *',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: ['Hidup Normal', 'Hidup Tidak Normal', 'Mati']
                        .map((option) {
                          final selected = _model.kondisiMesin == option;
                          return ChoiceChip(
                            label: Text(option),
                            selected: selected,
                            selectedColor: Colors.teal.shade100,
                            labelStyle: TextStyle(
                              color: selected
                                  ? Colors.teal.shade900
                                  : Colors.black87,
                              fontWeight: selected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                            onSelected: (val) {
                              if (val) {
                                setState(() => _model.kondisiMesin = option);
                                _triggerAutosave();
                              }
                            },
                          );
                        })
                        .toList(),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              _buildSectionCard(
                title: 'Status Mobilitas & Alamat',
                icon: Icons.map,
                children: [
                  TextFormField(
                    controller: _alamatController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Keterangan Alamat Kendaraan Ditemukan *',
                      hintText: 'Jalan, RT/RW, Patokan lokasi debitur',
                      prefixIcon: const Icon(Icons.home),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Keterangan alamat wajib diisi';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 14),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Kendaraan Bisa Dipindahkan? *',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      Switch(
                        value: _model.bisaDipindahkan,
                        activeColor: Colors.green,
                        onChanged: (val) {
                          setState(() {
                            _model.bisaDipindahkan = val;
                          });
                          _triggerAutosave();
                        },
                      ),
                    ],
                  ),

                  if (!_model.bisaDipindahkan) ...[
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _alasanController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText:
                            'Alasan Tidak Bisa Dipindahkan * (Min 30 Karakter)',
                        hintText:
                            'Jelaskan secara detail kendala fisik/hukum (min. 30 karakter)',
                        prefixIcon: const Icon(Icons.warning_amber),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        filled: true,
                        fillColor: Colors.red.shade50,
                      ),
                      validator: (value) {
                        if (!_model.bisaDipindahkan) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Alasan wajib diisi jika kendaraan tidak bisa dipindahkan!';
                          }
                          if (value.trim().length < 30) {
                            return 'Alasan minimal 30 karakter! (Saat ini: ${value.trim().length} karakter)';
                          }
                        }
                        return null;
                      },
                    ),
                  ],

                  const SizedBox(height: 14),

                  TextFormField(
                    controller: _catatanController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Catatan Tambahan (Opsional)',
                      hintText: 'Keterangan tambahan dari surveyor',
                      prefixIcon: const Icon(Icons.note),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _isSubmitting ? null : _submitForm,
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.send_rounded, color: Colors.white),
                  label: Text(
                    _isSubmitting
                        ? 'Mengirim Data...'
                        : 'SUBMIT INSPEKSI KENDARAAN',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo.shade900,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 3,
                  ),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLocationHeaderCard() {
    final hasLoc = _model.latitude != null && _model.longitude != null;
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: Colors.indigo.shade50,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            Icon(Icons.location_on, color: Colors.indigo.shade800, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Koordinat GPS Otomatis',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Colors.indigo.shade900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  if (_isLoadingLocation)
                    const Text(
                      'Mengambil lokasi GPS...',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    )
                  else if (hasLoc)
                    Text(
                      'Lat: ${_model.latitude!.toStringAsFixed(6)}, Long: ${_model.longitude!.toStringAsFixed(6)}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else
                    const Text(
                      'GPS belum didapatkan',
                      style: TextStyle(fontSize: 11, color: Colors.red),
                    ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.my_location),
              onPressed: _fetchLocation,
              tooltip: 'Perbarui Lokasi GPS',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    String? subtitle,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.indigo.shade800, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,

                      color: Colors.indigo.shade900,
                    ),
                  ),
                ),
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
            const Divider(height: 18),
            ...children,
          ],
        ),
      ),
    );
  }
}
