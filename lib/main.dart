import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';

const _forest = Color(0xFF073F3B);
const _forestLight = Color(0xFF0B5A51);
const _mint = Color(0xFFE4F2EB);
const _canvas = Color(0xFFF4F7F5);
const _ink = Color(0xFF172522);
const _muted = Color(0xFF71817B);

DateTime _keralaNow() => DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ml');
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
      colorScheme: ColorScheme.fromSeed(seedColor: _forest, brightness: Brightness.light),
      scaffoldBackgroundColor: _canvas,
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(backgroundColor: _forest, foregroundColor: Colors.white, elevation: 0),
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
  static const int locationCount = 140;

  Future<String> _read(String path) => rootBundle.loadString('assets/prayer_data/$path');

  Future<List<PrayerPlace>> places() async {
    final decoded = jsonDecode(await _read('index.json'));
    if (decoded is! List) throw const FormatException('സ്ഥലങ്ങളുടെ പട്ടിക വായിക്കാൻ കഴിഞ്ഞില്ല.');
    final result = <PrayerPlace>[];
    for (final district in decoded) {
      if (district is! Map || district['locations'] is! List) continue;
      for (final item in district['locations']) {
        if (item is Map && item['id'] != null && item['name'] != null) {
          result.add(PrayerPlace(
            id: '${item['id']}',
            name: '${item['name']}',
            district: '${district['name'] ?? ''}',
          ));
        }
      }
    }
    if (result.length != locationCount) {
      throw FormatException('Offline ഡാറ്റ അപൂർണ്ണമാണ്: ${result.length}/$locationCount സ്ഥലങ്ങൾ.');
    }
    return result;
  }

  Future<PrayerData> day(String id, DateTime date) async {
    final decoded = jsonDecode(await _read('$id.json'));
    if (decoded is! Map || decoded['prayer_times'] is! List) {
      throw FormatException('$id.json വായിക്കാൻ കഴിഞ്ഞില്ല.');
    }
    final key = DateFormat('MM-dd').format(date);
    for (final row in decoded['prayer_times']) {
      if (row is Map && row['date'] == key) {
        const fields = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];
        final times = <String, String>{};
        for (final field in fields) {
          final value = row[field];
          if (value == null || value.toString().trim().isEmpty) {
            throw FormatException('$field സമയം ലഭ്യമല്ല.');
          }
          times[field] = value.toString().trim();
        }
        return PrayerData(key, times);
      }
    }
    throw Exception('തിരഞ്ഞെടുത്ത തീയതിക്കുള്ള ഡാറ്റ ലഭ്യമല്ല.');
  }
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
  DateTime selectedDate = _keralaNow();
  Timer? clock;
  DateTime now = _keralaNow();
  bool loading = true, loadingTimes = false;
  String? error;

  static const prayerItems = [
    _Prayer('fajr', 'ഫജർ', 'Fajr', Icons.dark_mode_rounded, 'പ്രഭാതം'),
    _Prayer('sunrise', 'സൂര്യോദയം', 'Sunrise', Icons.wb_sunny_outlined, 'സൂര്യോദയം'),
    _Prayer('dhuhr', 'ളുഹർ', 'Dhuhr', Icons.wb_sunny_rounded, 'ഉച്ച'),
    _Prayer('asr', 'അസർ', 'Asr', Icons.wb_twilight_rounded, 'വൈകുന്നേരം'),
    _Prayer('maghrib', 'മഗ്‌രിബ്', 'Maghrib', Icons.nights_stay_rounded, 'സൂര്യാസ്തമയം'),
    _Prayer('isha', 'ഇശാ', 'Isha', Icons.nightlight_round, 'രാത്രി'),
  ];

  @override
  void initState() {
    super.initState();
    clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => now = _keralaNow());
    });
    initialize();
  }

  @override
  void dispose() {
    clock?.cancel();
    super.dispose();
  }

  Future<void> initialize() async {
    try {
      final list = await repository.places();
      if (!mounted) return;
      final chosen = list.firstWhere((p) => p.id == '408', orElse: () => list.first);
      setState(() { places = list; selected = chosen; loading = false; });
      await loadTimes(chosen, selectedDate);
    } catch (e) {
      if (mounted) setState(() { loading = false; error = e.toString().replaceFirst('FormatException: ', ''); });
    }
  }

  Future<void> loadTimes(PrayerPlace place, DateTime date) async {
    setState(() { selected = place; selectedDate = date; loadingTimes = true; error = null; });
    try {
      final result = await repository.day(place.id, date);
      if (mounted) setState(() { data = result; loadingTimes = false; });
    } catch (e) {
      if (mounted) setState(() { loadingTimes = false; error = e.toString().replaceFirst('Exception: ', ''); });
    }
  }

  DateTime? _at(String key, String value) {
    final parts = value.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    var hour = h;
    if (key == 'asr' || key == 'maghrib' || key == 'isha') hour += 12;
    return DateTime(selectedDate.year, selectedDate.month, selectedDate.day, hour, m);
  }

  ({_Prayer prayer, DateTime time})? get nextPrayer {
    if (data == null) return null;
    const keys = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
    for (final key in keys) {
      final value = data!.times[key];
      if (value == null) continue;
      final at = _at(key, value);
      if (at != null && at.isAfter(now)) {
        return (prayer: prayerItems.firstWhere((p) => p.key == key), time: at);
      }
    }
    return null;
  }

  String _countdown(DateTime target) {
    var seconds = target.difference(now).inSeconds;
    if (seconds < 0) seconds = 0;
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Future<void> pickPlace() async {
    final result = await showModalBottomSheet<PrayerPlace>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PlacePicker(places: places, selected: selected),
    );
    if (result != null && mounted) await loadTimes(result, selectedDate);
  }

  Future<void> pickDate() async {
    final result = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2027, 1, 1),
      lastDate: DateTime(2060, 12, 31),
      helpText: 'തീയതി തിരഞ്ഞെടുക്കുക',
      cancelText: 'റദ്ദാക്കുക',
      confirmText: 'ശരി',
    );
    if (result != null && selected != null && mounted) await loadTimes(selected!, result);
  }

  void showSettings() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('ക്രമീകരണങ്ങൾ', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: _ink)),
            const SizedBox(height: 14),
            ListTile(leading: const Icon(Icons.location_on_outlined, color: _forest), title: const Text('സ്ഥലം മാറ്റുക'), subtitle: Text(selected?.name ?? ''), onTap: () { Navigator.pop(context); pickPlace(); }),
            ListTile(leading: const Icon(Icons.calendar_month_outlined, color: _forest), title: const Text('തീയതി തിരഞ്ഞെടുക്കുക'), onTap: () { Navigator.pop(context); pickDate(); }),
            const ListTile(leading: Icon(Icons.offline_pin_outlined, color: _forest), title: Text('ഓഫ്‌ലൈൻ ഡാറ്റ'), subtitle: Text('140 സ്ഥലങ്ങളുടെ ഡാറ്റ ആപ്പിനുള്ളിൽ ഉൾപ്പെടുത്തിയിരിക്കുന്നു.')),
            const ListTile(leading: Icon(Icons.info_outline, color: _forest), title: Text('ഡാറ്റാ ഉറവിടം'), subtitle: Text('Kerala Azan Data · സമസ്ത സമയപ്പട്ടിക')),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateLabel = DateFormat('EEEE, d MMMM yyyy', 'ml').format(selectedDate);
    final next = nextPrayer;
    return Scaffold(
      backgroundColor: _canvas,
      body: loading
        ? const Center(child: CircularProgressIndicator(color: _forest))
        : CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 116,
              backgroundColor: _forest,
              automaticallyImplyLeading: false,
              titleSpacing: 18,
              title: Row(children: [
                Container(width: 42, height: 42, decoration: BoxDecoration(color: Colors.white.withValues(alpha: .13), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.mosque_rounded, color: Colors.white, size: 25)),
                const SizedBox(width: 11),
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('നിസ്കാര സമയം', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                  Text('കേരളം · Offline', style: TextStyle(color: Color(0xFFB9D8CE), fontSize: 11, fontWeight: FontWeight.w500)),
                ])),
              ]),
              actions: [
                IconButton(tooltip: 'ക്രമീകരണങ്ങൾ', onPressed: showSettings, icon: const Icon(Icons.tune_rounded, color: Colors.white)),
                const SizedBox(width: 5),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_forest, _forestLight])),
                  child: const Align(alignment: Alignment.bottomRight, child: Padding(padding: EdgeInsets.only(right: 20, bottom: 12), child: Icon(Icons.blur_on_rounded, color: Color(0x223FFFFFF), size: 76))),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
              sliver: SliverList.list(children: [
                Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(dateLabel, style: const TextStyle(color: _muted, fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 3),
                    const Text('അസ്സലാമു അലൈക്കും', style: TextStyle(color: _ink, fontSize: 21, fontWeight: FontWeight.w800)),
                  ])),
                  IconButton.filledTonal(onPressed: pickDate, icon: const Icon(Icons.calendar_month_outlined), tooltip: 'തീയതി'),
                ]),
                const SizedBox(height: 15),
                _LocationSelector(place: selected!, onTap: pickPlace),
                const SizedBox(height: 16),
                _NextPrayerCard(
                  prayerName: next?.prayer.name ?? 'ഇന്നത്തെ നിസ്കാരങ്ങൾ',
                  time: next == null ? '—' : DateFormat('hh:mm a').format(next.time),
                  countdown: next == null ? 'അടുത്ത സമയത്തിനായി കാത്തിരിക്കുന്നു' : 'അടുത്ത നിസ്കാരത്തിന്  ${_countdown(next.time)}',
                  nowLabel: DateFormat('hh:mm:ss a').format(now),
                ),
                const SizedBox(height: 23),
                Row(children: [
                  const Expanded(child: Text('നിസ്കാര സമയങ്ങൾ', style: TextStyle(color: _ink, fontSize: 19, fontWeight: FontWeight.w800))),
                  Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: _mint, borderRadius: BorderRadius.circular(30)), child: const Row(children: [Icon(Icons.offline_pin_rounded, size: 14, color: _forest), SizedBox(width: 5), Text('ഓഫ്‌ലൈൻ', style: TextStyle(color: _forest, fontSize: 11, fontWeight: FontWeight.w700))])),
                ]),
                const SizedBox(height: 11),
                if (loadingTimes) const Padding(padding: EdgeInsets.all(35), child: Center(child: CircularProgressIndicator(color: _forest)))
                else if (error != null) _ErrorCard(message: error!, onRetry: () => loadTimes(selected!, selectedDate))
                else if (data != null) ...prayerItems.map((p) {
                  final value = data!.times[p.key] ?? '--:--';
                  final isNext = next?.prayer.key == p.key;
                  return _PrayerRow(item: p, time: value, highlighted: isNext, subtitle: p.key == 'sunrise' ? 'സൂര്യോദയം' : null);
                }),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE6ECE8))),
                  child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.verified_outlined, color: _forest, size: 20),
                    SizedBox(width: 10),
                    Expanded(child: Text('സമയങ്ങൾ നൽകിയിരിക്കുന്ന കേരള സമയപ്പട്ടിക പ്രകാരമാണ്. പ്രാദേശിക മഹല്ല് അറിയിപ്പുമായി ഒത്തുനോക്കുക.', style: TextStyle(color: _muted, fontSize: 11, height: 1.5))),
                  ]),
                ),
              ]),
            ),
          ],
        ),
    );
  }
}

