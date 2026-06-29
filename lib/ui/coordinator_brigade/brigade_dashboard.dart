import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:vacunacion/core/constants.dart';
import 'package:vacunacion/core/services/firebase_service.dart';
import 'package:vacunacion/core/services/database_helper.dart';
import 'package:vacunacion/models/sector_model.dart';
import 'package:vacunacion/models/user_model.dart';
import 'package:vacunacion/models/vaccination_record.dart';
import 'package:vacunacion/ui/auth/login_screen.dart';

class BrigadeDashboard extends StatefulWidget {
  final UserModel user;
  const BrigadeDashboard({super.key, required this.user});

  @override
  State<BrigadeDashboard> createState() => _BrigadeDashboardState();
}

class _BrigadeDashboardState extends State<BrigadeDashboard> {
  int _currentIndex = 0;
  final FirebaseService _firebaseService = FirebaseService();

  List<SectorModel> _mySectors = [];
  List<UserModel> _myVaccinators = [];
  List<VaccinationRecord> _sectorRecords = [];

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      // 1. Fetch sectors
      final sectors = await _firebaseService.fetchSectors();
      
      // Filter sectors assigned to this coordinator
      final mySectors = sectors.where((s) => widget.user.assignedSectors.contains(s.id)).toList();

      // 2. Fetch vaccinators created by this coordinator
      final usersSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: AppRoles.vaccinator)
          .where('createdBy', isEqualTo: widget.user.uid)
          .get();

      final myVaccinators = usersSnapshot.docs
          .map((doc) => UserModel.fromMap(doc.data(), doc.id))
          .toList();

      // 3. Fetch vaccination records belonging to my sectors
      final querySnapshot = await FirebaseFirestore.instance.collection('vaccinations').get();
      final allRecords = querySnapshot.docs
          .map((doc) => VaccinationRecord.fromMap(doc.data(), doc.id))
          .toList();

      final sectorRecords = allRecords.where((r) => widget.user.assignedSectors.contains(r.sectorId)).toList();

      setState(() {
        _mySectors = mySectors;
        _myVaccinators = myVaccinators;
        _sectorRecords = sectorRecords;
      });
    } catch (_) {
      // Offline fallback: load from sqlite
      final localSectors = await DatabaseHelper.instance.getSectors();
      final mySectors = localSectors.where((s) => widget.user.assignedSectors.contains(s.id)).toList();
      
      final localUsers = await DatabaseHelper.instance.getUsers();
      final myVaccinators = localUsers
          .where((u) => u.role == AppRoles.vaccinator && u.createdBy == widget.user.uid)
          .toList();

      final localRecords = await DatabaseHelper.instance.getVaccinationRecords();
      final sectorRecords = localRecords.where((r) => widget.user.assignedSectors.contains(r.sectorId)).toList();

      setState(() {
        _mySectors = mySectors;
        _myVaccinators = myVaccinators;
        _sectorRecords = sectorRecords;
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

  @override
  Widget build(BuildContext context) {
    final List<Widget> children = [
      _buildStatsTab(),
      _buildVaccinatorsTab(),
      _buildRecordsCorrectionTab(),
    ];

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
              : children[_currentIndex],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        backgroundColor: AppTheme.surface,
        selectedItemColor: AppTheme.primary,
        unselectedItemColor: Colors.white38,
        onTap: (index) => setState(() => _currentIndex = index),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.analytics_outlined),
            activeIcon: Icon(Icons.analytics),
            label: 'Mi Sector',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment_ind_outlined),
            activeIcon: Icon(Icons.assignment_ind),
            label: 'Vacunadores',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.edit_note_outlined),
            activeIcon: Icon(Icons.edit_note),
            label: 'Correcciones',
          ),
        ],
      ),
    );
  }

  // --- TAB 1: STATISTICS ---
  Widget _buildStatsTab() {
    int total = _sectorRecords.length;
    int dogs = _sectorRecords.where((r) => r.petType.toLowerCase() == 'perro').length;
    int cats = _sectorRecords.where((r) => r.petType.toLowerCase() == 'gato').length;
    int pendingSync = _sectorRecords.where((r) => r.syncStatus == 'pending').length;

    // Grouping by sector
    Map<String, int> sectorCounts = {};
    for (var r in _sectorRecords) {
      sectorCounts[r.sectorName] = (sectorCounts[r.sectorName] ?? 0) + 1;
    }

    // Grouping by vaccinator
    Map<String, int> vaccinatorCounts = {};
    for (var r in _sectorRecords) {
      vaccinatorCounts[r.vaccinatorName] = (vaccinatorCounts[r.vaccinatorName] ?? 0) + 1;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header info
          const Text('Mis Sectores Asignados:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          _mySectors.isEmpty
              ? const Text('Sin sectores asignados por el Coordinador de Campaña.', style: TextStyle(color: AppTheme.error, fontSize: 13))
              : Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: _mySectors.map((s) => Chip(
                    label: Text(s.nombre),
                    backgroundColor: AppTheme.primary.withOpacity(0.15),
                    side: BorderSide.none,
                  )).toList(),
                ),
          const SizedBox(height: 20),

          // Stat Summary Cards Grid
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.4,
            children: [
              _buildStatCard('Total Sector', '$total', Icons.pets, AppTheme.primaryGradient),
              _buildStatCard('Perros', '$dogs', Icons.pets, const LinearGradient(colors: [Color(0xFF3B82F6), Color(0xFF60A5FA)])),
              _buildStatCard('Gatos', '$cats', Icons.pets_outlined, AppTheme.accentGradient),
              _buildStatCard('Pendiente Sinc', '$pendingSync', Icons.sync_problem, const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFFBBF24)])),
            ],
          ),
          const SizedBox(height: 24),

          // Sector breakdown
          Card(
            color: AppTheme.surface,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Vacunación por Sector', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  if (sectorCounts.isEmpty)
                    const Text('No hay registros en tus sectores.', style: TextStyle(color: Colors.white38))
                  else
                    ...sectorCounts.entries.map((e) => _buildProgressRow(e.key, e.value, total)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Vaccinator breakdown
          Card(
            color: AppTheme.surface,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Vacunación por Vacunador', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  if (vaccinatorCounts.isEmpty)
                    const Text('No hay registros de vacunadores.', style: TextStyle(color: Colors.white38))
                  else
                    ...vaccinatorCounts.entries.map((e) => _buildProgressRow(e.key, e.value, total)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String count, IconData icon, Gradient gradient) {
    return Container(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [AppTheme.softShadow],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: Colors.white, size: 28),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(count, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
              Text(title, style: const TextStyle(fontSize: 12, color: Colors.white70)),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildProgressRow(String label, int count, int total) {
    double progress = total > 0 ? count / total : 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(color: Colors.white70, fontSize: 14)),
              Text('$count', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.white10,
              valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primary),
            ),
          ),
        ],
      ),
    );
  }

  // --- TAB 2: VACCINATORS ---
  Widget _buildVaccinatorsTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: ElevatedButton.icon(
            onPressed: _mySectors.isEmpty ? null : _showCreateVaccinatorModal,
            icon: const Icon(Icons.person_add),
            label: const Text('Nuevo Vacunador'),
          ),
        ),
        Expanded(
          child: _myVaccinators.isEmpty
              ? const Center(child: Text('No hay vacunadores registrados bajo tu cargo.', style: TextStyle(color: Colors.white38)))
              : ListView.builder(
                  itemCount: _myVaccinators.length,
                  itemBuilder: (context, index) {
                    final vacc = _myVaccinators[index];
                    return Card(
                      color: AppTheme.surfaceLight,
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: ExpansionTile(
                          leading: const CircleAvatar(
                            backgroundColor: AppTheme.accent,
                            child: Icon(Icons.assignment_ind, color: Colors.white),
                          ),
                          title: Text(vacc.fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('Cédula: ${vacc.cedula} | Email: ${vacc.email}', style: const TextStyle(fontSize: 12, color: Colors.white60)),
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text('Teléfono: ${vacc.telefono}', style: const TextStyle(color: Colors.white70)),
                                  const SizedBox(height: 6),
                                  const Text('Sectores Asignados:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  const SizedBox(height: 4),
                                  vacc.assignedSectors.isEmpty
                                      ? const Text('Ningún sector asignado.', style: TextStyle(color: AppTheme.error, fontSize: 12))
                                      : Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: vacc.assignedSectors.map((sectorId) {
                                            final sec = _mySectors.firstWhere((s) => s.id == sectorId, orElse: () => SectorModel(id: sectorId, nombre: 'Sector Desconocido'));
                                            return Chip(
                                              label: Text(sec.nombre, style: const TextStyle(fontSize: 11)),
                                              backgroundColor: AppTheme.primary.withOpacity(0.15),
                                              side: BorderSide.none,
                                            );
                                          }).toList(),
                                        ),
                                  const SizedBox(height: 12),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(backgroundColor: AppTheme.surface),
                                    onPressed: () => _showAssignSectorsToVaccinatorModal(vacc),
                                    icon: const Icon(Icons.edit_location_alt_outlined, size: 18),
                                    label: const Text('Asignar / Reasignar Sector', style: TextStyle(fontSize: 14)),
                                  ),
                                ],
                              ),
                            )
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showCreateVaccinatorModal() {
    final formKey = GlobalKey<FormState>();
    final emailController = TextEditingController();
    final cedulaController = TextEditingController();
    final nombresController = TextEditingController();
    final apellidosController = TextEditingController();
    final phoneController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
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
                  const Text('Registrar Vacunador', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: cedulaController,
                    decoration: const InputDecoration(labelText: 'Cédula / ID (10 dígitos)'),
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Ingresa la cédula';
                      if (!RegExp(r'^\d{10}$').hasMatch(v.trim())) return 'La cédula debe tener exactamente 10 dígitos';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nombresController,
                    decoration: const InputDecoration(labelText: 'Nombres'),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa los nombres' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: apellidosController,
                    decoration: const InputDecoration(labelText: 'Apellidos'),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa los apellidos' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: phoneController,
                    decoration: const InputDecoration(labelText: 'Teléfono (10 dígitos)'),
                    keyboardType: TextInputType.phone,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Ingresa el teléfono';
                      if (!RegExp(r'^\d{10}$').hasMatch(v.trim())) return 'El teléfono debe tener exactamente 10 dígitos';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: emailController,
                    decoration: const InputDecoration(labelText: 'Correo Electrónico'),
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Ingresa el correo';
                      if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(v.trim())) return 'Correo inválido';
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      
                      setState(() => _isLoading = true);
                      Navigator.pop(context);

                      try {
                        await _firebaseService.createSubUser(
                          email: emailController.text.trim(),
                          password: AppConstants.defaultPassword,
                          cedula: cedulaController.text.trim(),
                          nombres: nombresController.text.trim(),
                          apellidos: apellidosController.text.trim(),
                          telefono: phoneController.text.trim(),
                          role: AppRoles.vaccinator,
                          createdById: widget.user.uid,
                        );
                        _loadData();
                      } catch (e) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.error),
                        );
                        setState(() => _isLoading = false);
                      }
                    },
                    child: const Text('Registrar Vacunador'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showAssignSectorsToVaccinatorModal(UserModel vaccinator) {
    // Keep track of checked sectors
    List<String> tempAssignedSectors = List.from(vaccinator.assignedSectors);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Asignar Sectores a ${vaccinator.fullName}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  const Text('Solo puedes asignar sectores que tienes asignados bajo tu brigada:', style: TextStyle(color: Colors.white54, fontSize: 13)),
                  const SizedBox(height: 16),
                  if (_mySectors.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: Text('No tienes sectores asignados.')),
                    )
                  else
                    SizedBox(
                      height: 250,
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _mySectors.length,
                        itemBuilder: (context, idx) {
                          final sector = _mySectors[idx];
                          final isSelected = tempAssignedSectors.contains(sector.id);
                          return CheckboxListTile(
                            title: Text(sector.nombre),
                            value: isSelected,
                            activeColor: AppTheme.primary,
                            onChanged: (val) {
                              setModalState(() {
                                if (val == true) {
                                  tempAssignedSectors.add(sector.id);
                                } else {
                                  tempAssignedSectors.remove(sector.id);
                                }
                              });
                            },
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () async {
                      try {
                        await _firebaseService.assignSectorsToUser(vaccinator.uid, tempAssignedSectors);
                        if (!context.mounted) return;
                        Navigator.pop(context);
                        _loadData();
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.error),
                        );
                      }
                    },
                    child: const Text('Guardar Asignaciones'),
                  ),
                ],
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

  // --- TAB 3: RECORDS CORRECTION ---
  Widget _buildRecordsCorrectionTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.all(16.0),
          child: Text(
            'Registros de Vacunación en tus Sectores:',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(
          child: _sectorRecords.isEmpty
              ? const Center(child: Text('No hay registros de vacunación en tus sectores.', style: TextStyle(color: Colors.white38)))
              : ListView.builder(
                  itemCount: _sectorRecords.length,
                  itemBuilder: (context, index) {
                    final record = _sectorRecords[index];
                    return Card(
                      color: AppTheme.surfaceLight,
                      child: ListTile(
                        leading: _buildRecordLeadingPhoto(record),
                        title: Text('${record.petName} (${record.petType})', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          'Propietario: ${record.ownerName}\nVacuna: ${record.vaccineName} | Sector: ${record.sectorName}',
                          style: const TextStyle(fontSize: 12, color: Colors.white60),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.edit, color: AppTheme.primary),
                          onPressed: () => _showEditRecordDialog(record),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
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
                      const Text('Corregir Registro de Vacunación', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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

                            // Update in Firebase Firestore if online
                            await _firebaseService.updateVaccinationRecord(updated);
                            await DatabaseHelper.instance.updateVaccinationRecordSyncStatus(updated.id, 'synced');

                            if (!context.mounted) return;
                            Navigator.pop(context);
                            _loadData();
                          } catch (e) {
                            // Offline or database error - fallback to offline update
                            if (!context.mounted) return;
                            Navigator.pop(context);
                            _loadData();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Guardado localmente. Se sincronizará al recuperar conexión.'),
                                backgroundColor: Colors.amber,
                              ),
                            );
                          }
                        },
                        child: const Text('Guardar Corrección'),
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
}
