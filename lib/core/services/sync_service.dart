import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:vacunacion/core/services/database_helper.dart';
import 'package:vacunacion/core/services/firebase_service.dart';
import 'package:vacunacion/models/user_model.dart';
import 'package:vacunacion/models/vaccination_record.dart';

class SyncService {
  static final SyncService instance = SyncService._init();
  final FirebaseService _firebaseService = FirebaseService();
  final Connectivity _connectivity = Connectivity();
  
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isSyncing = false;

  SyncService._init();

  bool get isSyncing => _isSyncing;

  // Initialize background listeners
  void initialize() {
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((results) {
      if (results.any((result) => result != ConnectivityResult.none)) {
        // Network restored, attempt synchronization
        syncPendingRecords();
        syncMetadataFromCloud();
      }
    });
  }

  void dispose() {
    _connectivitySubscription?.cancel();
  }

  // Check if internet connection is available
  Future<bool> hasInternetConnection() async {
    final results = await _connectivity.checkConnectivity();
    return results.any((result) => result != ConnectivityResult.none);
  }

  // Upload all pending SQLite records to Firebase
  Future<void> syncPendingRecords() async {
    if (_isSyncing) return;
    
    final hasNet = await hasInternetConnection();
    if (!hasNet) return;

    _isSyncing = true;

    try {
      final pendingRecords = await DatabaseHelper.instance.getPendingSyncRecords();

      for (var record in pendingRecords) {
        try {
          String? remoteUrl = record.remotePhotoUrl;

          // 1. Upload photo if it hasn't been uploaded yet
          if (record.localPhotoPath != null && (remoteUrl == null || remoteUrl.isEmpty)) {
            remoteUrl = await _firebaseService.uploadPhoto(
              record.localPhotoPath!,
              record.id,
            );
          }

          // 2. Save record to Firestore with remote photo url
          final syncedRecord = record.copyWith(
            remotePhotoUrl: remoteUrl,
            syncStatus: 'synced',
          );
          
          await _firebaseService.saveVaccinationRecord(syncedRecord);

          // 3. Mark as synced in local SQLite
          await DatabaseHelper.instance.updateVaccinationRecordSyncStatus(
            record.id,
            'synced',
            remotePhotoUrl: remoteUrl,
          );
        } catch (e) {
          // Log and continue to next record
          print('Error syncing record ${record.id}: $e');
        }
      }
    } finally {
      _isSyncing = false;
    }
  }

  // Fetch metadata from Cloud (Sectors, Users, Vaccinations) and sync to local DB cache
  Future<void> syncMetadataFromCloud() async {
    final hasNet = await hasInternetConnection();
    if (!hasNet) return;

    try {
      // 1. Sync Sectors
      await _firebaseService.fetchSectors();

      // 2. Sync Users
      final userSnapshot = await FirebaseFirestore.instance.collection('users').get();
      for (var doc in userSnapshot.docs) {
        final user = UserModel.fromMap(doc.data(), doc.id);
        await DatabaseHelper.instance.insertUser(user);
      }

      // 3. Sync Vaccination records (only download if not present or newer)
      final vaccinationSnapshot = await FirebaseFirestore.instance.collection('vaccinations').get();
      for (var doc in vaccinationSnapshot.docs) {
        final cloudRecord = doc.data();
        final localRecordId = doc.id;
        
        // Save to SQLite
        final vaccRecord = VaccinationRecord.fromMap(cloudRecord, localRecordId);
        // Save to SQLite
        await DatabaseHelper.instance.insertVaccinationRecord(
          vaccRecord.copyWith(syncStatus: 'synced'),
        );
      }
    } catch (e) {
      print('Error syncing cloud metadata: $e');
    }
  }
}
