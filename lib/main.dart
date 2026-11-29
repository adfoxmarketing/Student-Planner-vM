import 'dart:convert';
import 'dart:io';
import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

const blue = Color(0xFF2563EB);
const formulaNote = '(CC + TP + Dev1 + Dev2 + Exam) / 6';

double average(Map<String, dynamic> g) => ((g['cc'] ?? 0) + (g['tp'] ?? 0) + (g['dev1'] ?? 0) + (g['dev2'] ?? 0) + (g['exam'] ?? 0)) / 6;

class AppDb {
  static Database? _db;
  static Future<Database> get db async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    _db = await openDatabase(p.join(dir.path, 'school_manager.db'), version: 1, onCreate: (db, v) async {
      await db.execute('CREATE TABLE subjects(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, teacher TEXT, color INTEGER, coefficient REAL DEFAULT 1)');
      await db.execute('CREATE TABLE class_slots(id INTEGER PRIMARY KEY AUTOINCREMENT, subject_id INTEGER, day_of_week INTEGER, start_time TEXT, end_time TEXT)');
      await db.execute('CREATE TABLE tasks(id INTEGER PRIMARY KEY AUTOINCREMENT, subject_id INTEGER, title TEXT, due_date TEXT, is_completed INTEGER DEFAULT 0)');
      await db.execute('CREATE TABLE attachments(id INTEGER PRIMARY KEY AUTOINCREMENT, subject_id INTEGER, title TEXT, type TEXT, file_path TEXT, upload_date TEXT)');
      await db.execute('CREATE TABLE student_grades(id INTEGER PRIMARY KEY AUTOINCREMENT, subject_id INTEGER, cc REAL DEFAULT 0, tp REAL DEFAULT 0, dev1 REAL DEFAULT 0, dev2 REAL DEFAULT 0, exam REAL DEFAULT 0)');
      await db.execute('CREATE TABLE calendar_notes(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT UNIQUE, note TEXT)');
      await db.execute('CREATE TABLE teacher_sections(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT)');
      await db.execute('CREATE TABLE teacher_terms(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT)');
      await db.execute('CREATE TABLE teacher_grades(id INTEGER PRIMARY KEY AUTOINCREMENT, section_id INTEGER, term_id INTEGER, student_name TEXT, cc REAL DEFAULT 0, tp REAL DEFAULT 0, dev1 REAL DEFAULT 0, dev2 REAL DEFAULT 0, exam REAL DEFAULT 0)');
      await db.execute('CREATE TABLE tutoring_students(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, group_name TEXT, location TEXT, total_amount REAL DEFAULT 0, paid_amount REAL DEFAULT 0)');
      await db.insert('subjects', {'name': 'Mathematics', 'teacher': 'School', 'color': blue.value, 'coefficient': 1});
      await db.insert('subjects', {'name': 'Physics', 'teacher': 'School', 'color': 0xFF7C3AED, 'coefficient': 1});
      await db.insert('teacher_sections', {'name': 'Section A'});
      await db.insert('teacher_terms', {'name': 'Term 1'});
    });
    return _db!;
  }
  static Future<List<Map<String, dynamic>>> all(String table, {String? order}) async => (await db).query(table, orderBy: order);
  static Future<int> insert(String table, Map<String, dynamic> row) async => (await db).insert(table, row);
  static Future<int> update(String table, Map<String, dynamic> row, int id) async => (await db).update(table, row, where: 'id=?', whereArgs: [id]);
  static Future<int> delete(String table, int id) async => (await db).delete(table, where: 'id=?', whereArgs: [id]);
}

class AppState extends ChangeNotifier {
  String lang = 'en'; bool dark = false;
  bool get rtl => lang == 'ar';
  String t(String en, String ar) => rtl ? ar : en;
  Future<void> load() async { final p = await SharedPreferences.getInstance(); lang = p.getString('lang') ?? 'en'; dark = p.getBool('dark') ?? false; notifyListeners(); }
  Future<void> toggleLang() async { lang = rtl ? 'en' : 'ar'; final p = await SharedPreferences.getInstance(); await p.setString('lang', lang); notifyListeners(); }
  Future<void> toggleDark() async { dark = !dark; final p = await SharedPreferences.getInstance(); await p.setBool('dark', dark); notifyListeners(); }
}

