import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../network/paged.dart';
import 'states.dart';

/// Opens a searchable bottom sheet and returns the chosen item.
Future<T?> showSearchPicker<T>(
  BuildContext context, {
  required String title,
  required Future<List<T>> Function(String search) search,
  required String Function(T) label,
  String Function(T)? subtitle,
  Widget? Function(T)? trailing,
  Future<T?> Function()? onCreate,
  String createLabel = 'Add new',
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _SearchSheet<T>(
      title: title,
      search: search,
      label: label,
      subtitle: subtitle,
      trailing: trailing,
      onCreate: onCreate,
      createLabel: createLabel,
    ),
  );
}

/// Adapter: page fetcher → simple search function (first 50 results).
Future<List<T>> Function(String) searchFromPaged<T>(
  Future<Paged<T>> Function(ListQuery) fetch, {
  Map<String, Object?> filters = const {},
}) =>
    (s) async => (await fetch(ListQuery(perPage: 50, search: s, filters: filters))).items;

class _SearchSheet<T> extends StatefulWidget {
  const _SearchSheet({
    required this.title,
    required this.search,
    required this.label,
    this.subtitle,
    this.trailing,
    this.onCreate,
    required this.createLabel,
  });

  final String title;
  final Future<List<T>> Function(String search) search;
  final String Function(T) label;
  final String Function(T)? subtitle;
  final Widget? Function(T)? trailing;
  final Future<T?> Function()? onCreate;
  final String createLabel;

  @override
  State<_SearchSheet<T>> createState() => _SearchSheetState<T>();
}

class _SearchSheetState<T> extends State<_SearchSheet<T>> {
  final _controller = TextEditingController();
  Timer? _debounce;
  List<T>? _items;
  Object? _error;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final gen = ++_gen;
    setState(() => _error = null);
    try {
      final items = await widget.search(_controller.text.trim());
      if (mounted && gen == _gen) setState(() => _items = items);
    } catch (e) {
      if (mounted && gen == _gen) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Column(
          children: [
            ListTile(
              title: Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
              trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: TextField(
                controller: _controller,
                autofocus: true,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search'),
                onChanged: (_) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 350), _load);
                },
              ),
            ),
            if (widget.onCreate != null)
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(widget.createLabel),
                onTap: () async {
                  final created = await widget.onCreate!();
                  if (created != null && context.mounted) Navigator.pop(context, created);
                },
              ),
            const Divider(height: 1),
            Expanded(
              child: _error != null
                  ? ErrorView(error: _error!, onRetry: _load)
                  : _items == null
                  ? const LoadingView()
                  : _items!.isEmpty
                  ? const EmptyView(message: 'No matches')
                  : ListView.separated(
                      itemCount: _items!.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (c, i) {
                        final item = _items![i];
                        return ListTile(
                          title: Text(widget.label(item)),
                          subtitle: widget.subtitle == null ? null : Text(widget.subtitle!(item)),
                          trailing: widget.trailing?.call(item),
                          onTap: () => Navigator.pop(context, item),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Form field that shows the selected item and opens a picker on tap.
class PickerField<T> extends FormField<T> {
  PickerField({
    super.key,
    required String label,
    required T? value,
    required String Function(T) display,
    required Future<T?> Function(BuildContext context) pick,
    required ValueChanged<T?> onChanged,
    bool required = false,
    String? requiredMessage,
    String? serverError,
    bool enabled = true,
    String? helper,
  }) : super(
         initialValue: value,
         validator: (_) => required && value == null ? (requiredMessage ?? '$label is required') : null,
         builder: (state) {
           final current = value;
           return Padding(
             padding: const EdgeInsets.symmetric(vertical: 6),
             child: InkWell(
               onTap: !enabled
                   ? null
                   : () async {
                       final picked = await pick(state.context);
                       if (picked != null) {
                         state.didChange(picked);
                         onChanged(picked);
                       }
                     },
               child: InputDecorator(
                 isEmpty: current == null,
                 decoration: InputDecoration(
                   labelText: required ? '$label *' : label,
                   errorText: serverError ?? state.errorText,
                   helperText: helper,
                   enabled: enabled,
                   // Optional fields get a clear button once something is picked.
                   suffixIcon: !required && enabled && current != null
                       ? IconButton(
                           tooltip: 'Clear',
                           icon: const Icon(Icons.clear),
                           onPressed: () {
                             state.didChange(null);
                             onChanged(null);
                           },
                         )
                       : const Icon(Icons.arrow_drop_down),
                 ),
                 child: Text(current == null ? '' : display(current), overflow: TextOverflow.ellipsis),
               ),
             ),
           );
         },
       );
}
