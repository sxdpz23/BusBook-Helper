import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'msrtc_search.dart';
import 'passenger_bridge.dart';

const orange = Color(0xFFAD3F16);
const ink = Color(0xFF29241F);
const muted = Color(0xFF625B52);
const green = Color(0xFFE6EFD9);
const paper = Color(0xFFF8F7F4);
const line = Color(0xFFE6E3DE);
const ease = Cubic(.22, 1, .36, 1);
// All official pages use the platform's default persistent WebView cookie store.
final msrtcAccount = ValueNotifier<String?>(null);
final msrtcPersonalDetails = ValueNotifier<Map<String, String>>({});
void main() => runApp(const BusBookApp());

final msrtcAppListing = Uri.https('play.google.com', '/store/apps/details', {'id':'com.itms_consumer.msrtc.msrtc'});

Future<void> showBusInfo(BuildContext context, BusOption bus, DateTime? date) async {
  await showModalBottomSheet<void>(context:context,isScrollControlled:true,showDragHandle:true,builder:(context)=>SafeArea(child:SingleChildScrollView(
    padding:const EdgeInsets.all(24),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
      Text(bus.type,style:Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height:8),
      Text('Service ${bus.id}',style:const TextStyle(color:muted)),
      const SizedBox(height:24),
      DetailFields(values:{'Pickup':bus.fields['boarding'] ?? '', 'Alighting':bus.fields['arrival'] ?? '', 'Times':bus.timing, if(date!=null) 'Travel date':dateLabel(context,date), 'Fare':bus.fields['fare'] ?? '', 'Availability':bus.fields['seats'] ?? ''}),
      const SizedBox(height:24),
      FilledButton.icon(onPressed:()async{
        final opened=await launchUrl(msrtcAppListing,mode:LaunchMode.externalApplication,webOnlyWindowName:'_blank');
        if(!opened && context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not open the MSRTC app listing')));
      },icon:const Icon(Icons.android),label:const Text('MSRTC app on Google Play')),
      const SizedBox(height:12),
      OutlinedButton.icon(onPressed:()=>launchUrl(officialPortal,mode:LaunchMode.externalApplication,webOnlyWindowName:'_blank'),icon:const Icon(Icons.open_in_new),label:const Text('Continue on MSRTC website')),
      const SizedBox(height:12),
      const Text('On Google Play, use Open if MSRTC is installed. Search the same journey and match the service number in MSRTC.',style:TextStyle(color:muted,fontSize:13)),
    ]),
  )));
}

class BusBookApp extends StatefulWidget {
  const BusBookApp({super.key, this.today, this.search = const MsrtcSearch()});
  final DateTime? today;
  final MsrtcSearch search;
  @override
  State<BusBookApp> createState() => _BusBookAppState();
}

class _BusBookAppState extends State<BusBookApp> {
  bool contrast = false, reduceMotion = false;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'BusBook',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      iconTheme: const IconThemeData(size: 20, color: muted),
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(seedColor: orange).copyWith(
        primary: orange,
        onPrimary: Colors.white,
        surface: Colors.white,
        surfaceContainerLow: paper,
        surfaceContainerHighest: const Color(0xFFF0EFEB),
        secondaryContainer: green,
        onSecondaryContainer: ink,
        surfaceTint: Colors.transparent,
        onSurface: contrast ? Colors.black : ink,
        onSurfaceVariant: contrast ? Colors.black : muted,
      ),
      textTheme: TextTheme(
        headlineLarge: const TextStyle(
          fontSize: 32,
          height: 1.15,
          fontWeight: FontWeight.w500,
          color: ink,
        ),
        headlineMedium: const TextStyle(
          fontSize: 28,
          height: 1.2,
          fontWeight: FontWeight.w500,
          color: ink,
        ),
        titleLarge: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w500,
          color: ink,
        ),
        titleMedium: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w500,
          color: ink,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          height: 1.5,
          color: contrast ? Colors.black : ink,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          height: 1.5,
          color: contrast ? Colors.black : muted,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(fontFamily:'Roboto',fontSize: 20, fontWeight: FontWeight.w500, color: ink),
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent, showDragHandle: true),
      dialogTheme: const DialogThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent),
      listTileTheme: const ListTileThemeData(minVerticalPadding: 12, horizontalTitleGap: 16, iconColor: muted),
      chipTheme: ChipThemeData(backgroundColor: Colors.white, selectedColor: green, side: const BorderSide(color: line), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), labelStyle: const TextStyle(fontFamily:'Roboto',fontSize: 14, color: ink), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8)),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 56),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: contrast ? ink : line),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      ),
      dividerTheme: const DividerThemeData(color: line),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        elevation: 0,
        height: 80,
        indicatorColor: green,
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 12, color: ink, height: 1.25),
        ),
      ),
    ),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        disableAnimations:
            reduceMotion || MediaQuery.of(context).disableAnimations,
        highContrast: contrast || MediaQuery.of(context).highContrast,
      ),
      child: child!,
    ),
    home: HomePage(
      today: widget.today ?? DateTime.now(),
      search: widget.search,
      contrast: contrast,
      reduceMotion: reduceMotion,
      onContrast: (v) => setState(() => contrast = v),
      onMotion: (v) => setState(() => reduceMotion = v),
    ),
  );
}

Future<void> openOfficial(BuildContext context, {BusOption? bus, DateTime? date}) async {
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    await go(context, OfficialBookingPage(bus: bus, date: date));
    return;
  }
  try {
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        await supportsLaunchMode(LaunchMode.inAppBrowserView) &&
        await launchUrl(
          officialPortal,
          mode: LaunchMode.inAppBrowserView,
          browserConfiguration: const BrowserConfiguration(showTitle: true),
        )) {
      return;
    }
    if (!await launchUrl(
      officialPortal,
      mode: LaunchMode.externalApplication,
    )) {
      throw StateError('Browser unavailable');
    }
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'Could not open MSRTC. Copy the address and try your browser.',
        ),
        action: SnackBarAction(
          label: 'Copy link',
          onPressed: () =>
              Clipboard.setData(ClipboardData(text: officialPortal.toString())),
        ),
      ),
    );
  }
}

class OfficialBookingPage extends StatefulWidget {
  const OfficialBookingPage({super.key, this.bus, this.date, this.account = false, this.tickets = false, this.passengers = false, this.addPassenger = false});
  final BusOption? bus;
  final DateTime? date;
  final bool account;
  final bool tickets;
  final bool passengers, addPassenger;

  @override
  State<OfficialBookingPage> createState() => _OfficialBookingPageState();
}

class _OfficialBookingPageState extends State<OfficialBookingPage> {
  late final WebViewController controller;
  int progress = 0;
  String? error;
  bool submitted = false;
  bool selected = false;
  bool accountOpened = false;
  bool profileReturned = false;
  Timer? profilePoll;
  bool readingProfile = false;
  List<Map<String, String>>? liveTickets;
  String ticketCategory = 'Booked';
  String ticketFilter = 'All';
  bool readingTickets = false;
  bool showOfficialTickets = false;
  bool moreTickets = false;
  String ticketPageFingerprint = '';
  String? pendingTicketPdf;

  Future<void> downloadTicketPdf(String ticketNumber) async {
    final uri = Uri.tryParse(await controller.currentUrl() ?? '');
    if (uri?.scheme != 'https' || uri?.host != officialPortal.host) return;
    final id = jsonEncode(ticketNumber);
    final clicked = await controller.runJavaScriptReturningResult('''(() => {
      const id = $id;
      const table = [...document.querySelectorAll('table')].find(t => /ticket\\s*no/i.test(t.querySelector('thead')?.textContent || ''));
      if (!table) return false;
      const links = [...table.querySelectorAll('tbody a')].filter(n => n.textContent.trim() === id);
      if (links.length !== 1) return false;
      links[0].target = '_self';
      links[0].click(); return true;
    })()''');
    if (!mounted) return;
    if (clicked == true || clicked.toString() == 'true') {
      setState(() { pendingTicketPdf=ticketNumber; showOfficialTickets=true; });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Refresh the ticket list, then try Download PDF again.')));
    }
  }

