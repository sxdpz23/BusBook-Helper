import 'dart:convert';

import 'package:html/dom.dart';
import 'package:html/parser.dart';
import 'package:http/http.dart' as http;

final officialPortal = Uri.https('npublic.msrtcors.com', '/reservation-home', {
  'deviceType': 'browser',
  'faces-redirect': 'true',
});

class BusStop {
  const BusStop(this.id, this.label, {this.regionStops = const []});
  final String id, label;
  final List<BusStop> regionStops;
  bool get isRegion => regionStops.isNotEmpty;
  List<BusStop> get searchStops => isRegion ? regionStops : [this];

  factory BusStop.region(String query, List<BusStop> stops) {
    final title = query
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .map(
          (word) =>
              '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
        )
        .join(' ');
    final unique = <String, BusStop>{for (final stop in stops) stop.id: stop};
    final members = unique.values.toList(growable: false);
    return BusStop(
      'region:${query.trim().toLowerCase()}:${unique.keys.join(',')}',
      '$title region',
      regionStops: members,
    );
  }

  String get name {
    final parts = label.split('-');
    return parts.length >= 4
        ? parts.sublist(1, parts.length - 2).join('-').trim()
        : label;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    if (isRegion)
      'regionStops': regionStops.map((stop) => stop.toJson()).toList(),
  };

  factory BusStop.fromJson(Map<String, dynamic> json) => BusStop(
    json['id'] as String,
    json['label'] as String,
    regionStops: [
      for (final stop in json['regionStops'] as List? ?? const [])
        BusStop.fromJson(Map<String, dynamic>.from(stop as Map)),
    ],
  );
}

class BusOption {
  const BusOption(this.fields);
  final Map<String, String> fields;
  String get id => fields['id']!;
  String get type => fields['type']!;
  String get timing => fields['timing']!;
}

class MsrtcSearch {
  const MsrtcSearch();

  Future<List<BusOption>> busesForSelection(
    BusStop from,
    BusStop to,
    DateTime date,
  ) async {
    final pairs = [
      for (final origin in from.searchStops)
        for (final destination in to.searchStops)
          if (origin.id != destination.id) (origin, destination),
    ];
    final busesByJourney = <String, BusOption>{};
    Object? firstError;
    var successfulSearches = 0;

    // Keep pressure on the public service modest when both selections are regions.
    for (var start = 0; start < pairs.length; start += 4) {
      final end = (start + 4).clamp(0, pairs.length);
      final batch = await Future.wait([
        for (final pair in pairs.sublist(start, end))
          buses(pair.$1, pair.$2, date).then<(List<BusOption>?, Object?)>(
            (results) => (results, null),
            onError: (Object error) => (null, error),
          ),
      ]);
      for (final result in batch) {
        if (result.$1 == null) {
          firstError ??= result.$2;
          continue;
        }
        successfulSearches++;
        final pair = pairs[start + batch.indexOf(result)];
        for (final original in result.$1!) {
          final bus = BusOption({...original.fields,
            'fromId': pair.$1.id, 'fromLabel': pair.$1.label,
            'toId': pair.$2.id, 'toLabel': pair.$2.label,
          });
          final key = [
            bus.id,
            bus.fields['boarding'],
            bus.fields['arrival'],
            bus.timing,
          ].join('|');
          busesByJourney[key] = bus;
        }
      }
    }
    if (successfulSearches == 0 && firstError != null) throw firstError;
    return busesByJourney.values.toList(growable: false);
  }

  Future<List<BusStop>> stops(String query, {required bool origin}) async {
    if (const bool.fromEnvironment('dart.library.js_interop')) {
      final data = await _web('stops', {'q': query, 'origin': '$origin'});
      return [for (final item in data) BusStop(item['id']!, item['label']!)];
    }
    final session = _PortalSession();
    try {
      await session.start();
      final field = origin ? 'search:fromStopPojo' : 'search:toStopPojo';
      final result = await session.request(
        session.action,
        fields: {
          ...session.formFields,
          'javax.faces.partial.ajax': 'true',
          'javax.faces.source': field,
          'javax.faces.partial.execute': field,
          'javax.faces.partial.render': field,
          '${field}_query': query,
        },
        ajax: true,
      );
      final updates = RegExp(
        r'<update\b[^>]*>\s*<!\[CDATA\[([\s\S]*?)\]\]>',
      ).allMatches(result);
      if (!result.contains('<partial-response') ||
          result.contains('<error>') ||
          updates.isEmpty) {
        throw const FormatException('Unexpected MSRTC stop response');
      }
      return [
        for (final update in updates)
          for (final row in parseFragment(
            update[1],
          ).querySelectorAll('[data-item-value][data-item-label]'))
            BusStop(
              row.attributes['data-item-value']!,
              row.attributes['data-item-label']!,
            ),
      ];
    } finally {
      session.close();
    }
  }

