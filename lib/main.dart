import 'dart:async';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';

void main() => runApp(const BabyGuardApp());

class BabyGuardApp extends StatelessWidget {
  const BabyGuardApp({super.key});

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF082B59);
    return MaterialApp(
      title: 'Baby Guard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFD7A83E)),
        scaffoldBackgroundColor: const Color(0xFFF4F7FB),
        appBarTheme: const AppBarTheme(
          backgroundColor: navy, foregroundColor: Colors.white,
          centerTitle: true,
        ),
      ),
      home: const MonitorHome(),
    );
  }
}

enum DeviceRole { parent, baby }

class MonitorHome extends StatefulWidget {
  const MonitorHome({super.key});
  @override
  State<MonitorHome> createState() => _MonitorHomeState();
}

class _MonitorHomeState extends State<MonitorHome> {
  DeviceRole role = DeviceRole.parent;
  final AudioRecorder recorder = AudioRecorder();
  StreamSubscription<Amplitude>? amplitudeSub;
  bool monitoring = false;
  bool permissionGranted = false;
  bool alert = false;
  double currentDb = -60;
  double thresholdDb = -24;
  DateTime? lastAlert;
  String status = 'جاهز';

  Future<void> startMonitoring() async {
    final permission = await Permission.microphone.request();
    if (!permission.isGranted) {
      setState(() => status = 'يرجى السماح باستخدام الميكروفون');
      return;
    }
    permissionGranted = true;

    try {
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/baby_guard_temp.m4a';
      await recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, sampleRate: 44100),
        path: path,
      );
      amplitudeSub = recorder
          .onAmplitudeChanged(const Duration(milliseconds: 300))
          .listen((amp) {
        if (!mounted) return;
        final db = amp.current;
        setState(() {
          currentDb = db;
          if (db >= thresholdDb) {
            alert = true;
            lastAlert = DateTime.now();
            status = 'تم رصد صوت مرتفع';
          } else if (!alert) {
            status = 'المراقبة تعمل';
          }
        });
      });
      setState(() {
        monitoring = true;
        alert = false;
        status = 'المراقبة تعمل — رصد مستوى الصوت';
      });
    } catch (e) {
      setState(() => status = 'تعذر بدء الميكروفون: $e');
    }
  }

  Future<void> stopMonitoring() async {
    await amplitudeSub?.cancel();
    amplitudeSub = null;
    if (await recorder.isRecording()) {
      await recorder.stop();
    }
    if (!mounted) return;
    setState(() {
      monitoring = false;
      alert = false;
      status = 'تم إيقاف المراقبة';
    });
  }

  @override
  void dispose() {
    amplitudeSub?.cancel();
    recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isBaby = role == DeviceRole.baby;
    return Scaffold(
      appBar: AppBar(
        title: const Text('BABY GUARD', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        actions: [
          IconButton(
            onPressed: () => showAboutDialog(
              context: context,
              applicationName: 'Baby Guard',
              applicationVersion: '0.2.0 prototype',
              children: const [Text('نسخة اختبار أولية لرصد مستوى الصوت محليًا.')],
            ),
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF082B59), Color(0xFF145A91)]),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Column(
              children: [
                Icon(Icons.shield_moon_rounded, color: Color(0xFFFFD36A), size: 48),
                SizedBox(height: 8),
                Text('حماية واطمئنان في كل وقت', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                SizedBox(height: 4),
                Text('Your Baby, Always Protected', style: TextStyle(color: Colors.white70)),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SegmentedButton<DeviceRole>(
            segments: const [
              ButtonSegment(value: DeviceRole.parent, label: Text('جهاز الأب'), icon: Icon(Icons.phone_android)),
              ButtonSegment(value: DeviceRole.baby, label: Text('جهاز الطفل'), icon: Icon(Icons.child_care)),
            ],
            selected: {role},
            onSelectionChanged: (s) => setState(() => role = s.first),
          ),
          const SizedBox(height: 18),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Icon(alert ? Icons.notifications_active : Icons.graphic_eq,
                    size: 52, color: alert ? Colors.deepOrange : const Color(0xFF145A91)),
                  const SizedBox(height: 8),
                  Text(isBaby ? 'وضع جهاز الطفل' : 'وضع جهاز الأب',
                    style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 6),
                  Text(status, textAlign: TextAlign.center),
                  const SizedBox(height: 14),
                  if (isBaby) ...[
                    Text('مستوى الصوت: ${currentDb.toStringAsFixed(0)} dB'),
                    Slider(
                      value: thresholdDb,
                      min: -50,
                      max: -5,
                      divisions: 45,
                      label: '${thresholdDb.toStringAsFixed(0)} dB',
                      onChanged: (v) => setState(() => thresholdDb = v),
                    ),
                    Text('حساسية التنبيه: ${thresholdDb.toStringAsFixed(0)} dB',
                      style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: monitoring ? stopMonitoring : startMonitoring,
                      icon: Icon(monitoring ? Icons.stop : Icons.mic),
                      label: Text(monitoring ? 'إيقاف المراقبة' : 'ابدأ اختبار الميكروفون'),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'هذا الاختبار يرصد الأصوات المرتفعة فقط؛ لا يميز بكاء الطفل عن التلفاز أو أي صوت آخر.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ] else ...[
                    const Text(
                      'سيتم هنا استقبال إنذار جهاز الطفل وتشغيل الصوت المباشر بعد إعداد خدمة الربط عبر الإنترنت.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => _showMessage('ربط الجهازين',
                        'الربط عن بُعد يحتاج إعداد Firebase وخادم إشارات WebRTC. لم يتم تفعيله في هذه النسخة.'),
                      icon: const Icon(Icons.qr_code_2),
                      label: const Text('ربط جهاز الطفل (قريبًا)'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFFE7EEF6), borderRadius: BorderRadius.circular(14)),
            child: const Row(
              children: [
                Icon(Icons.campaign_outlined, color: Color(0xFF145A91)),
                SizedBox(width: 10),
                Expanded(child: Text('مساحة إعلانات — سيتم إضافة AdMob لاحقًا')),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'مهم: هذه نسخة اختبار محلية وليست جهاز مراقبة أطفال مكتملًا. لا يوجد إرسال إنذارات أو صوت عن بُعد بعد. لا تعتمد عليها لمراقبة الطفل دون إشراف مباشر.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  void _showMessage(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('حسنًا'))],
      ),
    );
  }
}