  Future<void> printReadyTicket() async {
    final id = pendingTicketPdf;
    if (id == null || !mounted) return;
    final uri = Uri.tryParse(await controller.currentUrl() ?? '');
    if (uri?.scheme != 'https' || uri?.host != officialPortal.host) return;
    final encoded = jsonEncode(id);
    final ready = await controller.runJavaScriptReturningResult('''(() => {
      const text=document.body.innerText;
      return /your journey ticket|trip information/i.test(text) && text.includes($encoded) &&
        [...document.images].every(image => image.complete);
    })()''');
    if (ready != true && ready.toString() != 'true') return;
    pendingTicketPdf=null;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final platform = controller.platform as AndroidWebViewController;
        await const MethodChannel('busbook/ticket_print').invokeMethod<void>('printTicket', {'webViewId':platform.webViewIdentifier});
      } else {
        await controller.runJavaScript('window.print()');
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not open PDF saving. Try the Print button on the ticket page.')));
    }
  }

  Future<void> readLiveTickets() async {
    if (readingTickets || !mounted) return;
    readingTickets = true;
    try {
      final url = Uri.tryParse(await controller.currentUrl() ?? '');
      if (url?.scheme != 'https' || url?.host != officialPortal.host) return;
      final raw = await controller.runJavaScriptReturningResult(r'''
        (() => {
          const norm = s => (s || '').replace(/\s+/g,' ').trim();
          const table = [...document.querySelectorAll('table')].find(t => {
            const h = norm(t.querySelector('thead')?.textContent);
            return /ticket\s*no/i.test(h) && /departure|depart|booking/i.test(h);
          });
          if (!table) return JSON.stringify(null);
          const headers = [...table.querySelectorAll('thead th')].map(n => norm(n.textContent));
          const rows = [...table.querySelectorAll('tbody > tr')];
          const tickets = [];
          for (const row of rows) {
            const cells = [...row.children].filter(n => n.tagName === 'TD');
            if (cells.length < 4) continue;
            const fields = {};
            cells.forEach((n,i) => {
              const clone = n.cloneNode(true); clone.querySelectorAll('.ui-column-title').forEach(n => n.remove());
              fields[headers[i] || ('Field '+i)] = norm(clone.textContent);
            });
            const idKey = Object.keys(fields).find(k => /ticket\s*no/i.test(k));
            if (!idKey || !fields[idKey]) continue;
            tickets.push({pnr:fields[idKey],fields});
          }
          const next = [...document.querySelectorAll('.ui-paginator-next')].find(n => !n.classList.contains('ui-state-disabled') && n.getAttribute('aria-disabled') !== 'true');
          return JSON.stringify({tickets,more:!!next});
        })()
      ''');
      dynamic data = jsonDecode(raw.toString());
      if (data is String) data = jsonDecode(data);
      if (data == null || !mounted) return;
      final records = <Map<String,String>>[];
      for (final ticket in data['tickets'] as List) {
        final fields = Map<String,String>.from(ticket['fields'] as Map);
        String field(String pattern) => fields.entries.where((e) => RegExp(pattern, caseSensitive:false).hasMatch(e.key)).firstOrNull?.value ?? '';
        final action = field(r'action|status');
        final status = RegExp('completed',caseSensitive:false).hasMatch(action) ? 'Completed' : ticketCategory == 'Booked' ? 'Booked' : ticketCategory;
        records.add({'pnr': ticket['pnr'] as String, 'from':field(r'^from'), 'to':field(r'^to'), 'departure':field(r'depart'), 'fare':field(r'amt|amount|fare'),
          'status':status, 'text':fields.entries.map((e) => '${e.key}: ${e.value}').join('\n'), 'saved':DateTime.now().toIso8601String()});
      }
      final fingerprint = jsonEncode([ticketCategory, records.map((r) => [r['pnr'],r['text']]).toList(),data['more']]);
      if (fingerprint == ticketPageFingerprint) return;
      ticketPageFingerprint = fingerprint;
      setState(() { liveTickets = records; moreTickets = data['more'] == true; showOfficialTickets=false; });
      try {
        final cached = await OfflineTickets.read();
        for (final record in records) { cached.removeWhere((t) => t['pnr'] == record['pnr']); cached.add(record); }
        await OfflineTickets.write(cached);
      } catch (_) { /* Live tickets remain available if caching fails. */ }
    } finally { readingTickets = false; }
  }

  Future<void> loadTicketCategory(String category) async {
    final uri = Uri.tryParse(await controller.currentUrl() ?? '');
    if (uri?.host != officialPortal.host || uri?.scheme != 'https') return;
    final label = jsonEncode('$category Ticket Details');
    final clicked = await controller.runJavaScriptReturningResult('''(() => {
      const label = $label;
      const link = [...document.querySelectorAll('a,button')].find(n => n.textContent.replace(/\\s+/g,' ').trim().toLowerCase() === label.toLowerCase());
      if (!link) return false;
      link.click(); return true;
    })()''');
    if (clicked == true || clicked.toString() == 'true') {
      setState(() {ticketCategory=category; liveTickets=null; ticketFilter='All'; showOfficialTickets=true;});
    }
  }

  Widget nativeTickets() => PageBody(children: [
    Text('My tickets', style: Theme.of(context).textTheme.headlineLarge),
    const SizedBox(height: 12),
    Wrap(spacing: 8, children: [for(final category in ['Booked','Failed','Cancelled']) ChoiceChip(label:Text(category),selected:ticketCategory==category,onSelected:(_)=>loadTicketCategory(category))]),
    if (ticketCategory == 'Booked') Wrap(spacing:8,children:[for(final filter in ['All','Booked','Completed']) FilterChip(label:Text(filter),selected:ticketFilter==filter,onSelected:(_)=>setState(()=>ticketFilter=filter))]),
    const SizedBox(height: 16),
    const Text('Live MSRTC records · fetched tickets are kept available offline automatically.'),
    for(final ticket in liveTickets ?? <Map<String,String>>[]) if(ticketFilter=='All' || ticket['status']==ticketFilter)
      Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Surface(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Wrap(spacing:12,runSpacing:8,children:[Text('Ticket ${ticket['pnr']}',style:const TextStyle(color:muted,fontSize:13)),Text(ticket['status'] ?? '',style:const TextStyle(color:ink,fontSize:13,fontWeight:FontWeight.w500))]),
        const SizedBox(height:16),
        Text('${ticket['from']} to ${ticket['to']}',style:Theme.of(context).textTheme.titleLarge),
        const SizedBox(height:16),
        const RouteThread(),
        const SizedBox(height:16),
        DetailFields(values:{'Departure':ticket['departure'] ?? '', 'Fare':'₹${ticket['fare']}'}),
        const SizedBox(height:16),
        TextButton(onPressed:()=>go(context,Scaffold(appBar:AppBar(title:Text('Ticket ${ticket['pnr']}')),body:SingleChildScrollView(padding:const EdgeInsets.all(24),child:SelectableText(ticket['text']!)))),child:const Text('View details')),
        if(ticket['status'] != 'Failed') TextButton.icon(onPressed:()=>downloadTicketPdf(ticket['pnr']!),icon:const Icon(Icons.picture_as_pdf_outlined),label:const Text('Download PDF')),
      ]))),
    if (liveTickets?.isEmpty == true) const Text('No tickets on this MSRTC page.'),
    if(moreTickets) OutlinedButton(onPressed:()async{
      await controller.runJavaScript("document.querySelector('.ui-paginator-next:not(.ui-state-disabled)')?.click()");
    },child:const Text('Next page')),
    TextButton(onPressed:()=>setState(()=>showOfficialTickets=true),child:const Text('Open official ticket controls')),
  ]);

  @override
  void dispose() {
    profilePoll?.cancel();
    super.dispose();
  }

  Future<void> readPersonalDetails(String url) async {
    final uri = Uri.tryParse(url);
    if (!widget.account || uri?.scheme != 'https' || uri?.host != officialPortal.host) return;
    final raw = await controller.runJavaScriptReturningResult(r'''
      (() => {
        const norm = s => (s || '').replace(/\s+/g,' ').trim();
        const headings = [...document.querySelectorAll('h1,h2,h3,h4,legend')];
        const heading = headings.find(n => /^personal details$/i.test(norm(n.textContent)));
        if (!heading) return JSON.stringify(null);
        let root = heading.parentElement;
        while (root && !root.querySelector('input:not([type=hidden]),select')) root = root.parentElement;
        if (!root) return JSON.stringify(null);
        const details = {};
        for (const field of root.querySelectorAll('input,select,textarea')) {
          if (!field.getClientRects().length || ['hidden','password','submit','button','reset'].includes(field.type)) continue;
          let label = [...root.querySelectorAll('label')].find(n => n.htmlFor === field.id)?.textContent;
          if (!label) {
            const parent = field.closest('.form-group,.field,tr');
            label = parent?.querySelector('label,th')?.textContent;
          }
          if (!label) {
            let sibling = field.previousElementSibling;
            for (let i=0; sibling && i<3; i++,sibling=sibling.previousElementSibling) {
              if (/^(name|gender|date of birth|email|mobile no\.?|inactive)\s*:?$/i.test(norm(sibling.textContent))) { label = sibling.textContent; break; }
            }
          }
          label = norm(label).replace(/[:*]+$/,'').trim();
          if (!label || /password|otp|token|captcha/i.test(label)) continue;
          const value = field.type === 'checkbox' ? (field.checked?'Yes':'No') : field.tagName === 'SELECT' ? field.selectedOptions[0]?.textContent : field.value;
          details[label] = norm(value) || 'Not provided';
        }
        return JSON.stringify(Object.keys(details).length ? details : null);
      })()
    ''');
    dynamic data = jsonDecode(raw.toString());
    if (data is String) data = jsonDecode(data);
    if (data == null || !mounted) return;
    msrtcPersonalDetails.value = Map<String, String>.from(data as Map);
    if (!profileReturned) {
      profileReturned = true;
      Navigator.pop(context);
    }
  }
  bool openingPoints = false;
  bool editingPassenger = false;
  bool passengerPresented = false;
  List<Map<String,dynamic>>? passengerRecords;
  String? passengerLoadError;
  bool readingPassengers = false;
  int passengerAttempts = 0;

  Future<void> openNativePassengerFlow() async {
    if (!mounted || editingPassenger) return;
    if (!widget.addPassenger || passengerPresented) {
      await viewPassengers();
      return;
    }
    final ready = await controller.runJavaScriptReturningResult(widget.addPassenger
      ? r'''(() => {
          const ready = [...document.querySelectorAll('[role=dialog],.ui-dialog')].some(n => n.getClientRects().length && /passenger details|add passenger/i.test(n.textContent));
          if(ready) return true;
          if(!window.busBookAddingPassenger) {
            const button = [...document.querySelectorAll('button,a')].find(n => /^add\s*(?:new\s*)?passenger$/i.test(n.textContent.trim()));
            if(button) { window.busBookAddingPassenger=true; button.click(); }
          }
          return false;
        })()'''
      : r'''[...document.querySelectorAll('table')].some(n => /name/i.test(n.querySelector('thead')?.textContent || '') && /gender|birth|age/i.test(n.querySelector('thead')?.textContent || ''))''');
    if (ready != true && ready.toString() != 'true') return;
    passengerPresented=true;
    if(widget.addPassenger) { await editPassenger(); } else { await viewPassengers(); }
  }

  Future<void> startAddPassenger() async {
    final url = Uri.tryParse(await controller.currentUrl() ?? '');
    if(url?.host != officialPortal.host || url?.scheme != 'https') return;
    await controller.runJavaScript(r'''(() => {
      const dialog = [...document.querySelectorAll('[role=dialog],.ui-dialog')].find(n => n.getClientRects().length && /passenger/i.test(n.textContent));
      if (dialog) return;
      const button = [...document.querySelectorAll('a,button')].find(n => /^add\s*(?:new\s*)?passenger$/i.test(n.textContent.trim()));
      if(button) button.click();
    })()''');
    await Future<void>.delayed(const Duration(milliseconds:500));
    if(mounted) await editPassenger();
  }

  Future<void> viewPassengers({Map<String,dynamic>? chosen}) async {
    if (readingPassengers) return;
    final uri = Uri.tryParse(await controller.currentUrl() ?? '');
    if (uri?.scheme != 'https' || uri?.host != officialPortal.host) return;
    readingPassengers=true;
    try {
      final raw = await controller.runJavaScriptReturningResult(readPassengersScript);
      dynamic data = jsonDecode(raw.toString());
      if (data is String) data = jsonDecode(data);
      if (!mounted) return;
      if (data == null) {
        passengerAttempts++;
        if(passengerAttempts >= 15) setState(() => passengerLoadError = 'Could not load the passenger list. Refresh or sign in again.');
        return;
      }
      final records = [for(final row in data as List) Map<String,dynamic>.from(row as Map)];
      setState(() { passengerRecords=records; passengerLoadError=null; });
      if (chosen == null) return;
      final latest = Uri.tryParse(await controller.currentUrl() ?? '');
      if (latest?.host != officialPortal.host || latest?.scheme != 'https') return;
      final payload = jsonEncode({'key':chosen['key'],'signature':chosen['signature']});
      final clicked = await controller.runJavaScriptReturningResult('''(() => {
        const d = $payload;
        const record = (window.busBookPassengers || []).find(p => p.key === d.key && p.signature === d.signature);
        const row = document.querySelector('[data-busbook-passenger="'+d.key+'"]');
        const button = row?.querySelector('[data-busbook-edit="'+d.key+'"]');
        if (!record || !button || !button.getClientRects().length) return false;
        const norm = s => (s || '').replace(/\\s+/g,' ').trim();
        const headers = [...row.closest('table').querySelectorAll('thead th')].map(n => norm(n.textContent));
        const details = [...row.children].filter(n => n.tagName === 'TD').map((cell,i) => {
          const clone = cell.cloneNode(true);
          clone.querySelectorAll('a,button,input,.ui-column-title').forEach(n => n.remove());
          return {label:headers[i] || 'Details',value:norm(clone.textContent)};
        }).filter(item => item.value && !/action|edit|delete/i.test(item.label));
        if (JSON.stringify(details) !== d.signature) return false;
        button.click(); return true;
      })()''');
      if (clicked != true && clicked.toString() != 'true') throw StateError('Passenger list changed');
      // The edit dialog is usually opened by an AJAX update.
      for (var attempt = 0; attempt < 12 && mounted; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        final ready = await controller.runJavaScriptReturningResult(r'''[...document.querySelectorAll('[role=dialog],.ui-dialog')].some(n => n.getClientRects().length && /passenger details|edit passenger|update passenger|add passenger/i.test(n.textContent))''');
        if (ready == true || ready.toString() == 'true') { await editPassenger(); return; }
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Once MSRTC opens the passenger dialog, tap Fill passenger details.')));
    } catch (_) {
      if (mounted) setState(() => passengerLoadError = 'Could not refresh passengers. Please try again.');
    } finally {
      readingPassengers=false;
    }
  }

  Future<void> editPassenger() async {
    if (editingPassenger) return;
    final uri = Uri.tryParse(await controller.currentUrl() ?? '');
    if (uri?.scheme != 'https' || uri?.host != officialPortal.host) return;
    editingPassenger = true;
    final controllers = <String, TextEditingController>{};
    try {
      final raw = await controller.runJavaScriptReturningResult(r'''
        (() => {
          const visible = n => n.getClientRects().length && getComputedStyle(n).visibility !== 'hidden';
          const dialogs = [...document.querySelectorAll('[role=dialog],.ui-dialog')].filter(visible);
          const dialog = dialogs.find(n => /add passenger|edit passenger|update passenger|passenger details/i.test(n.textContent));
          if (!dialog) return JSON.stringify(null);
          if (!dialog.id) return JSON.stringify(null);
          const fields = [...dialog.querySelectorAll('input,select,textarea')]
            .filter(n => !n.disabled && !['hidden','password','button','submit','reset','checkbox'].includes(n.type))
            .filter(n => n.tagName === 'SELECT' || n.type === 'radio' || (!n.closest('.ui-selectonemenu,.ui-helper-hidden-accessible') && n.getAttribute('role') !== 'combobox'));
          fields.forEach((n,i) => { if (!n.id) n.id='busbook-passenger-field-'+i; });
          const result = [];
          const radioNames = new Set();
          for (const n of fields) {
            if (n.type === 'radio' && radioNames.has(n.name)) continue;
            let label = [...dialog.querySelectorAll('label')].find(l => l.htmlFor === n.id)?.textContent;
            const row = n.closest('tr');
            if (row) label = row.querySelector('td')?.textContent || label;
            label = (label || n.placeholder || n.name || n.id).replace(/\s+/g,' ').trim();
            const hint = label+' '+n.name+' '+n.id;
            if (/birth|dob/i.test(hint)) label='Date of birth';
            else if (/concession/i.test(hint)) label='Concession';
            else if (/proof.*detail|rfid|identity.*number/i.test(hint)) label='Proof details';
            else if (/proof/i.test(hint)) label='Identity proof';
            else if (/gender|sex/i.test(hint)) label='Gender';
            else if (/name/i.test(hint)) label='Name';
            if (n.type === 'radio') {
              radioNames.add(n.name);
              const radios = fields.filter(r => r.type === 'radio' && r.name === n.name);
              result.push({id:n.id,label:'Gender',kind:'choice',value:radios.find(r => r.checked)?.id || '',options:radios.map(r => ({value:r.id,label:([...dialog.querySelectorAll('label')].find(l => l.htmlFor === r.id)?.textContent || r.value).trim()}))});
            } else if (n.tagName === 'SELECT') {
              result.push({id:n.id,label,kind:'choice',value:n.value,options:[...n.options].filter(o => !o.disabled).map(o => ({value:o.value,label:o.text.trim()}))});
            } else if (visible(n) || label === 'Name') {
              result.push({id:n.id,label,kind:/birth|dob/i.test(label+' '+n.id)?'date':'text',value:n.value,options:[],placeholder:n.placeholder||''});
            }
          }
          // Some layouts omit an id/label for the first name input.
          if (!result.some(f => f.label === 'Name')) {
            const candidate = fields.find(n => ['text',''].includes(n.type) && !n.closest('.ui-selectonemenu,.ui-helper-hidden-accessible') && !/date|dob|birth|proof|rfid/i.test(n.id+' '+n.name));
            if (candidate) result.unshift({id:candidate.id,label:'Name',kind:'text',value:candidate.value,options:[]});
          }
          const unique = result.filter((f,i) => result.findIndex(other => other.label === f.label && other.kind === f.kind) === i);
          const buttons = [...dialog.querySelectorAll('button,input[type=submit],a')];
          const submit = buttons.find(n => /^(update|save|add passenger)$/i.test((n.textContent || n.value || '').trim()));
          if (!submit || !submit.id || !result.length) return JSON.stringify(null);
          return JSON.stringify({dialog:dialog.id,submit:submit.id,fields:unique});
        })()
      ''');
      dynamic data = jsonDecode(raw.toString());
      if (data is String) data = jsonDecode(data);
      if (!mounted) return;
      if (data == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Open Add Passenger in the master list first, then tap Fill passenger details.')));
        return;
      }
      final fields = (data['fields'] as List).cast<Map<String, dynamic>>();
      if (!fields.any((field) => field['label'] == 'Name')) throw StateError('Name mapping unavailable');
      fields.sort((a,b) => (a['label']=='Name' ? 0 : 1).compareTo(b['label']=='Name' ? 0 : 1));
      final formKey = GlobalKey<FormState>();
      final values = <String, String>{};
      for (final field in fields) {
        values[field['id'] as String] = field['value'] as String;
        if (field['kind'] != 'choice') controllers[field['id'] as String] = TextEditingController(text: field['value'] as String);
      }
      final accepted = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true,
        builder: (context) => StatefulBuilder(builder: (context, update) => SafeArea(child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Passenger details', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            const Text('Details will be sent to your MSRTC account. MSRTC confirms the saved passenger.'),
            const SizedBox(height: 20),
            for (final field in fields) Padding(padding: const EdgeInsets.only(bottom: 16), child:
              field['kind'] == 'choice'
                ? DropdownButtonFormField<String>(isExpanded: true,
                    initialValue: (field['options'] as List).any((o) => o['value'] == values[field['id']]) ? values[field['id']] : null,
                    decoration: InputDecoration(labelText: field['label'] as String),
                    items: [for (final option in field['options']) DropdownMenuItem<String>(value: option['value'] as String, child: Text(option['label'] as String))],
                    onChanged: (value) => values[field['id'] as String] = value ?? '')
                : TextFormField(controller: controllers[field['id']],
                    validator: field['label']=='Name' ? (value) => (value?.trim().length ?? 0)<2 || (value?.trim().length ?? 0)>30 ? 'Enter a name between 2 and 30 characters' : null : null,
                    autocorrect: false,
                    decoration: InputDecoration(labelText: field['label'] as String, hintText: field['kind'] == 'date' ? 'Use the date format shown by MSRTC' : null),
                    keyboardType: field['kind'] == 'date' ? TextInputType.datetime : TextInputType.text)),
            FilledButton(onPressed: () { if(formKey.currentState!.validate()) Navigator.pop(context, true); }, child: const Text('Save passenger')),
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ]))),
        ))));
      if (accepted != true) return;
      for (final entry in controllers.entries) { values[entry.key] = entry.value.text.trim(); }
      final current = Uri.tryParse(await controller.currentUrl() ?? '');
      if (current?.host != officialPortal.host || current?.scheme != 'https') return;
      final payload = jsonEncode({'dialog':data['dialog'],'submit':data['submit'],'values':values});
      final applied = await controller.runJavaScriptReturningResult('''(() => {
        const d = $payload;
        const dialog = document.getElementById(d.dialog);
        const button = document.getElementById(d.submit);
        if (!dialog || !button || !dialog.contains(button) || !dialog.getClientRects().length) return false;
        for (const [id,value] of Object.entries(d.values)) {
          const n = document.getElementById(id);
          if (!n || !dialog.contains(n)) return false;
          if (n.type === 'radio') {
            const selected = document.getElementById(value);
            if (!selected || selected.name !== n.name || !dialog.contains(selected)) return false;
          } else if (n.tagName === 'SELECT' && ![...n.options].some(o => o.value === value)) return false;
        }
        for (const [id,value] of Object.entries(d.values)) {
          const n = document.getElementById(id);
          if (n.type === 'radio') { document.getElementById(value).click(); }
          else { n.value=value; n.dispatchEvent(new Event('input',{bubbles:true})); n.dispatchEvent(new Event('change',{bubbles:true})); }
        }
        button.click();
        return true;
      })()''');
      if(applied == true || applied.toString() == 'true') {
        await Future<void>.delayed(const Duration(seconds:1));
        final feedback = await controller.runJavaScriptReturningResult(r'''JSON.stringify([...document.querySelectorAll('.ui-messages-error,.ui-message-error,.ui-growl-message,.ui-messages-info')].filter(n => n.getClientRects().length).map(n => n.textContent.replace(/\s+/g,' ').trim()).join('\n'))''');
        dynamic message = jsonDecode(feedback.toString());
        if(message is String && message.startsWith('"')) { message=jsonDecode(message); }
        if(mounted) await showDialog<void>(context:context,builder:(context)=>AlertDialog(title:const Text('Passenger update'),content:Text(message is String && message.trim().isNotEmpty ? message : 'Submitted to MSRTC. Refresh the passenger list to verify your changes.'),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('OK'))]));
      } else if(mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('The passenger form changed. Reopen it and try again.')));
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open the passenger form. You can continue using MSRTC below.')));
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      for (final input in controllers.values) { input.dispose(); }
      editingPassenger = false;
    }
  }

  Future<void> chooseJourneyPoints() async {
    if (openingPoints || !mounted) return;
    final uri = Uri.tryParse(await controller.currentUrl() ?? '');
    if (uri?.host != officialPortal.host || uri?.scheme != 'https') return;
    final raw = await controller.runJavaScriptReturningResult(r'''
      (() => {
        const fields = [...document.querySelectorAll('select')].filter(n => !n.disabled);
        const describe = n => [n.id,n.name,...[...document.querySelectorAll('label')].filter(l => l.htmlFor === n.id).map(l => l.textContent)].join(' ');
        const boarding = fields.filter(n => /boarding|pickup|pick.up/i.test(describe(n)) && !/alight|drop/i.test(describe(n)));
        const alighting = fields.filter(n => /alight|dropping|drop.off/i.test(describe(n)));
        if (boarding.length !== 1 || alighting.length !== 1) return JSON.stringify(null);
        const read = n => ({id:n.id, value:n.value, options:[...n.options].filter(o => !o.disabled && o.value && o.value !== '-1' && !/^select/i.test(o.text.trim())).map(o => ({value:o.value,label:o.text.trim()}))});
        return JSON.stringify({boarding:read(boarding[0]),alighting:read(alighting[0])});
      })()
    ''');
    dynamic data = jsonDecode(raw.toString());
    if (data is String) data = jsonDecode(data);
    if (!mounted) return;
    if (data == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Open the selected trip’s pickup and alighting step first. You can also use MSRTC’s controls below.')));
      return;
    }
    openingPoints = true;
    try {
      String? boarding, alighting;
      final accepted = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (context) => StatefulBuilder(builder: (context, update) => SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Your pickup & alighting points', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 20),
        for (final key in ['boarding','alighting']) ...[
          DropdownButtonFormField<String>(isExpanded: true,
            decoration: InputDecoration(labelText: key == 'boarding' ? 'Pickup point' : 'Alighting point'),
            items: [for (final option in data[key]['options']) DropdownMenuItem(value: option['value'] as String, child: Text(option['label'] as String))],
            onChanged: (value) => update(() { if (key == 'boarding') {boarding = value;} else {alighting = value;} })),
          const SizedBox(height: 16),
        ],
        FilledButton(onPressed: boarding == null || alighting == null ? null : () => Navigator.pop(context, true), child: const Text('Use these points')),
      ])))));
      if (accepted != true) return;
      final payload = jsonEncode({'boarding': {'id': data['boarding']['id'], 'value': boarding}, 'alighting': {'id':data['alighting']['id'], 'value':alighting}});
      final result = await controller.runJavaScriptReturningResult('''(() => {
        const d = $payload;
        for (const field of Object.values(d)) {
          const n = document.getElementById(field.id);
          if (!n || ![...n.options].some(o => o.value === field.value)) return false;
        }
        for (const field of Object.values(d)) {
          const n = document.getElementById(field.id);
          n.value = field.value;
          n.dispatchEvent(new Event('change', {bubbles:true}));
        }
        return true;
      })()''');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result == true || result.toString() == 'true' ? 'Points selected. Review and continue on MSRTC below.' : 'The points changed. Please select them on MSRTC below.')));
    } finally { openingPoints = false; }
  }
  static const credentialsStore = FlutterSecureStorage();

  Future<void> saveOfflineTicket() async {
    try {
      final uri = Uri.tryParse(await controller.currentUrl() ?? '');
      if (uri?.scheme != 'https' || uri?.host != officialPortal.host) return;
      final result = await controller.runJavaScriptReturningResult(r'''
        (() => {
          const clone = document.body.cloneNode(true);
          clone.querySelectorAll('input,textarea,script,style,nav,header,footer').forEach(n => n.remove());
          return JSON.stringify({text: clone.innerText || clone.textContent || ''});
        })()
      ''');
      dynamic data = jsonDecode(result.toString());
      if (data is String) data = jsonDecode(data);
      final text = (data['text'] as String).replaceAll(RegExp(r'[ \t]+'), ' ').trim();
      final pnr = RegExp(r'(?:PNR|ticket\s*(?:number|no\.?))\s*[:#-]?\s*([A-Z0-9]{6,25})', caseSensitive: false).firstMatch(text);
      if (pnr == null || text.length > 100000) {
        throw StateError('Open one ticket first');
      }
      if (!mounted) return;
      final accepted = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
        title: const Text('Save ticket on this device?'),
        content: Text('Ticket ${pnr[1]} will be available offline, including the passenger details shown on this page. It remains here until you delete it.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save offline'))],
      ));
      if (accepted != true) return;
      final tickets = await OfflineTickets.read();
      tickets.removeWhere((ticket) => ticket['pnr'] == pnr[1]);
      tickets.insert(0, {'pnr': pnr[1]!, 'text': text, 'saved': DateTime.now().toIso8601String()});
      await OfflineTickets.write(tickets);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ticket saved for offline access.')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Open an individual MSRTC ticket showing its PNR, then try Save offline again.')));
    }
  }

  Future<void> savedLogin() async {
    final username = TextEditingController();
    final password = TextEditingController();
    try {
      final saved = await credentialsStore.read(key: 'msrtc_credentials');
      if (saved != null) {
        final data = jsonDecode(saved) as Map<String, dynamic>;
        username.text = data['username'] as String;
        password.text = data['password'] as String;
      }
      if (!mounted) return;
      var remember = saved != null;
      final action = await showDialog<String>(
        context: context,
        builder: (context) => StatefulBuilder(builder: (context, update) => AlertDialog(
          title: const Text('MSRTC login'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: username, autocorrect: false, enableSuggestions: false,
              decoration: const InputDecoration(labelText: 'MSRTC username')),
            const SizedBox(height: 12),
            TextField(controller: password, obscureText: true, autocorrect: false, enableSuggestions: false,
              decoration: const InputDecoration(labelText: 'Password')),
            CheckboxListTile(contentPadding: EdgeInsets.zero,
              title: const Text('Remember login on this device'),
              subtitle: const Text('Saved in encrypted device storage. You complete login on MSRTC.'),
              value: remember, onChanged: (value) => update(() => remember = value ?? false)),
          ])),
          actions: [
            if (saved != null) TextButton(onPressed: () => Navigator.pop(context, 'forget'), child: const Text('Forget saved login')),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, 'fill'), child: const Text('Fill login')),
          ],
        )),
      );
      if (action == 'forget') {
        await credentialsStore.delete(key: 'msrtc_credentials');
      } else if (action == 'fill') {
        if (username.text.trim().isEmpty || password.text.isEmpty) return;
        // Check the current origin before sending credentials to page JavaScript.
        final current = Uri.tryParse(await controller.currentUrl() ?? '');
        if (current?.scheme != 'https' || current?.host != officialPortal.host) {
          throw StateError('Open the official MSRTC login page first.');
        }
        final payload = jsonEncode({'username': username.text.trim(), 'password': password.text});
        final filled = await controller.runJavaScriptReturningResult('''
          (() => {
            const d = $payload;
            const passwords = [...document.querySelectorAll('input[type=password]')]
              .filter(n => n.getClientRects().length && !n.disabled);
            if (passwords.length !== 1) return false;
            const p = passwords[0];
            const inputs = [...(p.form || document).querySelectorAll('input')];
            const u = inputs.find(n => /user|login|email/i.test(n.name + ' ' + n.id) &&
              ['text', 'email', 'tel'].includes(n.type) && n.getClientRects().length && !n.disabled);
            if (!u) return false;
            for (const [input,value] of [[u,d.username],[p,d.password]]) {
              input.value = value;
              input.dispatchEvent(new Event('input', {bubbles:true}));
              input.dispatchEvent(new Event('change', {bubbles:true}));
            }
            return true;
          })()
        ''');
        if (filled != true && filled.toString() != 'true') {
          throw StateError('Open the MSRTC login form, then tap Saved login again.');
        }
        if (remember) {
          await credentialsStore.write(key: 'msrtc_credentials', value: payload);
        } else {
          await credentialsStore.delete(key: 'msrtc_credentials');
        }
      }
    } catch (_) {
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not fill or save login. Open the official login form and try again.'),
      ));
      }
    } finally {
      // Wait for the closing dialog animation before disposing its fields.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      username.dispose();
      password.dispose();
    }
  }

  Future<void> syncAccount(String url) async {
    if (Uri.tryParse(url)?.host != officialPortal.host) return;
    final value = await controller.runJavaScriptReturningResult(r'''
      (() => {
        const text = document.body.innerText;
        const controls = [...document.querySelectorAll('a,button,input[type=submit]')];
        const signedIn = controls.some(n => /^(log\s*out|sign\s*out)$/i.test((n.textContent || n.value || '').trim()));
        const welcome = text.match(/(?:welcome|hello)\s*[,!:]?\s*([^\n]{2,60})/i);
        return JSON.stringify({signedIn, name: signedIn && welcome ? welcome[1].trim() : null});
      })()
    ''');
    dynamic decoded = jsonDecode(value.toString());
    if (decoded is String) decoded = jsonDecode(decoded);
    msrtcAccount.value = decoded['signedIn'] == true
        ? (decoded['name'] as String? ?? 'MSRTC account') : null;
    if (decoded['signedIn'] != true) msrtcPersonalDetails.value = {};
    if ((!widget.account && !widget.tickets && !widget.passengers) || accountOpened) return;
    if ((widget.tickets || widget.passengers) && decoded['signedIn'] != true) {
      await controller.runJavaScript(r'''(() => {
        const login = [...document.querySelectorAll('a,button')].find(n => /^(log\s*in|sign\s*in)$/i.test(n.textContent.trim()));
        if (login) login.click();
      })()''');
      return;
    }
    accountOpened = true;
    if (widget.passengers) {
      await controller.runJavaScript(r'''(() => {
        const link = [...document.querySelectorAll('a,button')].find(n => /passenger\s*master|master\s*(?:passenger|list)|my\s*passengers/i.test(n.textContent.trim()));
        if (link) link.click();
      })()''');
      return;
    }
    if (widget.tickets) {
      await controller.runJavaScript(r'''(() => {
        const controls = [...document.querySelectorAll('a,button')];
        const tickets = controls.find(n => /^booked ticket details$/i.test(n.textContent.trim())) || controls.find(n => /my tickets|my bookings|booking history|ticket history|booked tickets/i.test(n.textContent.trim()));
        if (tickets) tickets.click();
      })()''');
      return;
    }
    await controller.runJavaScript(r'''
      (() => {
        const controls = [...document.querySelectorAll('a,button')];
        const profile = controls.find(n => /^(my\s+profile|profile|my\s+account)$/i.test(n.textContent.trim()));
        const login = controls.find(n => /^(log\s*in|sign\s*in)$/i.test(n.textContent.trim()));
        const target = profile || login;
        if (target) target.click();
      })()
    ''');
  }

  Future<void> advanceBooking(String url) async {
    final bus = widget.bus;
    final date = widget.date;
    if (bus == null || date == null || Uri.tryParse(url)?.host != officialPortal.host) return;
    final data = jsonEncode({...bus.fields,
      'date': '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}',
    });
    if (!submitted) {
      final result = await controller.runJavaScriptReturningResult('''
        (() => {
          const d = $data;
          const form = document.getElementById('search');
          if (!form || !d.fromId || !d.toId) return false;
          const values = {
            'search:fromStopPojo_input': d.fromLabel,
            'search:fromStopPojo_hinput': d.fromId,
            'search:toStopPojo_input': d.toLabel,
            'search:toStopPojo_hinput': d.toId,
            'search:popup2_input': d.date
          };
          for (const [id,value] of Object.entries(values)) {
            const input = document.getElementById(id);
            if (!input) return false;
            input.value = value;
          }
          const button = form.querySelector('[type=submit]');
          if (!button) return false;
          button.click();
          return true;
        })()
      ''');
      submitted = result == true || result.toString() == 'true';
      return;
    }
    if (selected) return;
    final result = await controller.runJavaScriptReturningResult('''
      (() => {
        const d = $data;
        const normalize = value => (value || '').replace(/\\s+/g, ' ').trim();
        const selectTrip = () => {
          if (window.busBookTripSelected) return true;
          const rows = document.querySelectorAll('[id="datatable-avl-bus-services_data"] tr[data-ri]');
          const matches = [...rows].filter(row => {
            const cell = row.querySelector('td');
            if (!cell) return false;
            // Responsive tables prepend a column label to the cell text.
            const values = [...cell.querySelectorAll('span,a')]
              .map(node => normalize(node.textContent));
            return values.includes(normalize(d.id)) ||
              normalize(cell.textContent) === normalize(d.id);
          });
          if (matches.length !== 1) return false;
          const buttons = [...matches[0].querySelectorAll('button,a,input[type=submit],input[type=button]')];
          const button = buttons.find(b =>
            /select\\s+trip/i.test(normalize(b.textContent || b.value)));
          if (!button || button.disabled) return false;
          window.busBookTripSelected = true;
          button.click();
          return true;
        };
        if (selectTrip()) return true;
        if (!window.busBookTripObserver) {
          const observer = new MutationObserver(() => {
            if (selectTrip()) observer.disconnect();
          });
          window.busBookTripObserver = observer;
          observer.observe(document.body, {childList: true, subtree: true});
          setTimeout(() => {
            observer.disconnect();
            window.busBookTripObserver = null;
          }, 30000);
        }
        return false;
      })()
    ''');
    selected = result == true || result.toString() == 'true';
  }

  @override
  void initState() {
    super.initState();
    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('BusBookTicket', onMessageReceived: (message) async {
        try {
          final uri = Uri.tryParse(await controller.currentUrl() ?? '');
          if (uri?.host != officialPortal.host || uri?.scheme != 'https') return;
          final data = jsonDecode(message.message) as Map<String, dynamic>;
          final bytes = base64Decode(data['base64'] as String);
          if (bytes.length > 15000000 || bytes.length < 5 || utf8.decode(bytes.take(5).toList(), allowMalformed: true) != '%PDF-') return;
          final directory = await getTemporaryDirectory();
          final file = File('${directory.path}/msrtc-ticket-${DateTime.now().millisecondsSinceEpoch}.pdf');
          await file.writeAsBytes(bytes, flush: true);
          await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], text: 'MSRTC ticket'));
        } catch (_) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not download ticket. Open your ticket and try again.')));
        }
      })
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (url) async {
          try { await readPersonalDetails(url); } catch (_) { /* The official profile stays available if its layout changes. */ }
          if (!mounted || profileReturned) return;
          if (widget.passengers && widget.addPassenger && Uri.tryParse(url)?.host == officialPortal.host) {
            await controller.runJavaScript(r'''(() => {
              if (window.busBookAddingPassenger) return;
              const link = [...document.querySelectorAll('a,button')].find(n => /^add\s*(?:new\s*)?passenger$/i.test(n.textContent.trim()));
              if (link) { window.busBookAddingPassenger = true; link.click(); }
            })()''');
          }
          if (Uri.tryParse(url)?.host == officialPortal.host) {
            await controller.runJavaScript(r'''
              (() => {
                if (window.busBookDownloadInstalled) return;
                window.busBookDownloadInstalled = true;
                document.addEventListener('click', async event => {
                  const link = event.target.closest('a[href]');
                  if (!link || !(/\.pdf(?:\?|$)/i.test(link.href) || link.hasAttribute('download'))) return;
                  if (new URL(link.href).origin !== location.origin && !link.href.startsWith('blob:')) return;
                  event.preventDefault();
                  try {
                    const response = await fetch(link.href, {credentials:'include'});
                    if (!response.ok) return;
                    const blob = await response.blob();
                    if (blob.size > 15000000) return;
                    const reader = new FileReader();
                    reader.onload = () => BusBookTicket.postMessage(JSON.stringify({base64: reader.result.split(',')[1]}));
                    reader.readAsDataURL(blob);
                  } catch (_) {}
                }, true);
              })()
            ''');
          }
          try { await syncAccount(url); } catch (_) { /* Keep the official page usable. */ }
          try { await advanceBooking(url); } catch (_) {
            if (mounted) setState(() => error = 'Continue your journey on the MSRTC page below.');
          }
        },
        onProgress: (value) {
          if (mounted) setState(() => progress = value);
        },
        onPageStarted: (_) {
          if (mounted) setState(() => error = null);
        },
        onWebResourceError: (failure) {
          if (mounted && failure.isForMainFrame == true) {
            setState(() => error = 'Could not load the booking page.');
          }
        },
        onNavigationRequest: (request) async {
          final uri = Uri.tryParse(request.url);
          if (uri == null) return NavigationDecision.prevent;
          if (uri.scheme == 'https' || uri.scheme == 'about') {
            return NavigationDecision.navigate;
          }
          // Payment apps use their own URI schemes.
          if (uri.scheme != 'http' && uri.scheme != 'javascript' &&
              uri.scheme != 'file' && uri.scheme != 'data') {
            try {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            } catch (_) {
              if (mounted) { ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Could not open the payment app. Try another payment method.')),
              );
              }
            }
          }
          return NavigationDecision.prevent;
        },
      ))
      ..loadRequest(officialPortal);
    if (widget.account) {
      profilePoll = Timer.periodic(const Duration(seconds: 1), (_) async {
        if (readingProfile || !mounted || profileReturned) return;
        readingProfile = true;
        try {
          await readPersonalDetails(await controller.currentUrl() ?? '');
        } catch (_) { /* Account navigation can replace the document mid-read. */ }
        finally { readingProfile = false; }
      });
    }
    if (widget.tickets) {
      profilePoll = Timer.periodic(const Duration(seconds: 1), (_) async {
        try { await printReadyTicket(); await readLiveTickets(); } catch (_) { /* Login and page changes may interrupt a read. */ }
      });
    }
    if(widget.passengers) {
      profilePoll = Timer.periodic(const Duration(seconds:1), (_) async {
        try { await openNativePassengerFlow(); } catch (_) { /* Wait for the account page to finish loading. */ }
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.passengers ? 'Passenger master list' : widget.tickets ? 'My MSRTC tickets' : widget.account ? 'My MSRTC account' : 'MSRTC booking'),
      leading: IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back),
        onPressed: () async {
          if (await controller.canGoBack()) {
            await controller.goBack();
          } else if (context.mounted) {
            Navigator.pop(context);
          }
        },
      ),
      actions: [
        if (widget.bus != null) IconButton(tooltip: 'Choose pickup and alighting', onPressed: chooseJourneyPoints, icon: const Icon(Icons.transfer_within_a_station)),
        if (widget.tickets && liveTickets != null) IconButton(tooltip: 'Show tickets in app', onPressed: () => setState(()=>showOfficialTickets=false), icon: const Icon(Icons.confirmation_number_outlined)),
        IconButton(tooltip: 'Saved login', onPressed: savedLogin, icon: const Icon(Icons.key_outlined)),
        IconButton(tooltip: 'Reload page', onPressed: () => controller.reload(), icon: const Icon(Icons.refresh)),
        IconButton(tooltip: 'Open in browser', onPressed: () => launchUrl(officialPortal, mode: LaunchMode.externalApplication), icon: const Icon(Icons.open_in_browser)),
        IconButton(tooltip: 'Close booking', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
      ],
    ),
    body: SafeArea(child: Column(children: [
      if (widget.passengers) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: SizedBox(width: double.infinity, child: FilledButton.icon(
        onPressed: startAddPassenger, icon: const Icon(Icons.person_add_alt_outlined), label: const Text('Add passenger'),
      ))),
      if(widget.passengers) Expanded(child:PageBody(children:[
        Text('Your passengers',style:Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height:12),
        const Text('View and manage the passengers in your MSRTC account.'),
        const SizedBox(height:20),
        if(passengerLoadError != null) SearchRetry(passengerLoadError!, () async {
          setState(() { passengerLoadError=null; passengerAttempts=0; });
          accountOpened=false;
          await controller.reload();
        })
        else if(passengerRecords == null) const Text('Loading passengers from your MSRTC account…'),
        if(passengerRecords?.isEmpty == true) const Notice(title:'No saved passengers',body:'Your MSRTC master list is empty. Use Add passenger to create one.'),
        for(final passenger in passengerRecords ?? <Map<String,dynamic>>[]) ...[
          Surface(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text((passenger['details'] as List).where((d)=>RegExp(r'\bname\b',caseSensitive:false).hasMatch(d['label'] as String)).firstOrNull?['value'] as String? ?? 'Passenger',style:Theme.of(context).textTheme.titleMedium),
            const SizedBox(height:8),
            DetailFields(values:{for(final detail in passenger['details'] as List) if(!RegExp(r'\bname\b|sr\.?|serial',caseSensitive:false).hasMatch(detail['label'] as String)) detail['label'] as String:detail['value'] as String}),
            if(passenger['editable']==true) TextButton.icon(onPressed:()=>viewPassengers(chosen:passenger),icon:const Icon(Icons.edit_outlined),label:const Text('Edit passenger')),
          ])),
          const SizedBox(height:12),
        ],
        if(msrtcAccount.value == null) FilledButton(onPressed:()async{
          await go(context,const OfficialBookingPage(account:true));
          if(mounted) { accountOpened=false; passengerPresented=false; await controller.loadRequest(officialPortal); }
        },child:const Text('Sign in to MSRTC')),
      ])),
      if (widget.passengers) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: SizedBox(width: double.infinity, child: OutlinedButton.icon(
        onPressed: () => viewPassengers(), icon: const Icon(Icons.refresh), label: const Text('Refresh passengers'),
      ))),
      if (progress < 100) LinearProgressIndicator(value: progress / 100),
      if (error != null) MaterialBanner(
        content: Text(error!),
        actions: [TextButton(onPressed: () => controller.reload(), child: const Text('Try again'))],
      ),
      if(widget.tickets && liveTickets != null && !showOfficialTickets) Expanded(child:nativeTickets()),
      Expanded(flex:widget.passengers || (widget.tickets && liveTickets != null && !showOfficialTickets) ? 0 : 1, child:SizedBox(height:widget.passengers || (widget.tickets && liveTickets != null && !showOfficialTickets) ? 1 : null, child:Opacity(opacity:widget.passengers?0:1,child:IgnorePointer(ignoring:widget.passengers,child:WebViewWidget(controller: controller))))),
    ])),
  );
}

