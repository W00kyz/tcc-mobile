/// Every user-facing pt-BR string in the app, in one place (RNF02).
///
/// Widgets never hold literal copy — they reference `AppStrings.*`. This is a
/// plain constant table, not a full i18n framework: the app ships pt-BR only
/// (Android, PU/UFCG field workers), so a `Locale`-aware `.arb` toolchain would
/// be machinery with no second locale to justify it. Interpolation and
/// pluralization are `static String name(...)` helpers.
///
/// Example:
/// ```dart
/// FilledButton(onPressed: scan, child: const Text(AppStrings.scanQrButton));
/// Text(AppStrings.routePendingSync(count));
/// ```
abstract final class AppStrings {
  // --- common (shared across screens) ---
  static const String commonCancel = 'Cancelar';
  static const String commonConfirm = 'Confirmar';
  static const String commonSave = 'Salvar';
  static const String commonBack = 'Voltar';

  /// A distance rendered as `<n> m` (candidate tiles, route legs).
  static String meters(int m) => '$m m';

  // --- login ---
  static const String loginBrand = 'PU · UFCG';
  static const String loginTitle = 'Monitoramento de Rotas';
  static const String loginEmailLabel = 'E-mail';
  static const String loginPasswordLabel = 'Senha';
  static const String loginSubmitButton = 'Entrar';
  static const String loginSubmitting = 'Entrando…';
  static const String loginInvalidCredentials = 'E-mail ou senha incorretos.';
  static const String loginNetworkError =
      'Sem conexão com o servidor. Tente novamente quando houver sinal.';
  static const String loginForgotPassword = 'Esqueci minha senha';
  static const String forgotPasswordTitle = 'Recuperar senha';
  static const String forgotPasswordIntro =
      'Informe seu e-mail cadastrado. Enviaremos um link para definir uma '
      'nova senha.';
  static const String forgotPasswordSend = 'Enviar link';
  static const String forgotPasswordCancel = 'Cancelar';
  static const String forgotPasswordSent =
      'Se o e-mail estiver cadastrado, você receberá um link em instantes.';
  static const String forgotPasswordError =
      'Não foi possível enviar o link. Verifique a conexão e tente novamente.';
  static const String loginCreateAccount = 'Criar conta';

  // --- self-registration (alocação automática §9) ---
  static const String registrationTitle = 'Criar conta';
  static const String registrationNameLabel = 'Nome';
  static const String registrationEmailLabel = 'E-mail';
  static const String registrationPasswordLabel = 'Senha';
  static const String registrationCompanyLabel = 'Empresa';
  static const String registrationNameRequired = 'Informe seu nome.';
  static const String registrationEmailInvalid = 'Informe um e-mail válido.';
  static const String registrationPasswordTooShort =
      'A senha precisa ter pelo menos 8 caracteres.';
  static const String registrationPasswordTooLong =
      'A senha pode ter no máximo 128 caracteres.';
  static const String registrationCompanyRequired = 'Escolha sua empresa.';
  static const String registrationAcceptNotice = 'Li e aceito';
  static const String registrationSubmit = 'Enviar cadastro';
  static const String registrationSubmitting = 'Enviando…';
  static const String registrationSent =
      'Cadastro enviado. Aguarde a aprovação do gestor.';
  static const String registrationEmailTaken =
      'Este e-mail já está cadastrado.';
  static const String registrationNoticeOutdated =
      'O aviso de privacidade foi atualizado. Leia e aceite a nova versão.';
  static const String registrationError =
      'Não foi possível enviar o cadastro. Verifique a conexão e tente '
      'novamente.';
  static const String registrationInvalidData =
      'Verifique os dados informados.';
  static const String registrationCompanyGone =
      'A empresa escolhida não está mais disponível. Escolha novamente.';
  static const String registrationServerError =
      'O servidor não conseguiu registrar o cadastro. Tente novamente mais '
      'tarde.';
  static const String registrationLoadError =
      'Não foi possível carregar as empresas e o aviso de privacidade.';
  static const String registrationRetry = 'Tentar novamente';

  /// The `Versão <n>` label under the privacy notice title.
  static String registrationNoticeVersion(int version) => 'Versão $version';

