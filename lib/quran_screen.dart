import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html;
import 'quran.dart';
import 'store.dart';
import 'quran_audio.dart';
import 'quran_radio.dart';

/// Parses Arabic-Indic and Western page numbers and rejects pages outside
/// the printed Madinah mushaf range.
int? parseQuranPage(String input) {
  final normalized = input.trim().replaceAllMapped(
      RegExp(r'[٠-٩]'), (match) => '٠١٢٣٤٥٦٧٨٩'.indexOf(match[0]!).toString());
  final page = int.tryParse(normalized);
  return page != null && page >= 1 && page <= 604 ? page : null;
}

class QuranScreen extends StatefulWidget {
  final LocalStore store;
  final bool ar;
  const QuranScreen({super.key, required this.store, required this.ar});
  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  late final QuranState state = QuranState(widget.store);
  late final Future<QuranCorpus> future = load();
  String tr(String a, String e) => widget.ar ? a : e;
  Future<QuranCorpus> load() async {
    await state.load();
    return QuranCorpus.load();
  }

  @override
  void dispose() {
    state.dispose();
    super.dispose();
  }

  void open(QuranCorpus c, {int? page, int? id, bool verses = false}) {
    final p = page ?? state.lastPage;
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => QuranReader(
            corpus: c,
            state: state,
            ar: widget.ar,
            initialPage: p,
            initialId: id,
            verses: verses)));
  }

  Future<void> plan() async {
    int days = state.planDays;
    final result = await showDialog<int>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, update) => AlertDialog(
                    title: Text(tr('خطة الختمة', 'Reading plan')),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('${tr('عدد الأيام', 'Number of days')}  $days'),
                      Slider(
                          value: days.toDouble(),
                          min: 7,
                          max: 90,
                          divisions: 83,
                          onChanged: (v) => update(() => days = v.round())),
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, days),
                          child: Text(tr('بدء الخطة', 'Start plan')))
                    ])));
    if (result != null) {
      await state.setPlan(result);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<QuranCorpus>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
              child: Text(tr('تعذر تحميل المصحف', 'Could not load Quran')));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final c = snapshot.data!;
        final range = state.todayPlan();
        return ListView(padding: const EdgeInsets.all(16), children: [
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => open(c),
              child: Ink(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [
                      Theme.of(context).colorScheme.primary,
                      Theme.of(context).colorScheme.primary.withValues(alpha: .82),
                    ],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .16),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Icon(
                          Icons.menu_book_rounded,
                          color: Colors.white,
                          size: 29,
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr('أكمل من حيث وصلت', 'Continue where you left off'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              tr('آخر صفحة: ', 'Last page: ') + state.lastPage.toString(),
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_rounded, color: Colors.white),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Wrap(spacing: 8, children: [
            OutlinedButton.icon(
                onPressed: () async {
                  final a = await showSearch<Ayah?>(
                      context: context, delegate: QuranSearch(c, widget.ar));
                  if (a != null && mounted) {
                    open(c, page: a.page, id: a.id, verses: true);
                  }
                },
                icon: const Icon(Icons.search),
                label: Text(tr('بحث', 'Search'))),
            OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => BookmarksPage(
                            corpus: c, state: state, ar: widget.ar))),
                icon: const Icon(Icons.bookmarks_outlined),
                label: Text(tr('العلامات', 'Bookmarks'))),
            OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => QuranAudioPage(
                            ar: widget.ar, store: widget.store, corpus: c))),
                icon: const Icon(Icons.headphones),
                label: Text(tr('مكتبة التلاوات', 'Recitations'))),
          ]),
          Card(
              child: ListTile(
                  leading: const Icon(Icons.radio),
                  title: Text(tr('إذاعات القرآن المباشرة', 'Live Quran radio')),
                  subtitle: Text(tr('استمع إلى المحطات المتاحة عبر الإنترنت', 'Listen to available online stations')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                              appBar: AppBar(title: Text(tr('إذاعات القرآن', 'Quran radio'))),
                              body: QuranRadioPage(ar: widget.ar)))))),
          Card(
              child: ListTile(
                  leading: const Icon(Icons.calendar_month),
                  title: Text(tr('خطة الختمة', 'Reading plan')),
                  subtitle: Text(range == null
                      ? tr('إعداد خطة', 'Set up a plan')
                      : '${tr('ورد اليوم من صفحة ', 'Today from page ')}${range.$1} – ${range.$2}'),
                  trailing:
                      IconButton(icon: const Icon(Icons.edit), onPressed: plan),
                  onTap: range == null ? plan : () => open(c, page: range.$1))),
          ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(tr('مصادر المصحف والتفسير', 'Sources')),
              onTap: () => showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                          title: Text(tr('المصادر', 'Sources')),
                          content: Text(tr(
                              'نص حفص والخط من مجمع الملك فهد عبر QuranEnc. بيانات الصفحات والسور من Tanzil. التفسير الميسر لمجمع الملك فهد عبر Quran.com، وفق ترخيص CC BY-NC-ND. قد لا يتوفر تفسير موثق لبعض الآيات.',
                              'Hafs text and font from the King Fahd Complex via QuranEnc. Page and chapter metadata from Tanzil. Tafsir Muyassar by the King Fahd Complex via Quran.com, CC BY-NC-ND. Some verses may lack verified tafsir.')),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: Text(tr('إغلاق', 'Close')))
                          ]))),
          const SizedBox(height: 12),
          Text(
            tr('تصفّح السور', 'Explore chapters'),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 6),
          for (final s in c.surahs)
            Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: ListTile(
                leading: Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    s.number.toString(),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                title: Text(
                  widget.ar ? s.name : s.english,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(s.count.toString() + tr(' آية', ' verses')),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  final a = c.byId(s.start + 1);
                  open(c, page: a.page, id: a.id, verses: true);
                },
              ),
            ),
        ]);
      });
}