Future<T?> go<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(
      PageRouteBuilder<T>(
        transitionDuration: MediaQuery.of(context).disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 300),
        reverseTransitionDuration: MediaQuery.of(context).disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 220),
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(parent: animation, curve: ease);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(.035, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.today,
    required this.search,
    required this.contrast,
    required this.reduceMotion,
    required this.onContrast,
    required this.onMotion,
  });
  final bool contrast, reduceMotion;
  final DateTime today;
  final MsrtcSearch search;
  final ValueChanged<bool> onContrast, onMotion;
  @override
  State<HomePage> createState() => _HomePageState();
}

class RecentJourney {
  const RecentJourney(this.from, this.to, this.date);
  final BusStop from, to;
  final DateTime date;

  String encode() => jsonEncode({
    'from': from.toJson(),
    'to': to.toJson(),
    'date': date.toIso8601String(),
  });
  static RecentJourney decode(String value) {
    final data = jsonDecode(value) as Map<String, dynamic>;
    final from = data['from'] as Map<String, dynamic>;
    final to = data['to'] as Map<String, dynamic>;
    return RecentJourney(
      BusStop.fromJson(from),
      BusStop.fromJson(to),
      DateUtils.dateOnly(DateTime.parse(data['date'] as String)),
    );
  }