  // --- approval gate (alocação automática §9) ---
  static const String approvalPendingMessage =
      'Seu cadastro está aguardando aprovação do gestor.';
  static const String approvalRejectedMessage =
      'Seu cadastro não foi aprovado.';
  static const String approvalDeactivatedMessage =
      'Seu cadastro foi desativado pelo gestor.';
  static const String approvalEmptyCard =
      'Seu cartão chega quando a gestora aprovar o cadastro';
  static const String approvalRefreshButton = 'Atualizar';
  static const String approvalExitButton = 'Sair';
  static const String approvalStillPending =
      'Seu cadastro ainda aguarda aprovação.';
  static const String approvalNetworkError =
      'Sem conexão com o servidor. Tente novamente quando houver sinal.';

  /// The manager's reason under a rejection.
  static String approvalRejectionReason(String reason) => 'Motivo: $reason';

  // --- route screen ---
  static const String routeLoadError = 'Não foi possível carregar sua rota.';
  static const String routeStartButton = 'Iniciar rota';
  static const String routeSignalImpossibilityButton =
      'Sinalizar impossibilidade';
  static const String routeNotificationsTooltip = 'Notificações';
  static const String routeCheckInDone = 'Check-in registrado.';
  static const String routeImpedimentReported = 'Impossibilidade sinalizada.';

  // --- route by building · floor and task actions ---
  static const String floorHasNoOpenTasks =
      'Este andar não tem tarefas abertas na sua rota';
  static const String floorCheckOutDone =
      'Andar concluído · enviado quando houver rede';
  static const String taskImpededDone = 'Impossibilidade registrada';
  static String exitQrWrongFloor(String floorLabel) =>
      'Este QR não é do $floorLabel';
  static const String floorDataOutdated =
      'Atualize a rota com internet para fazer o check-in do andar';

  /// The entry QR of a floor in another building: `Este QR é de <prédio>`.
  static String entryQrOtherBuilding(String building) =>
      'Este QR é de $building';

  /// A floor whose label is a bare number: `Andar <n>`.
  static String floorNumbered(String n) => 'Andar $n';
  static String floorCheckInDone(int n) =>
      'Check-in do andar feito · $n ${n == 1 ? 'tarefa' : 'tarefas'}';

  // --- task dialog and impossibility reason ---
  static const String taskObservationLabel =
      'Observação, sugestão ou reclamação';
  static const String taskAddPhotos = 'Adicionar fotos';
  static const String taskRemovePhoto = 'Remover foto';
  static const String taskNeedsFloorCheckIn =
      'Faça o check-in do andar para registrar esta tarefa';
  static const String taskConclude = 'Concluir tarefa';
  static const String taskGateLocationOff =
      'Ative a localização para concluir.';
  static const String taskGateSearching = 'Buscando sua posição…';

  /// The gate of a place: [distanceM] away, [radiusM] allowed.
  static String taskGateTooFar(int distanceM, int radiusM) =>
      'Você está a $distanceM m do local; chegue a até $radiusM m.';
  static const String taskRequiresPhotos = 'Exige pelo menos 2 fotos';
  static const String impossibilityReasonTitle = 'Por que não é possível?';
  static const String impossibilityNoteTrimmed =
      'A observação será enviada com os primeiros 500 caracteres';
  static const String taskSaveFailed =
      'Não foi possível salvar. Tente de novo.';

  // --- a location completion the server refused ---
  static const String locationRefusedPlaceFallback = 'este local';
  static String locationRefusedOutOfRadius(String place, int meters) =>
      'Conclusão recusada em $place: você estava a $meters m do local.';
  static String locationRefusedTooFar(String place) =>
      'Conclusão recusada em $place: você estava longe do local.';
  static String locationRefusedNoLocation(String place) =>
      'Conclusão recusada em $place: sem localização ativa.';

  // --- building sheet: header, floor card, scan footer ---
  static const String buildingSheetNext = 'Próximo ponto';
  static const String buildingSheetSelected = 'Prédio selecionado';
  static const String scanExitQrButton = 'Escanear QR de saída';
  static const String scanNeedsProximity =
      'Aproxime-se do prédio para escanear';
  static const String scanExitNeedsAllTasks =
      'Carimbe todas as tarefas do andar para sair';
  static const String floorCardDone = 'Prédio concluído';

