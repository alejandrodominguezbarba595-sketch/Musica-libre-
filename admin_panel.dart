import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _adminGreen = Color(0xFF1ED760);

class AdminPanel extends StatefulWidget {
  const AdminPanel({super.key, required this.onTracksChanged});
  final Future<void> Function() onTracksChanged;

  @override
  State<AdminPanel> createState() => _AdminPanelState();
}

class _AdminPanelState extends State<AdminPanel> {
  final _priceController = TextEditingController();
  final _annualPriceController = TextEditingController();
  final _pinController = TextEditingController();
  final _nameController = TextEditingController();
  List<String> _tracks = [];
  bool _showAds = true;
  bool _loading = true;
  String _currency = 'MXN';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _priceController.dispose();
    _annualPriceController.dispose();
    _pinController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _tracks = prefs.getStringList('admin_tracks') ?? [];
      _priceController.text = prefs.getString('premium_price') ?? '49.00';
      _annualPriceController.text = prefs.getString('premium_annual_price') ?? '499.00';
      _currency = prefs.getString('premium_currency') ?? 'MXN';
      _showAds = prefs.getBool('show_ads') ?? true;
      _loading = false;
    });
  }

  Future<void> _saveSettings() async {
    final price = double.tryParse(_priceController.text.replaceAll(',', '.'));
    if (price == null || price < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escribe un precio mensual válido.')),
      );
      return;
    }
    final annualPrice = double.tryParse(_annualPriceController.text.replaceAll(',', '.'));
    if (annualPrice == null || annualPrice < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escribe un precio anual válido.')),
      );
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('premium_price', price.toStringAsFixed(2));
    await prefs.setString('premium_annual_price', annualPrice.toStringAsFixed(2));
    await prefs.setString('premium_currency', _currency);
    await prefs.setBool('show_ads', _showAds);
    if (_pinController.text.trim().isNotEmpty) {
      if (_pinController.text.trim().length < 4) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('El nuevo PIN debe tener al menos 4 dígitos.')),
        );
        return;
      }
      await prefs.setString('admin_pin', _pinController.text.trim());
      _pinController.clear();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Configuración guardada en este dispositivo.')),
    );
  }

  Future<void> _addMusic() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: true,
      withData: false,
    );
    if (result == null) return;
    final appDir = await getApplicationDocumentsDirectory();
    final musicDir = Directory('${appDir.path}/owner_music');
    if (!await musicDir.exists()) await musicDir.create(recursive: true);
    final added = <String>[];
    for (final file in result.files) {
      final source = file.path;
      if (source == null) continue;
      final safeName = file.name.replaceAll(RegExp(r'[^a-zA-Z0-9._ -]'), '_');
      final target = '${musicDir.path}/${DateTime.now().microsecondsSinceEpoch}_$safeName';
      try {
        await File(source).copy(target);
        added.add(target);
      } catch (_) {
        // Skip a file that Android does not allow the app to copy.
      }
    }
    if (added.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudieron importar esos archivos.')),
      );
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    _tracks.addAll(added);
    await prefs.setStringList('admin_tracks', _tracks);
    if (!mounted) return;
    setState(() {});
    await widget.onTracksChanged();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${added.length} archivo(s) agregados a Música Libre.')),
    );
  }

  Future<void> _removeTrack(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
    _tracks.remove(path);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('admin_tracks', _tracks);
    if (mounted) setState(() {});
    await widget.onTracksChanged();
  }

  Future<void> _editWelcomeText() async {
    final prefs = await SharedPreferences.getInstance();
    _nameController.text = prefs.getString('premium_description') ??
        'Música sin anuncios, letras y audiolibros.';
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Descripción de Premium'),
        content: TextField(
          controller: _nameController,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Texto que verá el usuario'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(context, _nameController.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (value == null) return;
    await prefs.setString('premium_description', value);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Descripción guardada.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel privado del propietario'),
        backgroundColor: const Color(0xFF101A13),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF183B25),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.admin_panel_settings, color: _adminGreen, size: 32),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Solo administración\\nControla la música y los ajustes comerciales de la app.',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text('BIBLIOTECA DE MÚSICA',
                    style: TextStyle(color: _adminGreen, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _addMusic,
                  icon: const Icon(Icons.audio_file),
                  label: const Text('Agregar música desde mi teléfono'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _adminGreen,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
                Text('${_tracks.length} archivo(s) agregados por ti',
                    style: const TextStyle(color: Colors.white60, fontSize: 12)),
                if (_tracks.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Todavía no has agregado música.'),
                  ),
                ..._tracks.map((path) {
                  final fileName = path.split(Platform.pathSeparator).last;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.music_note, color: _adminGreen),
                    title: Text(fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(
                      tooltip: 'Quitar de la aplicación',
                      onPressed: () => _removeTrack(path),
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                    ),
                  );
                }),
                const Divider(height: 30),
                const Text('PRECIO Y PLAN PREMIUM',
                    style: TextStyle(color: _adminGreen, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: _priceController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Precio mensual',
                    helperText: 'Ejemplo: 49.00',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _annualPriceController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Precio anual',
                    helperText: 'Ejemplo: 499.00',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _currency,
                  decoration: const InputDecoration(
                    labelText: 'Moneda',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'MXN', child: Text('Pesos mexicanos (MXN)')),
                    DropdownMenuItem(value: 'USD', child: Text('Dólares (USD)')),
                  ],
                  onChanged: (value) => setState(() => _currency = value ?? 'MXN'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _editWelcomeText,
                  icon: const Icon(Icons.edit_note),
                  label: const Text('Editar descripción de Premium'),
                ),
                const SizedBox(height: 18),
                const Text('PUBLICIDAD',
                    style: TextStyle(color: _adminGreen, fontWeight: FontWeight.bold)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mostrar espacios para anuncios'),
                  subtitle: const Text('Activa o desactiva los espacios visuales de anuncios.'),
                  value: _showAds,
                  activeColor: _adminGreen,
                  onChanged: (value) => setState(() => _showAds = value),
                ),
                const Divider(height: 30),
                const Text('SEGURIDAD',
                    style: TextStyle(color: _adminGreen, fontWeight: FontWeight.bold)),
                TextField(
                  controller: _pinController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Cambiar PIN de administrador',
                    hintText: 'Deja vacío para conservar el actual',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _saveSettings,
                  icon: const Icon(Icons.save),
                  label: const Text('Guardar todos los cambios'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _adminGreen,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Importante: el precio y la opción de anuncios se guardan como configuración local. Para cobrar suscripciones mensuales de verdad, verificar pagos y administrar usuarios Premium desde internet, todavía se debe integrar Google Play Billing y un backend seguro. El PIN local sirve para pruebas, no sustituye una autenticación de servidor.',
                  style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.5),
                ),
              ],
            ),
    );
  }
}
