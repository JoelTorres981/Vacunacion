import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:vacunacion/core/constants.dart';
import 'package:vacunacion/core/services/firebase_service.dart';
import 'package:vacunacion/core/services/database_helper.dart';
import 'package:vacunacion/core/services/sync_service.dart';
import 'package:vacunacion/models/sector_model.dart';
import 'package:vacunacion/models/user_model.dart';
import 'package:vacunacion/models/vaccination_record.dart';
import 'package:vacunacion/ui/auth/login_screen.dart';
import 'package:vacunacion/ui/vaccinator/register_vaccination_screen.dart';

class VaccinatorDashboard extends StatefulWidget {
  final UserModel user;
  const VaccinatorDashboard({super.key, required this.user});

  @override
  State<VaccinatorDashboard> createState() => _VaccinatorDashboardState();
}

class _VaccinatorDashboardState extends State<VaccinatorDashboard> {
  final FirebaseService _firebaseService = FirebaseService();
  
  List<SectorModel> _mySectors = [];
  List<VaccinationRecord> _myRecords = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadData();
    // Start background sync manager
    SyncService.instance.initialize();
  }

  @override
  void dispose() {
    SyncService.instance.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      // 1. Fetch sectors
      final sectors = await _firebaseService.fetchSectors();
      final mySectors = sectors.where((s) => widget.user.assignedSectors.contains(s.id)).toList();

      // 2. Fetch my records from Firestore
      final querySnapshot = await FirebaseFirestore.instance
          .collection('vaccinations')
          .where('vaccinatorId', isEqualTo: widget.user.uid)
          .get();

      final records = querySnapshot.docs
          .map((doc) => VaccinationRecord.fromMap(doc.data(), doc.id))
          .toList();

      // Sync local DB cache
      for (var r in records) {
        await DatabaseHelper.instance.insertVaccinationRecord(r.copyWith(syncStatus: 'synced'));
      }

      // Add any pending local-only records that haven't synced yet
      final localRecords = await DatabaseHelper.instance.getVaccinationRecords();
      final pendingRecords = localRecords.where((r) => r.syncStatus == 'pending' && r.vaccinatorId == widget.user.uid);
      
      // Combine and filter duplicates (prefer local pending ones)
      final Set<String> pendingIds = pendingRecords.map((r) => r.id).toSet();
      final combinedRecords = [
        ...pendingRecords,
        ...records.where((r) => !pendingIds.contains(r.id)),
      ]..sort((a, b) => b.dateTime.compareTo(a.dateTime));

      setState(() {
        _mySectors = mySectors;
        _myRecords = combinedRecords;
      });
    } catch (_) {
      // Offline fallback: load from sqlite
      final localSectors = await DatabaseHelper.instance.getSectors();
      final mySectors = localSectors.where((s) => widget.user.assignedSectors.contains(s.id)).toList();

      final localRecords = await DatabaseHelper.instance.getVaccinationRecords();
      final myRecords = localRecords.where((r) => r.vaccinatorId == widget.user.uid).toList()
        ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

      setState(() {
        _mySectors = mySectors;
        _myRecords = myRecords;
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _logout() async {
    await _firebaseService.signOut();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  void _showEditRecordDialog(VaccinationRecord record) {
    final formKey = GlobalKey<FormState>();
    final ownerNameController = TextEditingController(text: record.ownerName);
    final ownerCedulaController = TextEditingController(text: record.ownerCedula);
    final ownerPhoneController = TextEditingController(text: record.ownerPhone);
    final petNameController = TextEditingController(text: record.petName);
    final petAgeController = TextEditingController(text: record.petAge.toString());
    final vaccineController = TextEditingController(text: record.vaccineName);
    final obsController = TextEditingController(text: record.observations);

    String petType = record.petType;
    String petSex = record.petSex;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                top: 24,
                left: 24,
                right: 24,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Editar Registro Propio', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: ownerNameController,
                        decoration: const InputDecoration(labelText: 'Nombre del Propietario'),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Requerido' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: ownerCedulaController,
                        decoration: const InputDecoration(labelText: 'Cédula del Propietario'),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Requerido' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: ownerPhoneController,
                        decoration: const InputDecoration(labelText: 'Teléfono del Propietario'),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: petType,
                              decoration: const InputDecoration(labelText: 'Tipo de Mascota'),
                              items: const [
                                DropdownMenuItem(value: 'perro', child: Text('Perro')),
                                DropdownMenuItem(value: 'gato', child: Text('Gato')),
                              ],
                              onChanged: (val) {
                                if (val != null) setModalState(() => petType = val);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: petSex,
                              decoration: const InputDecoration(labelText: 'Sexo'),
                              items: const [
                                DropdownMenuItem(value: 'Macho', child: Text('Macho')),
                                DropdownMenuItem(value: 'Hembra', child: Text('Hembra')),
                              ],
                              onChanged: (val) {
                                if (val != null) setModalState(() => petSex = val);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: petNameController,
                              decoration: const InputDecoration(labelText: 'Nombre Mascota'),
                              validator: (v) => v == null || v.trim().isEmpty ? 'Requerido' : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: petAgeController,
                              decoration: const InputDecoration(labelText: 'Edad aprox (años)'),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              validator: (v) {
                                if (v == null || v.isEmpty) return 'Requerido';
                                if (double.tryParse(v) == null) return 'Inválido';
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: vaccineController,
                        decoration: const InputDecoration(labelText: 'Vacuna Aplicada'),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Requerido' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: obsController,
                        decoration: const InputDecoration(labelText: 'Observaciones'),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;

                          final updated = record.copyWith(
                            ownerName: ownerNameController.text.trim(),
                            ownerCedula: ownerCedulaController.text.trim(),
                            ownerPhone: ownerPhoneController.text.trim(),
                            petType: petType,
                            petSex: petSex,
                            petName: petNameController.text.trim(),
                            petAge: double.parse(petAgeController.text),
                            vaccineName: vaccineController.text.trim(),
                            observations: obsController.text.trim(),
                            syncStatus: 'pending', // Queue it for sync
                          );

                          try {
                            // Update locally
                            await DatabaseHelper.instance.updateVaccinationRecord(updated);

                            // Try online update
                            await _firebaseService.updateVaccinationRecord(updated);
                            await DatabaseHelper.instance.updateVaccinationRecordSyncStatus(updated.id, 'synced');

                            if (!context.mounted) return;
                            Navigator.pop(context);
                            _loadData();
                          } catch (_) {
                            // Offline fallback
                            if (!context.mounted) return;
                            Navigator.pop(context);
                            _loadData();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Guardado localmente. Se sincronizará en segundo plano.'),
                                backgroundColor: Colors.amber,
                              ),
                            );
                          }
                        },
                        child: const Text('Guardar Cambios'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildRecordLeadingPhoto(VaccinationRecord record) {
    Widget? imageWidget;

    if (record.localPhotoPath != null) {
      final file = File(record.localPhotoPath!);
      if (file.existsSync()) {
        imageWidget = Image.file(file, fit: BoxFit.cover);
      }
    }

    if (imageWidget == null && record.remotePhotoUrl != null && record.remotePhotoUrl!.isNotEmpty) {
      imageWidget = Image.network(
        record.remotePhotoUrl!,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const Icon(Icons.pets, color: Colors.white60),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          );
        },
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 50,
        height: 50,
        color: AppTheme.surfaceLight,
        child: imageWidget ?? Icon(
          record.petType == 'perro' ? Icons.pets : Icons.pets_outlined,
          color: Colors.white60,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppRoles.getRoleName(widget.user.role)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _loadData,
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: AppTheme.error),
            onPressed: _logout,
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.backgroundGradient),
        child: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                  // Assigned Sectors horizontal chips
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Mis Sectores Asignados:', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        _mySectors.isEmpty
                            ? const Text('Sin sectores asignados. Consulta a tu Coordinador de Brigada.', style: TextStyle(color: AppTheme.error, fontSize: 13))
                            : Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: _mySectors.map((s) => Chip(
                                  label: Text(s.nombre),
                                  backgroundColor: AppTheme.primary.withOpacity(0.15),
                                  side: BorderSide.none,
                                )).toList(),
                              ),
                      ],
                    ),
                  ),

                  // Header of records list
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.0),
                    child: Text('Mis Registros de Vacunación:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 8),

                  Expanded(
                    child: _myRecords.isEmpty
                        ? const Center(child: Text('No has registrado ninguna vacunación aún.', style: TextStyle(color: Colors.white38)))
                        : ListView.builder(
                            itemCount: _myRecords.length,
                            itemBuilder: (context, index) {
                              final record = _myRecords[index];
                              final isSynced = record.syncStatus == 'synced';
                              return Card(
                                color: AppTheme.surfaceLight,
                                child: ListTile(
                                  leading: _buildRecordLeadingPhoto(record),
                                  title: Text('${record.petName} (${record.petType})', style: const TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: Text(
                                    'Propietario: ${record.ownerName}\nVacuna: ${record.vaccineName} | Sector: ${record.sectorName}',
                                    style: const TextStyle(fontSize: 12, color: Colors.white60),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        isSynced ? Icons.cloud_done : Icons.cloud_queue,
                                        color: isSynced ? AppTheme.accent : Colors.amber,
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.edit, color: AppTheme.primary),
                                        onPressed: () => _showEditRecordDialog(record),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
        ),
      ),
      floatingActionButton: _mySectors.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () async {
                final result = await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => RegisterVaccinationScreen(
                      user: widget.user,
                      sectors: _mySectors,
                    ),
                  ),
                );
                if (result == true) {
                  _loadData();
                }
              },
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_a_photo),
              label: const Text('Registrar Vacunación'),
            ),
    );
  }
}
