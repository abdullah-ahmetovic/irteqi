import 'package:material_ui/material_ui.dart';

import '../models/json_helpers.dart';
import '../providers/api_client.dart';
import 'common.dart';
import 'dialogs.dart';

const _padding = EdgeInsets.fromLTRB(16, 14, 16, 20);

/// Sadržaj ekrana sa API-ja. Osvježava se povlačenjem prema dole, a sam kad se promijeni neki od
/// [refreshOn] izvora (npr. stigne notifikacija ili učenik preda snimak) ili [filter].
class LivePage<T> extends StatefulWidget {
  const LivePage({super.key, required this.load, required this.builder, this.refreshOn = const [], this.filter});

  final Future<T> Function() load;
  final List<Widget> Function(T data) builder;
  final List<Listenable> refreshOn;
  final Object? filter;

  @override
  State<LivePage<T>> createState() => _LivePageState<T>();
}

class _LivePageState<T> extends State<LivePage<T>> {
  late final _changes = Listenable.merge(widget.refreshOn);
  ({T data})? _loaded;
  Object? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _changes.addListener(_load);
    _load();
  }

  @override
  void didUpdateWidget(LivePage<T> old) {
    super.didUpdateWidget(old);
    if (old.filter != widget.filter) _load();
  }

  @override
  void dispose() {
    _changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    try {
      final data = await widget.load();
      // Sporiji odgovor na stariji zahtjev ne smije zamijeniti noviji.
      if (!mounted || request != _request) return;
      setState(() {
        _loaded = (data: data);
        _error = null;
      });
    } catch (e) {
      if (mounted && request == _request) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = _loaded;
    if (loaded == null && _error == null) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _padding,
        children: [
          if (_error != null)
            loaded == null
                ? _LoadError(_error!, onRetry: _load)
                : Padding(padding: const EdgeInsets.only(bottom: 14), child: ErrorBox(errorText(_error!))),
          if (loaded != null) ...widget.builder(loaded.data),
        ],
      ),
    );
  }
}

/// Lista koja učitava stranicu po stranicu dok korisnik ide prema dole.
class PagedList<T> extends StatefulWidget {
  const PagedList({super.key, required this.load, required this.itemBuilder, required this.emptyText, this.refreshOn = const [], this.filter});

  final Future<SearchResult<T>> Function(int page) load;
  final Widget Function(T item) itemBuilder;
  final String emptyText;
  final List<Listenable> refreshOn;
  final Object? filter;

  @override
  State<PagedList<T>> createState() => _PagedListState<T>();
}

class _PagedListState<T> extends State<PagedList<T>> {
  late final _changes = Listenable.merge(widget.refreshOn);
  final _scroll = ScrollController();
  List<T>? _items;
  int _total = 0, _nextPage = 0, _request = 0;
  bool _loading = false;
  Object? _error;

  bool get _hasMore => _items != null && _items!.length < _total;

  @override
  void initState() {
    super.initState();
    _changes.addListener(_reload);
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 300 && _hasMore && !_loading && _error == null) _loadPage();
    });
    _reload();
  }

  @override
  void didUpdateWidget(PagedList<T> old) {
    super.didUpdateWidget(old);
    if (old.filter == widget.filter) return;
    _items = null;
    _reload();
  }

  @override
  void dispose() {
    _changes.removeListener(_reload);
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reload() {
    _nextPage = 0;
    return _loadPage();
  }

  Future<void> _loadPage() async {
    final request = ++_request;
    final page = _nextPage;
    _loading = true;
    try {
      final result = await widget.load(page);
      if (!mounted || request != _request) return;
      setState(() {
        _items = [if (page > 0) ...?_items, ...result.items];
        _total = result.count;
        _nextPage = page + 1;
        _error = null;
      });
    } catch (e) {
      if (mounted && request == _request) setState(() => _error = e);
    } finally {
      if (request == _request) _loading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    if (items == null && _error == null) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _padding,
        children: [
          if (items != null && items.isEmpty) EmptyState(widget.emptyText),
          for (final item in items ?? <T>[]) widget.itemBuilder(item),
          if (_error != null)
            _LoadError(_error!, onRetry: _loadPage)
          else if (_hasMore)
            const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError(this.error, {required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
        errorText(error),
        icon: Icons.cloud_off_outlined,
        action: OutlinedButton(onPressed: onRetry, child: const Text('Pokušaj ponovo')),
      );
}

/// Ekran sa unosom: greška sa API-ja na vrhu, polja i dugme na dnu; tastatura ne pokriva polja.
class FormPage extends StatelessWidget {
  const FormPage({super.key, required this.formKey, this.error, required this.children});
  final GlobalKey<FormState> formKey;
  final String? error;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: SingleChildScrollView(
          padding: _padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (error != null) ...[ErrorBox(error!), const SizedBox(height: 14)],
              ...children,
            ],
          ),
        ),
      );
}
