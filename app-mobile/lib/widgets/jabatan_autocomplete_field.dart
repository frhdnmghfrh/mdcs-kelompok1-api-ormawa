import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/master_models.dart';

/// Hasil pilihan/ketikan jabatan: bisa cocok dengan master `JabatanModel`
/// yang sudah ada (`id_jabatan`) ATAU teks bebas jabatan baru (`nama_jabatan`
/// + `is_pengurus`) yang otomatis find-or-create di server.
class JabatanSelection {
  const JabatanSelection({
    this.jabatan,
    this.customName,
    this.isPengurus = false,
  });

  final JabatanModel? jabatan;
  final String? customName;
  final bool isPengurus;

  int? get idJabatan => jabatan?.idJabatan;

  /// Terisi hanya jika user mengetik nama jabatan baru yang belum ada di master.
  String? get namaJabatanBaru {
    if (jabatan != null) return null;
    final trimmed = customName?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  bool get isCustomNew => namaJabatanBaru != null;

  bool get hasValue =>
      jabatan != null || (namaJabatanBaru != null && namaJabatanBaru!.length >= 2);
}

/// Input teks jabatan dinamis (mendukung ketik bebas nama jabatan baru sekaligus
/// saran cepat dari master tabel `jabatan` tanpa membuka dropdown panjang).
class JabatanAutocompleteField extends StatefulWidget {
  const JabatanAutocompleteField({
    super.key,
    required this.jabatanList,
    required this.selectedJabatanId,
    this.onChanged,
    this.onSelectionChanged,
    this.labelText = 'Jabatan',
    this.hintText = 'Ketik jabatan (mis. Wakil Ketua Komisi 1, Ketua, Anggota)',
    this.errorText,
    this.allowEmpty = false,
    this.emptyHelperText = 'Kosongkan untuk jabatan default (Anggota).',
    this.onlyPengurusPriority = false,
    this.defaultCustomIsPengurus,
  });

  final List<JabatanModel> jabatanList;
  final int? selectedJabatanId;
  final ValueChanged<JabatanModel?>? onChanged;
  final ValueChanged<JabatanSelection>? onSelectionChanged;
  final String labelText;
  final String hintText;
  final String? errorText;
  final bool allowEmpty;
  final String emptyHelperText;
  final bool onlyPengurusPriority;
  final bool? defaultCustomIsPengurus;

  @override
  State<JabatanAutocompleteField> createState() =>
      _JabatanAutocompleteFieldState();
}

class _JabatanAutocompleteFieldState extends State<JabatanAutocompleteField> {
  static final _pengurusKeywords = RegExp(
    r'\b(ketua|wakil|sekretaris|bendahara|koordinator|koor|kepala|komisi|kabid|kadiv|plt|head|vice|lead|presiden|gubernur|menteri|bph)\b',
    caseSensitive: false,
  );

  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _showSuggestions = false;
  bool _customIsPengurus = false;
  bool _userToggledPengurus = false;

  @override
  void initState() {
    super.initState();
    _customIsPengurus =
        widget.defaultCustomIsPengurus ?? widget.onlyPengurusPriority;
    _syncTextFromSelected();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant JabatanAutocompleteField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedJabatanId != widget.selectedJabatanId ||
        oldWidget.jabatanList.length != widget.jabatanList.length) {
      final selected = _findById(widget.selectedJabatanId);
      if (selected != null &&
          _controller.text.trim().toLowerCase() !=
              selected.namaJabatan.toLowerCase()) {
        _controller.text = selected.namaJabatan;
      } else if (selected == null &&
          oldWidget.selectedJabatanId != null &&
          widget.selectedJabatanId == null &&
          !_focusNode.hasFocus &&
          _controller.text.trim().isEmpty) {
        _controller.clear();
      }
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (!mounted) return;
    if (!_focusNode.hasFocus && _showSuggestions) {
      setState(() => _showSuggestions = false);
    }
  }

  JabatanModel? _findById(int? id) {
    if (id == null) return null;
    for (final j in widget.jabatanList) {
      if (j.idJabatan == id) return j;
    }
    return null;
  }

  JabatanModel? _findExactByName(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    for (final j in widget.jabatanList) {
      if (j.namaJabatan.toLowerCase() == normalized) return j;
    }
    return null;
  }

  bool _guessIsPengurus(String text) {
    if (widget.defaultCustomIsPengurus != null) {
      return widget.defaultCustomIsPengurus!;
    }
    if (widget.onlyPengurusPriority) return true;
    return _pengurusKeywords.hasMatch(text);
  }

  void _syncTextFromSelected() {
    final selected = _findById(widget.selectedJabatanId);
    if (selected != null) {
      _controller.text = selected.namaJabatan;
    }
  }

  void _emitSelection({JabatanModel? matched, String? typed}) {
    widget.onChanged?.call(matched);
    widget.onSelectionChanged?.call(
      JabatanSelection(
        jabatan: matched,
        customName: matched == null ? typed : null,
        isPengurus: matched?.isPengurus ?? _customIsPengurus,
      ),
    );
  }

  List<JabatanModel> _filteredOptions() {
    final query = _controller.text.trim().toLowerCase();
    final source = List<JabatanModel>.from(widget.jabatanList);
    if (widget.onlyPengurusPriority) {
      source.sort((a, b) {
        if (a.isPengurus != b.isPengurus) {
          return a.isPengurus ? -1 : 1;
        }
        return a.namaJabatan.toLowerCase().compareTo(
              b.namaJabatan.toLowerCase(),
            );
      });
    }
    if (query.isEmpty) {
      return source;
    }
    return source
        .where((j) => j.namaJabatan.toLowerCase().contains(query))
        .toList();
  }

