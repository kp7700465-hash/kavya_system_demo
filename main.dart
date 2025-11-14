// KavyaSystem - Flutter Starter (phase 1 prototype)
// Replace into a Flutter project lib/main.dart and run.
// This single-file starter contains core logic: XP, Quests, local Hive persistence (simple), and basic UI.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:hive_flutter/hive_flutter.dart';

// Simple data models
class Quest {
  String id;
  String title;
  String description;
  int xp;
  bool done;

  Quest({
    required this.id,
    required this.title,
    this.description = '',
    this.xp = 10,
    this.done = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'xp': xp,
        'done': done,
      };

  factory Quest.fromMap(Map map) => Quest(
        id: map['id'],
        title: map['title'],
        description: map['description'] ?? '',
        xp: map['xp'] ?? 10,
        done: map['done'] ?? false,
      );
}

class UserStats with ChangeNotifier {
  int level;
  int xp;

  UserStats({this.level = 1, this.xp = 0});

  int xpToNext() => level * 100;

  void addXP(int amount) {
    xp += amount;
    while (xp >= xpToNext()) {
      xp -= xpToNext();
      level++;
    }
    notifyListeners();
  }

  void loseXP(int amount) {
    xp -= amount;
    if (xp < 0) {
      if (level > 1) {
        level--;
        xp = xpToNext() + xp;
      } else {
        xp = 0;
      }
    }
    notifyListeners();
  }
}

// App State Provider
class AppState with ChangeNotifier {
  final Box? box;
  List<Quest> quests = [];
  UserStats stats;

  AppState({required this.box, required this.stats}) {
    _load();
  }

  void _load() {
    if (box != null && box!.isOpen && box!.containsKey('quests')) {
      final raw = box!.get('quests') as List;
      quests = raw.map((e) => Quest.fromMap(Map<String, dynamic>.from(e))).toList();
    } else {
      quests = [
        Quest(id: 'q1', title: '50 Push-ups', xp: 25),
        Quest(id: 'q2', title: '30 Min Study', xp: 40),
        Quest(id: 'q3', title: '10 Min Meditation', xp: 15),
      ];
      _saveQuests();
    }

    if (box != null && box!.isOpen && box!.containsKey('stats')) {
      final s = Map<String, dynamic>.from(box!.get('stats'));
      stats.level = s['level'] ?? stats.level;
      stats.xp = s['xp'] ?? stats.xp;
    } else {
      _saveStats();
    }

    notifyListeners();
  }

  void _saveQuests() {
    if (box != null && box!.isOpen) {
      box!.put('quests', quests.map((q) => q.toMap()).toList());
    }
  }

  void _saveStats() {
    if (box != null && box!.isOpen) {
      box!.put('stats', {'level': stats.level, 'xp': stats.xp});
    }
  }

  void toggleQuestDone(String id) {
    final q = quests.firstWhere((e) => e.id == id);
    q.done = !q.done;
    if (q.done) {
      stats.addXP(q.xp);
    } else {
      stats.loseXP(q.xp);
    }
    _saveQuests();
    _saveStats();
    notifyListeners();
  }

  void resetDaily() {
    for (var q in quests) {
      q.done = false;
    }
    _saveQuests();
    notifyListeners();
  }

  void addQuest(Quest q) {
    quests.add(q);
    _saveQuests();
    notifyListeners();
  }
}

// UI
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  final box = await Hive.openBox('kavya_system_box');

  final stats = UserStats();

  runApp(MyApp(box: box, stats: stats));
}

class MyApp extends StatelessWidget {
  final Box box;
  final UserStats stats;

  MyApp({required this.box, required this.stats});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => stats),
        ChangeNotifierProvider(create: (_) => AppState(box: box, stats: stats)),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'KavyaSystem',
        theme: ThemeData.dark().copyWith(
          scaffoldBackgroundColor: Color(0xFF0B0F12),
          primaryColor: Color(0xFF00AEEF),
        ),
        home: HomePage(),
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final app = Provider.of<AppState>(context);
    final stats = Provider.of<UserStats>(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('KavyaSystem'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _LevelCard(),
            SizedBox(height: 16),
            Expanded(
              child: Card(
                color: Color(0xFF091017),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Daily Quests', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      SizedBox(height: 10),
                      Expanded(
                        child: ListView.builder(
                          itemCount: app.quests.length,
                          itemBuilder: (context, i) {
                            final q = app.quests[i];
                            return QuestTile(quest: q);
                          },
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton.icon(
                              onPressed: () => app.resetDaily(),
                              icon: Icon(Icons.refresh),
                              label: Text('Reset')),
                          TextButton.icon(
                              onPressed: () => _showAddQuestDialog(context, app),
                              icon: Icon(Icons.add),
                              label: Text('Add Quest')),
                        ],
                      )
                    ],
                  ),
                ),
              ),
            )
          ],
        ),
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final stats = Provider.of<UserStats>(context);
    final double progress = stats.xp / (stats.xpToNext() == 0 ? 1 : stats.xpToNext());

    return Card(
      color: Color(0xFF071018),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF00AEEF), Color(0xFF004E92)]),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(child: Text('Lv\\n${stats.level}', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold))),
            ),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Awakened Progress', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  SizedBox(height: 8),
                  Stack(
                    children: [
                      Container(height: 14, decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(8))),
                      FractionallySizedBox(
                        widthFactor: progress.clamp(0.0, 1.0),
                        child: Container(height: 14, decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF00AEEF), Color(0xFF00FFEF)]), borderRadius: BorderRadius.circular(8))),
                      )
                    ],
                  ),
                  SizedBox(height: 6),
                  Text('${stats.xp} / ${stats.xpToNext()} XP')
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}

class QuestTile extends StatelessWidget {
  final Quest quest;
  QuestTile({required this.quest});

  @override
  Widget build(BuildContext context) {
    final app = Provider.of<AppState>(context);
    return Card(
      color: Color(0xFF051018),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: Checkbox(
          value: quest.done,
          onChanged: (_) => app.toggleQuestDone(quest.id),
        ),
        title: Text(quest.title, style: TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('${quest.xp} XP • ${quest.description}'),
        trailing: IconButton(
          icon: Icon(Icons.info_outline),
          onPressed: () {},
        ),
      ),
    );
  }
}

void _showAddQuestDialog(BuildContext context, AppState app) {
  final titleCtl = TextEditingController();
  final xpCtl = TextEditingController(text: '10');

  showDialog(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('Add Quest'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: titleCtl, decoration: InputDecoration(labelText: 'Title')),
          TextField(controller: xpCtl, decoration: InputDecoration(labelText: 'XP'), keyboardType: TextInputType.number),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text('Cancel')),
        ElevatedButton(
            onPressed: () {
              final id = DateTime.now().millisecondsSinceEpoch.toString();
              final xp = int.tryParse(xpCtl.text) ?? 10;
              app.addQuest(Quest(id: id, title: titleCtl.text, xp: xp));
              Navigator.pop(c);
            },
            child: Text('Add'))
      ],
    ),
  );
}