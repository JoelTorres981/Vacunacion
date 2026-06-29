import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:vacunacion/core/services/database_helper.dart';
import 'package:vacunacion/models/user_model.dart';
import 'package:vacunacion/models/sector_model.dart';
import 'package:vacunacion/models/vaccination_record.dart';

class FirebaseService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // Translates Firebase exception codes into user-friendly Spanish messages
  static String getReadableError(dynamic e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return 'El correo electrónico ingresado no tiene un formato válido.';
        case 'user-disabled':
          return 'Esta cuenta de usuario ha sido desactivada por el administrador.';
        case 'user-not-found':
          return 'No se encontró ningún usuario con este correo electrónico.';
        case 'wrong-password':
          return 'La contraseña ingresada es incorrecta.';
        case 'email-already-in-use':
          return 'El correo electrónico ya está registrado por otro usuario.';
        case 'weak-password':
          return 'La contraseña elegida es muy débil. Debe tener al menos 6 caracteres.';
        case 'invalid-credential':
          return 'El correo o la contraseña son incorrectos.';
        case 'network-request-failed':
          return 'Error de conexión. Verifica tu acceso a internet.';
        case 'too-many-requests':
          return 'Has realizado demasiados intentos fallidos. Inténtalo más tarde.';
        default:
          return e.message ?? 'Error de autenticación en el servidor.';
      }
    }
    
    if (e is FirebaseException) {
      switch (e.code) {
        case 'permission-denied':
          return 'No tienes permisos suficientes para realizar esta acción.';
        case 'unavailable':
          return 'El servidor de Firebase no se encuentra disponible. Se guardará localmente.';
        default:
          return e.message ?? 'Ocurrió un error en el servidor de base de datos.';
      }
    }

    return e.toString().replaceAll('Exception:', '').trim();
  }

  // Stream of auth state changes
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  // Sign in
  Future<UserModel> signIn(String email, String password) async {
    final UserCredential credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password.trim(),
    );

    if (credential.user == null) {
      throw Exception('Usuario no encontrado');
    }

    // Fetch user details from Firestore
    final doc = await _firestore.collection('users').doc(credential.user!.uid).get();
    if (!doc.exists) {
      throw Exception('Los datos de perfil de usuario no existen en la base de datos.');
    }

    final user = UserModel.fromMap(doc.data()!, doc.id);
    
    // Save/cache user locally
    await DatabaseHelper.instance.insertUser(user);

    return user;
  }

  // Sign out
  Future<void> signOut() async {
    await _auth.signOut();
  }

  // Reset password (recovery email)
  Future<void> sendPasswordReset(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  // Change password and update force-change flag
  Future<void> changePassword(String newPassword) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No hay una sesión activa');

    // Update password in Auth
    await user.updatePassword(newPassword);

    // Update mustChangePassword flag in Firestore
    await _firestore.collection('users').doc(user.uid).update({
      'mustChangePassword': false,
    });

    // Update local cache
    final localUser = await DatabaseHelper.instance.getUser(user.uid);
    if (localUser != null) {
      final updatedUser = UserModel(
        uid: localUser.uid,
        cedula: localUser.cedula,
        nombres: localUser.nombres,
        apellidos: localUser.apellidos,
        telefono: localUser.telefono,
        email: localUser.email,
        role: localUser.role,
        assignedSectors: localUser.assignedSectors,
        mustChangePassword: false,
        createdBy: localUser.createdBy,
      );
      await DatabaseHelper.instance.insertUser(updatedUser);
    }
  }

  // Get user profile
  Future<UserModel?> getUserProfile(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists) {
        final user = UserModel.fromMap(doc.data()!, doc.id);
        await DatabaseHelper.instance.insertUser(user);
        return user;
      }
    } catch (_) {
      // Fallback to local db if offline
      return await DatabaseHelper.instance.getUser(uid);
    }
    return await DatabaseHelper.instance.getUser(uid);
  }

  // Create Sub-User (Brigade Coordinator or Vaccinator) without signing out coordinator
  Future<UserModel> createSubUser({
    required String email,
    required String password,
    required String cedula,
    required String nombres,
    required String apellidos,
    required String telefono,
    required String role,
    List<String> assignedSectors = const [],
    required String createdById,
  }) async {
    // 1. Initialize secondary app to register user in Auth without signing out current user
    final String appName = 'SecondaryApp_${DateTime.now().millisecondsSinceEpoch}';
    FirebaseApp secondaryApp = await Firebase.initializeApp(
      name: appName,
      options: Firebase.app().options,
    );

    try {
      FirebaseAuth secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      UserCredential userCredential = await secondaryAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );

      final String newUid = userCredential.user!.uid;

      // 2. Create the user document in Firestore (using main app instance)
      final newUser = UserModel(
        uid: newUid,
        cedula: cedula,
        nombres: nombres,
        apellidos: apellidos,
        telefono: telefono,
        email: email.trim(),
        role: role,
        assignedSectors: assignedSectors,
        mustChangePassword: true,
        createdBy: createdById,
      );

      await _firestore.collection('users').doc(newUid).set(newUser.toMap());

      // Cache locally
      await DatabaseHelper.instance.insertUser(newUser);

      return newUser;
    } finally {
      await secondaryApp.delete();
    }
  }

  // Assign sectors to coordinator or vaccinator
  Future<void> assignSectorsToUser(String targetUid, List<String> sectorIds) async {
    await _firestore.collection('users').doc(targetUid).update({
      'assignedSectors': sectorIds,
    });

    // Update local cache
    final localUser = await DatabaseHelper.instance.getUser(targetUid);
    if (localUser != null) {
      final updatedUser = UserModel(
        uid: localUser.uid,
        cedula: localUser.cedula,
        nombres: localUser.nombres,
        apellidos: localUser.apellidos,
        telefono: localUser.telefono,
        email: localUser.email,
        role: localUser.role,
        assignedSectors: sectorIds,
        mustChangePassword: localUser.mustChangePassword,
        createdBy: localUser.createdBy,
      );
      await DatabaseHelper.instance.insertUser(updatedUser);
    }
  }

  // Create sector
  Future<SectorModel> createSector(String nombre, String descripcion) async {
    final docRef = _firestore.collection('sectors').doc();
    final sector = SectorModel(id: docRef.id, nombre: nombre, descripcion: descripcion);

    await docRef.set(sector.toMap());
    await DatabaseHelper.instance.insertSector(sector);

    return sector;
  }

  // Update sector and update sectorName in all matching vaccination records (Firestore & SQLite)
  Future<void> updateSector(SectorModel sector) async {
    await _firestore.collection('sectors').doc(sector.id).set(sector.toMap());
    await DatabaseHelper.instance.insertSector(sector);

    try {
      final recordsQuery = await _firestore
          .collection('vaccinations')
          .where('sectorId', isEqualTo: sector.id)
          .get();
          
      if (recordsQuery.docs.isNotEmpty) {
        final batch = _firestore.batch();
        for (var doc in recordsQuery.docs) {
          batch.update(doc.reference, {'sectorName': sector.nombre});
        }
        await batch.commit();
      }
    } catch (_) {
      // Ignore if offline
    }

    try {
      final db = await DatabaseHelper.instance.database;
      await db.update(
        'vaccination_records',
        {'sectorName': sector.nombre},
        where: 'sectorId = ?',
        whereArgs: [sector.id],
      );
    } catch (_) {
      // Ignore database errors
    }
  }

  // Delete sector
  Future<void> deleteSector(String id) async {
    await _firestore.collection('sectors').doc(id).delete();
    await DatabaseHelper.instance.deleteSector(id);
  }

  // Fetch all sectors from Firestore and cache locally
  Future<List<SectorModel>> fetchSectors() async {
    try {
      final querySnapshot = await _firestore.collection('sectors').get();
      final List<SectorModel> sectors = [];
      
      // Clear local sectors first to keep in sync
      await DatabaseHelper.instance.clearSectors();

      for (var doc in querySnapshot.docs) {
        final sector = SectorModel.fromMap(doc.data(), doc.id);
        await DatabaseHelper.instance.insertSector(sector);
        sectors.add(sector);
      }
      
      return sectors;
    } catch (_) {
      // Offline fallback
      return await DatabaseHelper.instance.getSectors();
    }
  }

  // Upload image to Firebase Storage
  Future<String> uploadPhoto(String localPath, String recordId) async {
    final file = File(localPath);
    if (!await file.exists()) {
      throw Exception('La foto local no existe en la ruta especificada.');
    }

    final ref = _storage.ref().child('photos').child('$recordId.jpg');
    final uploadTask = await ref.putFile(
      file,
      SettableMetadata(contentType: 'image/jpeg'),
    );

    return await uploadTask.ref.getDownloadURL();
  }

  // Delete image from Firebase Storage
  Future<void> deletePhoto(String recordId) async {
    try {
      final ref = _storage.ref().child('photos').child('$recordId.jpg');
      await ref.delete();
    } catch (_) {
      // Ignore if not found or errors (e.g. offline)
    }
  }

  // Save/Upload vaccination record
  Future<void> saveVaccinationRecord(VaccinationRecord record) async {
    await _firestore.collection('vaccinations').doc(record.id).set(record.toMap());
  }

  // Update vaccination record
  Future<void> updateVaccinationRecord(VaccinationRecord record) async {
    await _firestore.collection('vaccinations').doc(record.id).update(record.toMap());
  }

  // Delete vaccination record
  Future<void> deleteVaccinationRecord(String id) async {
    await _firestore.collection('vaccinations').doc(id).delete();
  }

  // Fetch all vaccination records from Firestore for local sync
  Future<List<VaccinationRecord>> fetchAllVaccinationRecords() async {
    final querySnapshot = await _firestore.collection('vaccinations').get();
    final List<VaccinationRecord> records = [];
    
    for (var doc in querySnapshot.docs) {
      final record = VaccinationRecord.fromMap(doc.data(), doc.id);
      await DatabaseHelper.instance.insertVaccinationRecord(
        record.copyWith(syncStatus: 'synced'),
      );
      records.add(record);
    }
    return records;
  }
}
