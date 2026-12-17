import '../../core/time/app_clock.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
//package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart' is not supported on web
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../app/app_controller.dart';
import '../../app/theme.dart';
import '../../core/widgets/common.dart';
import 'activity.dart';
import 'activity_api.dart';

const activityCategories = [
  'Kegiatan masjid',
  'Ibadah pribadi',
  'Kajian',
  'Sosial',
];

class ActivityForm extends StatefulWidget {
  const ActivityForm({
    super.key,
    required this.controller,
    this.initial,
    this.scan = false,
  });
  final AppController controller;
  final Activity? initial;
  final bool scan;
  @override
  State<ActivityForm> createState() => _ActivityFormState();
}

class _ActivityFormState extends State<ActivityForm> {
  final form = GlobalKey<FormState>();
  late final TextEditingController title, place, notes;
  late DateTime day;
  late TimeOfDay time;
  late String category, zone;
  late bool reminder;
  late int offset;
  String? ocrText;
  bool scanning = false, saving = false;
  bool dateConfirmed = true;
  bool fromOcr = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    zone = initial?.zone ?? widget.controller.city.zone;
    final current = initial == null
        ? tz.TZDateTime.from(
            AppClock.now(),
            tz.getLocation(zone),
          ).add(const Duration(hours: 1))
        : tz.TZDateTime.from(initial.startsAt, tz.getLocation(zone));
    day = DateTime(current.year, current.month, current.day);
    time = TimeOfDay(hour: current.hour, minute: current.minute);
    title = TextEditingController(text: initial?.title ?? '');
    place = TextEditingController(text: initial?.place ?? '');
    notes = TextEditingController(text: initial?.notes ?? '');
    category = initial?.category ?? activityCategories.first;
    reminder = !kIsWeb && (initial?.reminder ?? true);
    offset = initial?.offsetMinutes ?? 15;
    fromOcr = initial?.origin == 'ocr';
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (kIsWeb) return;
      if (widget.scan) await scanPoster();
      try {
        final lost = await ImagePicker().retrieveLostData();
        if (!mounted) return;
        if (lost.files?.isNotEmpty == true) await recognize(lost.files!.first);
      } catch (_) {
        // Recovery is best effort; the user can still select a new image.
      }
    });
  }

  @override
  void dispose() {
    title.dispose();
    place.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> scanPoster() async {
    if (kIsWeb) {
      showMessage(context, 'Pemindaian poster tersedia di aplikasi Android.');
      return;
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Pindai poster kegiatan',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Ambil foto'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Pilih dari galeri'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;
    try {
      final image = await ImagePicker().pickImage(
        source: source,
        imageQuality: 90,
      );
      if (image != null && mounted) await recognize(image);
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Gambar belum dapat dibuka. Periksa izin kamera atau pilih dari galeri.',
        );
      }
    }
  }

  // Recognize text from image using ML Kit
  //
  Future<void> recognize(XFile file) async {
    setState(() {
      scanning = true;
    });
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(file.path),
      );
      if (!mounted) return;
      setState(() {
        ocrText = result.text;
        fromOcr = true;
        dateConfirmed = false;
      });
      if (result.text.trim().isEmpty) {
        showMessage(
          context,
          'Teks belum terbaca. Coba foto yang lebih jelas atau isi manual.',
        );
      }
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Teks belum dapat dipindai. Anda tetap dapat mengisi kegiatan secara manual.',
        );
      }
    } finally {
      await recognizer.close();
      if (mounted) {
        setState(() {
          scanning = false;
        });
      }
    }
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    if (!dateConfirmed) {
      showMessage(
        context,
        'Periksa dan konfirmasikan tanggal serta jam kegiatan terlebih dahulu.',
      );
      return;
    }
    final start = tz.TZDateTime(
      tz.getLocation(zone),
      day.year,
      day.month,
      day.day,
      time.hour,
      time.minute,
    );
    if (reminder &&
        !start.subtract(Duration(minutes: offset)).isAfter(AppClock.now())) {
      showMessage(
        context,
        'Waktu pengingat sudah lewat. Ubah waktu/jeda atau matikan pengingat.',
      );
      return;
    }
    setState(() {
      saving = true;
    });
    try {
      if (reminder &&
          !(await widget.controller.notifications.access()).allowed) {
        await widget.controller.notifications.requestPermission();
      }
      await widget.controller.saveActivity(
        Activity(
          id: widget.initial?.id,
          serverId: widget.initial?.serverId,
          title: title.text.trim(),
          category: category,
          place: place.text.trim(),
          startsAt: start.toUtc(),
          zone: zone,
          notes: notes.text.trim(),
          offsetMinutes: offset,
          reminder: reminder,
          completed: widget.initial?.completed ?? false,
          origin: fromOcr ? 'ocr' : 'manual',
        ),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        showMessage(
          context,
          error is ActivityApiException
              ? error.message
              : 'Kegiatan belum tersimpan. Coba lagi.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.initial == null ? 'Tambah kegiatan' : 'Ubah kegiatan'),
    ),
    body: SafeArea(
      child: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 32),
          children: [
            PageIntro(
              'Agenda Anda',
              widget.initial == null
                  ? 'Luangkan waktu\nuntuk kebaikan.'
                  : 'Atur kembali\nrencana Anda.',
              kIsWeb
                  ? 'Simpan kegiatan Anda di browser ini.'
                  : 'Simpan kegiatan, lalu pilih kapan Anda ingin diingatkan.',
            ),
            if (!kIsWeb)
              OutlinedButton.icon(
                onPressed: scanning || saving ? null : scanPoster,
                icon: scanning
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.document_scanner_outlined),
                label: Text(
                  scanning ? 'Membaca poster…' : 'Baca teks dari poster',
                ),
              ),
            if (ocrText != null) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hasil pembacaan poster',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Pilih teks untuk judul. Tanggal dan jam tetap perlu Anda periksa.',
                      ),
                      const SizedBox(height: 12),
                      if (ocrText!.isEmpty)
                        const Text('Belum ada teks yang terbaca.'),
                      ...ocrText!
                          .split('\n')
                          .where((s) => s.trim().isNotEmpty)
                          .take(35)
                          .map(
                            (line) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: Text(line),
                              trailing: const Icon(
                                Icons.add_circle_outline,
                                size: 20,
                              ),
                              onTap: () {
                                title.text = line;
                              },
                            ),
                          ),
                      TextButton(
                        onPressed: () {
                          notes.text = ocrText!;
                        },
                        child: const Text('Salin seluruh teks ke catatan'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            TextFormField(
              controller: title,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Nama kegiatan'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Isi nama kegiatan.'
                  : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: category,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: activityCategories
                  .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                  .toList(),
              onChanged: (value) => setState(() {
                category = value!;
              }),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: place,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: 'Masjid atau tempat',
                hintText: 'Contoh: Masjid di lingkungan Anda',
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Isi tempat kegiatan.' : null,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(day)),
              onPressed: () async {
                final now = AppClock.now();
                final selected = await showDatePicker(
                  context: context,
                  initialDate: day,
                  firstDate: DateTime(now.year - 5),
                  lastDate: DateTime(now.year + 5),
                );
                if (selected != null && mounted) {
                  setState(() {
                    day = selected;
                  });
                }
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.schedule),
              label: Text(
                '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
              ),
              onPressed: () async {
                final selected = await showTimePicker(
                  context: context,
                  initialTime: time,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(alwaysUse24HourFormat: true),
                    child: child!,
                  ),
                );
                if (selected != null && mounted) {
                  setState(() {
                    time = selected;
                  });
                }
              },
            ),
            const SizedBox(height: 18),
            DropdownButtonFormField<String>(
              initialValue: zone,
              decoration: const InputDecoration(
                labelText: 'Zona waktu kegiatan',
              ),
              items: const [
                DropdownMenuItem(
                  value: 'Asia/Jakarta',
                  child: Text('WIB · Indonesia Barat'),
                ),
                DropdownMenuItem(
                  value: 'Asia/Makassar',
                  child: Text('WITA · Indonesia Tengah'),
                ),
                DropdownMenuItem(
                  value: 'Asia/Jayapura',
                  child: Text('WIT · Indonesia Timur'),
                ),
              ],
              onChanged: (value) => setState(() {
                zone = value!;
              }),
            ),
            if (fromOcr && ocrText != null)
              CheckboxListTile(
                value: dateConfirmed,
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Tanggal, jam, dan zona waktu sudah saya periksa',
                ),
                onChanged: (value) => setState(() {
                  dateConfirmed = value!;
                }),
              ),
            const SizedBox(height: 20),
            TextFormField(
              controller: notes,
              maxLines: 4,
              maxLength: 3000,
              decoration: const InputDecoration(
                labelText: 'Catatan',
                alignLabelWithHint: true,
              ),
            ),
            if (!kIsWeb)
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: reminder,
                title: const Text('Ingatkan saya'),
                subtitle: Text(
                  'Notifikasi lokal di HP Anda',
                  style: TextStyle(color: context.muted),
                ),
                onChanged: (value) => setState(() {
                  reminder = value;
                }),
              ),
            if (reminder)
              DropdownButtonFormField<int>(
                initialValue: offset,
                decoration: const InputDecoration(labelText: 'Waktu pengingat'),
                items: [0, 5, 10, 15, 30, 60]
                    .map(
                      (v) => DropdownMenuItem(
                        value: v,
                        child: Text(
                          v == 0
                              ? 'Saat kegiatan dimulai'
                              : '$v menit sebelumnya',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() {
                  offset = v!;
                }),
              ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: saving || scanning ? null : save,
              icon: const Icon(Icons.check),
              label: Text(saving ? 'Menyimpan…' : 'Simpan kegiatan'),
            ),
            const SizedBox(height: 12),
            const Text(
              kIsWeb
                  ? 'Kegiatan tersimpan di browser ini. Pengingat otomatis dan OCR tersedia di aplikasi Android.'
                  : 'Kegiatan tersimpan di perangkat ini. Pengingat yang lebih dari 7 hari akan dijadwalkan saat masuk jendela pengingat.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    ),
  );
}
