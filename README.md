# Música Libre — Android

Reproductor Flutter con diseño oscuro y verde, preparado para generar el APK en GitHub Actions.

## Incluye
- Reproduce los archivos de audio locales que Android permita consultar.
- Búsqueda de canciones por título o artista.
- Cola de reproducción, pausa y siguiente canción.
- Reproducción aleatoria.
- Emisoras de radio gratuitas por internet.
- Pestañas Mi música, Radio y Premium.
- Espacios visuales reservados para anuncios en el plan gratuito.
- Pantalla Premium pensada para una experiencia sin anuncios, letras y audiolibros licenciados.
- Panel privado del propietario protegido por PIN (PIN inicial: `246810`; cámbialo al entrar).
- Importación de archivos de audio desde el teléfono y guardado dentro de la app.
- Edición del precio mensual y anual y moneda del plan Premium.
- Edición de la descripción de Premium.
- Activar o desactivar los espacios reservados para anuncios.
- Flujo de GitHub Actions para compilar `app-release.apk`.

## Crear el APK usando solo tu Android

1. Descarga este ZIP y descomprímelo con **Mis archivos** o tu administrador de archivos.
2. Entra a [github.com](https://github.com) e inicia sesión.
3. Crea un repositorio nuevo llamado `musica-libre`. Puedes dejarlo público para facilitar el flujo.
4. En el repositorio, pulsa **Add file → Upload files**.
5. Sube TODO lo que está dentro de la carpeta `musica_libre` (no subas solamente la carpeta contenedora). Activa la opción para mostrar archivos ocultos si no ves `.github`.
6. Confirma con **Commit changes**. La carpeta `.github/workflows` y el archivo `build-apk.yml` son necesarios.
7. Abre la pestaña **Actions** del repositorio y entra en **Construir APK Android**.
8. Espera a que el proceso termine con una marca verde. Si no arranca solo, pulsa **Run workflow**.
9. Abre esa ejecución y busca **Artifacts**. Descarga `Musica-Libre-APK`.
10. Descomprime ese archivo y toca `app-release.apk` para instalarlo. Android puede pedir permiso para instalar aplicaciones desde esa fuente.

## Importante sobre funciones comerciales

El panel de propietario es local a este dispositivo; el PIN inicial es `246810`. Cámbialo inmediatamente desde el panel. Los precios mensual y anual se reflejan en la pantalla Premium, pero no cobran ni activan suscripciones reales. Los archivos que importes se copian al almacenamiento privado de la app y aparecerán en Mi música.

Esta entrega es un prototipo: **todavía no integra anuncios reales, pagos, suscripción Premium, letras completas ni catálogo de audiolibros**. La pantalla muestra cómo quedarán esos apartados. Para cobrar y distribuir esos contenidos hacen falta integrar un proveedor de pagos/anuncios y contar con las licencias correspondientes. No incluye música comercial pirateada ni acceso a catálogos de pago.

Las emisoras son streams gratuitos de terceros; su disponibilidad puede cambiar. La música local se reproduce desde archivos presentes en el teléfono.

## Compilar manualmente

Con Flutter instalado:

```bash
flutter pub get
flutter analyze
flutter build apk --release
```

APK: `build/app/outputs/flutter-apk/app-release.apk`
