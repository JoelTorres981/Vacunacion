import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:vacunacion/core/constants.dart';
import 'package:vacunacion/core/services/firebase_service.dart';
import 'package:vacunacion/core/services/database_helper.dart';
import 'package:vacunacion/models/sector_model.dart';
import 'package:vacunacion/models/user_model.dart';
import 'package:vacunacion/models/vaccination_record.dart';
import 'package:vacunacion/ui/auth/login_screen.dart';

class CampaignDashboard extends StatefulWidget {
  final UserModel user;
  const CampaignDashboard({super.key, required this.user});

  @override
  State<CampaignDashboard> createState() => _CampaignDashboardState();
}

class _CampaignDashboardState extends State<CampaignDashboard> {
  int _currentIndex = 0;
  final FirebaseService _firebaseService = FirebaseService();
  
  List<SectorModel> _sectors = [];
  List<UserModel> _coordinators = [];
  List<VaccinationRecord> _records = [];
  
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      // Fetch sectors from cloud/cache
      final sectors = await _firebaseService.fetchSectors();
      
      // Fetch brigade coordinators from Firestore
      final usersSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: AppRoles.brigadeCoordinator)
          .get();
      
      final coordinators = usersSnapshot.docs
          .map((doc) => UserModel.fromMap(doc.data(), doc.id))
          .toList();

      // Fetch all records
      final querySnapshot = await FirebaseFirestore.instance.collection('vaccinations').get();
      final records = querySnapshot.docs
          .map((doc) => VaccinationRecord.fromMap(doc.data(), doc.id))
          .toList();

      // Sync local records cache
      for (var r in records) {
        await DatabaseHelper.instance.insertVaccinationRecord(r.copyWith(syncStatus: 'synced'));
      }

      setState(() {
        _sectors = sectors;
        _coordinators = coordinators;
        _records = records;
      });
    } catch (_) {
      // Offline fallback: load from sqlite
      final localSectors = await DatabaseHelper.instance.getSectors();
      final localUsers = await DatabaseHelper.instance.getUsers();
      final localRecords = await DatabaseHelper.instance.getVaccinationRecords();
      
      setState(() {
        _sectors = localSectors;
        _coordinators = localUsers.where((u) => u.role == AppRoles.brigadeCoordinator).toList();
        _records = localRecords;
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
      _buildSectorsTab(),
      _buildCoordinatorsTab(),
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
            icon: Icon(Icons.dashboard_outlined),
            activeIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.map_outlined),
            activeIcon: Icon(Icons.map),
            label: 'Sectores',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.people_outline),
            activeIcon: Icon(Icons.people),
            label: 'Coordinadores',
          ),
        ],
      ),
    );
  }

  // --- TAB 1: STATISTICS ---
  Widget _buildStatsTab() {
    int total = _records.length;
    int dogs = _records.where((r) => r.petType.toLowerCase() == 'perro').length;
    int cats = _records.where((r) => r.petType.toLowerCase() == 'gato').length;
    int pendingSync = _records.where((r) => r.syncStatus == 'pending').length;

    // Grouping by sector
    Map<String, int> sectorCounts = {};
    for (var r in _records) {
      sectorCounts[r.sectorName] = (sectorCounts[r.sectorName] ?? 0) + 1;
    }

    // Grouping by vaccinator
    Map<String, int> vaccinatorCounts = {};
    for (var r in _records) {
      vaccinatorCounts[r.vaccinatorName] = (vaccinatorCounts[r.vaccinatorName] ?? 0) + 1;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Stat Summary Cards Grid
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.4,
            children: [
              _buildStatCard('Total Vacunados', '$total', Icons.pets, AppTheme.primaryGradient),
              _buildStatCard('Perros', '$dogs', Icons.pets, const LinearGradient(colors: [Color(0xFF3B82F6), Color(0xFF60A5FA)])),
              _buildStatCard('Gatos', '$cats', Icons.pets_outlined, AppTheme.accentGradient),
              _buildStatCard('Pendiente Sinc', '$pendingSync', Icons.sync_problem, const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFFBBF24)])),
            ],
          ),
          const SizedBox(height: 24),

          // Sectors Stats Card
          Card(
            color: AppTheme.surface,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Vacunación por Sector', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                  const SizedBox(height: 12),
                  if (sectorCounts.isEmpty)
                    const Text('No hay registros de vacunación.', style: TextStyle(color: Colors.white38))
                  else
                    ...sectorCounts.entries.map((e) => _buildProgressRow(e.key, e.value, total)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Vaccinator Stats Card
          Card(
            color: AppTheme.surface,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Vacunación por Vacunador', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                  const SizedBox(height: 12),
                  if (vaccinatorCounts.isEmpty)
                    const Text('No hay registros de vacunación.', style: TextStyle(color: Colors.white38))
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: Colors.white, size: 28),
              const Icon(Icons.trending_up, color: Colors.white70, size: 18),
            ],
          ),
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
              Text('$count', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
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

  // --- TAB 2: SECTORS ---
  Widget _buildSectorsTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: ElevatedButton.icon(
            onPressed: _showCreateSectorModal,
            icon: const Icon(Icons.add),
            label: const Text('Nuevo Sector'),
          ),
        ),
        Expanded(
          child: _sectors.isEmpty
              ? const Center(child: Text('No hay sectores registrados.', style: TextStyle(color: Colors.white38)))
              : ListView.builder(
                  itemCount: _sectors.length,
                  itemBuilder: (context, index) {
                    final sector = _sectors[index];
                    return Card(
                      color: AppTheme.surfaceLight,
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: AppTheme.primary,
                          child: Icon(Icons.location_on, color: Colors.white),
                        ),
                        title: Text(sector.nombre, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(sector.descripcion, style: const TextStyle(color: Colors.white54)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: AppTheme.primary),
                              onPressed: () => _showEditSectorModal(sector),
                              tooltip: 'Editar Sector',
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: AppTheme.error),
                              onPressed: () => _handleDeleteSector(sector),
                              tooltip: 'Eliminar Sector',
                            ),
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

  void _showCreateSectorModal() {
    final nameController = TextEditingController();
    final descController = TextEditingController();
    final formKey = GlobalKey<FormState>();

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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Registrar Nuevo Sector', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Nombre del Sector / Barrio'),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa el nombre' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: descController,
                  decoration: const InputDecoration(labelText: 'Descripción / Referencias'),
                  maxLines: 2,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    try {
                      await _firebaseService.createSector(nameController.text, descController.text);
                      if (!context.mounted) return;
                      Navigator.pop(context);
                      _loadData();
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.error),
                      );
                    }
                  },
                  child: const Text('Guardar Sector'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- TAB 3: COORDINATORS ---
  Widget _buildCoordinatorsTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: ElevatedButton.icon(
            onPressed: _showCreateCoordinatorModal,
            icon: const Icon(Icons.person_add),
            label: const Text('Nuevo Coordinador de Brigada'),
          ),
        ),
        Expanded(
          child: _coordinators.isEmpty
              ? const Center(child: Text('No hay coordinadores registrados.', style: TextStyle(color: Colors.white38)))
              : ListView.builder(
                  itemCount: _coordinators.length,
                  itemBuilder: (context, index) {
                    final coord = _coordinators[index];
                    return Card(
                      color: AppTheme.surfaceLight,
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: ExpansionTile(
                          leading: const CircleAvatar(
                            backgroundColor: AppTheme.secondary,
                            child: Icon(Icons.people, color: Colors.white),
                          ),
                          title: Text(coord.fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('Cédula: ${coord.cedula} | Email: ${coord.email}', style: const TextStyle(fontSize: 12, color: Colors.white60)),
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text('Teléfono: ${coord.telefono}', style: const TextStyle(color: Colors.white70)),
                                  const SizedBox(height: 6),
                                  const Text('Sectores Asignados:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  const SizedBox(height: 4),
                                  coord.assignedSectors.isEmpty
                                      ? const Text('Ningún sector asignado.', style: TextStyle(color: AppTheme.error, fontSize: 12))
                                      : Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: coord.assignedSectors.map((sectorId) {
                                            final sec = _sectors.firstWhere((s) => s.id == sectorId, orElse: () => SectorModel(id: sectorId, nombre: 'Sector Desconocido'));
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
                                    onPressed: () => _showAssignSectorsModal(coord),
                                    icon: const Icon(Icons.edit_location_alt_outlined, size: 18),
                                    label: const Text('Asignar / Editar Sectores', style: TextStyle(fontSize: 14)),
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

  void _showCreateCoordinatorModal() {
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
                  const Text('Registrar Coordinador de Brigada', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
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
                          role: AppRoles.brigadeCoordinator,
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
                    child: const Text('Registrar Coordinador'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showAssignSectorsModal(UserModel coordinator) {
    // Keep track of checked sectors
    List<String> tempAssignedSectors = List.from(coordinator.assignedSectors);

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
                  Text('Asignar Sectores a ${coordinator.fullName}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  const Text('Selecciona los sectores que administrará este coordinador de brigada:', style: TextStyle(color: Colors.white54, fontSize: 13)),
                  const SizedBox(height: 16),
                  if (_sectors.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: Text('Registra sectores primero.')),
                    )
                  else
                    SizedBox(
                      height: 250,
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _sectors.length,
                        itemBuilder: (context, idx) {
                          final sector = _sectors[idx];
                          final isSelected = tempAssignedSectors.contains(sector.id);
                          return CheckboxListTile(
                            title: Text(sector.nombre),
                            subtitle: Text(sector.descripcion, style: const TextStyle(fontSize: 11, color: Colors.white54)),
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
                        await _firebaseService.assignSectorsToUser(coordinator.uid, tempAssignedSectors);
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

  // Check if any user (coordinator or vaccinator) is assigned to a sector
  Future<bool> _isSectorAssigned(String sectorId) async {
    try {
      final querySnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('assignedSectors', arrayContains: sectorId)
          .get();
      return querySnapshot.docs.isNotEmpty;
    } catch (_) {
      // Offline fallback: check in SQLite local database
      final localUsers = await DatabaseHelper.instance.getUsers();
      return localUsers.any((u) => u.assignedSectors.contains(sectorId));
    }
  }

  // Display modal to edit a sector
  void _showEditSectorModal(SectorModel sector) {
    final nameController = TextEditingController(text: sector.nombre);
    final descController = TextEditingController(text: sector.descripcion);
    final formKey = GlobalKey<FormState>();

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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Editar Sector', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Nombre del Sector / Barrio'),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa el nombre' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: descController,
                  decoration: const InputDecoration(labelText: 'Descripción / Referencias'),
                  maxLines: 2,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    try {
                      final updatedSector = SectorModel(
                        id: sector.id,
                        nombre: nameController.text.trim(),
                        descripcion: descController.text.trim(),
                      );
                      await _firebaseService.updateSector(updatedSector);
                      if (!context.mounted) return;
                      Navigator.pop(context);
                      _loadData();
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.error),
                      );
                    }
                  },
                  child: const Text('Actualizar Sector'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Handle deleting a sector with assignment validation checks
  Future<void> _handleDeleteSector(SectorModel sector) async {
    setState(() => _isLoading = true);
    try {
      final isAssigned = await _isSectorAssigned(sector.id);
      
      if (!mounted) return;
      setState(() => _isLoading = false);

      if (isAssigned) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('No se puede eliminar', style: TextStyle(color: AppTheme.error)),
            content: Text('El sector "${sector.nombre}" no se puede eliminar porque existen usuarios asignados a él.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Entendido'),
              ),
            ],
          ),
        );
        return;
      }

      // Confirmation dialog
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Eliminar Sector'),
          content: Text('¿Estás seguro de que deseas eliminar el sector "${sector.nombre}"? Esta acción no se puede deshacer.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: AppTheme.error),
              child: const Text('Eliminar'),
            ),
          ],
        ),
      );

      if (confirm == true) {
        setState(() => _isLoading = true);
        await _firebaseService.deleteSector(sector.id);
        _loadData();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.error),
        );
      }
    }
  }
}
