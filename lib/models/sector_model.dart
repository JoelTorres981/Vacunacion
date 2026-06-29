class SectorModel {
  final String id;
  final String nombre;
  final String descripcion;

  SectorModel({
    required this.id,
    required this.nombre,
    this.descripcion = '',
  });

  factory SectorModel.fromMap(Map<String, dynamic> map, String id) {
    return SectorModel(
      id: id,
      nombre: map['nombre'] ?? '',
      descripcion: map['descripcion'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nombre': nombre,
      'descripcion': descripcion,
    };
  }
}