  void _handleTextChanged(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      _userToggledPengurus = false;
      _customIsPengurus =
          widget.defaultCustomIsPengurus ?? widget.onlyPengurusPriority;
      _emitSelection(matched: null, typed: null);
      setState(() => _showSuggestions = false);
      return;
    }

    final exact = _findExactByName(trimmed);
    if (exact != null) {
      _emitSelection(matched: exact);
      setState(() => _showSuggestions = false);
      return;
    }

    if (!_userToggledPengurus) {
      _customIsPengurus = _guessIsPengurus(trimmed);
    }
    _emitSelection(matched: null, typed: trimmed);

    final hasMatches = widget.jabatanList.any(
      (j) => j.namaJabatan.toLowerCase().contains(trimmed.toLowerCase()),
    );
    setState(() => _showSuggestions = hasMatches);
  }

  void _selectOption(JabatanModel item) {
    _controller.text = item.namaJabatan;
    _controller.selection = TextSelection.fromPosition(
      TextPosition(offset: _controller.text.length),
    );
    _userToggledPengurus = false;
    _emitSelection(matched: item);
    setState(() => _showSuggestions = false);
    _focusNode.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final typed = _controller.text.trim();
    final selected = _findExactByName(typed) ?? _findById(widget.selectedJabatanId);
    final isNewCustom = typed.isNotEmpty && _findExactByName(typed) == null;
    final options = _filteredOptions();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          focusNode: _focusNode,
          onChanged: _handleTextChanged,
          decoration: InputDecoration(
            labelText: widget.labelText,
            hintText: widget.hintText,
            prefixIcon: const Icon(Icons.work_outline, size: 19),
            errorText: widget.errorText,
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (typed.isNotEmpty)
                  IconButton(
                    tooltip: 'Hapus teks',
                    onPressed: () {
                      _controller.clear();
                      _userToggledPengurus = false;
                      _emitSelection(matched: null, typed: null);
                      setState(() => _showSuggestions = false);
                      _focusNode.requestFocus();
                    },
                    icon: const Icon(Icons.close, size: 17),
                  ),
                IconButton(
                  tooltip: _showSuggestions
                      ? 'Sembunyikan saran'
                      : 'Lihat saran jabatan',
                  onPressed: () {
                    setState(() => _showSuggestions = !_showSuggestions);
                  },
                  icon: Icon(
                    _showSuggestions ? Icons.expand_less : Icons.list_alt_outlined,
                    size: 19,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        if (!isNewCustom && selected != null)
          Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                size: 14,
                color: selected.isPengurus
                    ? AppTheme.indigo700
                    : AppTheme.emerald700,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  selected.isPengurus
                      ? 'Terpilih: ${selected.namaJabatan} · Pengurus (ID #${selected.idJabatan})'
                      : 'Terpilih: ${selected.namaJabatan} · Anggota biasa (ID #${selected.idJabatan})',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: selected.isPengurus
                        ? AppTheme.indigo700
                        : AppTheme.emerald700,
                  ),
                ),
              ),
            ],
          )
        else if (isNewCustom)
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 6),
            decoration: BoxDecoration(
              color: AppTheme.indigo50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.indigo100),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome_outlined,
                      size: 15,
                      color: AppTheme.indigo700,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        typed.length < 2
                            ? 'Nama jabatan minimal 2 karakter.'
                            : 'Jabatan baru "$typed" akan otomatis dibuat di server.',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.indigo800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                InkWell(
                  onTap: () {
                    setState(() {
                      _userToggledPengurus = true;
                      _customIsPengurus = !_customIsPengurus;
                    });
                    _emitSelection(matched: null, typed: typed);
                  },
                  child: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: Checkbox(
                          value: _customIsPengurus,
                          visualDensity: VisualDensity.compact,
                          onChanged: (val) {
                            setState(() {
                              _userToggledPengurus = true;
                              _customIsPengurus = val ?? false;
                            });
                            _emitSelection(matched: null, typed: typed);
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Tandai sebagai Pengurus (is_pengurus = 1)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else if (widget.allowEmpty)
          Text(
            widget.emptyHelperText,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppTheme.textSecondary,
            ),
          )
        else
          const Text(
            'Ketik nama jabatan bebas (mis. Wakil Ketua Komisi 1) atau ketuk ikon daftar untuk saran.',
            style: TextStyle(
              fontSize: 11.5,
              color: AppTheme.textSecondary,
            ),
          ),
        if (_showSuggestions && options.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            constraints: const BoxConstraints(maxHeight: 175),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: options.length,
              separatorBuilder: (_, _) => const Divider(
                height: 1,
                color: AppTheme.slate100,
              ),
              itemBuilder: (context, index) {
                final item = options[index];
                final isSelected =
                    !isNewCustom && item.idJabatan == selected?.idJabatan;
                return InkWell(
                  onTap: () => _selectOption(item),
                  child: Container(
                    color:
                        isSelected ? AppTheme.brand50 : Colors.transparent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.namaJabatan,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? AppTheme.brand800
                                  : AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        if (item.isPengurus)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.indigo50,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: AppTheme.indigo100),
                            ),
                            child: const Text(
                              'Pengurus',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.indigo800,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}
