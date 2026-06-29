class UserModel {
  final String uid;
  final String cedula;
  final String nombres;
  final String apellidos;
  final String telefono;
  final String email;
  final String role;
  final List<String> assignedSectors;
  final bool mustChangePassword;
  final String createdBy;

  UserModel({
    required this.uid,
    required this.cedula,
    required this.nombres,
    required this.apellidos,
    required this.telefono,
    required this.email,
    required this.role,
    this.assignedSectors = const [],
    this.mustChangePassword = true,
    required this.createdBy,
  });

  String get fullName => '$nombres $apellidos';

  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    return UserModel(
      uid: id,
      cedula: map['cedula'] ?? '',
      nombres: map['nombres'] ?? '',
      apellidos: map['apellidos'] ?? '',
      telefono: map['telefono'] ?? '',
      email: map['email'] ?? '',
      role: map['role'] ?? '',
      assignedSectors: List<String>.from(map['assignedSectors'] ?? []),
      mustChangePassword: map['mustChangePassword'] ?? true,
      createdBy: map['createdBy'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'cedula': cedula,
      'nombres': nombres,
      'apellidos': apellidos,
      'telefono': telefono,
      'email': email,
      'role': role,
      'assignedSectors': assignedSectors,
      'mustChangePassword': mustChangePassword,
      'createdBy': createdBy,
    };
  }
}