  bool sameAs(RecentJourney other) =>
      from.id == other.from.id &&
      to.id == other.to.id &&
      DateUtils.isSameDay(date, other.date);
}

class _HomePageState extends State<HomePage> {
  BusStop? from, to;
  String? error;
  late DateTime date = DateUtils.dateOnly(widget.today);
  int tab = 0;
  static const _historyKey = 'recent_journeys';
  List<RecentJourney> recent = [];
  late final Future<void> historyLoaded = _loadHistory();
  Future<void> writes = Future.value();

  @override
  void initState() {
    super.initState();
    unawaited(historyLoaded);
  }

  Future<void> _loadHistory() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final loaded = <RecentJourney>[];
      for (final entry
          in preferences.getStringList(_historyKey) ?? <String>[]) {
        try {
          final item = RecentJourney.decode(entry);
          if (!loaded.any((other) => other.sameAs(item))) loaded.add(item);
        } catch (_) {
          /* Ignore malformed saved entries. */
        }
      }
      if (mounted) setState(() => recent = loaded.take(3).toList());
    } catch (_) {
      /* Searching remains available if local storage fails. */
    }
  }

  void _record(RecentJourney item) {
    writes = writes.then((_) async {
      await historyLoaded;
      final updated = [
        item,
        ...recent.where((old) => !old.sameAs(item)),
      ].take(3).toList();
      if (mounted) setState(() => recent = updated);
      try {
        final preferences = await SharedPreferences.getInstance();
        await preferences.setStringList(
          _historyKey,
          updated.map((entry) => entry.encode()).toList(),
        );
      } catch (_) {
        /* Keep the in-memory history for this session. */
      }
    });
  }

  void _search(RecentJourney item) {
    setState(() {
      from = item.from;
      to = item.to;
      date = item.date;
      error = null;
    });
    _record(item);
    go(
      context,
      JourneyPage(
        from: item.from,
        to: item.to,
        date: item.date,
        search: widget.search,
      ),
    );
  }

  Future<void> choose(bool origin) async {
    final value = await go<BusStop>(
      context,
      StationPage(origin: origin, search: widget.search),
    );
    if (value != null && mounted) {
      setState(() {
        if (origin) {
          from = value;
        } else {
          to = value;
        }
        error = null;
      });
    }
  }

  void review() {
    if (from == null || to == null || from!.id == to!.id) {
      setState(
        () => error = from == null || to == null
            ? 'Choose your departure and destination first'
            : 'Choose two different places',
      );
      return;
    }
    _search(RecentJourney(from!, to!, date));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Row(
        children: [
          const Icon(Icons.directions_bus_outlined, color: orange),
          const SizedBox(width: 8),
          Text('BusBook', style: Theme.of(context).textTheme.titleLarge),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Accessibility settings',
          icon: const Icon(Icons.accessibility_new_outlined),
          onPressed: () => setState(() => tab = 2),
        ),
        const SizedBox(width: 12),
      ],
    ),
    bottomNavigationBar: MediaQuery.sizeOf(context).width >= 960 ? null : NavigationBar(
      selectedIndex: tab,
      onDestinationSelected: (i) => setState(() => tab = i),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.search_outlined),
          label: 'Plan a trip',
        ),
        NavigationDestination(
          icon: Icon(Icons.confirmation_number_outlined),
          label: 'My tickets',
        ),
        NavigationDestination(
          icon: Icon(Icons.tune_outlined),
          label: 'Help & settings',
        ),
        NavigationDestination(
          icon: Icon(Icons.account_circle_outlined),
          label: 'Profile',
        ),
      ],
    ),
    body: Row(children:[
      if(MediaQuery.sizeOf(context).width >= 960) NavigationRail(
        extended:true, minExtendedWidth:224, selectedIndex:tab,
        backgroundColor:paper, indicatorColor:green,
        onDestinationSelected:(i)=>setState(()=>tab=i),
        destinations:const [
          NavigationRailDestination(icon:Icon(Icons.search_outlined),label:Text('Plan a trip')),
          NavigationRailDestination(icon:Icon(Icons.confirmation_number_outlined),label:Text('My tickets')),
          NavigationRailDestination(icon:Icon(Icons.tune_outlined),label:Text('Help & settings')),
          NavigationRailDestination(icon:Icon(Icons.account_circle_outlined),label:Text('Profile')),
        ],
      ),
      Expanded(child:SafeArea(
      child: AnimatedSwitcher(
        duration: MediaQuery.of(context).disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 280),
        switchInCurve: ease,
        switchOutCurve: ease,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(position: Tween<Offset>(begin: const Offset(0,.015), end: Offset.zero).animate(animation), child: child),
        ),
        child: switch (tab) {
          0 => home(context),
          1 => const PortalPage(key: ValueKey('tickets')),
          3 => profilePage(context),
          _ => settings(context),
        },
      ),
    )),
    ]),
  );

  Future<void> openPassengers(bool add) async {
    if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS)) {
      await go(context, OfficialBookingPage(passengers: true, addPassenger: add));
    } else {
      await openOfficial(context);
    }
  }

  Widget profilePage(BuildContext context) => PageBody(
    key: const ValueKey('profile'),
    children: [
      Text('Profile', style: Theme.of(context).textTheme.headlineLarge),
      const SizedBox(height: 24),
      Surface(child: ValueListenableBuilder<String?>(
        valueListenable: msrtcAccount,
        builder: (context, profile, _) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.account_circle_outlined, color: orange),
          title: Text(profile ?? 'Your MSRTC account'),
          subtitle: Text(profile == null
              ? 'Use your MSRTC account for booking, or continue as a guest'
              : 'View your profile and manage your MSRTC account'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS)) {
              await go(context, const OfficialBookingPage(account: true));
            } else {
              await openOfficial(context);
            }
          },
        ),
      )),
      const SizedBox(height: 16),
      ValueListenableBuilder<Map<String, String>>(
        valueListenable: msrtcPersonalDetails,
        builder: (context, details, _) => Surface(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Personal details', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          if (details.isEmpty) const Text('Open your MSRTC account below to load your personal details.'),
          if(details.isNotEmpty) DetailFields(values:details),
          if (details.isNotEmpty) const Text('Loaded from MSRTC during this session. Open your account below to refresh.', style: TextStyle(fontSize: 12, color: muted)),
        ])),
      ),
      const SizedBox(height: 24),
      Surface(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Passenger master list', style: Theme.of(context).textTheme.titleLarge),
        ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.people_outline),
          title: const Text('View saved passengers'), subtitle: const Text('Passengers in your MSRTC account'),
          trailing: const Icon(Icons.chevron_right), onTap: () => openPassengers(false)),
        ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.person_add_alt_outlined),
          title: const Text('Add passenger'), subtitle: const Text('Save a passenger to your MSRTC master list'),
          trailing: const Icon(Icons.chevron_right), onTap: () => openPassengers(true)),
      ])),
      const SizedBox(height: 16),
    ],
  );

  Widget home(BuildContext context) => PageBody(
    key: const ValueKey('plan'),
    children: [
      const Text('Maharashtra, a little closer', style: TextStyle(color: muted, fontSize: 14)),
      const SizedBox(height: 8),
      Text('Where to next?', style: Theme.of(context).textTheme.headlineLarge),
      const SizedBox(height: 20),
      const RouteLandscape(),
      const SizedBox(height: 24),
      Surface(
        child: Column(
          children: [
            Row(children:[Expanded(child:PlaceControl(
              label: 'From',
              value: from?.name ?? 'Departure city or stop',
              icon: from?.isRegion == true ? Icons.public : Icons.trip_origin,
              onTap: () => choose(true),
            )),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Swap departure and destination',
                  onPressed: () => setState(() {
                    final old = from;
                    from = to;
                    to = old;
                    error = null;
                  }),
                  icon: const Icon(Icons.swap_vert),
                ),
              ],
            ),
            const Divider(height:16),
            PlaceControl(
              label: 'To',
              value: to?.name ?? 'Destination city or stop',
              icon: to?.isRegion == true ? Icons.public : Icons.location_on_outlined,
              onTap: () => choose(false),
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 12),
            PlaceControl(
              label: 'Travel date',
              value: MaterialLocalizations.of(context).formatMediumDate(date),
              icon: Icons.calendar_today_outlined,
              onTap: () async {
                final today = DateUtils.dateOnly(widget.today);
                final picked = await showDatePicker(
                  context: context,
                  initialDate: date.isBefore(today) ? today : date,
                  firstDate: today,
                  lastDate: today.add(const Duration(days: 60)),
                  helpText: 'Choose your travel date',
                );
                if (picked != null && mounted) setState(() => date = picked);
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final days in [0, 1])
                  ChoiceChip(
                    label: Text(days == 0 ? 'Today' : 'Tomorrow'),
                    selectedColor: green,
                    selected: DateUtils.isSameDay(
                      date,
                      widget.today.add(Duration(days: days)),
                    ),
                    onSelected: (_) => setState(
                      () => date = DateUtils.dateOnly(
                        widget.today.add(Duration(days: days)),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Semantics(
            liveRegion: true,
            child: Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ),
      const SizedBox(height: 20),
      Wide(
        child: FilledButton(
          onPressed: review,
          child: const Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [Text('Find buses'), Icon(Icons.arrow_forward, size: 20)],
          ),
        ),
      ),
      if (recent.isNotEmpty) ...[
        const SizedBox(height: 32),
        Text('Recent searches', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Surface(
          child: Column(
            children: [
              for (final (index, journey) in recent.indexed) ...[
                if (index > 0) const Divider(),
                Builder(
                  builder: (context) {
                    final today = DateUtils.dateOnly(widget.today);
                    final expired = journey.date.isBefore(today);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.history, color: muted),
                      title: Text('${journey.from.name} to ${journey.to.name}'),
                      subtitle: Text(
                        expired
                            ? 'Today · original date ${dateLabel(context, journey.date)} has passed'
                            : dateLabel(context, journey.date),
                      ),
                      trailing: const Icon(Icons.arrow_forward, size: 20),
                      onTap: () => _search(
                        RecentJourney(
                          journey.from,
                          journey.to,
                          expired ? today : journey.date,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
      const SizedBox(height: 28),
      const Text(
        'An independent interface for planning MSRTC journeys. Availability, tickets and payments are handled by MSRTC.',
        style: TextStyle(fontSize: 13, color: muted, height: 1.5),
      ),
    ],
  );

  Widget settings(BuildContext context) => PageBody(
    key: const ValueKey('settings'),
    children: [
      Text(
        'Help & settings',
        style: Theme.of(context).textTheme.headlineLarge,
      ),
      const SizedBox(height: 12),
      const Text('A few ways to make planning easier to read and use.'),
      const SizedBox(height: 28),
      Surface(
        child: Column(
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Higher contrast'),
              subtitle: const Text('Darker text and stronger control borders'),
              value: widget.contrast,
              onChanged: widget.onContrast,
            ),
            const Divider(),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Reduce motion'),
              subtitle: const Text('Use instant page changes'),
              value: widget.reduceMotion,
              onChanged: widget.onMotion,
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      Text(
        'Text that fits you',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      const Text(
        'BusBook follows your device’s text size and reduced-motion preferences. Change text size in your device settings.',
      ),
      const SizedBox(height: 28),
      Text('Booking help', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      const Text(
        'Find buses in BusBook. MSRTC handles seat selection, passenger details and payment.',
      ),
      const SizedBox(height: 16),
    ],
  );
}

String dateLabel(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatFullDate(date);

class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ),
    ],
  );
}

class Wide extends StatelessWidget {
  const Wide({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      SizedBox(width: double.infinity, child: child);
}

class Surface extends StatelessWidget {
  const Surface({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: MediaQuery.highContrastOf(context) ? ink : line,
      ),
    ),
    child: Material(color: Colors.transparent, child: child),
  );
}

class PlaceControl extends StatelessWidget {
  const PlaceControl({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });
  final String label, value;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$label: $value',
    excludeSemantics: true,
    onTap: onTap,
    child: InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            SizedBox(width: 24, child: Icon(icon, size: 20, color: muted)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(fontSize: 14, color: muted),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 16,
                      color: ink,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, size: 20, color: muted),
          ],
        ),
      ),
    ),
  );
}

class StationPage extends StatefulWidget {
  const StationPage({super.key, required this.origin, required this.search});
  final bool origin;
  final MsrtcSearch search;
  @override
  State<StationPage> createState() => _StationPageState();
}

class _StationPageState extends State<StationPage> {
  final controller = TextEditingController();
  Timer? debounce;
  int generation = 0;
  Future<List<BusStop>>? results;

  void search(String text, {bool now = false}) {
    debounce?.cancel();
    final current = ++generation;
    final query = text.trim();
    setState(() => results = null);
    if (query.length < 2) return;
    void lookup() {
      if (!mounted || current != generation) return;
      final pending = widget.search.stops(query, origin: widget.origin);
      setState(() {
        results = pending;
      });
    }

    if (now) {
      lookup();
    } else {
      debounce = Timer(const Duration(milliseconds: 360), lookup);
    }
  }

  @override
  void dispose() {
    debounce?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.origin ? 'Where from?' : 'Where to?')),
    body: SafeArea(
      child: PageBody(
        children: [
          TextField(
            controller: controller,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: search,
            onSubmitted: (text) => search(text, now: true),
            decoration: const InputDecoration(
              labelText: 'City or bus stop',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 16),
          if (results == null)
            const Text('Type at least two letters to find MSRTC stops'),
          if (results != null)
            FutureBuilder<List<BusStop>>(
              future: results,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SearchLoading('Finding stops');
                }
                if (snapshot.hasError) {
                  return SearchRetry(
                    kIsWeb &&
                            (Uri.base.host == 'localhost' ||
                                Uri.base.host == '127.0.0.1')
                        ? 'Could not load stops. Check that the local MSRTC relay is running, then try again.'
                        : 'Could not load stops from MSRTC',
                    () => search(controller.text, now: true),
                  );
                }
                final stops = snapshot.requireData;
                if (stops.isEmpty) {
                  return const Text(
                    'No stops found. Try a nearby city or a different spelling.',
                  );
                }
                final region = stops.length > 1
                    ? BusStop.region(controller.text, stops)
                    : null;
                return Column(
                  children: [
                    if (region != null) ...[
                      ListTile(
                        title: Text(region.name),
                        subtitle: Text(
                          'Search buses across all ${region.regionStops.length} stops in this region',
                        ),
                        leading: const Icon(Icons.public, color: orange),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pop(context, region),
                      ),
                      const Divider(),
                    ],
                    for (final stop in stops)
                      ListTile(
                        title: Text(stop.name),
                        subtitle: stop.name == stop.label
                            ? null
                            : Text(stop.label),
                        leading: const Icon(Icons.location_on_outlined),
                        onTap: () => Navigator.pop(context, stop),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    ),
  );
}

class JourneyPage extends StatefulWidget {
  const JourneyPage({
    super.key,
    required this.from,
    required this.to,
    required this.date,
    required this.search,
  });
  final BusStop from, to;
  final DateTime date;
  final MsrtcSearch search;
  @override
  State<JourneyPage> createState() => _JourneyPageState();
}

class _JourneyPageState extends State<JourneyPage> {
  late Future<List<BusOption>> results = load();
  String? busType, pickup, stop;
  TimeOfDay? after, before;

  int? departureMinutes(BusOption bus) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(bus.timing.trim());
    if (match == null) return null;
    final hour = int.parse(match[1]!);
    final minute = int.parse(match[2]!);
    return hour < 24 && minute < 60 ? hour * 60 + minute : null;
  }

  bool matches(BusOption bus) {
    if (busType != null && bus.type != busType) return false;
    if (pickup != null && bus.fields['boarding'] != pickup) return false;
    if (stop != null && bus.fields['arrival'] != stop) return false;
    if (after == null && before == null) return true;
    final departure = departureMinutes(bus);
    if (departure == null) return false;
    final start = after == null ? 0 : after!.hour * 60 + after!.minute;
    final end = before == null ? 1439 : before!.hour * 60 + before!.minute;
    return start <= end
        ? departure >= start && departure <= end
        : departure >= start || departure <= end;
  }

  bool get hasFilters =>
      busType != null ||
      pickup != null ||
      stop != null ||
      after != null ||
      before != null;

  Future<void> showFilters(List<BusOption> buses) async {
    String? selectedType = busType,
        selectedPickup = pickup,
        selectedStop = stop;
    TimeOfDay? selectedAfter = after, selectedBefore = before;
    List<String> options(String key) =>
        (buses
            .map((bus) => bus.fields[key] ?? '')
            .where((value) => value.isNotEmpty)
            .toSet()
            .toList()
          ..sort());
    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, update) {
          Widget choice(
            String label,
            String? value,
            List<String> values,
            ValueChanged<String?> change,
          ) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: DropdownButtonFormField<String>(
              initialValue: value,
              isExpanded: true,
              decoration: InputDecoration(labelText: label),
              hint: const Text('All'),
              items: [
                const DropdownMenuItem<String>(value: null, child: Text('All')),
                for (final option in values)
                  DropdownMenuItem(
                    value: option,
                    child: Text(option, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) => update(() => change(value)),
            ),
          );
          Future<void> pickTime(bool start) async {
            final value = await showTimePicker(
              context: context,
              initialTime:
                  (start ? selectedAfter : selectedBefore) ??
                  (start
                      ? const TimeOfDay(hour: 0, minute: 0)
                      : const TimeOfDay(hour: 23, minute: 59)),
            );
            if (value != null && context.mounted) {
              update(() {
                if (start) {
                  selectedAfter = value;
                } else {
                  selectedBefore = value;
                }
              });
            }
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                24,
                8,
                24,
                24 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Filter buses',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 20),
                  choice(
                    'Bus type',
                    selectedType,
                    options('type'),
                    (v) => selectedType = v,
                  ),
                  choice(
                    'Pickup point',
                    selectedPickup,
                    options('boarding'),
                    (v) => selectedPickup = v,
                  ),
                  choice(
                    'Destination stop',
                    selectedStop,
                    options('arrival'),
                    (v) => selectedStop = v,
                  ),
                  const Text('Departure time · India Standard Time'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => pickTime(true),
                        icon: const Icon(Icons.schedule),
                        label: Text(
                          selectedAfter == null
                              ? 'From time'
                              : 'From ${selectedAfter!.format(context)}',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => pickTime(false),
                        icon: const Icon(Icons.schedule),
                        label: Text(
                          selectedBefore == null
                              ? 'Until time'
                              : 'Until ${selectedBefore!.format(context)}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'If the end time is earlier, the range crosses midnight.',
                  ),
                  const SizedBox(height: 20),
                  Wide(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(sheetContext, true),
                      child: const Text('Show buses'),
                    ),
                  ),
                  Wide(
                    child: TextButton(
                      onPressed: () => update(() {
                        selectedType = null;
                        selectedPickup = null;
                        selectedStop = null;
                        selectedAfter = null;
                        selectedBefore = null;
                      }),
                      child: const Text('Clear filters'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (applied == true && mounted) {
      setState(() {
        busType = selectedType;
        pickup = selectedPickup;
        stop = selectedStop;
        after = selectedAfter;
        before = selectedBefore;
      });
    }
  }

  Future<List<BusOption>> load() =>
      widget.search.busesForSelection(widget.from, widget.to, widget.date);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bus options')),
    body: SafeArea(
      child: FutureBuilder<List<BusOption>>(
        future: results,
        builder: (context, snapshot) {
          final waiting = snapshot.connectionState != ConnectionState.done;
          final buses = !waiting && snapshot.hasData
              ? snapshot.requireData
              : const <BusOption>[];
          final filtered = buses.where(matches).toList();
          return PageBody(
            children: [
              Text(
                '${widget.from.name} to ${widget.to.name}',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(dateLabel(context, widget.date)),
              const SizedBox(height: 20),
              if (waiting)
                const SearchLoading('Finding MSRTC buses')
              else if (snapshot.hasError)
                SearchRetry('Could not load buses from MSRTC', () {
                  final pending = load();
                  setState(() {
                    results = pending;
                  });
                })
              else if (buses.isEmpty)
                const Notice(
                  title: 'No buses found',
                  body: 'Try a different date or a nearby stop.',
                )
              else ...[
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        '${filtered.length} of ${buses.length} buses · India Standard Time',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => showFilters(buses),
                      icon: const Icon(Icons.tune),
                      label: Text(
                        hasFilters ? 'Filters applied' : 'Filter buses',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Choose More info for service details and continue with the official MSRTC app or website.',
                ),
                const SizedBox(height: 20),
                if (filtered.isEmpty)
                  Notice(
                    title: 'No matching buses',
                    body: 'Change or clear your filters to see more options.',
                  ),
                for (final (index, bus) in filtered.indexed) ...[
                  ResultEntrance(
                    index: index,
                    child: BusCard(bus: bus, date: widget.date),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ],
          );
        },
      ),
    ),
  );
}

class DetailFields extends StatelessWidget {
  const DetailFields({super.key, required this.values});
  final Map<String,String> values;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder:(context, constraints) {
    final columns = constraints.maxWidth >= 600 && MediaQuery.textScalerOf(context).scale(1) < 1.6 ? 2 : 1;
    final width = (constraints.maxWidth - (columns - 1) * 24) / columns;
    return Wrap(spacing:24,runSpacing:16,children:[
      for(final entry in values.entries) SizedBox(width:width,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(entry.key,style:const TextStyle(color:muted,fontSize:13)),
        const SizedBox(height:4),
        SelectableText(entry.value,style:Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height:12),
        const Divider(height:1),
      ])),
    ]);
  });
}

class RouteThread extends StatelessWidget {
  const RouteThread({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(child:Row(children:[
    Container(width:8,height:8,decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(color:orange,width:2))),
    const Expanded(child:Divider(color:line,thickness:1)),
    Container(width:8,height:8,decoration:const BoxDecoration(shape:BoxShape.circle,color:orange)),
  ]));
}

class BusCard extends StatelessWidget {
  const BusCard({super.key, required this.bus, this.date});
  final BusOption bus;
  final DateTime? date;
  @override
  Widget build(BuildContext context) {
    final fields=bus.fields;
    final times=bus.timing.split(RegExp(r'\s+-\s+'));
    final soldOut=RegExp(r'^0\b').hasMatch(fields['seats'] ?? '');
    return Surface(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Padding(padding:EdgeInsets.only(top:2,right:12),child:Icon(Icons.directions_bus_outlined,size:20,color:orange)),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(bus.type,style:Theme.of(context).textTheme.titleMedium),
          const SizedBox(height:4),
          Text('Service ${bus.id}',style:const TextStyle(color:muted,fontSize:13)),
        ])),
      ]),
      const SizedBox(height:24),
      if(times.length==2) ...[
        Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Expanded(child:_JourneyTime(label:'Departs',time:times.first,place:fields['boarding'] ?? '')),
          const SizedBox(width:24),
          Expanded(child:_JourneyTime(label:'Arrives',time:times.last,place:fields['arrival'] ?? '')),
        ]),
        const SizedBox(height:16),
        const RouteThread(),
      ] else Text(bus.timing,style:Theme.of(context).textTheme.titleLarge),
      const SizedBox(height:16),
      Wrap(spacing:8,runSpacing:4,children:[
        const Icon(Icons.schedule,size:16,color:muted),
        Text(fields['duration'] ?? '',style:const TextStyle(color:muted,fontSize:13)),
        Text(fields['route'] ?? '',style:const TextStyle(color:muted,fontSize:13)),
      ]),
      const SizedBox(height:20),
      const Divider(height:1),
      const SizedBox(height:20),
      LayoutBuilder(builder:(context,constraints) {
        final fare=Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Fare',style:TextStyle(color:muted,fontSize:13)),
          const SizedBox(height:4),
          Text(fields['fare'] ?? '',style:const TextStyle(fontSize:24,fontWeight:FontWeight.w500,color:ink,fontFeatures:[FontFeature.tabularFigures()])),
          const SizedBox(height:4),
          Text('${fields['seats']} available when searched',style:const TextStyle(color:muted,fontSize:13)),
        ]);
        final action=soldOut ? const Text('Sold out') : FilledButton.icon(
          onPressed:()=>showBusInfo(context,bus,date),
          icon:const Icon(Icons.arrow_forward,size:20),
          label:Text('More info',semanticsLabel:'More info for service ${bus.id} at ${times.first}'),
        );
        if(constraints.maxWidth>=440 && MediaQuery.textScalerOf(context).scale(1)<1.5) {
          return Row(children:[Expanded(child:fare),const SizedBox(width:24),action]);
        }
        return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[fare,const SizedBox(height:16),action]);
      }),
    ]));
  }
}

class _JourneyTime extends StatelessWidget {
  const _JourneyTime({
    required this.label,
    required this.time,
    required this.place,
  });
  final String label, time, place;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: muted, fontSize: 13)),
      const SizedBox(height: 4),
      Text(
        time,
        style: const TextStyle(
          color: ink,
          fontSize: 28,
          fontWeight: FontWeight.w500,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
      const SizedBox(height: 4),
      Text(place, style: const TextStyle(color: muted, fontSize: 14)),
    ],
  );
}

class ResultEntrance extends StatelessWidget {
  const ResultEntrance({super.key, required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context) || index >= 6) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 320 + index * 45),
      curve: ease,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
        offset: Offset(0, 8 * (1 - value)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class SearchLoading extends StatelessWidget {
  const SearchLoading(this.message, {super.key});
  final String message;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message),
        const SizedBox(height: 12),
        const LinearProgressIndicator(),
      ],
    ),
  );
}

class SearchRetry extends StatelessWidget {
  const SearchRetry(this.message, this.retry, {super.key});
  final String message;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(liveRegion: true, child: Text(message)),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: retry, child: const Text('Try again')),
    ],
  );
}