void main() async { WidgetsFlutterBinding.ensureInitialized(); final state = AppState(); await state.load(); runApp(App(state)); }

class App extends StatelessWidget {
  final AppState state; const App(this.state, {super.key});
  @override Widget build(BuildContext context) => AnimatedBuilder(animation: state, builder: (_, __) => MaterialApp(debugShowCheckedModeBanner: false, title: 'School Manager', theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: blue, brightness: Brightness.light), useMaterial3: true, textTheme: GoogleFonts.cairoTextTheme()), darkTheme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: blue, brightness: Brightness.dark), useMaterial3: true, textTheme: GoogleFonts.cairoTextTheme(ThemeData.dark().textTheme)), themeMode: state.dark ? ThemeMode.dark : ThemeMode.light, home: Directionality(textDirection: state.rtl ? TextDirection.rtl : TextDirection.ltr, child: Gate(state))));
}

class Gate extends StatefulWidget { final AppState state; const Gate(this.state, {super.key}); @override State<Gate> createState() => _GateState(); }
class _GateState extends State<Gate> {
  String? role; bool licensed = false;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async { final p = await SharedPreferences.getInstance(); setState(() { role = p.getString('role'); licensed = p.getBool('licensed') ?? false; }); }
  @override Widget build(BuildContext context) { if (!licensed) return LicenseScreen(widget.state, onDone: () => setState(() => licensed = true)); if (role == null) return RoleScreen(widget.state, onSelected: (r) async { final p = await SharedPreferences.getInstance(); await p.setString('role', r); setState(() => role = r); }); return role == 'teacher' ? TeacherShell(widget.state) : StudentShell(widget.state); }
}

class LicenseScreen extends StatefulWidget { final AppState state; final VoidCallback onDone; const LicenseScreen(this.state, {required this.onDone, super.key}); @override State<LicenseScreen> createState() => _LicenseState(); }
class _LicenseState extends State<LicenseScreen> { final c = TextEditingController(); String? error;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(26),
                child: Column(
                  children: [
                    Icon(Icons.school_rounded, size: 72, color: blue),
                    const SizedBox(height: 12),
                    Text(widget.state.t('School Manager', 'مدير المدرسة'), style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text(widget.state.t('Activate your offline license', 'فعّل ترخيصك للعمل دون اتصال'), textAlign: TextAlign.center),
                    const SizedBox(height: 25),
                    TextField(controller: c, decoration: InputDecoration(labelText: widget.state.t('Payhip test key', 'مفتاح Payhip التجريبي'), prefixIcon: const Icon(Icons.key))),
                    if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: Colors.red))),
                    const SizedBox(height: 20),
                    FilledButton(onPressed: () async {
                      if (c.text.trim() == 'TEST-DEV-2024') {
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setBool('licensed', true);
                        widget.onDone();
                      } else {
                        setState(() => error = widget.state.t('Invalid key. Try TEST-DEV-2024', 'مفتاح غير صالح. جرّب TEST-DEV-2024'));
                      }
                    }, child: Text(widget.state.t('Activate license', 'تفعيل الترخيص'))),
                    TextButton(onPressed: widget.state.toggleLang, child: Text(widget.state.t('العربية', 'English'))),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

}

