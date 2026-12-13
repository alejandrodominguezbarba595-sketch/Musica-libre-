import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'admin_panel.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';

void main() => runApp(const MusicaLibreApp());

const green = Color(0xFF1ED760);
const background = Color(0xFF0B0F0C);
const panel = Color(0xFF17211A);

class MusicaLibreApp extends StatelessWidget {
  const MusicaLibreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Música Libre',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: green,
          brightness: Brightness.dark,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: background,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
      ),
      home: const MusicHome(),
    );
  }
}

class RadioStation {
  const RadioStation(this.name, this.genre, this.url);
  final String name;
  final String genre;
  final String url;
}

class MusicHome extends StatefulWidget {
  const MusicHome({super.key});

  @override
  State<MusicHome> createState() => _MusicHomeState();
}

class _MusicHomeState extends State<MusicHome> {
  final OnAudioQuery _audioQuery = OnAudioQuery();
  final AudioPlayer _player = AudioPlayer();
  final List<RadioStation> _stations = const [
    RadioStation('SomaFM Groove Salad', 'Ambient · Chill',
        'https://ice.somafm.com/groovesalad'),
    RadioStation('SomaFM Drone Zone', 'Ambient · Instrumental',
        'https://ice.somafm.com/dronezone'),
    RadioStation('SomaFM Indie Pop Rocks', 'Indie · Alternativo',
        'https://ice.somafm.com/indiepop'),
    RadioStation('SomaFM Secret Agent', 'Lounge · Espionaje',
        'https://ice.somafm.com/secretagent'),
  ];

  List<SongModel> _songs = [];
  int _tab = 0;
  String _query = '';
  String _status = 'Tu música del teléfono y radios gratuitas.';
  bool _loading = false;
  bool _shuffle = false;
  List<String> _adminTracks = [];

  @override
  void initState() {
    super.initState();
    _loadSongs();
    _loadAdminTracks();
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _loadSongs() async {
    setState(() {
      _loading = true;
      _status = 'Buscando canciones en tu teléfono…';
    });
    try {
      var permission = await Permission.audio.request();
      if (!permission.isGranted) {
        permission = await Permission.storage.request();
      }
      if (!permission.isGranted && !permission.isLimited) {
        if (!mounted) return;
        setState(() {
          _status = 'Permite el acceso a audio para mostrar tus canciones.';
          _loading = false;
        });
        return;
      }
      final found = await _audioQuery.querySongs(
        sortType: SongSortType.TITLE,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
      );
      if (!mounted) return;
      setState(() {
        _songs = found.where((song) => song.uri != null).toList();
        _status = _songs.isEmpty
            ? 'No encontré canciones. Agrega archivos de audio al teléfono.'
            : '${_songs.length} canciones listas para escuchar';
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = 'No se pudo leer la biblioteca. Revisa los permisos.';
        _loading = false;
      });
    }
  }

  Future<void> _playSong(SongModel song) async {
    final index = _songs.indexWhere((item) => item.id == song.id);
    if (index < 0) return;
    try {
      final sources = _songs
          .where((item) => item.uri != null)
          .map((item) => AudioSource.uri(Uri.parse(item.uri!)))
          .toList();
      await _player.setAudioSources(
        sources,
        initialIndex: index,
        initialPosition: Duration.zero,
      );
      await _player.play();
      if (!mounted) return;
      setState(() => _status = 'Reproduciendo tu música');
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = 'No se pudo reproducir este archivo.');
    }
  }


