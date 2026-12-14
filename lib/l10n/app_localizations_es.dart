// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'ZKVdrive';

  @override
  String get checkingVault => 'Comprobando ZKVdrive_Vault/...';

  @override
  String get authSubtitle =>
      'Bóveda cifrada 100 % zero-knowledge en tu propia nube. Sin servidores intermedios, claves derivadas localmente.';

  @override
  String get chooseCloudStorage => 'Elige tu almacenamiento en la nube';

  @override
  String get googleDriveSubtitle =>
      'OAuth 2.0 PKCE • Acceso limitado a ZKVdrive_Vault/';

  @override
  String get activeBadge => 'Activo';

  @override
  String get comingSoonBadge => 'Próximamente';

  @override
  String get oneDriveSubtitle => 'Almacenamiento personal y empresarial';

  @override
  String get dropboxSubtitle => 'Sincronización cifrada de extremo a extremo';

  @override
  String get webDavSubtitle => 'Servidor WebDAV autoalojado';

  @override
  String get languageLabel => 'Idioma';

  @override
  String get systemDefaultLanguage => 'Idioma del sistema';

  @override
  String get createVaultTitle => 'Crear tu bóveda';

  @override
  String get changeCloud => 'Cambiar de nube';

  @override
  String get noVaultDetectedTitle =>
      'No se detectó ninguna bóveda en este Drive';

  @override
  String get noVaultDetectedSubtitle =>
      'Elige una contraseña maestra segura. Deriva tu clave Argon2id localmente y nunca sale de tu dispositivo.';

  @override
  String get masterPasswordLabel => 'Contraseña maestra';

  @override
  String get confirmMasterPasswordLabel => 'Confirmar contraseña maestra';

  @override
  String get passwordsDoNotMatch => 'Las contraseñas no coinciden';

  @override
  String get argon2Moderate => 'Moderado';

  @override
  String get argon2Fast => 'Rápido';

  @override
  String get generatingArgon2Keys => 'Generando claves Argon2id...';

  @override
  String get createEncryptedVault => 'Crear bóveda cifrada';

  @override
  String strengthPrefix(String label) {
    return 'Seguridad: $label';
  }

  @override
  String get strengthWeak => 'Débil';

  @override
  String get strengthFair => 'Media';

  @override
  String get strengthGood => 'Buena';

  @override
  String get strengthExcellent => 'Excelente';

  @override
  String get passwordMinHint => 'Mín. 8 car. (12+ recomendado)';

  @override
  String get criteriaMinLength => '12+ car.';

  @override
  String get criteriaUpperLower => 'Mayús/minús';

  @override
  String get criteriaDigits => 'Números';

  @override
  String get criteriaSymbols => 'Símbolos';

  @override
  String get recoveryKeyMandatoryTitle => 'Clave de recuperación obligatoria';

  @override
  String get recoveryKeyWarning =>
      'ZKVdrive no puede restablecer tu contraseña. Guarda esta clave sin conexión (papel o gestor de contraseñas): solo se mostrará una vez.';

  @override
  String get yourRecoveryKeyLabel => 'Tu clave de recuperación (256 bits)';

  @override
  String get copyRecoveryKey => 'Copiar clave de recuperación';

  @override
  String get recoveryKeyCopied => 'Clave copiada al portapapeles';

  @override
  String get recoverySavedCheckbox =>
      'He guardado mi clave de recuperación en un lugar seguro y entiendo que es indispensable si olvido mi contraseña.';

  @override
  String get enterMyVault => 'Acceder a mi bóveda';

  @override
  String get unlockTitle => 'Desbloquear ZKVdrive';

  @override
  String get disconnect => 'Desconectar';

  @override
  String get vaultLockedTitle => 'Bóveda cifrada bloqueada';

  @override
  String get vaultRecoveryTitle => 'Recuperación de la bóveda';

  @override
  String get unlockPasswordSubtitle =>
      'Introduce tu contraseña maestra para descifrar tu bóveda localmente.';

  @override
  String get unlockRecoverySubtitle =>
      'Introduce tu clave de recuperación (grupos de 4 caracteres) para descifrar la clave maestra localmente.';

  @override
  String get recoveryKeyInputLabel => 'Clave de recuperación (XXXX-XXXX-...)';

  @override
  String get decryptingLocally => 'Descifrando localmente...';

  @override
  String get unlockButton => 'Desbloquear';

  @override
  String get unlockWithBiometrics => 'Desbloquear con biometría';

  @override
  String get useMasterPassword => 'Usar contraseña maestra';

  @override
  String get forgotPasswordUseRecovery =>
      '¿Olvidaste tu contraseña? Usa la clave de recuperación';

  @override
  String get invalidPasswordError => 'Contraseña maestra incorrecta.';

  @override
  String get invalidRecoveryKeyError =>
      'Clave de recuperación inválida o incorrecta.';

  @override
  String get biometricCancelledError =>
      'Autenticación biométrica cancelada o clave no disponible.';

  @override
  String get navMyVault => 'Mi Bóveda';

  @override
  String get navRecents => 'Recientes';

  @override
  String get navSettings => 'Ajustes';

  @override
  String get uploadAction => 'Subir';

  @override
  String get newFolderAction => 'Nueva carpeta';

  @override
  String get newAction => 'Nuevo';

  @override
  String get lockAction => 'Bloquear';

  @override
  String get syncAction => 'Sincronizar';

  @override
  String get syncedSnackbar => 'Bóveda sincronizada con la nube.';

  @override
  String get searchPlaceholder => 'Buscar en la bóveda (100 % local)...';

  @override
  String get dropOverlayText =>
      'Suelta archivos aquí para cifrarlos y subirlos';

  @override
  String emptySearchTitle(String query) {
    return 'Sin resultados para «$query»';
  }

  @override
  String get emptySearchSubtitle =>
      'La búsqueda se realiza localmente en tu índice descifrado.';

  @override
  String get emptyFolderTitle => 'Esta carpeta está vacía';

  @override
  String get emptyFolderSubtitle => 'Arrastra archivos aquí o pulsa Subir.';

  @override
  String get folderLabel => 'Carpeta';

  @override
  String get actionPreview => 'Vista previa segura';

  @override
  String get actionDownload => 'Descargar';

  @override
  String get actionRename => 'Renombrar';

  @override
  String get actionMove => 'Mover';

  @override
  String get actionDelete => 'Eliminar';

  @override
  String get cancelAction => 'Cancelar';

  @override
  String get createAction => 'Crear';

  @override
  String get saveAction => 'Guardar';

  @override
  String get folderNameLabel => 'Nombre de la carpeta';

  @override
  String get folderNameHint => 'Ej. Documentos fiscales';

  @override
  String get newNameLabel => 'Nuevo nombre';

  @override
  String moveToTitle(String name) {
    return 'Mover «$name» a';
  }

  @override
  String get vaultRootOption => 'Mi Bóveda (raíz)';

  @override
  String get deleteConfirmTitle => '¿Eliminar permanentemente?';

  @override
  String deleteConfirmBody(String name) {
    return '«$name» se eliminará de la bóveda cifrada y de la nube.';
  }

  @override
  String get saveDecryptedTitle => 'Guardar archivo descifrado';

  @override
  String downloadedSnackbar(String name) {
    return 'Descargado y descifrado: $name';
  }

  @override
  String transferUploading(String name, int percent) {
    return 'Cifrando y subiendo $name ($percent%)';
  }

  @override
  String transferDownloading(String name, int percent) {
    return 'Descargando y descifrando $name ($percent%)';
  }

  @override
  String get viewerSubtitle => 'Descifrado en memoria • Borrado al cerrar';

  @override
  String get viewerDecrypting => 'Descifrando de forma segura...';

  @override
  String viewerError(String error) {
    return 'No se pudo descifrar la vista previa:\n$error';
  }

  @override
  String viewerNoPreview(String mimeType, int bytes) {
    return 'Vista previa no disponible para este tipo ($mimeType). Archivo descifrado y verificado ($bytes bytes).';
  }

  @override
  String get viewerSaveToDevice => 'Guardar en el dispositivo';

  @override
  String viewerPdfVerified(int bytes) {
    return 'Documento PDF verificado • $bytes bytes';
  }

  @override
  String get viewerPdfTempNote =>
      'El archivo temporal aislado se sobrescribirá con ceros y se eliminará al cerrar.';

  @override
  String get viewerExportPdf => 'Exportar PDF descifrado';

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get biometricToggleTitle => 'Desbloqueo biométrico';

  @override
  String get biometricToggleSupported =>
      'Face ID, Touch ID, huella o Windows Hello. Clave maestra guardada solo en el almacén seguro de hardware.';

  @override
  String get biometricToggleUnsupported =>
      'Biometría no disponible o no configurada en este dispositivo.';

  @override
  String get autoLockTitle => 'Bloqueo automático por inactividad';

  @override
  String get autoLockSubtitle =>
      'Borra inmediatamente la clave maestra de la memoria y limpia la caché temporal.';

  @override
  String get autoLockNever => 'Nunca';

  @override
  String get appearanceTitle => 'Apariencia';

  @override
  String get themeAuto => 'Auto';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get syncSettingsTitle => 'Sincronización multidispositivo';

  @override
  String get syncSettingsSubtitle =>
      'Verifica ETag / fecha remota de index.enc antes de cada escritura y actualiza al volver al primer plano.';

  @override
  String get syncAutoMerge => 'Fusión auto';

  @override
  String get syncStrict => 'Estricto';

  @override
  String get vaultIdTitle => 'ID de la bóveda';

  @override
  String get cryptographyTitle => 'Criptografía';

  @override
  String get aboutSecurityTitle => 'Acerca de y Seguridad';

  @override
  String get aboutSecuritySubtitle =>
      'Diseño zero-knowledge, licencia GNU GPLv3 y repositorio en GitHub';

  @override
  String get lockVaultNow => 'Bloquear bóveda ahora';

  @override
  String get disconnectCloudAccount => 'Desconectar cuenta en la nube';

  @override
  String get aboutTagline =>
      'Bóveda en la nube 100 % Zero-Knowledge • Código abierto';

  @override
  String get aboutZkHeading => 'Arquitectura 100 % Zero-Knowledge';

  @override
  String get aboutZkBullet1 =>
      'Sin servidores de ZKVdrive: la aplicación se conecta directamente entre tu dispositivo y tu propia nube (Google Drive).';

  @override
  String get aboutZkBullet2 =>
      'Cifrado completo en el cliente: archivos, nombres y carpetas se cifran localmente antes de subirlos.';

  @override
  String get aboutZkBullet3 =>
      'Derivación local Argon2id: tu contraseña maestra nunca sale de tu dispositivo.';

  @override
  String get aboutZkBullet4 =>
      'Cifrado autenticado XChaCha20-Poly1305 y secretstream de 64 KiB mediante libsodium.';

  @override
  String get aboutZkBullet5 =>
      'Solo llavero de hardware: con biometría activa, la clave maestra nunca se escribe en texto plano en disco.';

  @override
  String get aboutLicenseHeading => 'Licencia libre GNU GPLv3';

  @override
  String get aboutLicenseBullet1 =>
      'ZKVdrive es software libre distribuido bajo la licencia GNU General Public License v3.0 (GPLv3).';

  @override
  String get aboutLicenseBullet2 =>
      'El código fuente es completamente auditable, modificable y redistribuible bajo GPLv3.';

  @override
  String get aboutGithubHeading =>
      'Código fuente y reporte de vulnerabilidades';

  @override
  String get aboutOpenGithub => 'Abrir repositorio en GitHub';

  @override
  String get aboutGithubCopied =>
      'Enlace de GitHub copiado: https://github.com/TMPJ-eng/ZKVdrive';

  @override
  String get googleClientIdMissing =>
      'Configura GOOGLE_CLIENT_ID mediante --dart-define=GOOGLE_CLIENT_ID=... para activar Google Drive OAuth PKCE.';

  @override
  String currentVersionLabel(String version) {
    return 'Versión $version';
  }

  @override
  String get updatesSectionTitle => 'Actualizaciones';

  @override
  String get updatesManualOnlyNote =>
      'ZKVdrive nunca busca actualizaciones automáticamente. Pulsa abajo para consultar GitHub Releases bajo demanda.';

  @override
  String get checkForUpdatesButton => 'Buscar actualizaciones';

  @override
  String get checkingForUpdates => 'Consultando GitHub Releases...';

  @override
  String updateAvailableMessage(String version) {
    return 'Hay una nueva versión ($version) disponible en GitHub Releases.';
  }

  @override
  String get downloadUpdateButton => 'Descargar actualización';

  @override
  String appUpToDateMessage(String version) {
    return 'ZKVdrive está actualizado (v$version).';
  }

  @override
  String get updateCheckError =>
      'No se pudieron comprobar las actualizaciones ahora. Revisa tu conexión.';

  @override
  String get aboutAndUpdatesChip => 'Actualizaciones e info';

  @override
  String get savedAccountsHeading => 'Tus bóvedas y cuentas';

  @override
  String get addAnotherAccountHeading => 'Añadir otro Drive o bóveda';

  @override
  String get localVaultTitle => 'Carpeta local cifrada';

  @override
  String get localVaultSubtitle =>
      'Sin configuración • Disco local, SSD externo, USB o carpeta iCloud';

  @override
  String get addGoogleDriveTitle => 'Conectar una cuenta de Google Drive';

  @override
  String get accountNameLabel => 'Nombre de la cuenta';

  @override
  String get googleClientIdHelper =>
      'Pega una sola vez tu Client ID y Client Secret de Google Desktop OAuth (guardados localmente para todas tus cuentas). Google exige ambos en aplicaciones de escritorio incluso con PKCE.';

  @override
  String get connectGoogleButton => 'Iniciar sesión con Google';

  @override
  String get switchAccountAction => 'Cambiar de cuenta / bóveda';

  @override
  String get openSetupGuideButton => 'Guía paso a paso (2 min)';

  @override
  String get googleGuideTitle => 'Guía de configuración de Google Drive';

  @override
  String get googleGuideIntro =>
      'Como ZKVdrive no usa servidores intermedios, te conectas a Google Drive con tu propio Client ID público y gratuito de Google OAuth. Solo lo haces una vez y luego podrás añadir 1, 2 o más cuentas en un clic.';

  @override
  String get googleGuideStep1Title =>
      'Crear un proyecto gratuito en Google Cloud';

  @override
  String get googleGuideStep1Body =>
      'Abre Google Cloud Console y crea un proyecto nuevo llamado \"ZKVdrive\" (no requiere tarjeta).';

  @override
  String get googleGuideOpenCloudConsole => 'Crear proyecto en Google Cloud';

  @override
  String get googleGuideStep2Title => 'Activar Google Drive API';

  @override
  String get googleGuideStep2Body =>
      'Dentro de tu proyecto ZKVdrive, abre Google Drive API y haz clic en \"Habilitar\".';

  @override
  String get googleGuideOpenDriveApi => 'Abrir Google Drive API';

  @override
  String get googleGuideStep3Title =>
      'Configurar la pantalla de consentimiento OAuth';

  @override
  String get googleGuideStep3Body =>
      'Elige \"Externo\", indica \"ZKVdrive\" y tu correo. En Permisos (Scopes) añade SOLO el alcance mínimo drive.file de abajo. En Usuarios de prueba añade cada cuenta Gmail que quieras conectar.';

  @override
  String get googleGuideOpenConsentScreen => 'Abrir pantalla de consentimiento';

  @override
  String get copyScopeTooltip => 'Copiar scope';

  @override
  String get googleGuideStep4Title =>
      'Crear un ID de cliente OAuth (Aplicación de escritorio)';

  @override
  String get googleGuideStep4Body =>
      'Ve a Credenciales → «Crear credenciales» → «ID de cliente de OAuth» → Tipo: «Aplicación de escritorio» (Desktop app). Copia TANTO el Client ID (.apps.googleusercontent.com) COMO el Client Secret (GOCSPX-...): Google exige ambos en escritorio incluso con PKCE.';

  @override
  String get googleGuideOpenCredentials => 'Abrir Credenciales';

  @override
  String get googleGuideStep5Title =>
      'Pega tu Client ID y Client Secret una sola vez';

  @override
  String get googleGuideStep5Body =>
      'Pega ambos valores abajo y pulsa Guardar y continuar. Se guardarán localmente para todas tus cuentas de Google Drive.';

  @override
  String get googleGuideSaveAndContinue => 'Guardar y continuar';

  @override
  String get downloadAndInstallButton => 'Descargar e instalar';

  @override
  String get openOnGithubButton => 'Abrir en GitHub';

  @override
  String downloadingUpdateProgress(int percent) {
    return 'Descargando $percent%...';
  }

  @override
  String get verifyingUpdateChecksum => 'Verificando suma SHA-256...';

  @override
  String get updateReadyInstalled =>
      'Actualización verificada (SHA-256 OK) y abierta. Sigue el instalador para reemplazar ZKVdrive — tus bóvedas y ajustes permanecen intactos.';

  @override
  String get updateOpenInstallerAgain => 'Abrir instalador de nuevo';

  @override
  String updateDownloadFailed(String error) {
    return 'Error al descargar o verificar SHA-256: $error';
  }

  @override
  String get googleClientSecretLabel =>
      'Client Secret de Google OAuth (Escritorio)';

  @override
  String get googleGuideTestUsersWarning =>
      'Importante: en Audiencia → Usuarios de prueba (Test users), DEBES añadir cada dirección de Gmail que quieras conectar, de lo contrario Google bloqueará el inicio de sesión (Error 403).';

  @override
  String get uploadFolderAction => 'Subir carpeta';

  @override
  String get restartToUpdateButton => 'Reiniciar para actualizar';

  @override
  String updateReadyToRestart(String version) {
    return 'La actualización $version está verificada (SHA-256 OK) y lista. Pulsa Reiniciar para aplicarla automáticamente — tus bóvedas y ajustes permanecen intactos.';
  }

  @override
  String get preparingUpdateInstall => 'Preparando actualización...';

  @override
  String get foldersSectionLabel => 'Carpetas';

  @override
  String get filesSectionLabel => 'Archivos';

  @override
  String get gridViewTooltip => 'Vista de cuadrícula';

  @override
  String get listViewTooltip => 'Vista de lista';

  @override
  String storageUsedLabel(int count, String size) {
    return '$count archivos cifrados • $size';
  }

  @override
  String get multiSyncAction => 'Sincronizar a otras bóvedas';

  @override
  String get multiSyncDialogTitle => 'Copiar a otras bóvedas';

  @override
  String get multiSyncDialogSubtitle =>
      'Selecciona una o más bóvedas (Google Drive, carpeta local, SSD…) para copiar y volver a cifrar este contenido. Los archivos idénticos se omiten.';

  @override
  String get multiSyncNoOtherVaults =>
      'Añade primero otra cuenta de Google Drive o bóveda local para sincronizar entre varias unidades.';

  @override
  String get multiSyncLockedHint =>
      'Desbloquea esta bóveda una vez en esta sesión para seleccionarla';

  @override
  String multiSyncStartButton(int count) {
    return 'Sincronizar ($count)';
  }

  @override
  String multiSyncDoneSnackbar(int copied, int vaults, int skipped) {
    return '$copied archivo(s) copiado(s) a $vaults bóveda(s) ($skipped ya actualizados).';
  }

  @override
  String get autoMirrorSectionTitle => 'Copia automática multi-bóveda';

  @override
  String get autoMirrorSectionSubtitle =>
      'Cada nuevo archivo o carpeta añadido a esta bóveda se copia y vuelve a cifrar automáticamente en las bóvedas activadas con su propia clave maestra (las eliminaciones nunca se propagan).';

  @override
  String get autoMirrorToggleInDialog =>
      'Sincronizar automáticamente todos los archivos futuros a estas bóvedas';

  @override
  String autoMirrorActiveBadge(int count) {
    return 'Copia automática activa ($count)';
  }

  @override
  String get securityModeTitle => 'Modo de seguridad';

  @override
  String get securityModeChillLabel => 'Relajado (Diario)';

  @override
  String get securityModeUltraLabel => 'Ultra-Seguro';

  @override
  String get securityModeChillDesc =>
      '100 % cifrado en Google Drive, pero abre directamente tus archivos en este dispositivo sin volver a escribir tu contraseña cada vez (bloqueo automático desactivado).';

  @override
  String get securityModeUltraDesc =>
      'Máxima seguridad: nunca recuerda tu clave en este dispositivo, pide la contraseña maestra cada vez y se bloquea automáticamente tras inactividad.';

  @override
  String get rememberOnThisDeviceLabel =>
      'Mantener desbloqueado en este dispositivo (Modo Relajado)';

  @override
  String get addWebDavTitle => 'Conectar WebDAV / Nextcloud';

  @override
  String get webDavUrlLabel => 'URL del servidor (HTTPS)';

  @override
  String get webDavUsernameLabel => 'Usuario';

  @override
  String get webDavPasswordLabel => 'Contraseña o contraseña de aplicación';

  @override
  String get webDavHelper =>
      'Compatible con Nextcloud (/remote.php/dav/files/usuario/), ownCloud, Synology NAS, kDrive, Koofr o cualquier servidor WebDAV. La contraseña se guarda en el llavero seguro del sistema.';
}
