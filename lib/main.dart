import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';

const _rawBase = 'https://raw.githubusercontent.com/Its-me-nishmal/KERALA-AZAN-DATA/main';
const _pagesBase = 'https://its-me-nishmal.github.io/KERALA-AZAN-DATA';
const _green = Color(0xFF075E48);
const _ink = Color(0xFF14231E);
const _muted = Color(0xFF718078);
DateTime _keralaNow() => DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ml');
  await Hive.initFlutter();
  await Hive.openBox<String>('kerala_prayer_data');
  runApp(const NiskaraSamayamApp());
}

class NiskaraSamayamApp extends StatelessWidget {
  const NiskaraSamayamApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'നിസ്കാര സമയം',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: _green, brightness: Brightness.light),
      scaffoldBackgroundColor: const Color(0xFFF5F7F4),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xFFF5F7F4), foregroundColor: _ink, elevation: 0),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(color: _ink, fontWeight: FontWeight.w800),
        titleLarge: TextStyle(color: _ink, fontWeight: FontWeight.w800),
      ),
    ),
    home: const PrayerHomePage(),
  );
}

class PrayerPlace {
  const PrayerPlace({required this.id, required this.name, required this.district});
  final String id, name, district;
}

class PrayerData {
  const PrayerData(this.dateKey, this.times);
  final String dateKey;
  final Map<String, String> times;
}

class KeralaPrayerRepository {
  KeralaPrayerRepository() : _box = Hive.box<String>('kerala_prayer_data');
  final Box<String> _box;
  final http.Client _client = http.Client();

  Future<String> _get(String path) async {
    Object? lastError;
    for (final base in [_rawBase, _pagesBase]) {
      try {
        final response = await _client.get(Uri.parse('$base/$path'))
            .timeout(const Duration(seconds: 25));
        if (response.statusCode == 200 && response.body.isNotEmpty) return response.body;
        lastError = Exception('HTTP ${response.statusCode} from data source');
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('സെർവറിൽ നിന്ന് ഡാറ്റ ലഭിച്ചില്ല. ${lastError ?? ''}');
  }

  Future<List<PrayerPlace>> places() async {
    String? raw;
    try {
      raw = await _get('index.json');
      await _box.put('index', raw);
    } catch (_) {
      raw = _box.get('index');
      if (raw == null) rethrow;
    }
    final decoded = jsonDecode(raw);
    if (decoded is! List) throw const FormatException('സ്ഥലങ്ങളുടെ പട്ടിക ശരിയായ രൂപത്തിലല്ല.');
    final result = <PrayerPlace>[];
    for (final district in decoded) {
      if (district is! Map || district['locations'] is! List) continue;
      for (final item in district['locations']) {
        if (item is Map && item['id'] != null && item['name'] != null) {
          result.add(PrayerPlace(
            id: '${item['id']}', name: '${item['name']}',
            district: '${district['name'] ?? ''}',
          ));
        }
      }
    }
    if (result.isEmpty) throw Exception('ഡാറ്റയിൽ സ്ഥലങ്ങൾ കണ്ടെത്തിയില്ല.');
    return result;
  }

  Future<PrayerData> day(String id, DateTime date) async {
    String? raw;
    try {
      raw = await _get('$id.json');
      await _box.put('place:$id', raw);
    } catch (_) {
      raw = _box.get('place:$id');
      if (raw == null) rethrow;
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map || decoded['prayer_times'] is! List) {
      throw const FormatException('നിസ്കാര സമയ ഡാറ്റയുടെ രൂപം ശരിയല്ല.');
    }
    final key = DateFormat('MM-dd').format(date);
    for (final row in decoded['prayer_times']) {
      if (row is Map && row['date'] == key) {
        const fields = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];
        final times = <String, String>{};
        for (final field in fields) {
          final value = row[field];
          if (value != null && value.toString().trim().isNotEmpty) {
            times[field] = value.toString().trim();
          }
        }
        if (times.length != fields.length) throw Exception('ചില സമയങ്ങൾ ഡാറ്റയിൽ ലഭ്യമല്ല.');
        return PrayerData(key, times);
      }
    }
    throw Exception('ഈ തീയതിക്കുള്ള സമയം ഡാറ്റയിൽ ലഭ്യമല്ല.');
  }

  Future<int> downloadAll(void Function(int done, int total) onProgress) async {
    final listRaw = await _get('index.json');
    await _box.put('index', listRaw);
    final decoded = jsonDecode(listRaw);
    if (decoded is! List) throw const FormatException('സ്ഥലങ്ങളുടെ പട്ടിക ശരിയല്ല.');
    final ids = <String>[];
    for (final district in decoded) {
      if (district is Map && district['locations'] is List) {
        for (final item in district['locations']) {
          if (item is Map && item['id'] != null) ids.add('${item['id']}');
        }
      }
    }
    if (ids.isEmpty) throw Exception('ഡൗൺലോഡ് ചെയ്യാൻ സ്ഥലങ്ങൾ കണ്ടെത്തിയില്ല.');
    var done = 0;
    final failures = <String>[];
    for (final id in ids) {
      try {
        final raw = await _get('$id.json');
        final parsed = jsonDecode(raw);
        if (parsed is! Map || parsed['prayer_times'] is! List) {
          throw const FormatException('Invalid location JSON');
        }
        await _box.put('place:$id', raw);
      } catch (_) {
        failures.add(id);
      }
      done++;
      onProgress(done, ids.length);
    }
    if (failures.isNotEmpty) {
      throw Exception('${failures.length} സ്ഥലങ്ങളുടെ ഡാറ്റ ഡൗൺലോഡ് ആയില്ല. വീണ്ടും ശ്രമിക്കുക.');
    }
    await _box.put('download_complete', 'true');
    return ids.length;
  }

  bool get isDownloaded => _box.get('download_complete') == 'true';
  int get cachedLocations => _box.keys.where((key) => key.toString().startsWith('place:')).length;
}

class PrayerHomePage extends StatefulWidget {
  const PrayerHomePage({super.key});
  @override
  State<PrayerHomePage> createState() => _PrayerHomePageState();
}

class _PrayerHomePageState extends State<PrayerHomePage> {
  final repository = KeralaPrayerRepository();
  List<PrayerPlace> places = [];
  PrayerPlace? selected;
  PrayerData? data;
  bool loading = true, loadingTimes = false, downloading = false, offline = false;
  int downloadDone = 0, downloadTotal = 0;
  String? error;

