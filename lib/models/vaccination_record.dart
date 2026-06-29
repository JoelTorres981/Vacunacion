class VaccinationRecord {
  final String id;
  
  // Owner info
  final String ownerName;
  final String ownerCedula;
  final String ownerPhone;
  
  // Pet info
  final String petType; // 'perro' or 'gato'
  final String petName;
  final double petAge; // approximate age in years
  final String petSex; // 'Macho' or 'Hembra'
  final String vaccineName;
  final String observations;
  
  // Photos & Media
  final String? localPhotoPath;
  final String? remotePhotoUrl;
  
  // GPS & Metadata
  final double latitude;
  final double longitude;
  final DateTime dateTime;
  
  // System metadata
  final String vaccinatorId;
  final String vaccinatorName;
  final String sectorId;
  final String sectorName;
  final String syncStatus; // 'pending' or 'synced'

  VaccinationRecord({
    required this.id,
    required this.ownerName,
    required this.ownerCedula,
    required this.ownerPhone,
    required this.petType,
    required this.petName,
    required this.petAge,
    required this.petSex,
    required this.vaccineName,
    this.observations = '',
    this.localPhotoPath,
    this.remotePhotoUrl,
    required this.latitude,
    required this.longitude,
    required this.dateTime,
    required this.vaccinatorId,
    required this.vaccinatorName,
    required this.sectorId,
    required this.sectorName,
    this.syncStatus = 'pending',
  });

  factory VaccinationRecord.fromMap(Map<String, dynamic> map, String id) {
    return VaccinationRecord(
      id: id,
      ownerName: map['ownerName'] ?? '',
      ownerCedula: map['ownerCedula'] ?? '',
      ownerPhone: map['ownerPhone'] ?? '',
      petType: map['petType'] ?? '',
      petName: map['petName'] ?? '',
      petAge: (map['petAge'] as num?)?.toDouble() ?? 0.0,
      petSex: map['petSex'] ?? '',
      vaccineName: map['vaccineName'] ?? '',
      observations: map['observations'] ?? '',
      localPhotoPath: map['localPhotoPath'],
      remotePhotoUrl: map['remotePhotoUrl'],
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      dateTime: map['dateTime'] != null 
          ? DateTime.parse(map['dateTime']) 
          : DateTime.now(),
      vaccinatorId: map['vaccinatorId'] ?? '',
      vaccinatorName: map['vaccinatorName'] ?? '',
      sectorId: map['sectorId'] ?? '',
      sectorName: map['sectorName'] ?? '',
      syncStatus: map['syncStatus'] ?? 'pending',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'ownerName': ownerName,
      'ownerCedula': ownerCedula,
      'ownerPhone': ownerPhone,
      'petType': petType,
      'petName': petName,
      'petAge': petAge,
      'petSex': petSex,
      'vaccineName': vaccineName,
      'observations': observations,
      'localPhotoPath': localPhotoPath,
      'remotePhotoUrl': remotePhotoUrl,
      'latitude': latitude,
      'longitude': longitude,
      'dateTime': dateTime.toIso8601String(),
      'vaccinatorId': vaccinatorId,
      'vaccinatorName': vaccinatorName,
      'sectorId': sectorId,
      'sectorName': sectorName,
      'syncStatus': syncStatus,
    };
  }

  VaccinationRecord copyWith({
    String? localPhotoPath,
    String? remotePhotoUrl,
    String? syncStatus,
    String? ownerName,
    String? ownerCedula,
    String? ownerPhone,
    String? petType,
    String? petName,
    double? petAge,
    String? petSex,
    String? vaccineName,
    String? observations,
    double? latitude,
    double? longitude,
    String? sectorId,
    String? sectorName,
  }) {
    return VaccinationRecord(
      id: id,
      ownerName: ownerName ?? this.ownerName,
      ownerCedula: ownerCedula ?? this.ownerCedula,
      ownerPhone: ownerPhone ?? this.ownerPhone,
      petType: petType ?? this.petType,
      petName: petName ?? this.petName,
      petAge: petAge ?? this.petAge,
      petSex: petSex ?? this.petSex,
      vaccineName: vaccineName ?? this.vaccineName,
      observations: observations ?? this.observations,
      localPhotoPath: localPhotoPath ?? this.localPhotoPath,
      remotePhotoUrl: remotePhotoUrl ?? this.remotePhotoUrl,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      dateTime: dateTime,
      vaccinatorId: vaccinatorId,
      vaccinatorName: vaccinatorName,
      sectorId: sectorId ?? this.sectorId,
      sectorName: sectorName ?? this.sectorName,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }
}
