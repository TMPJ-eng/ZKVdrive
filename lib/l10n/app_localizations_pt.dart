// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'ZKVdrive';

  @override
  String get checkingVault => 'Verificando ZKVdrive_Vault/...';

  @override
  String get authSubtitle =>
      'Cofre criptografado 100% zero-knowledge na sua própria nuvem. Sem servidores intermediários, chaves derivadas localmente.';

  @override
  String get chooseCloudStorage => 'Escolha seu armazenamento em nuvem';

  @override
  String get googleDriveSubtitle =>
      'OAuth 2.0 PKCE • Acesso restrito a ZKVdrive_Vault/';

  @override
  String get activeBadge => 'Ativo';

  @override
  String get comingSoonBadge => 'Em breve';

  @override
  String get oneDriveSubtitle => 'Armazenamento pessoal e corporativo';

  @override
  String get dropboxSubtitle => 'Sincronização criptografada de ponta a ponta';

  @override
  String get webDavSubtitle => 'Servidor WebDAV auto-hospedado';

  @override
  String get languageLabel => 'Idioma';

  @override
  String get systemDefaultLanguage => 'Idioma do sistema';

  @override
  String get createVaultTitle => 'Criar seu cofre';

  @override
  String get changeCloud => 'Trocar nuvem';

  @override
  String get noVaultDetectedTitle => 'Nenhum cofre detectado neste Drive';

  @override
  String get noVaultDetectedSubtitle =>
      'Escolha uma senha mestra forte. Ela deriva localmente sua chave Argon2id e nunca sai do seu dispositivo.';

  @override
  String get masterPasswordLabel => 'Senha mestra';

  @override
  String get confirmMasterPasswordLabel => 'Confirmar senha mestra';

  @override
  String get passwordsDoNotMatch => 'As senhas não coincidem';

  @override
  String get argon2Moderate => 'Moderado';

  @override
  String get argon2Fast => 'Rápido';

  @override
  String get generatingArgon2Keys => 'Gerando chaves Argon2id...';

  @override
  String get createEncryptedVault => 'Criar cofre criptografado';

  @override
  String strengthPrefix(String label) {
    return 'Força: $label';
  }

  @override
  String get strengthWeak => 'Fraca';

  @override
  String get strengthFair => 'Média';

  @override
  String get strengthGood => 'Boa';

  @override
  String get strengthExcellent => 'Excelente';

  @override
  String get passwordMinHint => 'Mín. 8 car. (12+ recomendado)';

  @override
  String get criteriaMinLength => '12+ car.';

  @override
  String get criteriaUpperLower => 'Maiús/minús';

  @override
  String get criteriaDigits => 'Números';

  @override
  String get criteriaSymbols => 'Símbolos';

  @override
  String get recoveryKeyMandatoryTitle => 'Chave de recuperação obrigatória';

  @override
  String get recoveryKeyWarning =>
      'O ZKVdrive não pode redefinir sua senha. Guarde esta chave offline (papel ou gerenciador de senhas): ela será exibida apenas uma vez.';

  @override
  String get yourRecoveryKeyLabel => 'Sua chave de recuperação (256 bits)';

  @override
  String get copyRecoveryKey => 'Copiar chave de recuperação';

  @override
  String get recoveryKeyCopied => 'Chave copiada para a área de transferência';

  @override
  String get recoverySavedCheckbox =>
      'Guardei minha chave de recuperação em local seguro e entendo que ela é indispensável caso eu esqueça a senha.';

  @override
  String get enterMyVault => 'Acessar meu cofre';

  @override
  String get unlockTitle => 'Desbloquear ZKVdrive';

  @override
  String get disconnect => 'Desconectar';

  @override
  String get vaultLockedTitle => 'Cofre criptografado bloqueado';

  @override
  String get vaultRecoveryTitle => 'Recuperação do cofre';

  @override
  String get unlockPasswordSubtitle =>
      'Digite sua senha mestra para descriptografar o cofre localmente.';

  @override
  String get unlockRecoverySubtitle =>
      'Digite sua chave de recuperação (grupos de 4 caracteres) para descriptografar a chave mestra localmente.';

  @override
  String get recoveryKeyInputLabel => 'Chave de recuperação (XXXX-XXXX-...)';

  @override
  String get decryptingLocally => 'Descriptografando localmente...';

  @override
  String get unlockButton => 'Desbloquear';

  @override
  String get unlockWithBiometrics => 'Desbloquear com biometria';

  @override
  String get useMasterPassword => 'Usar senha mestra';

  @override
  String get forgotPasswordUseRecovery =>
      'Esqueceu a senha? Use a chave de recuperação';

  @override
  String get invalidPasswordError => 'Senha mestra incorreta.';

  @override
  String get invalidRecoveryKeyError =>
      'Chave de recuperação inválida ou incorreta.';

  @override
  String get biometricCancelledError =>
      'Autenticação biométrica cancelada ou chave indisponível.';

  @override
  String get navMyVault => 'Meu Cofre';

  @override
  String get navRecents => 'Recentes';

  @override
  String get navSettings => 'Configurações';

  @override
  String get uploadAction => 'Enviar';

  @override
  String get newFolderAction => 'Nova pasta';

  @override
  String get newAction => 'Novo';

  @override
  String get lockAction => 'Bloquear';

  @override
  String get syncAction => 'Sincronizar';

  @override
  String get syncedSnackbar => 'Cofre sincronizado com a nuvem.';

  @override
  String get searchPlaceholder => 'Pesquisar no cofre (100% local)...';

  @override
  String get dropOverlayText =>
      'Solte arquivos aqui para criptografar e enviar';

  @override
  String emptySearchTitle(String query) {
    return 'Nenhum resultado para \"$query\"';
  }

  @override
  String get emptySearchSubtitle =>
      'A busca ocorre localmente no seu índice descriptografado.';

  @override
  String get emptyFolderTitle => 'Esta pasta está vazia';

  @override
  String get emptyFolderSubtitle =>
      'Arraste arquivos aqui ou clique em Enviar.';

  @override
  String get folderLabel => 'Pasta';

  @override
  String get actionPreview => 'Prévia segura';

  @override
  String get actionDownload => 'Baixar';

  @override
  String get actionRename => 'Renomear';

  @override
  String get actionMove => 'Mover';

  @override
  String get actionDelete => 'Excluir';

  @override
  String get cancelAction => 'Cancelar';

  @override
  String get createAction => 'Criar';

  @override
  String get saveAction => 'Salvar';

  @override
  String get folderNameLabel => 'Nome da pasta';

  @override
  String get folderNameHint => 'Ex.: Documentos fiscais';

  @override
  String get newNameLabel => 'Novo nome';

  @override
  String moveToTitle(String name) {
    return 'Mover \"$name\" para';
  }

  @override
  String get vaultRootOption => 'Meu Cofre (raiz)';

  @override
  String get deleteConfirmTitle => 'Excluir permanentemente?';

  @override
  String deleteConfirmBody(String name) {
    return '\"$name\" será excluído do cofre criptografado e da nuvem.';
  }

  @override
  String get saveDecryptedTitle => 'Salvar arquivo descriptografado';

  @override
  String downloadedSnackbar(String name) {
    return 'Baixado e descriptografado: $name';
  }

  @override
  String transferUploading(String name, int percent) {
    return 'Criptografando e enviando $name ($percent%)';
  }

  @override
  String transferDownloading(String name, int percent) {
    return 'Baixando e descriptografando $name ($percent%)';
  }

  @override
  String get viewerSubtitle =>
      'Descriptografado em memória • Apagado ao fechar';

  @override
  String get viewerDecrypting => 'Descriptografando com segurança...';

  @override
  String viewerError(String error) {
    return 'Não foi possível descriptografar a prévia:\n$error';
  }

  @override
  String viewerNoPreview(String mimeType, int bytes) {
    return 'Prévia integrada indisponível para este tipo ($mimeType). Arquivo descriptografado e verificado ($bytes bytes).';
  }

  @override
  String get viewerSaveToDevice => 'Salvar no dispositivo';

  @override
  String viewerPdfVerified(int bytes) {
    return 'Documento PDF verificado • $bytes bytes';
  }

  @override
  String get viewerPdfTempNote =>
      'Um arquivo temporário isolado será sobrescrito com zeros e excluído ao fechar.';

  @override
  String get viewerExportPdf => 'Exportar PDF descriptografado';

  @override
  String get settingsTitle => 'Configurações';

  @override
  String get biometricToggleTitle => 'Desbloqueio biométrico';

  @override
  String get biometricToggleSupported =>
      'Face ID, Touch ID, digital ou Windows Hello. Chave mestra armazenada apenas no cofre de hardware.';

  @override
  String get biometricToggleUnsupported =>
      'Biometria indisponível ou não configurada neste dispositivo.';

  @override
  String get autoLockTitle => 'Bloqueio automático por inatividade';

  @override
  String get autoLockSubtitle =>
      'Apaga imediatamente a chave mestra da memória e limpa o cache temporário.';

  @override
  String get autoLockNever => 'Nunca';

  @override
  String get appearanceTitle => 'Aparência';

  @override
  String get themeAuto => 'Auto';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeDark => 'Escuro';

  @override
  String get syncSettingsTitle => 'Sincronização multidispositivo';

  @override
  String get syncSettingsSubtitle =>
      'Verifica ETag / data remota de index.enc antes de gravar e atualiza ao voltar ao primeiro plano.';

  @override
  String get syncAutoMerge => 'Mesclagem auto';

  @override
  String get syncStrict => 'Estrito';

  @override
  String get vaultIdTitle => 'ID do cofre';

  @override
  String get cryptographyTitle => 'Criptografia';

  @override
  String get aboutSecurityTitle => 'Sobre e Segurança';

  @override
  String get aboutSecuritySubtitle =>
      'Design zero-knowledge, licença GNU GPLv3 e repositório GitHub';

  @override
  String get lockVaultNow => 'Bloquear cofre agora';

  @override
  String get disconnectCloudAccount => 'Desconectar conta na nuvem';

  @override
  String get aboutTagline =>
      'Cofre em nuvem 100% Zero-Knowledge • Código aberto';

  @override
  String get aboutZkHeading => 'Arquitetura 100% Zero-Knowledge';

  @override
  String get aboutZkBullet1 =>
      'Sem servidores ZKVdrive: o app se comunica diretamente entre seu dispositivo e seu Google Drive.';

  @override
  String get aboutZkBullet2 =>
      'Criptografia total no cliente: arquivos, nomes e pastas são criptografados localmente antes do envio.';

  @override
  String get aboutZkBullet3 =>
      'Derivação local Argon2id: sua senha mestra nunca sai do dispositivo.';

  @override
  String get aboutZkBullet4 =>
      'XChaCha20-Poly1305 autenticado e secretstream de 64 KiB via libsodium.';

  @override
  String get aboutZkBullet5 =>
      'Somente chaveiro de hardware: com biometria ativada, a chave mestra nunca é gravada em texto plano no disco.';

  @override
  String get aboutLicenseHeading => 'Licença livre GNU GPLv3';

  @override
  String get aboutLicenseBullet1 =>
      'ZKVdrive é software livre distribuído sob a GNU General Public License v3.0 (GPLv3).';

  @override
  String get aboutLicenseBullet2 =>
      'O código-fonte é totalmente auditável, modificável e redistribuível sob os termos da GPLv3.';

  @override
  String get aboutGithubHeading => 'Código-fonte e relato de vulnerabilidades';

  @override
  String get aboutOpenGithub => 'Abrir repositório GitHub';

  @override
  String get aboutGithubCopied =>
      'Link do GitHub copiado: https://github.com/TMPJ-eng/ZKVdrive';

  @override
  String get googleClientIdMissing =>
      'Configure GOOGLE_CLIENT_ID via --dart-define=GOOGLE_CLIENT_ID=... para ativar Google Drive OAuth PKCE.';

  @override
  String currentVersionLabel(String version) {
    return 'Versão $version';
  }

  @override
  String get updatesSectionTitle => 'Atualizações';

  @override
  String get updatesManualOnlyNote =>
      'O ZKVdrive nunca verifica atualizações automaticamente. Clique abaixo para consultar o GitHub Releases sob demanda.';

  @override
  String get checkForUpdatesButton => 'Verificar atualizações';

  @override
  String get checkingForUpdates => 'Consultando GitHub Releases...';

  @override
  String updateAvailableMessage(String version) {
    return 'Uma nova versão ($version) está disponível no GitHub Releases.';
  }

  @override
  String get downloadUpdateButton => 'Baixar atualização';

  @override
  String appUpToDateMessage(String version) {
    return 'O ZKVdrive está atualizado (v$version).';
  }

  @override
  String get updateCheckError =>
      'Não foi possível verificar atualizações agora. Verifique sua conexão.';

  @override
  String get aboutAndUpdatesChip => 'Atualizações e info';

  @override
  String get savedAccountsHeading => 'Seus cofres e contas';

  @override
  String get addAnotherAccountHeading => 'Adicionar outro Drive ou cofre';

  @override
  String get localVaultTitle => 'Pasta local criptografada';

  @override
  String get localVaultSubtitle =>
      'Zero configuração • Disco local, SSD externo, USB ou pasta iCloud';

  @override
  String get addGoogleDriveTitle => 'Conectar conta Google Drive';

  @override
  String get accountNameLabel => 'Nome da conta';

  @override
  String get googleClientIdHelper =>
      'Cole uma única vez seu Client ID e Client Secret do Google Desktop OAuth (salvos localmente para todas as suas contas). O Google exige ambos em apps desktop mesmo com PKCE.';

  @override
  String get connectGoogleButton => 'Entrar com Google';

  @override
  String get switchAccountAction => 'Trocar conta / cofre';

  @override
  String get openSetupGuideButton => 'Guia passo a passo (2 min)';

  @override
  String get googleGuideTitle => 'Guia de configuração do Google Drive';

  @override
  String get googleGuideIntro =>
      'Como o ZKVdrive não tem servidores intermediários, você conecta ao Google Drive usando seu próprio Client ID público e gratuito do Google OAuth. Você faz isso apenas uma vez e depois pode adicionar 1, 2 ou quantas contas quiser.';

  @override
  String get googleGuideStep1Title =>
      'Criar um projeto gratuito no Google Cloud';

  @override
  String get googleGuideStep1Body =>
      'Abra o Google Cloud Console e crie um novo projeto chamado \"ZKVdrive\" (não exige cartão de crédito).';

  @override
  String get googleGuideOpenCloudConsole => 'Criar projeto no Google Cloud';

  @override
  String get googleGuideStep2Title => 'Ativar a Google Drive API';

  @override
  String get googleGuideStep2Body =>
      'No seu projeto ZKVdrive, abra a página da Google Drive API e clique em \"Ativar\".';

  @override
  String get googleGuideOpenDriveApi => 'Abrir Google Drive API';

  @override
  String get googleGuideStep3Title => 'Configurar a tela de permissão OAuth';

  @override
  String get googleGuideStep3Body =>
      'Escolha \"Externo\", preencha \"ZKVdrive\" e seu e-mail. Em Escopos, adicione APENAS o escopo mínimo drive.file abaixo. Em Usuários de teste, adicione cada Gmail que deseja conectar.';

  @override
  String get googleGuideOpenConsentScreen => 'Abrir tela de permissão OAuth';

  @override
  String get copyScopeTooltip => 'Copiar escopo';

  @override
  String get googleGuideStep4Title =>
      'Criar um ID do cliente OAuth (App para computador)';

  @override
  String get googleGuideStep4Body =>
      'Vá em Credenciais → «Criar credenciais» → «ID do cliente OAuth» → Tipo: «App para computador» (Desktop app). Copie TANTO o Client ID (.apps.googleusercontent.com) QUANTO o Client Secret (GOCSPX-...): o Google exige ambos no desktop mesmo com PKCE.';

  @override
  String get googleGuideOpenCredentials => 'Abrir página de Credenciais';

  @override
  String get googleGuideStep5Title =>
      'Cole seu Client ID e Client Secret uma única vez';

  @override
  String get googleGuideStep5Body =>
      'Cole os dois valores abaixo e clique em Salvar e continuar. Eles serão lembrados localmente para todas as suas contas Google Drive.';

  @override
  String get googleGuideSaveAndContinue => 'Salvar e continuar';

  @override
  String get downloadAndInstallButton => 'Baixar e instalar';

  @override
  String get openOnGithubButton => 'Abrir no GitHub';

  @override
  String downloadingUpdateProgress(int percent) {
    return 'Baixando $percent%...';
  }

  @override
  String get verifyingUpdateChecksum => 'Verificando hash SHA-256...';

  @override
  String get updateReadyInstalled =>
      'Atualização verificada (SHA-256 OK) e aberta. Siga o instalador para substituir o ZKVdrive — seus cofres e configurações permanecem intactos.';

  @override
  String get updateOpenInstallerAgain => 'Abrir instalador novamente';

  @override
  String updateDownloadFailed(String error) {
    return 'Falha ao baixar ou verificar SHA-256: $error';
  }

  @override
  String get googleClientSecretLabel =>
      'Client Secret do Google OAuth (Desktop)';

  @override
  String get googleGuideTestUsersWarning =>
      'Importante: em Público-alvo → Usuários de teste (Test users), você DEVE adicionar cada endereço Gmail que deseja conectar, caso contrário o Google bloqueará o login (Erro 403).';

  @override
  String get uploadFolderAction => 'Enviar pasta';

  @override
  String get restartToUpdateButton => 'Reiniciar para atualizar';

  @override
  String updateReadyToRestart(String version) {
    return 'Atualização $version verificada (SHA-256 OK) e pronta. Clique em Reiniciar para aplicá-la automaticamente — seus cofres e configurações permanecem intactos.';
  }

  @override
  String get preparingUpdateInstall => 'Preparando atualização...';

  @override
  String get foldersSectionLabel => 'Pastas';

  @override
  String get filesSectionLabel => 'Arquivos';

  @override
  String get gridViewTooltip => 'Visualização em grade';

  @override
  String get listViewTooltip => 'Visualização em lista';

  @override
  String storageUsedLabel(int count, String size) {
    return '$count arquivos criptografados • $size';
  }

  @override
  String get multiSyncAction => 'Sincronizar para outros cofres';

  @override
  String get multiSyncDialogTitle => 'Copiar para outros cofres';

  @override
  String get multiSyncDialogSubtitle =>
      'Selecione um ou mais cofres (Google Drive, pasta local, SSD…) para copiar e recriptografar este conteúdo. Arquivos idênticos são ignorados.';

  @override
  String get multiSyncNoOtherVaults =>
      'Adicione primeiro outro Google Drive ou cofre local para espelhar pastas em vários drives.';

  @override
  String get multiSyncLockedHint =>
      'Desbloqueie este cofre uma vez nesta sessão para selecioná-lo';

  @override
  String multiSyncStartButton(int count) {
    return 'Sincronizar ($count)';
  }

  @override
  String multiSyncDoneSnackbar(int copied, int vaults, int skipped) {
    return '$copied arquivo(s) copiado(s) para $vaults cofre(s) ($skipped já atualizados).';
  }

  @override
  String get autoMirrorSectionTitle => 'Backup automático multi-cofres';

  @override
  String get autoMirrorSectionSubtitle =>
      'Todo novo arquivo ou pasta adicionado a este cofre é copiado e recriptografado automaticamente nos cofres ativados com sua própria chave mestra (exclusões nunca são propagadas).';

  @override
  String get autoMirrorToggleInDialog =>
      'Sincronizar automaticamente todos os arquivos futuros para estes cofres';

  @override
  String autoMirrorActiveBadge(int count) {
    return 'Backup automático ativo ($count)';
  }

  @override
  String get securityModeTitle => 'Modo de segurança';

  @override
  String get securityModeChillLabel => 'Relax (Diário)';

  @override
  String get securityModeUltraLabel => 'Ultra-Seguro';

  @override
  String get securityModeChillDesc =>
      '100% criptografado no Google Drive, mas abre direto seus arquivos neste dispositivo sem redigitar a senha toda hora (bloqueio automático desligado).';

  @override
  String get securityModeUltraDesc =>
      'Segurança máxima: nunca lembra sua chave neste dispositivo, pede a senha mestra sempre e bloqueia automaticamente após inatividade.';

  @override
  String get rememberOnThisDeviceLabel =>
      'Permanecer desbloqueado neste dispositivo (Modo Relax)';

  @override
  String get addWebDavTitle => 'Conectar WebDAV / Nextcloud';

  @override
  String get webDavUrlLabel => 'URL do servidor (HTTPS)';

  @override
  String get webDavUsernameLabel => 'Usuário';

  @override
  String get webDavPasswordLabel => 'Senha ou senha de aplicativo';

  @override
  String get webDavHelper =>
      'Funciona com Nextcloud (/remote.php/dav/files/usuario/), ownCloud, Synology NAS, kDrive, Koofr ou qualquer servidor WebDAV. A senha fica salva no chaveiro seguro do sistema.';
}