  /// Another floor's check-in is still open:
  /// `Finalize <prédio> · <andar> antes`.
  static String scanFinishOpenFloor(String building, String floor) =>
      'Finalize $building · $floor antes';

  /// The floor card's title: `Complete <n> tarefas`.
  static String floorCardTitle(int n) =>
      'Complete $n ${n == 1 ? 'tarefa' : 'tarefas'}';

  static const String routeLocationUnavailable =
      'Não foi possível obter sua localização.';
  static const String routeLocationUnavailableCheckIn =
      'Sem localização agora. O registro foi feito mesmo assim.';

  // --- route screen · batches (spec 2026-10-20-alocacao-automatica §6.4) ---
  static const String routeNotServiceDay = 'Hoje não é dia de serviço.';
  static const String routeStartOffline =
      'Conecte-se à internet para iniciar a rota.';
  static const String routeOutsideCampus =
      'Você precisa estar no campus para iniciar.';
  static const String routeWorkdayOver = 'O expediente de hoje já terminou.';
  static const String routeStartNotOpenYet = 'O expediente ainda não abriu.';
  static const String routeStartLocationOff =
      'Ative a localização para iniciar a rota.';
  static const String routeFinishedButton = 'Rota finalizada';
  static String routeStartCountdown(Duration left) {
    final minutes = left.inMinutes.toString().padLeft(2, '0');
    final seconds = (left.inSeconds % 60).toString().padLeft(2, '0');
    return 'Abre em $minutes:$seconds';
  }

  static const String routeNoMorePoints = 'Não há mais pontos agora.';
  static const String routeStartFailed =
      'Não foi possível iniciar a rota. Tente novamente.';
  static const String routeNextBatchOffline =
      'Conecte-se para receber mais pontos';

  /// Why a paused route's points went back to the pool.
  static String routePausedReason(String reason) => 'Motivo: $reason';

  /// A stop's `release_reason` code in words (same labels as the dashboard).
  static String releaseReasonLabel(String code) => switch (code) {
    'IMPEDIMENT' => 'Impedimento',
    'ROUTE_REMAINDER' => 'Resto da rota impedido',
    'LEFT_CAMPUS' => 'Saiu do campus',
    'LOCATION_SILENCE' => 'Sem localização',
    'END_OF_DAY' => 'Fim do expediente',
    _ => code,
  };

  // --- route screen · sync banner ---
  static const String routeSyncBlockedBanner =
      'Sincronização bloqueada — toque para ver';
  static const String routeAllSynced = 'Tudo enviado';
  // --- sync snackbars and detail sheet (redesign §6.7) ---
  static String syncSending(int n) =>
      'Enviando $n ${n == 1 ? 'registro' : 'registros'}…';
  static String syncWaiting(int n) =>
      '$n ${n == 1 ? 'registro aguardando' : 'registros aguardando'} envio';
  static String syncBlockedNotice(int n) => n == 1
      ? '1 registro não pôde ser enviado'
      : '$n registros não puderam ser enviados';
  static const String syncSendAction = 'Enviar';
  static const String syncSeeAction = 'Ver';
  static const String syncDetailTitle = 'Envio de registros';
  static String syncDetailPending(int n) => '$n aguardando envio';
  static String syncDetailBlocked(int n) => '$n bloqueados';
  static const String syncSendNow = 'Enviar agora';
  static const String syncSeeBlocked = 'Ver registros bloqueados';

  // --- background sync notifications (redesign §6.9) ---
  static const String syncNotificationChannelName = 'Envio de registros';
  static const String syncNotificationChannelDescription =
      'Mostra o envio dos registros feito com o app fechado.';
  static const String syncAttentionChannelName = 'Registros com problema';
  static const String syncAttentionChannelDescription =
      'Avisa quando um registro não pôde ser enviado.';
  static String syncNotificationProgress(int done, int total) =>
      'Enviando registros · $done de $total';
  static String syncNotificationFinished(int n) =>
      'Registros enviados · $n ${n == 1 ? 'registro' : 'registros'}';
  static String syncNotificationAttention(int n) => n == 1
      ? '1 registro precisa de atenção'
      : '$n registros precisam de atenção';

