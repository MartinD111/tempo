import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/highway_section.dart';

/// Offline repository loading Slovenian average-speed sections from bundled JSON assets.
class SectionRepository {
  SectionRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const String assetPath = 'assets/data/slovenia_sections.json';

  final AssetBundle _bundle;
  List<HighwaySection>? _cache;

  Future<List<HighwaySection>> loadSections() async {
    if (_cache != null) return _cache!;
    final raw = await _bundle.loadString(assetPath);
    final decoded = jsonDecode(raw) as List<dynamic>;
    _cache = decoded
        .map(
          (dynamic item) =>
              HighwaySection.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
    return _cache!;
  }
}