class Notice extends StatelessWidget {
  const Notice({super.key, required this.title, required this.body});
  final String title, body;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: green,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(
          body,
          style: const TextStyle(fontSize: 16, height: 1.5, color: ink),
        ),
      ],
    ),
  );
}

class OfflineTickets {
  static String status(Map<String, String> ticket) {
    final explicit = ticket['status'];
    if (['Completed', 'Failed', 'Cancelled', 'Booked'].contains(explicit)) return explicit!;
    final match = RegExp(
      r'(?:booking|ticket|transaction|journey)\s+status\s*[:\-]?\s*(completed|failed|cancelled|canceled|booked|confirmed)\b',
      caseSensitive: false,
    ).firstMatch(ticket['text'] ?? '');
    return switch (match?[1]?.toLowerCase()) {
      'completed' => 'Completed',
      'failed' => 'Failed',
      'cancelled' || 'canceled' => 'Cancelled',
      'booked' || 'confirmed' => 'Booked',
      _ => 'Unknown',
    };
  }
  static const storage = FlutterSecureStorage();
  static Future<List<Map<String, String>>> read() async {
    final saved = await storage.read(key: 'offline_msrtc_tickets');
    if (saved == null) return [];
    return [for (final item in jsonDecode(saved) as List) Map<String, String>.from(item as Map)];
  }
  static Future<void> write(List<Map<String, String>> tickets) => storage.write(key: 'offline_msrtc_tickets', value: jsonEncode(tickets));
}