  /// `<n> ação(ões) aguardando sincronização`.
  static String routePendingSync(int n) =>
      '$n ${n == 1 ? 'ação' : 'ações'} aguardando sincronização';

  // --- in-progress block (redesign §6.2) ---
  /// Under a closed "Concluir": `Falta 1 foto` / `Faltam <n> fotos`
  /// (ruling R11).
  static String missingPhotos(int n) =>
      n == 1 ? 'Falta 1 foto' : 'Faltam $n fotos';

  // --- photo-sequence camera ---
  static const String photoSequenceDone = 'Pronto';
  static const String photoSequenceDelete = 'Apagar';
  static const String photoSequenceShutter = 'Tirar foto';
  static const String photoSequenceClose = 'Fechar';
  static const String photoSequenceSynced = 'Foto já enviada';
  static const String photoSequenceNotSent = 'Foto ainda não enviada';
  static const String photoSequenceBlocked = 'Foto não pôde ser enviada';
  static const String photoSequenceCameraError =
      'Não foi possível abrir a câmera.';
  static const String photoSequenceSaveError =
      'Não foi possível salvar a foto.';
  static const String photoSequenceDeleteError =
      'Não foi possível apagar a foto.';

  /// `<prédio> · <andar>`; an outdoor place has no floor, so [floor] is null
  /// and the title is its name alone.
  static String photoSequenceTitle(String building, String? floor) =>
      floor == null ? building : '$building · $floor';
  static String photoSequenceRequiredCounter(int n, int minimum) =>
      '$n de $minimum obrigatórias';
  static String photoSequenceCounter(int n) => n == 1 ? '1 foto' : '$n fotos';
  static String photoSequenceMissing(int n) => 'Falta $n';
  static String photoSequencePhoto(int n) => 'Foto $n';
  static String photoSequencePending(int n) => 'Foto $n pendente';

  // --- map ---
  static const String mapApproximateLegLabel = 'trajeto aproximado';
  static String buildingPinSemantics(
    int number,
    String name,
    int done,
    int total,
  ) => '$number. $name, $done de $total tarefas';

  // --- scan screen ---
  static const String scanInvalidQr =
      'Esse QR não é do sistema. Tente o QR fixado no andar.';
  static const String scanFramingPrompt = 'Aponte para o QR Code do andar';
  static const String scanTorch = 'Lanterna';
  static const String scanCancel = 'Cancelar';
  static const String scanPermissionTitle = 'A câmera está desligada';
  static const String scanPermissionBody =
      'O app precisa da câmera para ler o QR Code fixado no andar e '
      'confirmar que você está no lugar certo.';
  static const String scanOpenSettings = 'Abrir configurações';
  static const String scanCameraError = 'Não foi possível abrir a câmera.';

  /// Context line under the frame at check-in: `Entrada · <prédio>`.
  static String scanEntryContext(String building) => 'Entrada · $building';

  /// Context line under the frame at check-out:
  /// `Saída · <prédio> · <andar>`.
  static String scanExitContext(String building, String floor) =>
      'Saída · $building · $floor';

  // --- blocked sync screen ---
  static const String blockedSyncAppBarTitle = 'Sincronização bloqueada';
  static const String blockedSyncLoadError =
      'Não foi possível carregar as operações bloqueadas.';
  static const String blockedSyncEmpty = 'Nenhuma operação bloqueada.';
  static const String blockedSyncRetryButton = 'Tentar de novo';
  static const String blockedSyncUnknownError = 'Erro desconhecido';
  static const String blockedSyncKindCheckIn = 'Check-in';
  static const String blockedSyncKindCheckOut = 'Check-out';
  static const String blockedSyncKindPhoto = 'Foto';
  static const String blockedSyncKindNote = 'Observação';
  static const String blockedSyncKindImpediment = 'Impedimento';
  static const String blockedSyncKindLocationCompletion =
      'Conclusão por localização';

  /// A `<kind> — <reference>` outbox-row label.
  static String blockedSyncRowLabel(String kind, String reference) =>
      '$kind — $reference';