class RoleScreen extends StatelessWidget { final AppState state; final ValueChanged<String> onSelected; const RoleScreen(this.state, {required this.onSelected, super.key});
  @override Widget build(BuildContext context) => Scaffold(body: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(children: [Icon(Icons.school, size: 76, color: blue), const SizedBox(height: 16), Text(state.t('Welcome to School Manager', 'مرحباً بك في مدير المدرسة'), style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center), const SizedBox(height: 8), Text(state.t('Choose your workspace', 'اختر مساحة العمل الخاصة بك')), const SizedBox(height: 28), _role(context, 'teacher', Icons.co_present, state.t('Teacher', 'المعلم')), _role(context, 'student', Icons.backpack, state.t('Student', 'الطالب')), const SizedBox(height: 20), TextButton(onPressed: state.toggleLang, child: Text(state.t('العربية', 'English')))]))));
  Widget _role(BuildContext c, String value, IconData icon, String label) {
    return SizedBox(
      width: 300,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: FilledButton.tonalIcon(
          onPressed: () => onSelected(value),
          icon: Icon(icon),
          label: Padding(padding: const EdgeInsets.all(13), child: Text(label, style: const TextStyle(fontSize: 17))),
        ),
      ),
    );
  }
}

class Shell extends StatefulWidget { final AppState state; final bool teacher; const Shell(this.state, this.teacher, {super.key}); @override State<Shell> createState() => _ShellState(); }
class _ShellState extends State<Shell> { int tab = 0;
 @override Widget build(BuildContext context) { final labels = widget.teacher ? [widget.state.t('Timetable','الجدول'), widget.state.t('Grading','التقييم'), widget.state.t('Tutoring','الدروس')] : [widget.state.t('Timetable','الجدول'), widget.state.t('Averages','المعدلات'), widget.state.t('Calendar','التقويم')]; final icons = widget.teacher ? [Icons.calendar_month, Icons.grading, Icons.payments] : [Icons.calendar_month, Icons.analytics, Icons.event_note]; return Scaffold(appBar: AppBar(title: Text(widget.state.t('School Manager','مدير المدرسة')), actions: [IconButton(onPressed: widget.state.toggleLang, icon: const Icon(Icons.translate)), IconButton(onPressed: widget.state.toggleDark, icon: Icon(widget.state.dark ? Icons.light_mode : Icons.dark_mode))]), body: IndexedStack(index: tab, children: widget.teacher ? [Timetable(widget.state, true), Grading(widget.state), Tutoring(widget.state)] : [Timetable(widget.state, false), Averages(widget.state), CalendarNotes(widget.state)]), bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (i) => setState(() => tab = i), destinations: [for (var i=0;i<3;i++) NavigationDestination(icon: Icon(icons[i]), label: labels[i])]), floatingActionButton: tab == 0 ? FloatingActionButton.extended(onPressed: () => showSlotDialog(context, widget.state), icon: const Icon(Icons.add), label: Text(widget.state.t('Add class','إضافة حصة'))) : null); }
}
class StudentShell extends Shell { const StudentShell(AppState state, {super.key}) : super(state, false); }
class TeacherShell extends Shell { const TeacherShell(AppState state, {super.key}) : super(state, true); }