  Future<void> _loadAdminTracks() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _adminTracks = prefs.getStringList('admin_tracks') ?? []);
  }

  Future<void> _openAdmin() async {
    final prefs = await SharedPreferences.getInstance();
    final pinController = TextEditingController();
    final pin = prefs.getString('admin_pin') ?? '246810';
    final entered = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Acceso del propietario'),
        content: TextField(
          controller: pinController,
          obscureText: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Código de administrador',
            hintText: 'PIN',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              pinController.text == pin,
            ),
            child: const Text('Entrar'),
          ),
        ],
      ),
    );
    pinController.dispose();
    if (entered != true || !mounted) {
      if (entered == false && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Código incorrecto o acceso cancelado.')),
        );
      }
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdminPanel(
          onTracksChanged: _loadAdminTracks,
        ),
      ),
    );
    await _loadAdminTracks();
  }

  Future<void> _playImportedTrack(String path) async {
    try {
      await _player.setFilePath(path);
      await _player.play();
      if (mounted) setState(() => _status = 'Reproduciendo música agregada por el propietario');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir ese archivo.')),
        );
      }
    }
  }

  Future<void> _playRadio(RadioStation station) async {
    try {
      await _player.setUrl(station.url);
      await _player.play();
      if (!mounted) return;
      setState(() => _status = 'Radio en vivo · ${station.name}');
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = 'No se pudo conectar. Revisa tu internet.');
    }
  }

  Future<void> _toggleShuffle() async {
    _shuffle = !_shuffle;
    await _player.setShuffleModeEnabled(_shuffle);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _songs.where((song) {
      final text = '${song.title} ${song.artist ?? ''}'.toLowerCase();
      return text.contains(_query.toLowerCase());
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.graphic_eq, color: green, size: 29),
            SizedBox(width: 9),
            Text('Música Libre',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _openAdmin,
            icon: const Icon(Icons.admin_panel_settings_outlined),
            tooltip: 'Panel privado del propietario',
          ),
          IconButton(
            onPressed: _loadSongs,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar música',
          ),
        ],
      ),
      body: Column(
        children: [
          _hero(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                _tabButton('Mi música', 0, Icons.library_music),
                const SizedBox(width: 7),
                _tabButton('Radio', 1, Icons.radio),
                const SizedBox(width: 7),
                _tabButton('Premium', 2, Icons.workspace_premium),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _tab == 0
                ? _musicTab(filtered)
                : _tab == 1
                    ? _radioTab()
                    : _premiumTab(),
          ),
          _miniPlayer(),
        ],
      ),
    );
  }

  Widget _hero() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(15, 5, 15, 14),
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(23),
        gradient: const LinearGradient(
          colors: [Color(0xFF164D2A), Color(0xFF101B13)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'TU MÚSICA, A TU MANERA',
            style: TextStyle(
              color: Color(0xFFB9F6CA),
              letterSpacing: 1.4,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Descubre. Reproduce. Disfruta.',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(_status,
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 13),
          Row(
            children: [
              FilledButton.icon(
                onPressed: _loadSongs,
                icon: const Icon(Icons.library_music, size: 18),
                label: const Text('Mi biblioteca'),
                style: FilledButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.black,
                ),
              ),
              const Spacer(),
              if (_loading)
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _musicTab(List<SongModel> songs) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: TextField(
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: 'Buscar canción o artista',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: panel,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : songs.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(26),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.music_off,
                                size: 48, color: Colors.white38),
                            const SizedBox(height: 12),
                            Text(
                              _songs.isEmpty
                                  ? 'Tu biblioteca está vacía.\nGuarda MP3 u otros audios en el teléfono y toca actualizar.'
                                  : 'No hay resultados para esa búsqueda.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white60),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _loadSongs,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Actualizar canciones'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _adminTracks.where((path) =>
                              path.toLowerCase().contains(_query.toLowerCase())).length +
                          songs.length + 1,
                      itemBuilder: (context, index) {
                        final imported = _adminTracks.where((path) =>
                            path.toLowerCase().contains(_query.toLowerCase())).toList();
                        if (index < imported.length) {
                          final path = imported[index];
                          final name = path.split(Platform.pathSeparator).last.replaceAll(RegExp(r'\.[^.]+$'), '');
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 17),
                            leading: Container(
                              width: 46, height: 46,
                              decoration: BoxDecoration(
                                color: const Color(0xFF203A28),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.library_add, color: green),
                            ),
                            title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: const Text('Agregada por el propietario'),
                            trailing: IconButton(
                              onPressed: () => _playImportedTrack(path),
                              icon: const Icon(Icons.play_circle_fill, color: green, size: 32),
                            ),
                            onTap: () => _playImportedTrack(path),
                          );
                        }
                        final songIndex = index - imported.length;
                        if (songIndex == songs.length) return _adPlaceholder();
                        final song = songs[songIndex];
                        return ListTile(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 17),
                          leading: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: const Color(0xFF203A28),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.music_note, color: green),
                          ),
                          title: Text(song.title,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(song.artist ?? 'Artista desconocido',
                              maxLines: 1),
                          trailing: IconButton(
                            onPressed: () => _playSong(song),
                            icon: const Icon(Icons.play_circle_fill,
                                color: green, size: 32),
                          ),
                          onTap: () => _playSong(song),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _radioTab() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 10),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 8, 18, 12),
          child: Text('Emisoras gratuitas por internet',
              style: TextStyle(color: Colors.white70)),
        ),
        ..._stations.map(
          (station) => Card(
            color: panel,
            margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFF24452E),
                child: Icon(Icons.radio, color: green),
              ),
              title: Text(station.name),
              subtitle: Text(station.genre),
              trailing: const Icon(Icons.play_arrow, color: green),
              onTap: () => _playRadio(station),
            ),
          ),
        ),
        _adPlaceholder(),
      ],
    );
  }

  Widget _premiumTab() {
    return FutureBuilder<SharedPreferences>(
      future: SharedPreferences.getInstance(),
      builder: (context, snapshot) {
        final prefs = snapshot.data;
        final price = prefs?.getString('premium_price') ?? '49.00';
        final annualPrice = prefs?.getString('premium_annual_price') ?? '499.00';
        final currency = prefs?.getString('premium_currency') ?? 'MXN';
        final description = prefs?.getString('premium_description') ??
            'Música sin anuncios, letras y audiolibros.';
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Icon(Icons.workspace_premium, color: green, size: 45),
            const SizedBox(height: 8),
            const Text('Tu música, sin interrupciones',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            _planCard(
              title: 'GRATIS',
              price: '\$0',
              color: panel,
              features: const [
                'Reproduce música de tu teléfono',
                'Escucha emisoras gratuitas',
                'Con espacios reservados para anuncios',
              ],
            ),
            const SizedBox(height: 12),
            _planCard(
              title: 'PREMIUM',
              price: '\$$price $currency / mes',
              color: const Color(0xFF183B25),
              features: [
                'Toda la experiencia sin publicidad',
                description,
                'Letras y audiolibros cuando estén licenciados',
              ],
            ),
            const SizedBox(height: 10),
            _planCard(
              title: 'PREMIUM ANUAL',
              price: '\$$annualPrice $currency / año',
              color: const Color(0xFF14251A),
              features: const [
                'Pago anual (precio configurable por el propietario)',
                'Sin anuncios',
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'El precio mostrado es una configuración del propietario. Los pagos y la activación real de Premium aún necesitan Google Play Billing y un servidor seguro.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.5),
            ),
          ],
        );
      },
    );
  }

  Widget _planCard({
    required String title,
    required String price,
    required Color color,
    required List<String> features,
  }) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: title == 'PREMIUM' ? green : Colors.white12,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  color: green, fontWeight: FontWeight.bold, letterSpacing: 1)),
          const SizedBox(height: 5),
          Text(price,
              style:
                  const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          ...features.map(
            (feature) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.check, color: green, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(feature)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _adPlaceholder() {
    return FutureBuilder<SharedPreferences>(
      future: SharedPreferences.getInstance(),
      builder: (context, snapshot) {
        final show = snapshot.data?.getBool('show_ads') ?? true;
        if (!show) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF18211B),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: Colors.white24),
          ),
          child: const Column(
            children: [
              Text('ESPACIO PUBLICITARIO',
                  style: TextStyle(
                      color: Colors.white54,
                      fontSize: 10,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.bold)),
              SizedBox(height: 4),
              Text('Aquí se podrán mostrar anuncios en el plan gratuito.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        );
      },
    );
  }

  Widget _miniPlayer() {
    return StreamBuilder<SequenceState?>(
      stream: _player.sequenceStateStream,
      builder: (context, snapshot) {
        final currentIndex = snapshot.data?.currentIndex;
        final title = currentIndex != null && currentIndex < _songs.length
            ? _songs[currentIndex].title
            : 'Música Libre · Radio o reproductor';
        return Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: const BoxDecoration(
            color: Color(0xFF18221B),
            border: Border(top: BorderSide(color: Colors.white10)),
          ),
          child: Row(
            children: [
              const Icon(Icons.graphic_eq, color: green, size: 27),
              const SizedBox(width: 9),
              Expanded(
                child: Text(title,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              IconButton(
                tooltip: 'Aleatorio',
                onPressed: _toggleShuffle,
                icon: Icon(Icons.shuffle,
                    color: _shuffle ? green : Colors.white54),
              ),
              StreamBuilder<PlayerState>(
                stream: _player.playerStateStream,
                builder: (context, state) {
                  final playing = state.data?.playing ?? false;
                  return IconButton(
                    onPressed: () =>
                        playing ? _player.pause() : _player.play(),
                    icon: Icon(
                      playing ? Icons.pause_circle_filled : Icons.play_circle_fill,
                      color: green,
                      size: 35,
                    ),
                  );
                },
              ),
              IconButton(
                tooltip: 'Siguiente',
                onPressed: _player.seekToNext,
                icon: const Icon(Icons.skip_next),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tabButton(String label, int index, IconData icon) {
    final selected = _tab == index;
    return Expanded(
      child: FilledButton.tonalIcon(
        onPressed: () => setState(() => _tab = index),
        icon: Icon(icon, size: 17),
        label: Text(label, maxLines: 1),
        style: FilledButton.styleFrom(
          backgroundColor:
              selected ? const Color(0xFF176B35) : const Color(0xFF18221B),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 5),
        ),
      ),
    );
  }
}