  // --- released stops with local data: blocked sync screen and /contestacoes
  // (alocação automática §7.5) ---
  static const String releasedStopAppealButton = 'Contestar';
  static const String releasedStopDiscardButton = 'Descartar';
  static const String releasedStopDiscardTitle = 'Descartar dados deste ponto?';
  static const String releasedStopDiscardBody =
      'As fotos e registros feitos offline neste ponto serão '
      'apagados do aparelho.';
  static const String releasedStopDiscarded = 'Dados do ponto descartados.';

  /// The heading of a stop whose late writes the server refused.
  static String releasedStopTitle(String reference) =>
      'Ponto liberado — $reference';

  /// Why the server released that stop.
  static String releasedStopReason(String reason) => 'Motivo: $reason';

  /// Under a released stop the worker can no longer appeal.
  static const String releasedStopNotAppealable =
      'Não aceita contestação — você pode descartar os dados.';

  // --- impediment dialog (alocação automática §7.1) ---
  static const String impedimentReasonAccessBlocked = 'Acesso bloqueado';
  static const String impedimentReasonSiteRefusal = 'Recusa do local';
  static const String impedimentReasonHealthIssue = 'Problema de saúde';
  static const String impedimentReasonOther = 'Outro';

  // --- bottom bar ---
  static const String tabRoute = 'Rota';
  static const String tabAppeals = 'Contestações';

  // --- appeals (alocação automática §7.5) ---
  static const String appealsTooltip = 'Contestações';
  static const String appealsAppBarTitle = 'Contestações';
  static const String appealsLocalTitle =
      'Pontos liberados com dados neste aparelho';
  static const String appealsEligibleTitle =
      'Pontos liberados que você pode contestar';
  static const String appealsEligibleEmpty = 'Nenhum ponto para contestar.';
  static const String appealsEmptyTitle = 'Nenhuma contestação por enquanto';
  static const String appealsEmptyBody =
      'Quando um ponto seu for liberado, você poderá contestar por aqui.';
  static const String appealsMineTitle = 'Minhas contestações';
  static const String appealsMineEmpty = 'Você ainda não enviou contestações.';
  static const String appealsLoadError =
      'Não foi possível carregar as contestações.';
  static const String releasedStopsSnackbar =
      'Estes pontos foram liberados — você pode contestar.';
  static const String releasedStopsSnackbarAction = 'Contestar';

  /// The details line of a contestable point. [floor] is null for an
  /// outdoor place, which has none.
  static String appealEligibleDetails({
    required String building,
    required String? floor,
    required String reason,
    required String deadline,
  }) {
    final where = floor == null ? building : '$building · $floor';
    return '$where\nMotivo: $reason · Prazo: $deadline';
  }

  /// The details line of a filed appeal: `<prédio> · enviado em <quando>`.
  static String appealFiledDetails(String building, String filedAt) =>
      '$building · enviado em $filedAt';

  /// An appeal's `status` in words.
  static String appealStatusLabel(String status) => switch (status) {
    'PENDING' => 'Em análise',
    'ACCEPTED' => 'Aceito',
    'REJECTED' => 'Recusado',
    _ => status,
  };

  /// Who decided an appeal and, when they wrote one, their note.
  static String appealReview(String reviewer, String? note) =>
      note == null ? 'Por $reviewer' : '$reviewer: $note';

  // --- appeal form (alocação automática §7.5) ---
  static const String appealFormTitle = 'Contestar';
  static const String appealReasonLabel = 'Motivo';
  static const String appealReasonNoSignal = 'Fiquei sem sinal';
  static const String appealReasonLeftBriefly = 'Saí rapidamente do campus';
  static const String appealReasonAppClosed = 'O app fechou ou descarregou';
  static const String appealReasonOther = 'Outro';
  static const String appealNoteHint = 'Observação (opcional)';
  static const String appealClaimedTimeLabel = 'Horário declarado';
  static const String appealClaimedTimeNone = 'Não informado';
  static const String appealSubmit = 'Enviar contestação';
  static const String appealLocalDataWarning =
      'As fotos feitas offline neste ponto não serão enviadas com '
      'a contestação e serão apagadas do aparelho.';
  static const String appealWarningConfirm = 'Enviar';
  static const String appealSent = 'Contestação enviada.';
  static const String appealSentCleanupFailed =
      'A contestação foi enviada, mas os dados deste ponto não puderam ser '
      'apagados do aparelho. Toque em "Enviar contestação" de novo.';
  static const String appealSendError =
      'Não foi possível enviar a contestação. Verifique a conexão e tente '
      'novamente.';