class _Prayer {
  const _Prayer(this.key, this.name, this.english, this.icon, this.period);
  final String key, name, english, period;
  final IconData icon;
  String get prayerTimeLabel => english;
}

class _LocationSelector extends StatelessWidget {
  const _LocationSelector({required this.place, required this.onTap});
  final PrayerPlace place;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        child: Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: _mint, borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.place_rounded, color: _forest)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('നിങ്ങളുടെ സ്ഥലം', style: TextStyle(color: _muted, fontSize: 11)),
            Text(place.name, style: const TextStyle(color: _ink, fontSize: 15, fontWeight: FontWeight.w800)),
            Text(place.district, style: const TextStyle(color: _muted, fontSize: 11)),
          ])),
          const Icon(Icons.keyboard_arrow_down_rounded, color: _forest),
        ]),
      ),
    ),
  );
}

class _NextPrayerCard extends StatelessWidget {
  const _NextPrayerCard({required this.prayerName, required this.time, required this.countdown, required this.nowLabel});
  final String prayerName, time, countdown, nowLabel;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(25),
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_forest, Color(0xFF126B5D)]),
      boxShadow: [BoxShadow(color: _forest.withValues(alpha: .16), blurRadius: 18, offset: const Offset(0, 8))],
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.schedule_rounded, color: Color(0xFFB9D8CE), size: 17),
        const SizedBox(width: 7),
        const Text('ഇപ്പോഴത്തെ സമയം', style: TextStyle(color: Color(0xFFB9D8CE), fontSize: 12, fontWeight: FontWeight.w600)),
        const Spacer(),
        Text(nowLabel, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 20),
      Text('അടുത്ത നിസ്കാരം', style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 12)),
      const SizedBox(height: 4),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: Text(prayerName, style: const TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w800))),
        Text(time, style: const TextStyle(color: Color(0xFFE1F3E9), fontSize: 17, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 13),
      Container(height: 1, color: Colors.white.withValues(alpha: .18)),
      const SizedBox(height: 12),
      Row(children: [
        const Icon(Icons.hourglass_bottom_rounded, color: Color(0xFFB9D8CE), size: 17),
        const SizedBox(width: 8),
        Text(countdown, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
      ]),
    ]),
  );
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({required this.item, required this.time, required this.highlighted, this.subtitle});
  final _Prayer item;
  final String time;
  final bool highlighted;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    decoration: BoxDecoration(
      color: highlighted ? _mint : Colors.white,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: highlighted ? const Color(0xFFB8D8C8) : const Color(0xFFE8EEEA)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(children: [
        Container(width: 42, height: 42, decoration: BoxDecoration(color: highlighted ? Colors.white : _canvas, borderRadius: BorderRadius.circular(13)), child: Icon(item.icon, color: _forest, size: 21)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item.name, style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 15)),
          Text(item.english, style: const TextStyle(color: _muted, fontSize: 10)),
        ])),
        if (highlighted) Container(margin: const EdgeInsets.only(right: 10), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)), child: const Text('അടുത്തത്', style: TextStyle(color: _forest, fontSize: 9, fontWeight: FontWeight.w800))),
        Text(time, style: const TextStyle(color: _forest, fontSize: 18, fontWeight: FontWeight.w800)),
      ]),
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
      height: MediaQuery.sizeOf(context).height * .8,
      decoration: const BoxDecoration(color: _canvas, borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: const Color(0xFFD1DBD5), borderRadius: BorderRadius.circular(8)))),
        const SizedBox(height: 18),
        const Text('സ്ഥലം തിരഞ്ഞെടുക്കുക', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: _ink)),
        const SizedBox(height: 12),
        TextField(onChanged: (v) => setState(() => query = v), decoration: InputDecoration(
          hintText: 'സ്ഥലം അല്ലെങ്കിൽ ജില്ല തിരയുക',
          prefixIcon: const Icon(Icons.search, color: _forest),
          filled: true, fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
        )),
        const SizedBox(height: 10),
        Expanded(child: filtered.isEmpty ? const Center(child: Text('സ്ഥലം കണ്ടെത്തിയില്ല.')) : ListView.builder(
          itemCount: filtered.length,
          itemBuilder: (context, i) {
            final p = filtered[i];
            return Card(
              color: Colors.white,
              elevation: 0,
              child: ListTile(
                title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(p.district),
                trailing: p.id == widget.selected?.id ? const Icon(Icons.check_circle, color: _forest) : null,
                onTap: () => Navigator.pop(context, p),
              ),
            );
          },
        )),
      ]),
    ));
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
    child: Column(children: [
      const Icon(Icons.error_outline_rounded, color: _forest, size: 30),
      const SizedBox(height: 8),
      Text(message, textAlign: TextAlign.center, style: const TextStyle(color: _ink)),
      const SizedBox(height: 10),
      FilledButton.tonalIcon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('വീണ്ടും ശ്രമിക്കുക')),
    ]),
  );
}