  static const prayers = [
    _Prayer('fajr', 'ഫജർ', 'Fajr', Icons.nightlight_round),
    _Prayer('sunrise', 'സൂര്യോദയം', 'Sunrise', Icons.wb_sunny_outlined),
    _Prayer('dhuhr', 'ളുഹർ', 'Dhuhr', Icons.wb_sunny),
    _Prayer('asr', 'അസർ', 'Asr', Icons.wb_twilight),
    _Prayer('maghrib', 'മഗ്‌രിബ്', 'Maghrib', Icons.nights_stay_outlined),
    _Prayer('isha', 'ഇശാ', 'Isha', Icons.dark_mode_outlined),
  ];

  @override
  void initState() { super.initState(); initialize(); }

  Future<void> initialize() async {
    try {
      final list = await repository.places();
      if (!mounted) return;
      setState(() {
        places = list;
        selected = list.firstWhere((p) => p.id == '408', orElse: () => list.first);
        loading = false;
      });
      await loadTimes(selected!);
    } catch (e) {
      if (mounted) setState(() { loading = false; error = _friendly(e); });
    }
  }

  String _friendly(Object e) {
    final value = e.toString().replaceFirst('Exception: ', '');
    return value.length > 180 ? 'ഡാറ്റ ലഭിച്ചില്ല. ഇന്റർനെറ്റ് പരിശോധിക്കുക അല്ലെങ്കിൽ മുഴുവൻ ഡാറ്റ ഡൗൺലോഡ് ചെയ്യുക.' : value;
  }

  Future<void> loadTimes(PrayerPlace place) async {
    setState(() { selected = place; loadingTimes = true; error = null; offline = false; });
    try {
      final result = await repository.day(place.id, _keralaNow());
      if (mounted) setState(() {
        data = result;
        loadingTimes = false;
        offline = !repository.isDownloaded;
      });
    } catch (e) {
      if (mounted) setState(() { loadingTimes = false; error = _friendly(e); });
    }
  }