  /// `Motivo da liberação: <motivo>`.
  static String appealReleaseReason(String reason) =>
      'Motivo da liberação: $reason';

  /// Why the server refused an appeal (409 `NOT_APPEALABLE` `reason_code`).
  static String appealRefusal(String reasonCode) => switch (reasonCode) {
    'NOT_OWNER' => 'Este ponto não é seu.',
    'NOT_RELEASED' => 'Este ponto não está liberado.',
    'REASON_NOT_APPEALABLE' =>
      'Pontos liberados por impedimento não aceitam contestação.',
    'ALREADY_CHECKED_OUT' => 'A conclusão deste ponto já foi registrada.',
    'WINDOW_EXPIRED' => 'O prazo para contestar este ponto terminou.',
    'ALREADY_APPEALED' => 'Você já contestou este ponto.',
    _ => appealSendError,
  };

  // --- notifications screen ---
  static const String notificationsAppBarTitle = 'Notificações';
  static const String notificationsLoadError =
      'Não foi possível carregar as notificações.';
  static const String notificationsEmpty = 'Nenhuma notificação.';
  static const String notificationsEmptyBody =
      'Avisos da gestora e alertas da rota aparecem aqui.';
  static const String notificationKindAlert = 'Alerta';
  static const String notificationKindImpedimentReported = 'Impossibilidade';
  static const String notificationKindAppealFiled = 'Contestação';

  /// `<kind> · <timestamp>` metadata line under a notification.
  static String notificationMeta(String kind, String timestamp) =>
      '$kind · $timestamp';

  // --- permissions onboarding (first access) ---
  static const String permissionsTitle = 'Permissões do aplicativo';
  static const String permissionsIntro =
      'Para trabalhar a rota, o aplicativo precisa de algumas permissões do '
      'celular. Toque em cada uma para permitir.';
  static const String permissionLocationLabel = 'Localização';
  static const String permissionLocationWhy =
      'Mostra onde você está no mapa e registra os pontos visitados.';
  static const String permissionCameraLabel = 'Câmera';
  static const String permissionCameraWhy =
      'Lê os QR Codes dos andares e tira as fotos de evidência.';
  static const String permissionNotificationsLabel = 'Notificações';
  static const String permissionNotificationsWhy =
      'Avisa sobre alertas da rota, como o aviso de silêncio.';
  static const String permissionAlwaysLabel =
      'Localização o tempo todo (recomendada)';
  static const String permissionAlwaysWhy =
      'Continua registrando a rota mesmo com a tela bloqueada.';
  static const String permissionsMissingSnack =
      'Faltam permissões para o app funcionar. '
      'Ative-as nas configurações do app.';
  static const String permissionsContinue = 'Continuar';
  static const String permissionsOpenSettings = 'Abrir configurações';
  static const String permissionsSettingsHint =
      'Permissão negada. Libere nas configurações do celular e volte aqui.';

  // --- consent gate (Etapa 11 Task 10) ---
  static const String consentTitle = 'Antes de continuar';
  static const String consentBody =
      '[Texto de consentimento — placeholder. A Prefeitura Universitária da '
      'UFCG coleta seus dados de identificação, localização durante a jornada '
      'de trabalho e registros de execução de rota para fins de fiscalização '
      'da prestação de serviços (LGPD, art. 7º). O tratamento segue a '
      'finalidade descrita e os dados são retidos pelo prazo definido na '
      'política interna. Substituir por texto revisado pelo DPO antes do '
      'piloto.]';
  static const String consentAcceptButton = 'Li e concordo';
  static const String consentLoadError =
      'Não foi possível carregar o termo de consentimento.';
  static const String consentExitButton = 'Sair';

