import 'package:material_ui/material_ui.dart';

import '../models/json_helpers.dart';
import '../providers/api_client.dart';
import '../providers/base_provider.dart';
import '../utils/app_theme.dart';
import 'common.dart';

class TableColumnDef<T> {
  const TableColumnDef(this.title, this.cell, {this.flex = 1, this.width});

  final String title;
  final Widget Function(T item) cell;
  final int flex;

  /// Fiksna širina (npr. kolona sa dugmadima); ako je null, koristi se flex.
  final double? width;
}

/// Tabela sa stranicama. Podatke učitava sama preko [load]; kad se promijeni [filter],
/// vraća se na prvu stranicu, a kad [refreshOn] javi izmjenu, osvježi se (poslije dodavanja prikaže prvu stranicu).
class PagedTable<T> extends StatefulWidget {
  const PagedTable({
    super.key,
    required this.columns,
    required this.load,
    this.filter,
    this.refreshOn,
    this.onRowTap,
    this.isSelected,
    this.emptyText = 'Nema zapisa za odabrane filtere.',
    this.pageSize = 10,
  });

  final List<TableColumnDef<T>> columns;
  final Future<SearchResult<T>> Function(int page, int pageSize) load;
  final Object? filter;
  final Listenable? refreshOn;
  final ValueChanged<T>? onRowTap;
  final bool Function(T item)? isSelected;
  final String emptyText;
  final int pageSize;

  @override
  State<PagedTable<T>> createState() => _PagedTableState<T>();
}

class _PagedTableState<T> extends State<PagedTable<T>> {
  int _page = 0;
  SearchResult<T>? _result;
  Object? _error;
  bool _loading = false;
  int _requestNo = 0;
  late int? _insertCount = _currentInsertCount;

  int? get _currentInsertCount => switch (widget.refreshOn) {
        final BaseProvider provider => provider.insertCount,
        _ => null,
      };

  void _onDataChanged() {
    if (_insertCount != _currentInsertCount) {
      _insertCount = _currentInsertCount;
      _page = 0;
    }
    _load();
  }

  @override
  void initState() {
    super.initState();
    widget.refreshOn?.addListener(_onDataChanged);
    _load();
  }

  @override
  void didUpdateWidget(PagedTable<T> old) {
    super.didUpdateWidget(old);
    if (old.refreshOn != widget.refreshOn) {
      old.refreshOn?.removeListener(_onDataChanged);
      widget.refreshOn?.addListener(_onDataChanged);
    }
    if (old.filter != widget.filter) {
      _page = 0;
      _load();
    }
  }

  @override
  void dispose() {
    widget.refreshOn?.removeListener(_onDataChanged);
    super.dispose();
  }

  Future<void> _load() async {
    // Ako korisnik brzo mijenja filtere, prikazuje se samo odgovor zadnjeg zahtjeva.
    final request = ++_requestNo;
    if (mounted) setState(() => _loading = true);
    try {
      final result = await widget.load(_page, widget.pageSize);
      if (!mounted || request != _requestNo) return;
      if (result.items.isEmpty && _page > 0) {
        _page--;
        return await _load();
      }
      setState(() {
        _result = result;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _requestNo) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _goTo(int page) {
    _page = page;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(),
          SizedBox(height: 2, child: _loading ? const LinearProgressIndicator(minHeight: 2) : null),
          if (_error != null)
            EmptyState(
              errorText(_error!),
              icon: Icons.cloud_off_outlined,
              action: OutlinedButton(onPressed: _load, child: const Text('Pokušaj ponovo')),
            )
          else if (_result == null)
            const SizedBox(height: 120)
          else if (_result!.items.isEmpty)
            EmptyState(widget.emptyText)
          else ...[
            for (final item in _result!.items) _row(item),
            _footer(),
          ],
        ],
      ),
    );
  }

  Widget _cells(Widget Function(TableColumnDef<T>) build) => Row(
        children: [
          for (final c in widget.columns)
            if (c.width != null)
              SizedBox(width: c.width, child: _pad(build(c)))
            else
              Expanded(flex: c.flex, child: _pad(build(c))),
        ],
      );

  Widget _pad(Widget child) =>
      Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Align(alignment: Alignment.centerLeft, child: child));

  Widget _header() => Container(
        color: AppColors.tableHeader,
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: _cells((c) => Text(
              c.title.toUpperCase(),
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, letterSpacing: 0.4, color: AppColors.faint),
            )),
      );

  Widget _row(T item) => Material(
        color: widget.isSelected?.call(item) ?? false ? AppColors.primary50 : Colors.white,
        child: InkWell(
          onTap: widget.onRowTap == null ? null : () => widget.onRowTap!(item),
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.rowLine))),
            child: _cells((c) => c.cell(item)),
          ),
        ),
      );

  Widget _footer() {
    final total = _result!.count;
    final first = _page * widget.pageSize + 1;
    final last = first + _result!.items.length - 1;
    final pages = (total / widget.pageSize).ceil();
    // Najviše 5 brojeva stranica oko trenutne.
    final start = (_page - 2).clamp(0, (pages - 5).clamp(0, pages));
    final end = (start + 5).clamp(0, pages);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(child: Text('Prikazano $first–$last od $total', style: const TextStyle(fontSize: 12.5, color: AppColors.muted))),
          if (pages > 1) ...[
            _PageButton(icon: Icons.chevron_left, tooltip: 'Prethodna stranica', onTap: _page == 0 ? null : () => _goTo(_page - 1)),
            for (var i = start; i < end; i++) _PageButton(label: '${i + 1}', selected: i == _page, onTap: () => _goTo(i)),
            _PageButton(icon: Icons.chevron_right, tooltip: 'Sljedeća stranica', onTap: _page >= pages - 1 ? null : () => _goTo(_page + 1)),
          ],
        ],
      ),
    );
  }
}

class _PageButton extends StatelessWidget {
  const _PageButton({this.label, this.icon, this.tooltip, this.selected = false, required this.onTap});
  final String? label, tooltip;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = onTap == null ? AppColors.borderStrong : (selected ? Colors.white : AppColors.text);
    final button = Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Material(
        color: selected ? AppColors.primary : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: SizedBox.square(
            dimension: 30,
            child: Center(
              child: icon != null
                  ? Icon(icon, size: 17, color: color)
                  : Text(label!, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: color)),
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}