class Timetable extends StatefulWidget { final AppState state; final bool teacher; const Timetable(this.state, this.teacher, {super.key}); @override State<Timetable> createState()=>_TimetableState(); }
class _TimetableState extends State<Timetable> { List<Map<String,dynamic>> slots=[]; List<Map<String,dynamic>> subjects=[]; @override void initState(){super.initState(); _load();} Future<void> _load() async { slots=await AppDb.all('class_slots'); subjects=await AppDb.all('subjects'); setState((){}); }
 @override Widget build(BuildContext context) { final days = widget.state.rtl ? ['الأحد','الإثنين','الثلاثاء','الأربعاء','الخميس','الجمعة','السبت'] : ['Sun','Mon','Tue','Wed','Thu','Fri','Sat']; return ListView(padding: const EdgeInsets.all(12), children: [Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [const Icon(Icons.swipe, color: blue), const SizedBox(width: 8), Expanded(child: Text(widget.state.t('Weekly planner · 8 AM — 8 PM · tap a class for tasks and files','المخطط الأسبوعي · 8 صباحاً — 8 مساءً · اضغط على الحصة للمهام والملفات')))]))), SizedBox(height: 560, child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (var d=0;d<7;d++) SizedBox(width: 142, child: Column(children: [Container(width: double.infinity, padding: const EdgeInsets.all(12), color: blue.withOpacity(.12), child: Text(days[d], textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold))), for (var h=8;h<=20;h++) _hour(d,h)]))]))), const SizedBox(height: 20), Text(widget.state.t('Tip: use the plus button to add a class. Long-press a card to remove it.','نصيحة: استخدم زر الإضافة لإضافة حصة. اضغط مطولاً على البطاقة لحذفها.'))]); }
 Widget _hour(int d,int h){ final found=slots.where((s)=>s['day_of_week']==d && int.tryParse((s['start_time']??'').split(':').first) == h).toList(); return GestureDetector(onLongPress: found.isEmpty?null:() async { await AppDb.delete('class_slots', found.first['id']); _load(); }, child: Container(height: 42, margin: const EdgeInsets.all(2), decoration: BoxDecoration(border: Border.all(color: Colors.grey.withOpacity(.16)), borderRadius: BorderRadius.circular(8)), child: found.isEmpty ? Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(left:4), child: Text('$h:00', style: const TextStyle(fontSize: 10, color: Colors.grey)))) : Container(padding: const EdgeInsets.all(5), decoration: BoxDecoration(color: blue, borderRadius: BorderRadius.circular(8)), child: Text(subjects.firstWhere((x)=>x['id']==found.first['subject_id'], orElse:()=>{'name':'Class'})['name'], style: const TextStyle(color: Colors.white, fontSize: 11), maxLines:2, overflow: TextOverflow.ellipsis)))); }
}

Future<void> showSlotDialog(BuildContext context, AppState state) async { final subs=await AppDb.all('subjects'); final title=TextEditingController(); int day=0; int hour=8; if(!context.mounted)return; await showDialog(context:context,builder:(_)=>StatefulBuilder(builder:(c,set)=>AlertDialog(title:Text(state.t('Add class','إضافة حصة')),content:SingleChildScrollView(child:Column(children:[DropdownButtonFormField<int>(value:day,decoration:InputDecoration(labelText:state.t('Day','اليوم')),items:[for(var i=0;i<7;i++)DropdownMenuItem(value:i,child:Text(['Sun','Mon','Tue','Wed','Thu','Fri','Sat'][i]))],onChanged:(v)=>set(()=>day=v!)),DropdownButtonFormField<int>(value:hour,decoration:InputDecoration(labelText:state.t('Start time','وقت البدء')),items:[for(var i=8;i<=20;i++)DropdownMenuItem(value:i,child:Text('$i:00'))],onChanged:(v)=>set(()=>hour=v!)),DropdownButtonFormField<int>(value:subs.first['id'] as int,decoration:InputDecoration(labelText:state.t('Subject','المادة')),items:[for(final s in subs)DropdownMenuItem(value:s['id'] as int,child:Text(s['name']))],onChanged:(v)=>set(()=>title.text=v.toString()))])),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:Text(state.t('Cancel','إلغاء'))),FilledButton(onPressed:()async{await AppDb.insert('class_slots',{'subject_id':int.tryParse(title.text)??subs.first['id'],'day_of_week':day,'start_time':'$hour:00','end_time':'${hour+1}:00'});if(c.mounted)Navigator.pop(c);},child:Text(state.t('Save','حفظ')))]))); }

