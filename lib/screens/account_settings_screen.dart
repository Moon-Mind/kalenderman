import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/account_model.dart';
import '../providers/calendar_provider.dart';

class AccountSettingsScreen extends StatelessWidget {
  const AccountSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final calendar = context.watch<CalendarProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Konten & Quellen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section(context, 'Geräte-Kalender'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.phone_android),
                  title: const Text('Geräte-Kalender'),
                  subtitle: Text('${calendar.calendars.length} Kalender verfügbar'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {},
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          _section(context, 'CalDAV'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud_outlined),
                  title: const Text('CalDAV-Konto hinzufügen'),
                  subtitle: const Text('Nextcloud, iCloud, FastMail, ...'),
                  trailing: const Icon(Icons.add),
                  onTap: () => _showCalDavForm(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          _section(context, 'ICS-Abonnements'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.rss_feed),
                  title: const Text('ICS-URL abonnieren'),
                  subtitle: const Text('Feiertage, Sport, Stundenpläne'),
                  trailing: const Icon(Icons.add),
                  onTap: () => _showIcsSubscriptionForm(context),
                ),
                if (calendar.accounts.where((a) => a.type == AccountType.icsSubscription).isNotEmpty)
                  ...calendar.accounts.where((a) => a.type == AccountType.icsSubscription).map((a) => ListTile(
                    title: Text(a.name),
                    subtitle: Text(a.serverUrl, style: const TextStyle(fontSize: 11)),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () {},
                    ),
                  )),
              ],
            ),
          ),
          const SizedBox(height: 16),

          _section(context, 'Weitere Quellen'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cake),
                  title: const Text('Geburtstage aus Kontakten'),
                  subtitle: const Text('Automatisch generiert'),
                  trailing: Switch(value: false, onChanged: (_) {}),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.event_note),
                  title: const Text('Lokaler Kalender'),
                  subtitle: const Text('Offline, keine Synchronisation'),
                  trailing: Switch(value: true, onChanged: (_) {}),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _section(BuildContext ctx, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(title, style: TextStyle(
        fontSize: 13, fontWeight: FontWeight.bold, color: Theme.of(ctx).colorScheme.primary,
      )),
    );
  }

  void _showCalDavForm(BuildContext context) {
    final serverCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final nameCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16, right: 16, top: 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('CalDAV-Konto', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name', hintText: 'Mein Kalender')),
            const SizedBox(height: 12),
            TextField(controller: serverCtrl, decoration: const InputDecoration(labelText: 'Server-URL', hintText: 'https://...'), keyboardType: TextInputType.url),
            const SizedBox(height: 12),
            TextField(controller: userCtrl, decoration: const InputDecoration(labelText: 'Benutzername'), autocorrect: false),
            const SizedBox(height: 12),
            TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'Passwort'), obscureText: true),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Verbinden'),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _showIcsSubscriptionForm(BuildContext context) {
    final urlCtrl = TextEditingController();
    final nameCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16, right: 16, top: 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('ICS abonnieren', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name', hintText: 'Feiertage 2026')),
            const SizedBox(height: 12),
            TextField(controller: urlCtrl, decoration: const InputDecoration(labelText: 'ICS-URL', hintText: 'https://... oder webcal://...'), keyboardType: TextInputType.url),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Abonnieren'),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