class QuranReader extends StatefulWidget {
  final QuranCorpus corpus;
  final QuranState state;
  final bool ar, verses;
  final int initialPage;
  final int? initialId;
  const QuranReader(
      {super.key,
      required this.corpus,
      required this.state,
      required this.ar,
      required this.initialPage,
      this.initialId,
      this.verses = false});
  @override
  State<QuranReader> createState() => _QuranReaderState();
}

class _QuranReaderState extends State<QuranReader> {
  late int page = widget.initialPage.clamp(1, 604);
  late bool verses = widget.verses;
  late final PageController pages = PageController(initialPage: page - 1);
  // Share the app-wide player with the recitation library. A reader route
  // is temporary UI: popping it must not dispose the audio session or stop
  // background playback managed by just_audio_background.
  late final audio = QuranAudioPlayer.shared(widget.state.store);
  final targetVerse = GlobalKey();
  String tr(String a, String e) => widget.ar ? a : e;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.state.openPage(
            page, widget.initialId ?? widget.corpus.pages[page]!.first.id);
        if (verses && targetVerse.currentContext != null) {
          Scrollable.ensureVisible(targetVerse.currentContext!,
              duration: const Duration(milliseconds: 200));
        }
      }
    });
  }

  @override
  void dispose() {
    pages.dispose();
    // The shared audio player outlives this reader route.
    super.dispose();
  }

  void changePage(int p) {
    if (p < 1 || p > 604) return;
    pages.animateToPage(p - 1,
        duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  void onPage(int i) {
    final p = i + 1;
    setState(() => page = p);
    widget.state.openPage(p, widget.corpus.pages[p]!.first.id);
  }

  void tafsir(Ayah a) {
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
            child: SizedBox(
                height: MediaQuery.sizeOf(ctx).height * .72,
                child: ListView(padding: const EdgeInsets.all(20), children: [
                  Text('${widget.corpus.surahs[a.surah - 1].name} ${a.key}',
                      style: Theme.of(ctx).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  Text(a.text,
                      textDirection: TextDirection.rtl,
                      style:
                          const TextStyle(fontFamily: 'Hafs20', fontSize: 25)),
                  const Divider(),
                  Text(tr('التفسير الميسر · مجمع الملك فهد',
                      'Tafsir Muyassar · King Fahd Complex')),
                  if (a.tafsir != null && a.tafsir!.isNotEmpty)
                    Directionality(
                        textDirection: TextDirection.rtl,
                        child: SelectableText(
                            html.parseFragment(a.tafsir!).text ?? ''))
                  else
                    Text(tr('لا يتوفر تفسير موثق لهذه الآية في المصدر الحالي.',
                        'No verified tafsir is available for this verse in the current source.')),
                ]))));
  }

  Future<void> play(Ayah a) async {
    final ok = await audio.play(a);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr(
              'اختار قارئ ورواية من مكتبة القراء، وتأكد من اتصال الإنترنت أو أضف تسجيلًا محليًا مرخصًا.',
              'Select a reciter and recitation, check your internet connection, or add a licensed local recording.'))));
    }
  }

  Widget pageText(int p) {
    final list = widget.corpus.pages[p]!;
    final groups = <List<Ayah>>[];
    for (final a in list) {
      if (groups.isEmpty || groups.last.first.surah != a.surah) groups.add([]);
      groups.last.add(a);
    }
    return SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(children: [
          for (final g in groups) ...[
            Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xffc5a55a)),
                    borderRadius: BorderRadius.circular(10)),
                child: Text(widget.corpus.surahs[g.first.surah - 1].name,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge)),
            const SizedBox(height: 12),
            Directionality(
                textDirection: TextDirection.rtl,
                child: Text.rich(
                    TextSpan(children: [
                      for (final a in g)
                        TextSpan(text: '${a.text} ﴿${arabicNumber(a.aya)}﴾ ')
                    ]),
                    textAlign: TextAlign.justify,
                    style: const TextStyle(
                        fontFamily: 'Hafs20', fontSize: 27, height: 2.1))),
            const SizedBox(height: 16),
          ],
          Text(tr('صفحة ', 'Page ') + p.toString()),
        ]));
  }

  String arabicNumber(int n) =>
      n.toString().split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]).join();
  Widget verseList(int p) => SingleChildScrollView(
          child: Column(children: [
        for (final a in widget.corpus.pages[p]!)
          Card(
              key: a.id == widget.initialId ? targetVerse : ValueKey(a.id),
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                            '${widget.corpus.surahs[a.surah - 1].name} · ${a.key}'),
                        const SizedBox(height: 8),
                        Text(a.text,
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(
                                fontFamily: 'Hafs20',
                                fontSize: 26,
                                height: 1.8)),
                        Row(children: [
                          IconButton(
                              tooltip: tr('تفسير', 'Tafsir'),
                              icon: const Icon(Icons.info_outline),
                              onPressed: () => tafsir(a)),
                          IconButton(
                              tooltip: tr('تشغيل', 'Play'),
                              icon: const Icon(Icons.play_arrow),
                              onPressed: () => play(a)),
                          IconButton(
                              tooltip: tr('تكرار', 'Repeat'),
                              icon: const Icon(Icons.repeat_one),
                              onPressed: () async {
                                await audio.repeat();
                                await play(a);
                              }),
                          IconButton(
                              tooltip: tr('علامة', 'Bookmark'),
                              icon: Icon(widget.state.bookmarks.contains(a.id)
                                  ? Icons.bookmark
                                  : Icons.bookmark_border),
                              onPressed: () async {
                                await widget.state.toggleBookmark(a.id);
                                if (mounted) setState(() {});
                              }),
                        ]),
                      ]))),
        TextButton.icon(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await widget.state.markRead(p);
              if (mounted) {
                messenger.showSnackBar(SnackBar(
                    content: Text(
                        tr('تم تسجيل قراءة الصفحة', 'Page marked as read'))));
              }
            },
            icon: const Icon(Icons.check),
            label: Text(tr('تسجيل قراءة الصفحة', 'Mark page read'))),
      ]));
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar:
          AppBar(title: Text(tr('صفحة ', 'Page ') + page.toString()), actions: [
        IconButton(
            tooltip: tr('تغيير العرض', 'Change view'),
            icon: Icon(verses ? Icons.chrome_reader_mode : Icons.list),
            onPressed: () => setState(() => verses = !verses)),
        IconButton(
            tooltip: tr('تسجيل قراءة الصفحة', 'Mark page read'),
            icon: const Icon(Icons.check_circle_outline),
            onPressed: () async {
              await widget.state.markRead(page);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(tr('تم تسجيل القراءة', 'Reading recorded'))));
              }
            }),
        IconButton(
            tooltip: tr('تنزيل تلاوة الصفحة', 'Download page audio'),
            icon: const Icon(Icons.download_outlined),
            onPressed: () async {
              final cat = AudioCatalog(widget.state.store);
              await cat.load();
              final r = cat.current;
              if (!context.mounted) return;
              if (r == null || r.urls.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(tr('أضف روابط مرخصة إلى مكتبة التلاوات',
                        'Add licensed links to the recitation library'))));
                return;
              }
              int count = 0;
              try {
                for (final a in widget.corpus.pages[page]!) {
                  await cat.download(r, a.key);
                  count++;
                }
              } catch (_) {}
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(tr('المقاطع المتاحة ', 'Available clips ') +
                        count.toString())));
              }
            }),
        IconButton(
            tooltip: tr('إيقاف الصوت', 'Stop audio'),
            icon: const Icon(Icons.stop),
            onPressed: audio.stop),
      ]),
      body: Column(children: [
        Expanded(
            child: PageView.builder(
                controller: pages,
                itemCount: 604,
                onPageChanged: onPage,
                itemBuilder: (_, i) =>
                    verses ? verseList(i + 1) : pageText(i + 1))),
        SafeArea(
            top: false,
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  TextButton(
                      onPressed: page > 1 ? () => changePage(page - 1) : null,
                      child: Text(tr('السابق', 'Previous'))),
                  TextButton(
                      onPressed: () async {
                        final ctl =
                            TextEditingController(text: page.toString());
                        final p = await showDialog<int>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                                    title: Text(tr(
                                        'الانتقال إلى صفحة (١–٦٠٤)',
                                        'Go to page (1–604)')),
                                    content: TextField(
                                        controller: ctl,
                                        autofocus: true,
                                        keyboardType: TextInputType.number,
                                        decoration: InputDecoration(
                                            hintText:
                                                tr('رقم الصفحة', 'Page number')),
                                        onSubmitted: (_) => Navigator.pop(
                                            ctx, parseQuranPage(ctl.text))),
                                    actions: [
                                      TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx),
                                          child: Text(tr('إلغاء', 'Cancel'))),
                                      FilledButton(
                                          onPressed: () => Navigator.pop(
                                              ctx, parseQuranPage(ctl.text)),
                                          child: Text(tr('انتقال', 'Go')))
                                    ]));
                        ctl.dispose();
                        if (p != null) {
                          changePage(p);
                        } else if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content: Text(tr(
                                      'اكتب رقم صفحة صحيح من ١ إلى ٦٠٤',
                                      'Enter a valid page from 1 to 604'))));
                        }
                      },
                      child: Text('$page / 604')),
                  TextButton(
                      onPressed: page < 604 ? () => changePage(page + 1) : null,
                      child: Text(tr('التالي', 'Next'))),
                ])),
      ]));
}