class Averages extends StatefulWidget { final AppState state; const Averages(this.state,{super.key}); @override State<Averages> createState()=>_AveragesState(); }
class _AveragesState extends State<Averages>{List<Map<String,dynamic>> subs=[], grades=[]; @override void initState(){super.initState();_load();}Future<void>_load()async{subs=await AppDb.all('subjects');grades=await AppDb.all('student_grades');setState((){});}Map<String,dynamic> gFor(int id)=>grades.firstWhere((g)=>g['subject_id']==id,orElse:()=>{'cc':0.0,'tp':0.0,'dev1':0.0,'dev2':0.0,'exam':0.0});@override Widget build(BuildContext c)=>ListView(padding:const EdgeInsets.all(14),children:[Text(widget.state.t('Student averages','معدلات الطالب'),style:Theme.of(c).textTheme.headlineSmall),const SizedBox(height:8),Text(widget.state.t('Exam is out of 40 · Formula: $formulaNote','الامتحان من 40 · المعادلة: $formulaNote')),const SizedBox(height:16),for(final s in subs)_card(s) ]);Widget _card(Map<String,dynamic>s){final g=gFor(s['id']);final a=average(g);return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(s['name'],style:const TextStyle(fontWeight:FontWeight.bold,fontSize:17)),Text(a.toStringAsFixed(2),style:TextStyle(color:a>=10?Colors.green:Colors.orange,fontWeight:FontWeight.bold,fontSize:18))]),const SizedBox(height:10),Wrap(spacing:7,runSpacing:7,children:[for(final f in ['cc','tp','dev1','dev2','exam'])SizedBox(width:82,child:TextFormField(initialValue:'${g[f]}',keyboardType:TextInputType.number,decoration:InputDecoration(labelText:f.toUpperCase(),isDense:true),onChanged:(v)async{g[f]=double.tryParse(v)??0;final existing=grades.where((x)=>x['subject_id']==s['id']).toList();if(existing.isEmpty){await AppDb.insert('student_grades',{'subject_id':s['id'],...g});}else await AppDb.update('student_grades',g,existing.first['id']);setState((){});}))])])));}}

class Grading extends StatefulWidget { final AppState state; const Grading(this.state,{super.key}); @override State<Grading> createState()=>_GradingState(); }
class _GradingState extends State<Grading>{List<Map<String,dynamic>> rows=[]; @override void initState(){super.initState();_load();}Future<void>_load()async{rows=await AppDb.all('teacher_grades');setState((){});}Future<void>_export()async{final data=[['Student','CC /20','TP /20','Dev1 /20','Dev2 /20','Exam /40','Average'] ,...rows.map((r)=>[r['student_name'],r['cc'],r['tp'],r['dev1'],r['dev2'],r['exam'],average(r).toStringAsFixed(2)])];final dir=await getTemporaryDirectory();final file=File(p.join(dir.path,'grades.csv'));await file.writeAsString(const ListToCsvConverter().convert(data));await Share.shareXFiles([XFile(file.path)],text:widget.state.t('Grades export','تصدير الدرجات'));}@override Widget build(BuildContext c)=>ListView(padding:const EdgeInsets.all(14),children:[Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(widget.state.t('Grading system','نظام التقييم'),style:Theme.of(c).textTheme.headlineSmall),IconButton(onPressed:_export,icon:const Icon(Icons.share),tooltip:widget.state.t('Export CSV','تصدير CSV'))]),Text(widget.state.t('Exam out of 40 · $formulaNote','الامتحان من 40 · $formulaNote')),const SizedBox(height:12),for(final r in rows)_row(r),FilledButton.tonalIcon(onPressed:()async{await AppDb.insert('teacher_grades',{'student_name':widget.state.t('New student','طالب جديد'),'cc':0,'tp':0,'dev1':0,'dev2':0,'exam':0});_load();},icon:const Icon(Icons.person_add),label:Text(widget.state.t('Add student','إضافة طالب')))]);Widget _row(Map<String,dynamic>r)=>Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(children:[Row(children:[Expanded(child:TextFormField(initialValue:r['student_name'],decoration:const InputDecoration(labelText:'Student'),onChanged:(v)async{r['student_name']=v;await AppDb.update('teacher_grades',r,r['id']);})),IconButton(onPressed:()async{await AppDb.delete('teacher_grades',r['id']);_load();},icon:const Icon(Icons.delete_outline))]),Wrap(spacing:6,children:[for(final f in ['cc','tp','dev1','dev2','exam'])SizedBox(width:61,child:TextFormField(initialValue:'${r[f]}',keyboardType:TextInputType.number,decoration:InputDecoration(labelText:f.toUpperCase(),isDense:true),onChanged:(v)async{r[f]=double.tryParse(v)??0;await AppDb.update('teacher_grades',r,r['id']);setState((){});})),Text('${average(r).toStringAsFixed(2)} / 20',style:const TextStyle(fontWeight:FontWeight.bold))])])));
}