  Future<void> downloadAll() async {
    if (downloading) return;
    setState(() { downloading = true; downloadDone = 0; downloadTotal = 0; error = null; });
    try {
      final count = await repository.downloadAll((done, total) {
        if (mounted) setState(() { downloadDone = done; downloadTotal = total; });
      });
      if (mounted) {
        final list = await repository.places();
        final previousId = selected?.id;
        final chosen = list.firstWhere(
          (place) => place.id == previousId,
          orElse: () => list.firstWhere((place) => place.id == '408', orElse: () => list.first),
        );
        setState(() {
          places = list;
          selected = chosen;
          loading = false;
          downloading = false;
          offline = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$count സ്ഥലങ്ങളുടെ ഡാറ്റ ഫോണിൽ സേവ് ചെയ്തു. ഇനി ഇന്റർനെറ്റ് ആവശ്യമില്ല.')),
        );
        await loadTimes(chosen);
      }
    } catch (e) {
      if (mounted) setState(() { downloading = false; error = _friendly(e); });
    }
  }

  Future<void> choosePlace() async {
    final place = await showModalBottomSheet<PrayerPlace>(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (_) => _PlacePicker(places: places, selected: selected),
    );
    if (place != null && mounted) await loadTimes(place);
  }

  @override
  Widget build(BuildContext context) {
    final date = DateFormat('EEEE, d MMMM yyyy', 'ml').format(_keralaNow());
    return Scaffold(
      appBar: AppBar(
        title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('നിസ്കാര സമയം', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
          Text('കേരളം', style: TextStyle(fontSize: 12, color: _muted)),
        ]),
        actions: [
          IconButton(tooltip: 'പുതുക്കുക', onPressed: loadingTimes || selected == null ? null : () => loadTimes(selected!), icon: const Icon(Icons.refresh_rounded)),
          const SizedBox(width: 6),
        ],
      ),
      body: loading
        ? const Center(child: CircularProgressIndicator())
        : places.isEmpty
          ? ListView(padding: const EdgeInsets.all(18), children: [
              _ErrorPanel(message: error ?? 'സ്ഥലങ്ങളുടെ പട്ടിക ലഭ്യമല്ല.', onRetry: initialize),
              const SizedBox(height: 12),
              _DownloadPanel(downloading: downloading, done: downloadDone, total: downloadTotal, onDownload: downloadAll),
            ])
          : RefreshIndicator(
            onRefresh: () => selected == null ? initialize() : loadTimes(selected!),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              children: [
                Text(date, style: const TextStyle(color: _muted, fontWeight: FontWeight.w500)),
                const SizedBox(height: 16),
                _LocationCard(place: selected!, onTap: choosePlace),
                const SizedBox(height: 16),
                _DownloadPanel(downloading: downloading, done: downloadDone, total: downloadTotal, onDownload: downloadAll, cached: repository.cachedLocations),
                const SizedBox(height: 22),
                Row(children: [
                  const Expanded(child: Text('ഇന്നത്തെ സമയങ്ങൾ', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _ink))),
                  if (offline) const _OfflineChip(),
                ]),
                const SizedBox(height: 12),
                if (loadingTimes) const Padding(padding: EdgeInsets.symmetric(vertical: 52), child: Center(child: CircularProgressIndicator()))
                else if (error != null) _ErrorPanel(message: error!, onRetry: () => loadTimes(selected!))
                else if (data != null) ...prayers.map((p) => _PrayerTile(item: p, time: data!.times[p.key] ?? '--:--')),
                const SizedBox(height: 16),
                const Text('സമയങ്ങളുടെ ഉറവിടം: Kerala Azan Data. സംശയമുണ്ടെങ്കിൽ പ്രാദേശിക മഹല്ല് അറിയിപ്പുമായി ഒത്തുനോക്കുക.',
                  textAlign: TextAlign.center, style: TextStyle(color: _muted, fontSize: 11, height: 1.5)),
              ],
            ),
          ),
    );
  }
}

class _Prayer {
  const _Prayer(this.key, this.name, this.english, this.icon);
  final String key, name, english;
  final IconData icon;
}