class PortalPage extends StatefulWidget {
  const PortalPage({super.key});
  @override
  State<PortalPage> createState() => _PortalPageState();
}

class _PortalPageState extends State<PortalPage> {
  String selectedStatus = 'All';
  late Future<List<Map<String, String>>> saved = kIsWeb ? Future.value([]) : OfflineTickets.read();
  @override
  Widget build(BuildContext context) => PageBody(
    children: [
      Text(
        'Your tickets,\nwith MSRTC',
        style: Theme.of(context).textTheme.headlineLarge,
      ),
      const SizedBox(height: 28),
      const Notice(
        title: 'Already booked?',
        body:
            'Load your tickets directly from your MSRTC account. Ticket records are cached automatically for offline access.',
      ),
      const SizedBox(height: 24),
      FilledButton.icon(
        icon: const Icon(Icons.confirmation_number_outlined),
        label: const Text('View my MSRTC tickets'),
        onPressed: () async {
          if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS)) {
            await go(context, const OfficialBookingPage(tickets: true));
            if (mounted) setState(() => saved = OfflineTickets.read());
          } else {
            await openOfficial(context);
          }
        },
      ),
      const SizedBox(height: 12),
      const Text('Your MSRTC login is shared with Profile and booking. Refresh online to get the latest ticket status.'),
      const SizedBox(height: 24),
      Text('My tickets · last synced', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final status in ['All', 'Booked', 'Completed', 'Failed', 'Cancelled', 'Unknown'])
          ChoiceChip(label: Text(status), selected: selectedStatus == status,
            onSelected: (_) => setState(() => selectedStatus = status)),
      ]),
      const Text('Saved details may be outdated. Check MSRTC online for cancellations and current status. Keep the official ticket PDF for travel.'),
      FutureBuilder<List<Map<String, String>>>(future: saved, builder: (context, snapshot) {
        if (snapshot.hasError) return const Text('Could not unlock saved tickets.');
        if (!snapshot.hasData) return const Text('Unlocking saved tickets…');
        if (snapshot.requireData.isEmpty) return const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('No tickets saved on this device yet.'));
        final filtered = snapshot.requireData.where((ticket) => selectedStatus == 'All' || OfflineTickets.status(ticket) == selectedStatus).toList();
        if (filtered.isEmpty) return Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text('No ${selectedStatus.toLowerCase()} tickets saved on this device.'));
        return Column(children: [for (final ticket in filtered) ListTile(
          leading: const Icon(Icons.offline_pin_outlined),
          title: Text('Ticket ${ticket['pnr']}'),
          subtitle: Text('${OfflineTickets.status(ticket)} · Saved ${ticket['saved']!.split('T').first}'),
          onTap: () => go(context, Scaffold(appBar: AppBar(title: Text('Ticket ${ticket['pnr']}')), body: SingleChildScrollView(padding: const EdgeInsets.all(24), child: SelectableText(ticket['text']!)))),
          trailing: IconButton(tooltip: 'Delete offline ticket', icon: const Icon(Icons.delete_outline), onPressed: () async {
            final tickets = await OfflineTickets.read();
            tickets.removeWhere((item) => item['pnr'] == ticket['pnr']);
            await OfflineTickets.write(tickets);
            if (mounted) setState(() => saved = OfflineTickets.read());
          }),
        )]);
      }),
    ],
  );
}

