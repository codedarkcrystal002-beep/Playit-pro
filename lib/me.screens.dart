import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MeTabScreen extends StatefulWidget {
  final Color accent;
  final String? wall;
  final double op;
  final double bl;
  final Function(Color, String?, double, double) onSaveTheme;
  final Future<void> Function() onRefresh;

  const MeTabScreen({
    super.key,
    required this.accent,
    required this.wall,
    required this.op,
    required this.bl,
    required this.onSaveTheme,
    required this.onRefresh,
  });

  @override
  State<MeTabScreen> createState() => _MeTabScreenState();
}

class _MeTabScreenState extends State<MeTabScreen> {
  late Color _selectedColor;
  String? _selectedWall;
  late double _selectedOpacity;
  late double _selectedBlur;
  List<String> _recycleBin = [];

  final List<Color> _presetColors = const [
    Color(0xFF00E676),
    Color(0xFFFF4D6D),
    Color(0xFF29B6F6),
    Color(0xFFFFB300),
    Color(0xFFAB47BC),
    Color(0xFF26A69A),
  ];

  @override
  void initState() {
    super.initState();
    _selectedColor = widget.accent;
    _selectedWall = widget.wall;
    _selectedOpacity = widget.op;
    _selectedBlur = widget.bl;
    _loadRecycleBin();
  }

  Future<void> _loadRecycleBin() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _recycleBin = p.getStringList('recycle_bin') ?? [];
    });
  }

  Future<void> _pickWallpaper() async {
    final xf = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (xf == null || !mounted) return;
    setState(() => _selectedWall = xf.path);
    await widget.onSaveTheme(
      _selectedColor,
      _selectedWall,
      _selectedOpacity,
      _selectedBlur,
    );
  }

  Future<void> _clearWallpaper() async {
    setState(() => _selectedWall = null);
    await widget.onSaveTheme(
      _selectedColor,
      null,
      _selectedOpacity,
      _selectedBlur,
    );
  }

  Future<void> _applyThemeChanges() async {
    await widget.onSaveTheme(
      _selectedColor,
      _selectedWall,
      _selectedOpacity,
      _selectedBlur,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Theme settings saved'),
        backgroundColor: widget.accent,
      ),
    );
  }

  Future<void> _restoreFromBin(int index) async {
    if (index < 0 || index >= _recycleBin.length) return;
    final entry = _recycleBin[index];
    final parts = entry.split('|');
    final hiddenId = parts.isNotEmpty ? parts[0] : '';

    final p = await SharedPreferences.getInstance();
    final hidden = (p.getStringList('hidden_ids') ?? []).toSet();
    if (hiddenId.isNotEmpty) {
      hidden.remove(hiddenId);
      await p.setStringList('hidden_ids', hidden.toList());
    }

    _recycleBin.removeAt(index);
    await p.setStringList('recycle_bin', _recycleBin);
    if (!mounted) return;
    setState(() {});
    await widget.onRefresh();
  }

  Future<void> _clearBin() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('recycle_bin');
    if (!mounted) return;
    setState(() => _recycleBin = []);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 140),
      children: [
        Text(
          'Accent Color',
          style: TextStyle(
            color: widget.accent,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: _presetColors.map((c) {
            final active = _selectedColor.toARGB32() == c.toARGB32();
            return GestureDetector(
              onTap: () async {
                setState(() => _selectedColor = c);
                await widget.onSaveTheme(c, _selectedWall, _selectedOpacity, _selectedBlur);
              },
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: active ? Border.all(color: Colors.white, width: 3) : null,
                ),
                child: active ? const Icon(Icons.check, color: Colors.black) : null,
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        Text(
          'Wallpaper & Overlay',
          style: TextStyle(
            color: widget.accent,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: widget.accent),
                onPressed: _pickWallpaper,
                icon: const Icon(Icons.wallpaper, color: Colors.black),
                label: const Text('Choose Wallpaper', style: TextStyle(color: Colors.black)),
              ),
            ),
            if (_selectedWall != null) ...[
              const SizedBox(width: 10),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                onPressed: _clearWallpaper,
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Text('Dim Opacity: ${(_selectedOpacity * 100).round()}%'),
        Slider(
          activeColor: widget.accent,
          min: 0.0,
          max: 0.9,
          value: _selectedOpacity.clamp(0.0, 0.9),
          onChanged: (v) => setState(() => _selectedOpacity = v),
          onChangeEnd: (_) => _applyThemeChanges(),
        ),
        Text('Blur Sigma: ${_selectedBlur.toStringAsFixed(1)}'),
        Slider(
          activeColor: widget.accent,
          min: 0.0,
          max: 20.0,
          value: _selectedBlur.clamp(0.0, 20.0),
          onChanged: (v) => setState(() => _selectedBlur = v),
          onChangeEnd: (_) => _applyThemeChanges(),
        ),
        const Divider(height: 28, color: Colors.white24),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.refresh, color: widget.accent),
          title: const Text('Rescan Device Media'),
          subtitle: const Text('Refresh videos, songs, and folders'),
          onTap: () async {
            await widget.onRefresh();
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: const Text('Library refreshed'), backgroundColor: widget.accent),
            );
          },
        ),
        const Divider(height: 24, color: Colors.white24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recycle Bin (${_recycleBin.length})',
              style: TextStyle(
                color: widget.accent,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            if (_recycleBin.isNotEmpty)
              TextButton(
                onPressed: _clearBin,
                child: const Text('Empty Bin', style: TextStyle(color: Colors.redAccent)),
              ),
          ],
        ),
        if (_recycleBin.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('No hidden items in Recycle Bin', style: TextStyle(color: Colors.white54)),
          )
        else
          ...List.generate(_recycleBin.length, (i) {
            final parts = _recycleBin[i].split('|');
            final name = parts.length > 1 ? parts[1] : 'Hidden File';
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.restore_from_trash, color: widget.accent),
              title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: TextButton(
                onPressed: () => _restoreFromBin(i),
                child: Text('Restore', style: TextStyle(color: widget.accent)),
              ),
            );
          }),
        if (_selectedWall != null && File(_selectedWall!).existsSync())
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: _selectedBlur, sigmaY: _selectedBlur),
                child: Image.file(
                  File(_selectedWall!),
                  height: 110,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