class CalendarNotes extends StatefulWidget { final AppState state; const CalendarNotes(this.state,{super.key}); @override State<CalendarNotes> createState()=>_CalendarState(); }
class _CalendarState extends State<CalendarNotes>{DateTime selected=DateTime.now();String note='';@override void initState(){super.initState();_load();}Future<void>_load()async{final x=await (await AppDb.db).query('calendar_notes',where:'date=?',whereArgs:[DateFormat('yyyy-MM-dd').format(selected)]);note=x.isEmpty?'':x.first['note'] as String;setState((){});}Future<void>_save()async{await (await AppDb.db).insert('calendar_notes',{'date':DateFormat('yyyy-MM-dd').format(selected),'note':note},conflictAlgorithm:ConflictAlgorithm.replace);if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.state.t('Saved offline','تم الحفظ دون اتصال'))));}@override Widget build(BuildContext c)=>ListView(padding:const EdgeInsets.all(14),children:[Text(widget.state.t('Calendar & notes','التقويم والملاحظات'),style:Theme.of(c).textTheme.headlineSmall),const SizedBox(height:12),CalendarDatePicker(initialDate:selected,firstDate:DateTime(2020),lastDate:DateTime(2035),onDateChanged:(d){selected=d;_load();}),Text(DateFormat.yMMMMd(widget.state.lang).format(selected),style:const TextStyle(fontWeight:FontWeight.bold)),const SizedBox(height:8),TextField(minLines:5,maxLines:8,controller:TextEditingController(text:note)..selection=TextSelection.collapsed(offset:note.length),onChanged:(v)=>note=v,decoration:InputDecoration(labelText:widget.state.t('Offline note','ملاحظة دون اتصال'),border:const OutlineInputBorder())),const SizedBox(height:12),FilledButton.icon(onPressed:_save,icon:const Icon(Icons.save),label:Text(widget.state.t('Save note','حفظ الملاحظة')))]);}

class Tutoring extends StatefulWidget { final AppState state; const Tutoring(this.state,{super.key}); @override State<Tutoring> createState()=>_TutoringState(); }
class _TutoringState extends State<Tutoring> {
  List<Map<String, dynamic>> rows = [];
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async { rows = await AppDb.all('tutoring_students'); if (mounted) setState(() {}); }
  @override Widget build(BuildContext c) {
    return ListView(padding: const EdgeInsets.all(14), children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(widget.state.t('Tutoring & finance', 'الدروس والمالية'), style: Theme.of(c).textTheme.headlineSmall),
        IconButton(onPressed: () async { await AppDb.insert('tutoring_students', {'name': widget.state.t('New student', 'طالب جديد'), 'group_name': '', 'location': '', 'total_amount': 0, 'paid_amount': 0}); _load(); }, icon: const Icon(Icons.person_add)),
      ]),
      for (final r in rows) Card(child: ListTile(
        title: TextFormField(initialValue: r['name'], decoration: const InputDecoration(labelText: 'Name'), onChanged: (v) async { r['name'] = v; await AppDb.update('tutoring_students', r, r['id']); }),
        subtitle: Text('${widget.state.t('Remaining', 'المتبقي')}: ${((r['total_amount'] ?? 0) - (r['paid_amount'] ?? 0)).toStringAsFixed(2)}'),
        trailing: IconButton(onPressed: () async { await AppDb.delete('tutoring_students', r['id']); _load(); }, icon: const Icon(Icons.delete_outline)),
      )),
    ]);
  }
}
