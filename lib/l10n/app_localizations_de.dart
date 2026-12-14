// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'ZKVdrive';

  @override
  String get checkingVault => 'Prüfe ZKVdrive_Vault/...';

  @override
  String get authSubtitle =>
      '100 % Zero-Knowledge-Tresor auf deiner eigenen Cloud. Keine Server, lokal abgeleitete Schlüssel.';

  @override
  String get chooseCloudStorage => 'Cloud-Speicher auswählen';

  @override
  String get googleDriveSubtitle =>
      'OAuth 2.0 PKCE • Zugriff auf ZKVdrive_Vault/ beschränkt';

  @override
  String get activeBadge => 'Aktiv';

  @override
  String get comingSoonBadge => 'Demnächst';

  @override
  String get oneDriveSubtitle => 'Privater & geschäftlicher Speicher';

  @override
  String get dropboxSubtitle => 'Ende-zu-Ende-verschlüsselte Synchronisation';

  @override
  String get webDavSubtitle => 'Selbst gehosteter WebDAV-Server';

  @override
  String get languageLabel => 'Sprache';

  @override
  String get systemDefaultLanguage => 'Systemsprache';

  @override
  String get createVaultTitle => 'Tresor erstellen';

  @override
  String get changeCloud => 'Cloud wechseln';

  @override
  String get noVaultDetectedTitle => 'Kein Tresor auf diesem Drive gefunden';

  @override
  String get noVaultDetectedSubtitle =>
      'Wähle ein starkes Master-Passwort. Es leitet deinen Argon2id-Schlüssel lokal ab und verlässt nie dein Gerät.';

  @override
  String get masterPasswordLabel => 'Master-Passwort';

  @override
  String get confirmMasterPasswordLabel => 'Master-Passwort bestätigen';

  @override
  String get passwordsDoNotMatch => 'Passwörter stimmen nicht überein';

  @override
  String get argon2Moderate => 'Moderat';

  @override
  String get argon2Fast => 'Schnell';

  @override
  String get generatingArgon2Keys => 'Argon2id-Schlüssel werden erzeugt...';

  @override
  String get createEncryptedVault => 'Verschlüsselten Tresor erstellen';

  @override
  String strengthPrefix(String label) {
    return 'Stärke: $label';
  }

  @override
  String get strengthWeak => 'Schwach';

  @override
  String get strengthFair => 'Mittel';

  @override
  String get strengthGood => 'Gut';

  @override
  String get strengthExcellent => 'Sehr stark';

  @override
  String get passwordMinHint => 'Min. 8 Zeichen (12+ empfohlen)';

  @override
  String get criteriaMinLength => '12+ Zeichen';

  @override
  String get criteriaUpperLower => 'Groß/Klein';

  @override
  String get criteriaDigits => 'Ziffern';

  @override
  String get criteriaSymbols => 'Symbole';

  @override
  String get recoveryKeyMandatoryTitle =>
      'Wiederherstellungsschlüssel (Pflicht)';

  @override
  String get recoveryKeyWarning =>
      'ZKVdrive kann dein Passwort nicht zurücksetzen. Bewahre diesen Schlüssel offline auf (Papier oder Passwortmanager): Er wird nur einmal angezeigt.';

  @override
  String get yourRecoveryKeyLabel =>
      'Dein Wiederherstellungsschlüssel (256 Bit)';

  @override
  String get copyRecoveryKey => 'Wiederherstellungsschlüssel kopieren';

  @override
  String get recoveryKeyCopied => 'Schlüssel in die Zwischenablage kopiert';

  @override
  String get recoverySavedCheckbox =>
      'Ich habe meinen Wiederherstellungsschlüssel sicher gespeichert und weiß, dass er bei Passwortverlust unverzichtbar ist.';

  @override
  String get enterMyVault => 'Tresor öffnen';

  @override
  String get unlockTitle => 'ZKVdrive entsperren';

  @override
  String get disconnect => 'Trennen';

  @override
  String get vaultLockedTitle => 'Verschlüsselter Tresor gesperrt';

  @override
  String get vaultRecoveryTitle => 'Tresor wiederherstellen';

  @override
  String get unlockPasswordSubtitle =>
      'Gib dein Master-Passwort ein, um deinen Tresor lokal zu entschlüsseln.';

  @override
  String get unlockRecoverySubtitle =>
      'Gib deinen Wiederherstellungsschlüssel (4er-Gruppen) ein, um den Hauptschlüssel lokal zu entschlüsseln.';

  @override
  String get recoveryKeyInputLabel =>
      'Wiederherstellungsschlüssel (XXXX-XXXX-...)';

  @override
  String get decryptingLocally => 'Lokal entschlüsseln...';

  @override
  String get unlockButton => 'Entsperren';

  @override
  String get unlockWithBiometrics => 'Biometrisch entsperren';

  @override
  String get useMasterPassword => 'Master-Passwort verwenden';

  @override
  String get forgotPasswordUseRecovery =>
      'Passwort vergessen? Wiederherstellungsschlüssel nutzen';

  @override
  String get invalidPasswordError => 'Falsches Master-Passwort.';

  @override
  String get invalidRecoveryKeyError =>
      'Ungültiger oder falscher Wiederherstellungsschlüssel.';

  @override
  String get biometricCancelledError =>
      'Biometrische Prüfung abgebrochen oder Schlüssel nicht verfügbar.';

  @override
  String get navMyVault => 'Mein Tresor';

  @override
  String get navRecents => 'Zuletzt';

  @override
  String get navSettings => 'Einstellungen';

  @override
  String get uploadAction => 'Hochladen';

  @override
  String get newFolderAction => 'Neuer Ordner';

  @override
  String get newAction => 'Neu';

  @override
  String get lockAction => 'Sperren';

  @override
  String get syncAction => 'Synchronisieren';

  @override
  String get syncedSnackbar => 'Tresor mit der Cloud synchronisiert.';

  @override
  String get searchPlaceholder => 'Tresor durchsuchen (100 % lokal)...';

  @override
  String get dropOverlayText =>
      'Dateien hier ablegen zum Verschlüsseln und Hochladen';

  @override
  String emptySearchTitle(String query) {
    return 'Keine Ergebnisse für „$query“';
  }

  @override
  String get emptySearchSubtitle =>
      'Die Suche läuft lokal auf deinem entschlüsselten Index.';

  @override
  String get emptyFolderTitle => 'Dieser Ordner ist leer';

  @override
  String get emptyFolderSubtitle =>
      'Dateien hierher ziehen oder auf Hochladen klicken.';

  @override
  String get folderLabel => 'Ordner';

  @override
  String get actionPreview => 'Sichere Vorschau';

  @override
  String get actionDownload => 'Herunterladen';

  @override
  String get actionRename => 'Umbenennen';

  @override
  String get actionMove => 'Verschieben';

  @override
  String get actionDelete => 'Löschen';

  @override
  String get cancelAction => 'Abbrechen';

  @override
  String get createAction => 'Erstellen';

  @override
  String get saveAction => 'Speichern';

  @override
  String get folderNameLabel => 'Ordnername';

  @override
  String get folderNameHint => 'z. B. Steuerunterlagen';

  @override
  String get newNameLabel => 'Neuer Name';

  @override
  String moveToTitle(String name) {
    return '„$name“ verschieben nach';
  }

  @override
  String get vaultRootOption => 'Mein Tresor (Stammordner)';

  @override
  String get deleteConfirmTitle => 'Dauerhaft löschen?';

  @override
  String deleteConfirmBody(String name) {
    return '„$name“ wird aus dem verschlüsselten Tresor und der Cloud gelöscht.';
  }

  @override
  String get saveDecryptedTitle => 'Entschlüsselte Datei speichern';

  @override
  String downloadedSnackbar(String name) {
    return 'Heruntergeladen und entschlüsselt: $name';
  }

  @override
  String transferUploading(String name, int percent) {
    return 'Verschlüsseln & Hochladen von $name ($percent %)';
  }

  @override
  String transferDownloading(String name, int percent) {
    return 'Herunterladen & Entschlüsseln von $name ($percent %)';
  }

  @override
  String get viewerSubtitle => 'Im RAM entschlüsselt • Beim Schließen gelöscht';

  @override
  String get viewerDecrypting => 'Sicher entschlüsseln...';

  @override
  String viewerError(String error) {
    return 'Vorschau konnte nicht entschlüsselt werden:\n$error';
  }

  @override
  String viewerNoPreview(String mimeType, int bytes) {
    return 'Keine integrierte Vorschau für diesen Typ ($mimeType). Datei entschlüsselt und verifiziert ($bytes Bytes).';
  }

  @override
  String get viewerSaveToDevice => 'Auf Gerät speichern';

  @override
  String viewerPdfVerified(int bytes) {
    return 'Verifiziertes PDF-Dokument • $bytes Bytes';
  }

  @override
  String get viewerPdfTempNote =>
      'Eine isolierte temporäre Datei wird beim Schließen mit Nullen überschrieben und gelöscht.';

  @override
  String get viewerExportPdf => 'Entschlüsseltes PDF exportieren';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get biometricToggleTitle => 'Biometrisches Entsperren';

  @override
  String get biometricToggleSupported =>
      'Face ID, Touch ID, Fingerabdruck oder Windows Hello. Schlüssel nur im Hardware-Schlüsselbund gespeichert.';

  @override
  String get biometricToggleUnsupported =>
      'Biometrie auf diesem Gerät nicht verfügbar oder nicht eingerichtet.';

  @override
  String get autoLockTitle => 'Automatische Sperre bei Inaktivität';

  @override
  String get autoLockSubtitle =>
      'Löscht sofort den Hauptschlüssel im RAM und leert den temporären Cache.';

  @override
  String get autoLockNever => 'Nie';

  @override
  String get appearanceTitle => 'Darstellung';

  @override
  String get themeAuto => 'Auto';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get syncSettingsTitle => 'Geräteübergreifende Synchronisation';

  @override
  String get syncSettingsSubtitle =>
      'Prüft Remote-ETag / Zeitstempel von index.enc vor jedem Schreibvorgang und aktualisiert bei Rückkehr.';

  @override
  String get syncAutoMerge => 'Auto-Merge';

  @override
  String get syncStrict => 'Strikt';

  @override
  String get vaultIdTitle => 'Tresor-ID';

  @override
  String get cryptographyTitle => 'Kryptographie';

  @override
  String get aboutSecurityTitle => 'Über & Sicherheit';

  @override
  String get aboutSecuritySubtitle =>
      'Zero-Knowledge-Architektur, GNU GPLv3 und GitHub-Repository';

  @override
  String get lockVaultNow => 'Tresor jetzt sperren';

  @override
  String get disconnectCloudAccount => 'Cloud-Konto trennen';

  @override
  String get aboutTagline => '100 % Zero-Knowledge-Cloud-Tresor • Open Source';

  @override
  String get aboutZkHeading => '100 % Zero-Knowledge-Architektur';

  @override
  String get aboutZkBullet1 =>
      'Keine ZKVdrive-Server: Die App kommuniziert direkt zwischen deinem Gerät und deinem Google Drive.';

  @override
  String get aboutZkBullet2 =>
      'Vollständige Client-Verschlüsselung: Dateien, Namen und Ordner werden lokal vor dem Upload verschlüsselt.';

  @override
  String get aboutZkBullet3 =>
      'Lokale Argon2id-Schlüsselableitung: Dein Master-Passwort verlässt nie dein Gerät.';

  @override
  String get aboutZkBullet4 =>
      'Authentifiziertes XChaCha20-Poly1305 & 64-KiB-Secretstream über libsodium.';

  @override
  String get aboutZkBullet5 =>
      'Nur Hardware-Schlüsselbund: Bei aktiver Biometrie wird der Schlüssel nie im Klartext auf die Festplatte geschrieben.';

  @override
  String get aboutLicenseHeading => 'Freie Softwarelizenz GNU GPLv3';

  @override
  String get aboutLicenseBullet1 =>
      'ZKVdrive ist freie Software unter der GNU General Public License v3.0 (GPLv3).';

  @override
  String get aboutLicenseBullet2 =>
      'Der Quellcode ist vollständig prüfbar, veränderbar und unter GPLv3 weiterverbreitbar.';

  @override
  String get aboutGithubHeading => 'Quellcode & Sicherheitslücken melden';

  @override
  String get aboutOpenGithub => 'GitHub-Repository öffnen';

  @override
  String get aboutGithubCopied =>
      'GitHub-Link kopiert: https://github.com/TMPJ-eng/ZKVdrive';

  @override
  String get googleClientIdMissing =>
      'Setze GOOGLE_CLIENT_ID per --dart-define=GOOGLE_CLIENT_ID=..., um Google Drive OAuth PKCE zu aktivieren.';

  @override
  String currentVersionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get updatesSectionTitle => 'Updates';

  @override
  String get updatesManualOnlyNote =>
      'ZKVdrive sucht niemals automatisch nach Updates. Klicke unten, um GitHub Releases manuell abzufragen.';

  @override
  String get checkForUpdatesButton => 'Nach Updates suchen';

  @override
  String get checkingForUpdates => 'Prüfe GitHub Releases...';

  @override
  String updateAvailableMessage(String version) {
    return 'Eine neuere Version ($version) ist auf GitHub Releases verfügbar.';
  }

  @override
  String get downloadUpdateButton => 'Update herunterladen';

  @override
  String appUpToDateMessage(String version) {
    return 'ZKVdrive ist aktuell (v$version).';
  }

  @override
  String get updateCheckError =>
      'Updates konnten derzeit nicht geprüft werden. Bitte überprüfe deine Verbindung.';

  @override
  String get aboutAndUpdatesChip => 'Updates & Info';

  @override
  String get savedAccountsHeading => 'Deine Tresore & Konten';

  @override
  String get addAnotherAccountHeading =>
      'Weiteres Drive oder Tresor hinzufügen';

  @override
  String get localVaultTitle => 'Lokaler verschlüsselter Ordner';

  @override
  String get localVaultSubtitle =>
      'Ohne Einrichtung • Lokale Festplatte, externe SSD, USB oder iCloud-Ordner';

  @override
  String get addGoogleDriveTitle => 'Google-Drive-Konto verbinden';

  @override
  String get accountNameLabel => 'Kontoname';

  @override
  String get googleClientIdHelper =>
      'Füge einmalig deine Google Desktop OAuth Client-ID und das Client-Secret ein (lokal für alle deine Google-Drive-Konten gespeichert). Google verlangt für Desktop-Apps beides, auch mit PKCE.';

  @override
  String get connectGoogleButton => 'Mit Google anmelden';

  @override
  String get switchAccountAction => 'Konto / Tresor wechseln';

  @override
  String get openSetupGuideButton => 'Schritt-für-Schritt-Anleitung (2 Min.)';

  @override
  String get googleGuideTitle => 'Google-Drive-Einrichtungsanleitung';

  @override
  String get googleGuideIntro =>
      'Da ZKVdrive ohne eigene Server arbeitet, verbindest du dich direkt mit deiner kostenlosen Google-OAuth-Client-ID. Das machst du nur einmal – danach kannst du 1, 2 oder beliebig viele Google-Drive-Konten per Klick verbinden.';

  @override
  String get googleGuideStep1Title =>
      'Kostenloses Google-Cloud-Projekt erstellen';

  @override
  String get googleGuideStep1Body =>
      'Öffne die Google Cloud Console und erstelle ein neues Projekt namens „ZKVdrive“ (keine Kreditkarte nötig).';

  @override
  String get googleGuideOpenCloudConsole => 'Projekt in Google Cloud erstellen';

  @override
  String get googleGuideStep2Title => 'Google Drive API aktivieren';

  @override
  String get googleGuideStep2Body =>
      'Öffne in deinem ZKVdrive-Projekt die Seite „Google Drive API“ und klicke auf „Aktivieren“.';

  @override
  String get googleGuideOpenDriveApi => 'Google Drive API öffnen';

  @override
  String get googleGuideStep3Title => 'OAuth-Zustimmungsbildschirm einrichten';

  @override
  String get googleGuideStep3Body =>
      'Wähle „Extern“, gib „ZKVdrive“ und deine E-Mail an. Füge unter Bereiche NUR den minimalen Scope drive.file unten hinzu und trage unter Testnutzer jede Gmail-Adresse ein, die du verbinden möchtest.';

  @override
  String get googleGuideOpenConsentScreen => 'Zustimmungsbildschirm öffnen';

  @override
  String get copyScopeTooltip => 'Scope kopieren';

  @override
  String get googleGuideStep4Title => 'Desktop-OAuth-Client-ID erstellen';

  @override
  String get googleGuideStep4Body =>
      'Gehe zu Anmeldedaten → «Anmeldedaten erstellen» → «OAuth-Client-ID» → Anwendungstyp: «Desktop-App». Kopiere SOWOHL die Client-ID (.apps.googleusercontent.com) ALS AUCH das Client-Secret (GOCSPX-...): Google verlangt bei Desktop-Apps beides.';

  @override
  String get googleGuideOpenCredentials => 'Anmeldedaten öffnen';

  @override
  String get googleGuideStep5Title => 'Client-ID & Secret einmalig einfügen';

  @override
  String get googleGuideStep5Body =>
      'Füge beide Werte unten ein und tippe auf Speichern & weiter. Sie werden lokal für alle deine Google-Drive-Konten gespeichert.';

  @override
  String get googleGuideSaveAndContinue => 'Speichern & weiter';

  @override
  String get downloadAndInstallButton => 'Herunterladen & installieren';

  @override
  String get openOnGithubButton => 'Auf GitHub öffnen';

  @override
  String downloadingUpdateProgress(int percent) {
    return 'Wird heruntergeladen $percent%...';
  }

  @override
  String get verifyingUpdateChecksum => 'SHA-256-Prüfsumme wird geprüft...';

  @override
  String get updateReadyInstalled =>
      'Update geprüft (SHA-256 OK) und geöffnet. Folge dem Installer, um ZKVdrive zu ersetzen — deine Tresore und Einstellungen bleiben erhalten.';

  @override
  String get updateOpenInstallerAgain => 'Installer erneut öffnen';

  @override
  String updateDownloadFailed(String error) {
    return 'Download oder SHA-256-Prüfung fehlgeschlagen: $error';
  }

  @override
  String get googleClientSecretLabel => 'Google OAuth Client-Secret (Desktop)';

  @override
  String get googleGuideTestUsersWarning =>
      'Wichtig: Unter Zielgruppe → Testnutzer (Test users) MUSST du jede Gmail-Adresse hinzufügen, die du verbinden möchtest – sonst blockiert Google die Anmeldung (Fehler 403).';

  @override
  String get uploadFolderAction => 'Ordner hochladen';

  @override
  String get restartToUpdateButton => 'Zum Aktualisieren neu starten';

  @override
  String updateReadyToRestart(String version) {
    return 'Update $version wurde geprüft (SHA-256 OK) und ist bereit. Klicke auf Neu starten, um es automatisch anzuwenden — deine Tresore und Einstellungen bleiben erhalten.';
  }

  @override
  String get preparingUpdateInstall => 'Update wird vorbereitet...';

  @override
  String get foldersSectionLabel => 'Ordner';

  @override
  String get filesSectionLabel => 'Dateien';

  @override
  String get gridViewTooltip => 'Rasteransicht';

  @override
  String get listViewTooltip => 'Listenansicht';

  @override
  String storageUsedLabel(int count, String size) {
    return '$count verschlüsselte Dateien • $size';
  }

  @override
  String get multiSyncAction => 'Mit anderen Tresoren synchronisieren';

  @override
  String get multiSyncDialogTitle => 'In andere Tresore spiegeln';

  @override
  String get multiSyncDialogSubtitle =>
      'Wähle einen oder mehrere Tresore (Google Drive, lokaler Ordner, SSD…), um diesen Inhalt zu kopieren und neu zu verschlüsseln. Identische Dateien werden übersprungen.';

  @override
  String get multiSyncNoOtherVaults =>
      'Füge zuerst ein weiteres Google Drive oder einen lokalen Tresor hinzu, um über mehrere Speicher zu synchronisieren.';

  @override
  String get multiSyncLockedHint =>
      'Entsperre diesen Tresor einmal in dieser Sitzung, um ihn auszuwählen';

  @override
  String multiSyncStartButton(int count) {
    return 'Jetzt synchronisieren ($count)';
  }

  @override
  String multiSyncDoneSnackbar(int copied, int vaults, int skipped) {
    return '$copied Datei(en) in $vaults Tresor(e) gespiegelt ($skipped bereits aktuell).';
  }

  @override
  String get autoMirrorSectionTitle => 'Automatisches Multi-Tresor-Backup';

  @override
  String get autoMirrorSectionSubtitle =>
      'Jede neue Datei und jeder neue Ordner in diesem Tresor wird automatisch kopiert und mit dem eigenen Hauptschlüssel der aktivierten Backup-Tresore neu verschlüsselt (Löschungen werden nie übertragen).';

  @override
  String get autoMirrorToggleInDialog =>
      'Alle zukünftigen Dateien ebenfalls automatisch in diese Tresore spiegeln';

  @override
  String autoMirrorActiveBadge(int count) {
    return 'Auto-Backup aktiv ($count)';
  }

  @override
  String get securityModeTitle => 'Sicherheitsmodus';

  @override
  String get securityModeChillLabel => 'Entspannt (Alltag)';

  @override
  String get securityModeUltraLabel => 'Ultra-Sicher';

  @override
  String get securityModeChillDesc =>
      'Weiterhin 100 % verschlüsselt auf Google Drive, öffnet aber direkt deine Dateien auf diesem Gerät ohne ständige Passworteingabe (Auto-Sperre aus).';

  @override
  String get securityModeUltraDesc =>
      'Maximale Sicherheit: speichert niemals deinen Schlüssel auf diesem Gerät, fragt bei jedem Öffnen nach dem Master-Passwort und sperrt automatisch bei Inaktivität.';

  @override
  String get rememberOnThisDeviceLabel =>
      'Auf diesem Gerät entsperrt bleiben (Entspannt-Modus)';

  @override
  String get addWebDavTitle => 'WebDAV / Nextcloud verbinden';

  @override
  String get webDavUrlLabel => 'Server-URL (HTTPS)';

  @override
  String get webDavUsernameLabel => 'Benutzername';

  @override
  String get webDavPasswordLabel => 'Passwort oder App-Passwort';

  @override
  String get webDavHelper =>
      'Funktioniert mit Nextcloud (/remote.php/dav/files/benutzer/), ownCloud, Synology NAS, kDrive, Koofr oder jedem WebDAV-Server. Das Passwort wird sicher im System-Schlüsselbund gespeichert.';
}
