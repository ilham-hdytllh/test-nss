import 'dart:convert';

class PhotoMetadata {
  final String categoryKey;
  final String path;
  final double latitude;
  final double longitude;
  final String timestampIso;
  final String surveyorName;

  PhotoMetadata({
    required this.categoryKey,
    required this.path,
    required this.latitude,
    required this.longitude,
    required this.timestampIso,
    required this.surveyorName,
  });

  Map<String, dynamic> toJson() => {
    'categoryKey': categoryKey,
    'path': path,
    'latitude': latitude,
    'longitude': longitude,
    'timestampIso': timestampIso,
    'surveyorName': surveyorName,
  };

  factory PhotoMetadata.fromJson(Map<String, dynamic> json) => PhotoMetadata(
    categoryKey: json['categoryKey'] ?? '',
    path: json['path'] ?? '',
    latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
    longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
    timestampIso: json['timestampIso'] ?? '',
    surveyorName: json['surveyorName'] ?? 'Surveyor 01',
  );
}

class InspectionFormModel {
  String nomorPolisi;
  Map<String, PhotoMetadata> photos;
  String kondisiEksterior;
  String kondisiMesin;
  int kilometer;
  double? latitude;
  double? longitude;
  String alamat;
  bool bisaDipindahkan;
  String alasanTidakBisaDipindahkan;
  String catatanTambahan;
  String? signaturePath;
  String lastSavedAt;
  bool isSynced;

  InspectionFormModel({
    this.nomorPolisi = '',
    Map<String, PhotoMetadata>? photos,
    this.kondisiEksterior = 'Baik',
    this.kondisiMesin = 'Hidup Normal',
    this.kilometer = 0,
    this.latitude,
    this.longitude,
    this.alamat = '',
    this.bisaDipindahkan = true,
    this.alasanTidakBisaDipindahkan = '',
    this.catatanTambahan = '',
    this.signaturePath,
    String? lastSavedAt,
    this.isSynced = false,
  }) : photos = photos ?? {},
       lastSavedAt = lastSavedAt ?? DateTime.now().toIso8601String();

  Map<String, dynamic> toJson() => {
    'nomorPolisi': nomorPolisi,
    'photos': photos.map((k, v) => MapEntry(k, v.toJson())),
    'kondisiEksterior': kondisiEksterior,
    'kondisiMesin': kondisiMesin,
    'kilometer': kilometer,
    'latitude': latitude,
    'longitude': longitude,
    'alamat': alamat,
    'bisaDipindahkan': bisaDipindahkan,
    'alasanTidakBisaDipindahkan': alasanTidakBisaDipindahkan,
    'catatanTambahan': catatanTambahan,
    'signaturePath': signaturePath,
    'lastSavedAt': lastSavedAt,
    'isSynced': isSynced,
  };

  factory InspectionFormModel.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photos'] as Map<String, dynamic>? ?? {};
    final parsedPhotos = <String, PhotoMetadata>{};
    rawPhotos.forEach((key, val) {
      if (val is Map<String, dynamic>) {
        parsedPhotos[key] = PhotoMetadata.fromJson(val);
      }
    });

    return InspectionFormModel(
      nomorPolisi: json['nomorPolisi'] ?? '',
      photos: parsedPhotos,
      kondisiEksterior: json['kondisiEksterior'] ?? 'Baik',
      kondisiMesin: json['kondisiMesin'] ?? 'Hidup Normal',
      kilometer: json['kilometer'] ?? 0,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      alamat: json['alamat'] ?? '',
      bisaDipindahkan: json['bisaDipindahkan'] ?? true,
      alasanTidakBisaDipindahkan: json['alasanTidakBisaDipindahkan'] ?? '',
      catatanTambahan: json['catatanTambahan'] ?? '',
      signaturePath: json['signaturePath'],
      lastSavedAt: json['lastSavedAt'],
      isSynced: json['isSynced'] ?? false,
    );
  }

  String toJsonString() => jsonEncode(toJson());

  factory InspectionFormModel.fromJsonString(String source) =>
      InspectionFormModel.fromJson(jsonDecode(source));
}