  // --- "meus dados" screen (Etapa 11 Task 11) ---
  static const String myDataTitle = 'Meus dados';
  static const String myDataLoading = 'Carregando seus dados…';
  static const String myDataError = 'Não foi possível carregar seus dados.';
  static const String myDataEmpty = 'Nenhum dado registrado.';
  static const String myDataSectionProfile = 'Perfil';
  static const String myDataSectionConsent = 'Consentimento';
  static const String myDataSectionActivity = 'Atividade';
  static const String myDataSectionFieldWorker = 'Cadastro de campo';
  static const String myDataSectionAuthEvents = 'Acessos à conta';
  static const String myDataSectionExecutions = 'Execuções de rota';
  static const String myDataSectionEvidence = 'Evidências';
  static const String myDataSectionPositions = 'Registros de localização';
  static const String myDataSectionNotifications = 'Notificações';
  static const String myDataFieldEmail = 'E-mail';
  static const String myDataFieldName = 'Nome';
  static const String myDataFieldRole = 'Perfil de acesso';
  static const String myDataFieldActive = 'Conta ativa';
  static const String myDataFieldInactive = 'Conta inativa';
  static const String myDataFieldCreatedAt = 'Criada em';
  static const String myDataFieldFullName = 'Nome completo';
  static const String myDataFieldCompany = 'Empresa contratada';
  static const String myDataFieldServiceTypes = 'Tipos de serviço';
  static const String myDataFieldTotal = 'Total';
  static const String myDataFieldFirstAt = 'Primeiro registro';
  static const String myDataFieldLastAt = 'Último registro';
  static const String myDataFieldEvidenceItems = 'Itens';
  static const String myDataFieldEvidenceBytes = 'Tamanho aproximado';
  static const String myDataFieldNotificationsUnread = 'Não lidas';

  /// A `versão <n>` label for a consent-history entry.
  static String myDataConsentVersion(int version) => 'versão $version';

  /// An approximate size rendered in kilobytes, e.g. `~ 1234 KB`.
  static String myDataKilobytes(int bytes) => '~ ${(bytes / 1024).round()} KB';

  // --- data-collection notice (Etapa 11 Task 12) ---
  static const String collectionNotificationTitle =
      'Coleta de localização ativa';
  static const String collectionNotificationBody =
      'Sua localização está sendo registrada durante a rota para fins de '
      'fiscalização.';
  static const String collectionNotificationChannelName =
      'Coleta de localização';
  static const String collectionNotificationChannelDescription =
      'Aviso persistente enquanto a localização é registrada durante a rota.';
  static const String locationPurposeRationale =
      'A localização é usada apenas para confirmar a presença nos pontos da '
      'rota e não é compartilhada fora da Prefeitura Universitária.';

  // --- location in two modes and the silence warning (alocação §7.3) ---
  /// The fixed notification of the background-location foreground service.
  static const String routeInProgressTitle = 'Rota em andamento';
  static const String routeInProgressText = collectionNotificationBody;
  static const String locationAlwaysRationale =
      'Para não perder seus pontos com a tela bloqueada, permita a '
      'localização o tempo todo durante a rota.';
  static const String locationForegroundOnlyNote =
      'Sem essa permissão, abra o app de tempos em tempos durante a rota.';
  static const String locationPromptContinue = 'Continuar';
  static const String locationPromptUnderstood = 'Entendi';
  static const String silenceNotificationTitle = 'Localização não enviada';
  static const String silenceNotificationChannelName = 'Aviso de localização';
  static const String silenceNotificationChannelDescription =
      'Avisa quando a localização não é enviada há algum tempo durante a '
      'rota.';

  /// The silence warning: [silent] minutes without a sent position, the
  /// points released in [untilRelease] minutes — or, with none left, the
  /// [silenceWarningPastRelease] copy.
  static String silenceWarning(int silent, int untilRelease) =>
      untilRelease <= 0
      ? silenceWarningPastRelease(silent)
      : 'Sem enviar sua localização há $silent min. Seus pontos serão '
            'liberados em $untilRelease min. Abra o app ou procure sinal.';

  /// The warning once the release window has run out.
  static String silenceWarningPastRelease(int silent) =>
      'Sem enviar sua localização há $silent min. Seus pontos podem ter '
      'sido liberados. Abra o app ou procure sinal.';

