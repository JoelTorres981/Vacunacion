# Sistema de Gestión de Vacunación de Mascotas 🐾

Este es un proyecto de Flutter desarrollado para el registro, control y seguimiento de campañas de vacunación de mascotas, con un esquema de permisos basado en roles, soporte para el trabajo sin conexión (Offline-First) y sincronización en la nube con Firebase.

---

## 📲 Descarga de la Aplicación

Puedes descargar el archivo APK ejecutable para instalarlo directamente en tu dispositivo Android:

👉 **[Descargar vacunacion.apk](./APK/vacunacion.apk)**

---

## 🛠️ Tecnologías y Arquitectura

*   **Framework**: [Flutter](https://flutter.dev/)
*   **Base de Datos Local**: [SQLite (sqflite)](https://pub.dev/packages/sqflite) para almacenamiento persistente y caché de registros en el dispositivo.
*   **Servidor Cloud**: [Firebase](https://firebase.google.com/)
    *   **Authentication**: Control de inicio de sesión de usuarios y cambio de contraseña obligatorio en el primer acceso.
    *   **Cloud Firestore**: Base de datos de documentos en tiempo real para almacenar usuarios, sectores y registros de vacunación.
    *   **Firebase Storage**: Almacenamiento de fotografías comprimidas de las mascotas.
*   **Geolocalización**: [Geolocator](https://pub.dev/packages/geolocator) para capturar automáticamente las coordenadas GPS del vacunador.
*   **Compresión de Imagen**: [Image Picker](https://pub.dev/packages/image_picker) con límites de resolución (`800x800`) y compresión JPEG al `60%` para reducir el consumo de almacenamiento en Firebase.
*   **Sincronización en Segundo Plano**: [Connectivity Plus](https://pub.dev/packages/connectivity_plus) para detectar automáticamente el estado de la red y sincronizar datos encolados en SQLite hacia Firestore cuando se recupera la conexión.

---

## 👥 Roles del Sistema

1.  **Coordinador de Campaña**:
    *   Crear, editar y eliminar sectores/barrios.
    *   Registrar Coordinadores de Brigada.
    *   Asignar sectores a Coordinadores de Brigada.
    *   Visualizar estadísticas y dashboards globales.
2.  **Coordinador de Brigada**:
    *   Ver sectores asignados a su brigada.
    *   Registrar Vacunadores.
    *   Asignar/reasignar sectores a sus Vacunadores.
    *   Visualizar estadísticas de su sector.
    *   Corregir registros de vacunación ingresados por sus brigadistas.
3.  **Vacunador**:
    *   Ver sectores asignados a su cuenta.
    *   Registrar vacunaciones (cédula del dueño, teléfono, tipo de mascota, sexo, vacuna, observaciones, fotografía obligatoria y geolocalización automática).
    *   Editar sus propios registros locales.

---

## ⚙️ Configuración Inicial de Firebase

Dado que el archivo `.gitignore` excluye las credenciales por seguridad, se debe configurar Firebase:

**Registrar la aplicación**:
Asegúrate de estar logueado en Firebase CLI (`firebase login`) y ejecutar:
```bash
firebase configure
```
Esto generará el archivo `lib/firebase_options.dart`.


---

## 🔑 Coordinador de Campaña

El primer usuario (Coordinador de Campaña) debe crearse manualmente en la consola de Firebase para poder iniciar sesión.

Una vez logueado se puede registrar a los coordinadores de brigada usando la contraseña por defecto `Ecuador2026`. Al iniciar sesión por primera vez con esa clave, el sistema obligará a cambiarla de forma segura en la interfaz.

---

## 🚀 Comandos

### Ejecutar en Desarrollo
```bash
flutter run
```

### Generar APK (Release)
```bash
flutter build apk --release
```
El archivo ejecutable se guardará en:
`build/app/outputs/flutter-apk/app-release.apk`

## Credenciales de sistema
- Email: coordinador@campana.com
- Contraseña: Ecuador2026

