import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import 'package:vacunacion/core/constants.dart';
import 'package:vacunacion/core/services/database_helper.dart';
import 'package:vacunacion/core/services/firebase_service.dart';
import 'package:vacunacion/core/services/location_service.dart';
import 'package:vacunacion/models/sector_model.dart';
import 'package:vacunacion/models/user_model.dart';
import 'package:vacunacion/models/vaccination_record.dart';

class RegisterVaccinationScreen extends StatefulWidget {
  final UserModel user;
  final List<SectorModel> sectors;

  const RegisterVaccinationScreen({
    super.key,
    required this.user,
    required this.sectors,
  });

  @override
  State<RegisterVaccinationScreen> createState() => _RegisterVaccinationScreenState();
}

class _RegisterVaccinationScreenState extends State<RegisterVaccinationScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  final _formKey = GlobalKey<FormState>();

  final _ownerNameController = TextEditingController();
  final _ownerCedulaController = TextEditingController();
  final _ownerPhoneController = TextEditingController();
  final _petNameController = TextEditingController();
  final _petAgeController = TextEditingController();
  final _vaccineController = TextEditingController();
  final _observationsController = TextEditingController();
  final _petTypeSpecifyController = TextEditingController();

  String? _selectedSectorId;
  String _selectedPetType = 'perro'; // Default
  String _selectedPetSex = 'Macho'; // Default

  File? _capturedImage;
  bool _isLocating = false;
  double? _latitude;
  double? _longitude;
  
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.sectors.isNotEmpty) {
      _selectedSectorId = widget.sectors.first.id;
    }
    _fetchGPSLocation();
  }

  @override
  void dispose() {
    _ownerNameController.dispose();
    _ownerCedulaController.dispose();
    _ownerPhoneController.dispose();
    _petNameController.dispose();
    _petAgeController.dispose();
    _vaccineController.dispose();
    _observationsController.dispose();
    _petTypeSpecifyController.dispose();
    super.dispose();
  }

  Future<void> _fetchGPSLocation() async {
    setState(() {
      _isLocating = true;
      _latitude = null;
      _longitude = null;
    });

    try {
      final position = await LocationService.getCurrentLocation();
      if (position != null) {
        setState(() {
          _latitude = position.latitude;
          _longitude = position.longitude;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo obtener el GPS. Verifica que la ubicación esté activa.'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    } catch (_) {
      // Ignored
    } finally {
      setState(() => _isLocating = false);
    }
  }

  Future<void> _capturePhoto() async {
    final picker = ImagePicker();
    try {
      // Compressing and resizing image at the source to limit storage consumption
      final pickedFile = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 60, // 60% quality JPEG compression
      );

      if (pickedFile != null) {
        setState(() {
          _capturedImage = File(pickedFile.path);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al abrir la cámara: $e'), backgroundColor: AppTheme.error),
      );
    }
  }

  Future<void> _saveRecord() async {
    if (!_formKey.currentState!.validate()) return;

    if (_capturedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Es obligatorio tomar una fotografía de la mascota.'), backgroundColor: AppTheme.error),
      );
      return;
    }

    if (_latitude == null || _longitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay coordenadas GPS. Intentando obtener de nuevo...'), backgroundColor: AppTheme.error),
      );
      await _fetchGPSLocation();
      if (_latitude == null || _longitude == null) return;
    }

    setState(() => _isSaving = true);

    try {
      final sector = widget.sectors.firstWhere((s) => s.id == _selectedSectorId);
      final recordId = const Uuid().v4();

      final record = VaccinationRecord(
        id: recordId,
        ownerName: _ownerNameController.text.trim(),
        ownerCedula: _ownerCedulaController.text.trim(),
        ownerPhone: _ownerPhoneController.text.trim(),
        petType: _selectedPetType == 'otro'
            ? (_petTypeSpecifyController.text.trim().isEmpty
                ? 'Otro'
                : _petTypeSpecifyController.text.trim())
            : _selectedPetType,
        petName: _petNameController.text.trim(),
        petAge: double.parse(_petAgeController.text),
        petSex: _selectedPetSex,
        vaccineName: _vaccineController.text.trim(),
        observations: _observationsController.text.trim(),
        localPhotoPath: _capturedImage!.path,
        remotePhotoUrl: null, // Set during upload
        latitude: _latitude!,
        longitude: _longitude!,
        dateTime: DateTime.now(),
        vaccinatorId: widget.user.uid,
        vaccinatorName: widget.user.fullName,
        sectorId: sector.id,
        sectorName: sector.nombre,
        syncStatus: 'pending',
      );

      // 1. Save to local SQLite cache
      await DatabaseHelper.instance.insertVaccinationRecord(record);

      // 2. Try online upload
      try {
        // Upload photo
        final String downloadUrl = await _firebaseService.uploadPhoto(_capturedImage!.path, recordId);
        
        // Save record document to firestore
        final syncedRecord = record.copyWith(
          remotePhotoUrl: downloadUrl,
          syncStatus: 'synced',
        );
        await _firebaseService.saveVaccinationRecord(syncedRecord);

        // Update sqlite status to synced
        await DatabaseHelper.instance.updateVaccinationRecordSyncStatus(recordId, 'synced', remotePhotoUrl: downloadUrl);

        if (!mounted) return;
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Registro guardado y sincronizado con éxito.'), backgroundColor: AppTheme.accent),
        );
      } catch (cloudError) {
        // Firebase failure (most likely offline)
        if (!mounted) return;
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Guardado localmente (Offline). Se sincronizará automáticamente cuando haya internet.'),
            backgroundColor: Colors.amber,
            duration: Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al guardar: $e'), backgroundColor: AppTheme.error),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Registrar Vacunación'),
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.backgroundGradient),
        child: SafeArea(
          child: _isSaving
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text('Guardando y comprimiendo imagen...'),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20.0),
                  child: Form(
                    key: _formKey,
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Camera & Photo Preview
                      Center(
                        child: GestureDetector(
                          onTap: _capturePhoto,
                          child: Container(
                            height: 180,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceLight,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white10),
                            ),
                            child: _capturedImage != null
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: Image.file(_capturedImage!, fit: Platform.isWindows ? BoxFit.contain : BoxFit.cover),
                                  )
                                : const Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.camera_alt_outlined, size: 50, color: Colors.white60),
                                      SizedBox(height: 8),
                                      Text('Presiona para Capturar Foto (Obligatorio)', style: TextStyle(color: Colors.white54, fontSize: 13)),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // GPS Coordinate Card
                      Card(
                        color: AppTheme.surface,
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Row(
                            children: [
                              Icon(
                                _latitude != null ? Icons.gps_fixed : Icons.gps_not_fixed,
                                color: _latitude != null ? AppTheme.accent : AppTheme.error,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _isLocating
                                    ? const Text('Obteniendo ubicación GPS...', style: TextStyle(color: Colors.white60))
                                    : Text(
                                        _latitude != null
                                            ? 'Coordenadas: $_latitude, $_longitude'
                                            : 'Ubicación GPS no obtenida.',
                                        style: const TextStyle(fontSize: 13),
                                      ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.refresh, color: AppTheme.primary),
                                onPressed: _isLocating ? null : _fetchGPSLocation,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Sector dropdown
                      DropdownButtonFormField<String>(
                        value: _selectedSectorId,
                        decoration: const InputDecoration(labelText: 'Sector de Vacunación'),
                        items: widget.sectors.map((s) {
                          return DropdownMenuItem(value: s.id, child: Text(s.nombre));
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedSectorId = val);
                        },
                        validator: (v) => v == null || v.isEmpty ? 'Selecciona un sector de vacunación' : null,
                      ),
                      const SizedBox(height: 24),

                      const Text('Datos del Propietario', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                      const SizedBox(height: 12),
                      
                      TextFormField(
                        controller: _ownerNameController,
                        decoration: const InputDecoration(labelText: 'Nombres y Apellidos'),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa los nombres del propietario' : null,
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _ownerCedulaController,
                        decoration: const InputDecoration(labelText: 'Cédula de Identidad (10 dígitos)'),
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Ingresa la cédula del propietario';
                          if (!RegExp(r'^\d{10}$').hasMatch(v.trim())) {
                            return 'La cédula debe tener exactamente 10 dígitos';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _ownerPhoneController,
                        decoration: const InputDecoration(labelText: 'Teléfono de Contacto (10 dígitos)'),
                        keyboardType: TextInputType.phone,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Ingresa el teléfono del propietario';
                          if (!RegExp(r'^\d{10}$').hasMatch(v.trim())) {
                            return 'El teléfono debe tener exactamente 10 dígitos';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),

                      const Text('Datos de la Mascota', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                      const SizedBox(height: 12),

                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _selectedPetType,
                              decoration: const InputDecoration(labelText: 'Tipo de Mascota'),
                              items: const [
                                DropdownMenuItem(value: 'perro', child: Text('Perro')),
                                DropdownMenuItem(value: 'gato', child: Text('Gato')),
                                DropdownMenuItem(value: 'otro', child: Text('Otro')),
                              ],
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedPetType = val);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _selectedPetSex,
                              decoration: const InputDecoration(labelText: 'Sexo'),
                              items: const [
                                DropdownMenuItem(value: 'Macho', child: Text('Macho')),
                                DropdownMenuItem(value: 'Hembra', child: Text('Hembra')),
                              ],
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedPetSex = val);
                              },
                            ),
                          ),
                        ],
                      ),
                      if (_selectedPetType == 'otro') ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _petTypeSpecifyController,
                          decoration: const InputDecoration(labelText: 'Especifique tipo de mascota (ej. Conejo)'),
                          validator: (v) => _selectedPetType == 'otro' && (v == null || v.trim().isEmpty)
                              ? 'Ingresa la especie de la mascota'
                              : null,
                        ),
                      ],
                      const SizedBox(height: 12),

                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _petNameController,
                              decoration: const InputDecoration(labelText: 'Nombre'),
                              validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa el nombre de la mascota' : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _petAgeController,
                              decoration: const InputDecoration(labelText: 'Edad (años aprox)'),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              validator: (v) {
                                if (v == null || v.isEmpty) return 'Ingresa la edad';
                                if (double.tryParse(v) == null) return 'Ingresa un número';
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _vaccineController,
                        decoration: const InputDecoration(labelText: 'Vacuna Aplicada (ej. Antirrábica)'),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa la vacuna aplicada' : null,
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _observationsController,
                        decoration: const InputDecoration(labelText: 'Observaciones / Notas'),
                        maxLines: 3,
                      ),
                      const SizedBox(height: 32),

                      ElevatedButton(
                        onPressed: _saveRecord,
                        child: const Text('Guardar Registro'),
                      ),
                    ],
                  ),
                ),
              ),
        ),
      ),
    );
  }
}