  // --- batch card atoms (not-by-colour labels) ---
  static String slotDone(String hour) => 'Concluído às $hour';

  static String slotReleased(String? reason) =>
      reason == null ? 'Liberado' : 'Liberado: $reason';
  static const String slotPending = 'Pendente';
  static const String slotNext = 'Próximo';
  static const String slotInProgress = 'Em andamento';
  static const String slotStamped = 'Carimbado, aguardando a saída do andar';
  static const String slotImpeded = 'Impossibilitado';
  static const String slotPendingSync = 'aguardando envio';
  static String batchCardTitle(int n) => 'CARTÃO DO LOTE $n';
  static String batchCardSubtitle(int total) => 'Junte os $total carimbos';
  static String batchReleasedCount(int n) =>
      n == 1 ? '1 liberado' : '$n liberados';

  // --- map home (redesign §6.2, §6.10) ---
  static const String scanQrButton = 'Escanear QR';
  static const String myPositionTooltip = 'Minha posição';
  static const String myPositionOffTooltip =
      'Ative a localização para centralizar o mapa';
  static const String profileTooltip = 'Abrir perfil';
  static const String collectionChip = 'Coleta de localização ativa';
  static const String dayNoService = 'Hoje não tem serviço para você';
  static const String dayResumeButton = 'Continuar rota';
  static const String dayDoneTitle = 'Dia concluído';
  static const String retryButton = 'Tentar de novo';

  /// `Lote <n> · <done> de <total> pontos hoje` (top bar).
  static String dayProgress(int batch, int done, int total) =>
      'Lote $batch · $done de $total pontos hoje';

  /// The day's summary under "Dia concluído".
  static String dayDoneSummary(int done) =>
      done == 1 ? '1 ponto concluído hoje' : '$done pontos concluídos hoje';

  /// The silence chip over the map: `Sem localização há <min> min`.
  static String silenceChip(int minutes) => 'Sem localização há $minutes min';

  /// A building's floor line in the sheet: `<prédio> · <andar>`.
  static String buildingFloor(String building, String floor) =>
      '$building · $floor';

  // --- gamification (redesign §6.8): full card, profile, achievements ---
  static const String fullCardTitle = 'CARTÃO COMPLETO!';
  static const String fullCardNextBatch = 'Pegar próximo lote';
  static const String fullCardSeeMap = 'Ver mapa';
  static const String profileTitle = 'Seu perfil';
  static const String profileAchievements = 'Conquistas';
  static const String profileStreakNote =
      'Dia sem serviço não quebra a sequência.';
  static const String profileSignOut = 'Sair';
  static const String profileEndDay = 'Encerrar por hoje';
  static const String profileEndDaySubtitle =
      'Libera as tarefas que faltam e pausa a rota';
  static const String profileNoServiceDay = 'Sem serviço';

  /// "Encerrar por hoje" while a floor's check-in is open:
  /// `Finalize <prédio> · <andar> antes de encerrar`.
  static String endDayFinishOpenFloor(String building, String floor) =>
      'Finalize $building · $floor antes de encerrar';

  /// `Lote <n> · <total> pontos em <h> h <min> min` under the full card.
  static String fullCardSummary(int batch, int total, Duration elapsed) =>
      'Lote $batch · $total pontos em ${elapsed.inHours} h '
      '${elapsed.inMinutes.remainder(60)} min';

  /// `<n> dias seguidos` (the streak); singular for one, as R10/R11 did.
  static String streakDays(int n) =>
      n == 1 ? '1 dia seguido' : '$n dias seguidos';

  /// Seg..Dom, indexed by `DateTime.weekday - 1`.
  static const List<String> weekdayShort = [
    'Seg',
    'Ter',
    'Qua',
    'Qui',
    'Sex',
    'Sáb',
    'Dom',
  ];

  static const String achievementFirstCard = 'Primeiro cartão completo';
  static const String achievementStreak5 = '5 dias seguidos';
  static const String achievementStreak20 = '20 dias seguidos';
  static const String achievementPoints100 = '100 pontos concluídos';
  static const String achievementCleanCard = 'Cartão completo sem pendências';

  /// A locked achievement's progress: `12/20`.
  static String achievementProgress(int current, int target) =>
      '$current/$target';
}