  Future<List<BusOption>> buses(BusStop from, BusStop to, DateTime date) async {
    final day = '${date.day}'.padLeft(2, '0');
    final month = '${date.month}'.padLeft(2, '0');
    final dateText = '$day/$month/${date.year}';
    if (const bool.fromEnvironment('dart.library.js_interop')) {
      final data = await _web('buses', {
        'fromId': from.id,
        'fromLabel': from.label,
        'toId': to.id,
        'toLabel': to.label,
        'date': dateText,
      });
      return data.map(BusOption.new).toList();
    }
    final session = _PortalSession();
    try {
      await session.start();
      final submit = session.form
          .querySelector('[type=submit]')
          ?.attributes['name'];
      if (submit == null) {
        throw const FormatException('MSRTC search button missing');
      }
      final response = parse(
        await session.request(
          session.action,
          fields: {
            ...session.formFields,
            submit: '',
            'search:fromStopPojo_input': from.label,
            'search:fromStopPojo_hinput': from.id,
            'search:toStopPojo_input': to.label,
            'search:toStopPojo_hinput': to.id,
            'search:popup2_input': dateText,
          },
        ),
      );
      final results = response.getElementById(
        'datatable-avl-bus-services_data',
      );
      if (results == null) {
        final noBuses = response
            .querySelectorAll('script')
            .any(
              (script) => script.text.toLowerCase().contains(
                'searched bus services are not available at the moment',
              ),
            );
        if (noBuses) {
          return [];
        }
        throw const FormatException('MSRTC results unavailable');
      }
      return [
        for (final row in results.querySelectorAll('tr[data-ri]'))
          _parseBus(row),
      ];
    } finally {
      session.close();
    }
  }

  BusOption _parseBus(Element row) {
    final cells = row.children.where((cell) => cell.localName == 'td').toList();
    if (cells.length != 18) {
      throw const FormatException('MSRTC changed its bus results');
    }
    return BusOption({
      for (final (label, index) in [
        ('id', 0),
        ('type', 1),
        ('fare', 2),
        ('route', 10),
        ('boarding', 11),
        ('timing', 12),
        ('arrival', 13),
        ('duration', 14),
        ('seats', 16),
      ])
        label: _text(
          cells[index].querySelector('span, a, .duration-tab')?.text ??
              cells[index].text,
        ),
    });
  }

  Future<List<Map<String, String>>> _web(
    String method,
    Map<String, String> args,
  ) async {
    final isLocal =
        Uri.base.host == 'localhost' || Uri.base.host == '127.0.0.1';
    final relay = isLocal && Uri.base.port != 8765 && Uri.base.port != 8081
        ? Uri.parse('http://127.0.0.1:8765/api/msrtc/$method')
        : Uri.base.resolve('/api/msrtc/$method');
    final response = await http
        .get(relay.replace(queryParameters: args))
        .timeout(const Duration(seconds: 35));
    if (response.statusCode != 200) throw StateError('MSRTC lookup failed');
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as List;
    return [for (final item in data) Map<String, String>.from(item as Map)];
  }
}

String _text(String value) => value.replaceAll(RegExp(r'\s+'), ' ').trim();

class _PortalSession {
  final _client = http.Client();
  final _cookies = <String, String>{};
  late Element form;
  late Uri action;
  late Map<String, String> formFields;
  Uri _page = officialPortal;

  Future<void> start() async {
    final root = parse(await request(officialPortal));
    final element = root.querySelector('form[id="search"]');
    if (element == null) {
      throw const FormatException('MSRTC search form missing');
    }
    form = element;
    action = _page.resolve(form.attributes['action'] ?? '');
    formFields = {'search': 'search'};
    for (final input in form.querySelectorAll(
      'input[type=hidden][name][value]',
    )) {
      final name = input.attributes['name']!;
      if (!name.endsWith('_hinput')) {
        formFields[name] = input.attributes['value']!;
      }
    }
  }

  Future<String> request(
    Uri url, {
    Map<String, String>? fields,
    bool ajax = false,
  }) async {
    for (var hop = 0; hop < 5; hop++) {
      if (url.origin != officialPortal.origin) {
        throw StateError('Unexpected MSRTC host');
      }
      final req = http.Request(fields == null ? 'GET' : 'POST', url)
        ..followRedirects = false;
      if (_cookies.isNotEmpty) {
        req.headers['cookie'] = _cookies.values.join('; ');
      }
      if (ajax) {
        req.headers['Faces-Request'] = 'partial/ajax';
        req.headers['X-Requested-With'] = 'XMLHttpRequest';
      }
      if (fields != null) req.bodyFields = fields;
      final response = await _client
          .send(req)
          .timeout(const Duration(seconds: 15));
      final cookieHeader = response.headers['set-cookie'] ?? '';
      for (final match in RegExp(
        r'(?:^|,\s*)([^=;,\s]+)=([^;,]*)',
      ).allMatches(cookieHeader)) {
        _cookies[match[1]!] = '${match[1]}=${match[2]}';
      }
      final bytes = await response.stream.toBytes().timeout(
        const Duration(seconds: 15),
      );
      final location = response.headers['location'];
      if (response.statusCode >= 300 &&
          response.statusCode < 400 &&
          location != null) {
        url = url.resolve(location);
        if (response.statusCode != 307 && response.statusCode != 308) {
          fields = null;
        }
        continue;
      }
      if (response.statusCode != 200) {
        throw StateError('MSRTC returned ${response.statusCode}');
      }
      _page = url;
      return utf8.decode(bytes, allowMalformed: true);
    }
    throw StateError('Too many MSRTC redirects');
  }

  void close() => _client.close();
}