class QuranSearch extends SearchDelegate<Ayah?> {
  final QuranCorpus corpus;
  final bool ar;
  QuranSearch(this.corpus, this.ar);
  @override
  List<Widget> buildActions(BuildContext context) => [
        IconButton(
            icon: const Icon(Icons.clear),
            onPressed: () {
              query = '';
            })
      ];
  @override
  Widget buildLeading(BuildContext context) =>
      BackButton(onPressed: () => close(context, null));
  @override
  Widget buildResults(BuildContext context) => results(context);
  @override
  Widget buildSuggestions(BuildContext context) => results(context);
  Widget results(BuildContext context) {
    final matches = corpus.search(query);
    return ListView.builder(
        itemCount: matches.length,
        itemBuilder: (_, i) {
          final a = matches[i];
          return ListTile(
              title: Text(a.text, textDirection: TextDirection.rtl),
              subtitle: Text(a.key),
              onTap: () => close(context, a));
        });
  }
}

class BookmarksPage extends StatelessWidget {
  final QuranCorpus corpus;
  final QuranState state;
  final bool ar;
  const BookmarksPage(
      {super.key, required this.corpus, required this.state, required this.ar});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(ar ? 'العلامات' : 'Bookmarks')),
      body: ListenableBuilder(
          listenable: state,
          builder: (_, __) {
            final ids = state.bookmarks.toList()..sort();
            if (ids.isEmpty) {
              return Center(
                  child: Text(ar ? 'لا توجد علامات بعد' : 'No bookmarks yet'));
            }
            return ListView(children: [
              for (final id in ids)
                ListTile(
                  title: Text(corpus.byId(id).text,
                      textDirection: TextDirection.rtl),
                  subtitle: Text(corpus.byId(id).key),
                  trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => state.toggleBookmark(id)),
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => QuranReader(
                              corpus: corpus,
                              state: state,
                              ar: ar,
                              initialPage: corpus.byId(id).page,
                              initialId: id,
                              verses: true))),
                )
            ]);
          }));
}