// Original vector vignette; no official logos or third-party assets.
class RouteLandscape extends StatelessWidget {
  const RouteLandscape({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 80,
        width: double.infinity,
        child: CustomPaint(painter: _LandscapePainter()),
      ),
    ),
  );
}

class _LandscapePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(1, size.height / 112);
    size = Size(size.width, 112);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFF0F3E9),
    );
    final hills = Path()
      ..moveTo(0, 76)
      ..quadraticBezierTo(size.width * .22, 0, size.width * .45, 70)
      ..quadraticBezierTo(size.width * .72, 12, size.width, 52)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(hills, Paint()..color = const Color(0xFFD6E3C4));
    final road = Path()
      ..moveTo(-20, 106)
      ..cubicTo(
        size.width * .3,
        34,
        size.width * .65,
        140,
        size.width + 20,
        64,
      );
    canvas.drawPath(
      road,
      Paint()
        ..color = paper
        ..style = PaintingStyle.stroke
        ..strokeWidth = 24,
    );
    canvas.drawPath(
      road,
      Paint()
        ..color = const Color(0xFF87917F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.save();
    canvas.translate(size.width * .7, 65);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 68, 30),
        const Radius.circular(6),
      ),
      Paint()..color = orange,
    );
    for (var i = 0; i < 4; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(7 + i * 14, 5, 10, 12),
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0xFFFFF4E8),
      );
    }
    for (final x in [14.0, 54.0]) {
      canvas.drawCircle(Offset(x, 30), 6, Paint()..color = ink);
      canvas.drawCircle(Offset(x, 30), 2, Paint()..color = paper);
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
