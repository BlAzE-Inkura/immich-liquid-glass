import 'package:flutter/widgets.dart';

class LockedFolderCopy {
  const LockedFolderCopy(this.german);

  final bool german;

  factory LockedFolderCopy.of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return LockedFolderCopy(code.startsWith('de'));
  }

  String get unassigned => german ? 'Ohne Ordner' : 'Without a folder';
  String get create => german ? 'Ordner anlegen' : 'New folder';
  String get rename => german ? 'Umbenennen' : 'Rename';
  String get cover => german ? 'Titelbild' : 'Cover';
  String get delete => german ? 'Löschen' : 'Delete';
  String get emptyTitle => german ? 'Noch keine Ordner' : 'No folders yet';
  String get emptyBody => german
      ? 'Lege einen Ordner an und lege gesperrte Fotos hinein. Fotos ohne Ordner bleiben unten.'
      : 'Create a folder for locked photos. Photos without a folder stay below.';
  String get nameHint => german ? 'Name' : 'Name';
  String get save => german ? 'Speichern' : 'Save';
  String get cancel => german ? 'Abbrechen' : 'Cancel';
  String get move => german ? 'In Ordner verschieben' : 'Move to folder';
  String get moveFailed => german ? 'Verschieben ist fehlgeschlagen.' : 'Could not move the photos.';
  String get moveRejected =>
      german ? 'Der Server hat die Fotos nicht verschoben.' : 'The server did not move the photos.';
  String get remove => german ? 'Aus Ordner nehmen' : 'Remove from folder';
  String get skip => german ? 'Überspringen' : 'Skip';
  String get newFolder => german ? 'Neuer Ordner' : 'New folder';
  String get deleteTitle => german ? 'Ordner löschen?' : 'Delete folder?';
  String get deleteBody =>
      german ? 'Fotos bleiben gesperrt und landen in Ohne Ordner.' : 'Photos stay locked and move to Without a folder.';
  String get confirm => german ? 'Löschen' : 'Delete';
  String get emptyFolder => german ? 'Dieser Ordner ist leer.' : 'This folder is empty.';
  String count(int value) =>
      german ? (value == 1 ? '1 Foto' : '$value Fotos') : (value == 1 ? '1 photo' : '$value photos');
}