class _DownloadPanel extends StatelessWidget {
  const _DownloadPanel({required this.downloading, required this.done, required this.total, required this.onDownload, this.cached = 0});
  final bool downloading;
  final int done, total, cached;
  final VoidCallback onDownload;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: const Color(0xFFE7F1EB), borderRadius: BorderRadius.circular(18)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.download_for_offline_outlined, color: _green),
        const SizedBox(width: 9),
        const Expanded(child: Text('ഓഫ്‌ലൈനായി ഉപയോഗിക്കാൻ ഡാറ്റ ഡൗൺലോഡ് ചെയ്യുക', style: TextStyle(color: _green, fontWeight: FontWeight.w800, fontSize: 13))),
      ]),
      const SizedBox(height: 6),
      Text(cached > 0 ? '$cached സ്ഥലങ്ങളുടെ ഡാറ്റ ഉപകരണത്തിൽ സേവ് ചെയ്തിട്ടുണ്ട്.' : 'എല്ലാ സ്ഥലങ്ങളുടെയും സമയങ്ങൾ ഒരിക്കൽ ഡൗൺലോഡ് ചെയ്ത് സൂക്ഷിക്കുക.',
        style: const TextStyle(color: _muted, fontSize: 11)),
      if (downloading) ...[
        const SizedBox(height: 10),
        LinearProgressIndicator(value: total == 0 ? null : done / total),
        const SizedBox(height: 5),
        Text('$done / $total സ്ഥലങ്ങൾ ഡൗൺലോഡ് ചെയ്തു', style: const TextStyle(fontSize: 11, color: _green)),
      ] else ...[
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: onDownload,
          icon: const Icon(Icons.download_rounded),
          label: Text(cached >= 140 ? 'ഡാറ്റ വീണ്ടും അപ്ഡേറ്റ് ചെയ്യുക' : 'മുഴുവൻ ഡാറ്റ ഡൗൺലോഡ് ചെയ്യുക'),
          style: FilledButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white),
        )),
      ],
    ]),
  );
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.place, required this.onTap});
  final PrayerPlace place;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: _green, borderRadius: BorderRadius.circular(24),
    child: InkWell(
      onTap: onTap, borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(15)),
            child: const Icon(Icons.location_on_outlined, color: Colors.white, size: 25)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(place.district, style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 3),
            Text(place.name, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
          ])),
          const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 28),
        ]),
      ),
    ),
  );
}

class _PrayerTile extends StatelessWidget {
  const _PrayerTile({required this.item, required this.time});
  final _Prayer item;
  final String time;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      leading: Container(width: 43, height: 43, decoration: BoxDecoration(color: const Color(0xFFEAF2ED), borderRadius: BorderRadius.circular(14)),
        child: Icon(item.icon, color: _green, size: 21)),
      title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
      subtitle: Text(item.english, style: const TextStyle(color: _muted, fontSize: 11)),
      trailing: Text(time, style: const TextStyle(color: _green, fontSize: 18, fontWeight: FontWeight.w800)),
    ),
  );
}

class _PlacePicker extends StatefulWidget {
  const _PlacePicker({required this.places, required this.selected});
  final List<PrayerPlace> places;
  final PrayerPlace? selected;
  @override
  State<_PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends State<_PlacePicker> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final filtered = widget.places.where((p) =>
      p.name.toLowerCase().contains(query.toLowerCase()) ||
      p.district.toLowerCase().contains(query.toLowerCase())).toList();
    return SafeArea(child: Container(
      height: MediaQuery.sizeOf(context).height * .78,
      decoration: const BoxDecoration(color: Color(0xFFF7F8F6), borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: const Color(0xFFD2D9D4), borderRadius: BorderRadius.circular(8)))),
        const SizedBox(height: 18),
        const Text('സ്ഥലം തിരഞ്ഞെടുക്കുക', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: _ink)),
        const SizedBox(height: 12),
        TextField(onChanged: (v) => setState(() => query = v), decoration: InputDecoration(
          hintText: 'സ്ഥലം അല്ലെങ്കിൽ ജില്ല തിരയുക', prefixIcon: const Icon(Icons.search), filled: true, fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none))),
        const SizedBox(height: 10),
        Expanded(child: filtered.isEmpty ? const Center(child: Text('സ്ഥലം കണ്ടെത്തിയില്ല.')) : ListView.builder(
          itemCount: filtered.length,
          itemBuilder: (context, i) {
            final p = filtered[i];
            return ListTile(title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(p.district),
              trailing: p.id == widget.selected?.id ? const Icon(Icons.check_circle, color: _green) : null,
              onTap: () => Navigator.pop(context, p));
          },
        )),
      ]),
    ));
  }
}

class _OfflineChip extends StatelessWidget {
  const _OfflineChip();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: const Color(0xFFFFF2D8), borderRadius: BorderRadius.circular(30)),
    child: const Text('സേവ് ചെയ്ത ഡാറ്റ', style: TextStyle(fontSize: 11, color: Color(0xFF805500), fontWeight: FontWeight.w700)),
  );
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
    child: Column(children: [
      const Icon(Icons.cloud_off_outlined, size: 34, color: _muted), const SizedBox(height: 10),
      Text(message, textAlign: TextAlign.center), const SizedBox(height: 12),
      FilledButton.tonalIcon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('വീണ്ടും ശ്രമിക്കുക')),
    ]),
  );
}
