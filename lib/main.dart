import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _apiBase = 'https://its-me-nishmal.github.io/KERALA-AZAN-DATA';
const _green = Color(0xFF075E48);
const _ink = Color(0xFF14231E);
const _muted = Color(0xFF718078);
DateTime _keralaNow() => DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

void main() { WidgetsFlutterBinding.ensureInitialized(); runApp(const NiskaraSamayamApp()); }

class NiskaraSamayamApp extends StatelessWidget {
  const NiskaraSamayamApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'നിസ്കാര സമയം', debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: _green, brightness: Brightness.light),
      scaffoldBackgroundColor: const Color(0xFFF5F7F4),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xFFF5F7F4), foregroundColor: _ink, elevation: 0),
      cardTheme: CardTheme(color: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
      textTheme: const TextTheme(headlineSmall: TextStyle(color: _ink, fontWeight: FontWeight.w800), titleLarge: TextStyle(color: _ink, fontWeight: FontWeight.w800)),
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
  Map<String, dynamic> toJson() => {'date': dateKey, 'times': times};
  factory PrayerData.fromJson(Map<String, dynamic> json) => PrayerData(
    json['date'] as String,
    (json['times'] as Map).map((k, v) => MapEntry('$k', '$v')),
  );
}

class KeralaPrayerApi {
  final http.Client client;
  KeralaPrayerApi([http.Client? client]) : client = client ?? http.Client();

  Future<List<PrayerPlace>> fetchPlaces() async {
    final response = await client.get(Uri.parse('$_apiBase/index.json')).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw Exception('സ്ഥലങ്ങളുടെ പട്ടിക ലഭിച്ചില്ല.');
    final decoded = jsonDecode(response.body);
    if (decoded is! List) throw const FormatException('സ്ഥലങ്ങളുടെ ഡാറ്റ ശരിയായ രൂപത്തിലല്ല.');
    final result = <PrayerPlace>[];
    for (final district in decoded) {
      if (district is! Map || district['locations'] is! List) continue;
      final districtName = '${district['name'] ?? ''}';
      for (final location in district['locations']) {
        if (location is Map && location['id'] != null && location['name'] != null) {
          result.add(PrayerPlace(id: '${location['id']}', name: '${location['name']}', district: districtName));
        }
      }
    }
    if (result.isEmpty) throw Exception('API-യിൽ സ്ഥലങ്ങൾ കണ്ടെത്താനായില്ല.');
    result.sort((a, b) => a.district == b.district ? a.name.compareTo(b.name) : a.district.compareTo(b.district));
    return result;
  }

  Future<PrayerData> fetchDay(String locationId, DateTime date) async {
    final response = await client.get(Uri.parse('$_apiBase/$locationId.json')).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw Exception('നിസ്കാര സമയ ഡാറ്റ ലഭിച്ചില്ല.');
    final decoded = jsonDecode(response.body);
    if (decoded is! Map || decoded['prayer_times'] is! List) throw const FormatException('സമയ ഡാറ്റയുടെ രൂപം ശരിയല്ല.');
    final key = DateFormat('MM-dd').format(date);
    for (final row in decoded['prayer_times']) {
      if (row is Map && row['date'] == key) {
        const fields = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];
        final times = <String, String>{};
        for (final field in fields) {
          if (row[field] != null && '${row[field]}'.trim().isNotEmpty) times[field] = '${row[field]}'.trim();
        }
        if (times.length != fields.length) throw Exception('ചില സമയങ്ങൾ ഡാറ്റയിൽ ലഭ്യമല്ല.');
        return PrayerData(key, times);
      }
    }
    throw Exception('ഇന്നത്തെ തീയതിക്കുള്ള സമയം ഡാറ്റയിൽ ലഭ്യമല്ല.');
  }
}

class PrayerHomePage extends StatefulWidget {
  const PrayerHomePage({super.key});
  @override
  State<PrayerHomePage> createState() => _PrayerHomePageState();
}

class _PrayerHomePageState extends State<PrayerHomePage> {
  final api = KeralaPrayerApi();
  List<PrayerPlace> places = [];
  PrayerPlace? selected;
  PrayerData? data;
  bool loadingPlaces = true, loadingTimes = false, offline = false;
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
      final prefs = await SharedPreferences.getInstance();
      final list = await api.fetchPlaces();
      final savedId = prefs.getString('selected_place_id');
      var initial = list.first;
      for (final p in list) { if (p.id == savedId) { initial = p; break; } }
      if (!mounted) return;
      setState(() { places = list; selected = initial; loadingPlaces = false; });
      await loadTimes(initial);
    } catch (e) {
      if (mounted) setState(() { loadingPlaces = false; error = friendly(e); });
    }
  }

  String friendly(Object e) {
    final value = e.toString().replaceFirst('Exception: ', '');
    return value.length > 150 ? 'ഡാറ്റ ലഭിച്ചില്ല. ഇന്റർനെറ്റ് പരിശോധിച്ച് വീണ്ടും ശ്രമിക്കുക.' : value;
  }

  Future<void> loadTimes(PrayerPlace place) async {
    setState(() { selected = place; loadingTimes = true; error = null; offline = false; });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('selected_place_id', place.id);
      final result = await api.fetchDay(place.id, _keralaNow());
      await prefs.setString('prayer_${place.id}_${result.dateKey}', jsonEncode(result.toJson()));
      if (mounted) setState(() { data = result; loadingTimes = false; });
    } catch (e) {
      try {
        final key = DateFormat('MM-dd').format(_keralaNow());
        final prefs = await SharedPreferences.getInstance();
        final cached = prefs.getString('prayer_${place.id}_$key');
        if (cached != null) {
          final result = PrayerData.fromJson(jsonDecode(cached) as Map<String, dynamic>);
          if (mounted) setState(() { data = result; offline = true; loadingTimes = false; });
          return;
        }
      } catch (_) {}
      if (mounted) setState(() { loadingTimes = false; error = friendly(e); });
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
        actions: [IconButton(tooltip: 'പുതുക്കുക', onPressed: loadingTimes ? null : () { if (selected != null) loadTimes(selected!); }, icon: const Icon(Icons.refresh_rounded)), const SizedBox(width: 6)],
      ),
      body: loadingPlaces
        ? const Center(child: CircularProgressIndicator())
        : places.isEmpty
          ? _ErrorPanel(message: error ?? 'സ്ഥലങ്ങളുടെ പട്ടിക ലഭ്യമല്ല.', onRetry: initialize)
          : RefreshIndicator(
            onRefresh: () => selected == null ? initialize() : loadTimes(selected!),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              children: [
                Text(date, style: const TextStyle(color: _muted, fontWeight: FontWeight.w500)),
                const SizedBox(height: 16),
                _LocationCard(place: selected!, onTap: choosePlace),
                const SizedBox(height: 23),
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
          Container(width: 48, height: 48, decoration: BoxDecoration(color: Colors.white.withOpacity(.14), borderRadius: BorderRadius.circular(15)),
            child: const Icon(Icons.location_on_outlined, color: Colors.white, size: 25)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(place.district, style: TextStyle(color: Colors.white.withOpacity(.75), fontSize: 12, fontWeight: FontWeight.w600)),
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
