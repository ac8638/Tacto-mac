/* =====================================================================
   100% ES5-COMPATIBLE CLIENT (iOS 9 Safari -> iPadOS 18 / Android / Mac)
   ===================================================================== */
var TOKEN_KEY = "tacto_auth_token";
var authToken = "";
var appConfig = null;
var liveState = {};
var currentPageId = null;
var ws = null;
var wsConnected = false;
var reconnectTimer = null;
var pinBuffer = "";

var numpadDisplay = "0";
var timersState = {};
var pomoState = {};
var slideIndex = 0;
var lastSlideTick = 0;

var audioCtx = null;
var noiseBuffer = null;
var keepAwakeActive = false;
var wakeLockSentinel = null;
var awakeInterval = null;
var autoAwakeAppliedOnce = false;
var mediaHubSourceMap = {};
var ytSpeedCycle = 1.0;
var localLangOverride = "";
var holdPressTimer = null;
var holdConsumedClickId = "";
var activeQuickNoteTarget = "appleNotes";
var appVolLockUntil = 0;

var I18N_STRINGS = {
  "es": {
    conn: "CONECTANDO", live: "EN VIVO · MAC", pairPin: "VINCULAR PIN", reconn: "RECONECTANDO",
    pairStep: "[02] ● VINCULAR CON TACTO", pairDesc: "Escribe el código de 6 dígitos que muestra Tacto en tu Mac",
    autoOn: "AUTO", autoFixed: "FIJO", night: "NOCHE", back: "← Volver",
    awakeOn: "☀ ACTIVA", awakeOff: "☾ PANTALLA", awakeLanOnly: "🔒 SOLO LAN",
    awakeBlockedMsg: "🔒 Por seguridad, «Pantalla Activa» solo se permite conectado a la misma red Wi-Fi local del Mac.",
    awakeEnabledMsg: "☀ Pantalla activa: tu móvil/tablet no se apagará en red local",
    awakeDisabledMsg: "☾ Ahorro normal de pantalla restaurado",
    vol: "VOLUMEN", out: "SALIDA ↻", mic: "MICRO", micOpen: "ABIERTO", micMuted: "CERRADO",
    playing: "SONANDO", readyPlay: "Listo para reproducir", noPlay: "Sin reproducción",
    tapWake: "TOCA PARA VOLVER AL PANEL"
  },
  "en": {
    conn: "CONNECTING", live: "LIVE · MAC", pairPin: "ENTER PIN", reconn: "RECONNECTING",
    pairStep: "[02] ● PAIR WITH TACTO", pairDesc: "Enter the 6-digit pairing code shown on your Mac",
    autoOn: "AUTO", autoFixed: "LOCKED", night: "NIGHT", back: "← Back",
    awakeOn: "☀ AWAKE", awakeOff: "☾ SCREEN", awakeLanOnly: "🔒 LAN ONLY",
    awakeBlockedMsg: "🔒 For security, Keep Screen Awake is only allowed while on the same local Wi-Fi network as your Mac.",
    awakeEnabledMsg: "☀ Screen Wake Lock active on local Wi-Fi",
    awakeDisabledMsg: "☾ Normal screen auto-lock restored",
    vol: "VOLUME", out: "OUTPUT ↻", mic: "MIC", micOpen: "LIVE", micMuted: "MUTED",
    playing: "NOW PLAYING", readyPlay: "Ready to play", noPlay: "Nothing playing",
    tapWake: "TAP ANYWHERE TO WAKE PAD"
  },
  "fr": {
    conn: "CONNEXION", live: "EN DIRECT · MAC", pairPin: "CODE PIN", reconn: "RECONNEXION",
    pairStep: "[02] ● ASSOCIER À TACTO", pairDesc: "Saisissez le code PIN à 6 chiffres affiché sur votre Mac",
    autoOn: "AUTO", autoFixed: "FIXE", night: "NUIT", back: "← Retour",
    awakeOn: "☀ ÉCRAN ON", awakeOff: "☾ ÉCRAN", awakeLanOnly: "🔒 LAN SEUL",
    awakeBlockedMsg: "🔒 Par sécurité, le maintien de l'écran allumé n'est autorisé que sur le Wi-Fi local du Mac.",
    awakeEnabledMsg: "☀ Écran maintenu actif sur le réseau local",
    awakeDisabledMsg: "☾ Verrouillage automatique normal rétabli",
    vol: "VOLUME", out: "SORTIE ↻", mic: "MICRO", micOpen: "OUVERT", micMuted: "COUPÉ",
    playing: "LECTURE", readyPlay: "Prêt à lire", noPlay: "Aucune lecture",
    tapWake: "TOUCHEZ POUR REVENIR"
  },
  "de": {
    conn: "VERBINDEN", live: "LIVE · MAC", pairPin: "PIN EINGEBEN", reconn: "VERBINDE NEU",
    pairStep: "[02] ● MIT TACTO KOPPELN", pairDesc: "6-stelligen PIN-Code vom Mac eingeben",
    autoOn: "AUTO", autoFixed: "FEST", night: "NACHT", back: "← Zurück",
    awakeOn: "☀ WACH", awakeOff: "☾ DISPLAY", awakeLanOnly: "🔒 NUR LAN",
    awakeBlockedMsg: "🔒 Aus Sicherheitsgründen ist Display-Wachhalten nur im lokalen Heim-WLAN erlaubt.",
    awakeEnabledMsg: "☀ Display bleibt im lokalen WLAN eingeschaltet",
    awakeDisabledMsg: "☾ Normale Bildschirmsperre wiederhergestellt",
    vol: "LAUTSTÄRKE", out: "AUSGANG ↻", mic: "MIKRO", micOpen: "AKTIV", micMuted: "STUMM",
    playing: "WIEDERGABE", readyPlay: "Bereit", noPlay: "Keine Wiedergabe",
    tapWake: "TIPPEN ZUM AUFWECKEN"
  },
  "pt": {
    conn: "CONECTANDO", live: "AO VIVO · MAC", pairPin: "CÓDIGO PIN", reconn: "RECONECTANDO",
    pairStep: "[02] ● VINCULAR AO TACTO", pairDesc: "Digite o código de 6 dígitos exibido no seu Mac",
    autoOn: "AUTO", autoFixed: "FIXO", night: "NOITE", back: "← Voltar",
    awakeOn: "☀ ATIVA", awakeOff: "☾ TELA", awakeLanOnly: "🔒 SÓ LAN",
    awakeBlockedMsg: "🔒 Por segurança, manter a tela ativa só é permitido na mesma rede Wi-Fi local do Mac.",
    awakeEnabledMsg: "☀ Tela mantida acesa na rede local",
    awakeDisabledMsg: "☾ Bloqueio normal de tela restaurado",
    vol: "VOLUME", out: "SAÍDA ↻", mic: "MICROFONE", micOpen: "ABERTO", micMuted: "MUDO",
    playing: "TOCANDO", readyPlay: "Pronto para tocar", noPlay: "Sem reprodução",
    tapWake: "TOQUE PARA VOLTAR AO PAINEL"
  }
};

function currentLangCode() {
  var raw = localLangOverride || (appConfig && appConfig.language ? appConfig.language : "auto");
  if (raw && raw !== "auto" && I18N_STRINGS[raw]) return raw;
  var nav = ((navigator.language || navigator.userLanguage || "es") + "").toLowerCase();
  if (nav.indexOf("es") === 0) return "es";
  if (nav.indexOf("fr") === 0) return "fr";
  if (nav.indexOf("de") === 0) return "de";
  if (nav.indexOf("pt") === 0) return "pt";
  return "en";
}

function tr(key) {
  var code = currentLangCode();
  var pack = I18N_STRINGS[code] || I18N_STRINGS["en"];
  return pack[key] || I18N_STRINGS["es"][key] || key;
}

function cyclePadLanguage() {
  var order = ["es", "en", "fr", "de", "pt"];
  var cur = currentLangCode();
  var next = "en";
  for (var i = 0; i < order.length; i++) {
    if (order[i] === cur) { next = order[(i + 1) % order.length]; break; }
  }
  localLangOverride = next;
  try { localStorage.setItem("tacto_lang_override", next); } catch (e) {}
  playClickBeep(640);
  refreshLocalizedChrome();
  if (appConfig) {
    renderBottomDock();
    renderCurrentPageGrid();
  }
}

function isClientOnLocalNetwork() {
  if (liveState && liveState.clientOnLocalLAN === false) return false;
  var h = ((window.location && window.location.hostname) ? window.location.hostname : "").toLowerCase();
  if (!h) return true;
  if (h.indexOf(".ts.net") !== -1) return false;
  var parts = h.split(".");
  if (parts.length === 4) {
    var p0 = parseInt(parts[0], 10), p1 = parseInt(parts[1], 10);
    if (p0 === 100 && p1 >= 64 && p1 <= 127) return false;
    if (p0 === 127 || p0 === 10 || (p0 === 192 && p1 === 168) || (p0 === 172 && p1 >= 16 && p1 <= 31)) return true;
    return false;
  }
  return (h === "localhost" || h === "::1" || h.indexOf(".local") !== -1);
}

function refreshAwakeButtonUI() {
  var btn = document.getElementById("awake-btn");
  if (!btn) return;
  if (!isClientOnLocalNetwork()) {
    if (keepAwakeActive) disableKeepAwakeInternal();
    btn.className = "pb-btn";
    btn.style.opacity = "0.52";
    btn.textContent = tr("awakeLanOnly");
    return;
  }
  btn.style.opacity = "1";
  btn.className = keepAwakeActive ? "pb-btn lit" : "pb-btn";
  btn.textContent = keepAwakeActive ? tr("awakeOn") : tr("awakeOff");
}

function refreshLocalizedChrome() {
  var code = currentLangCode().toUpperCase();
  var lBtn = document.getElementById("lang-btn");
  if (lBtn) lBtn.textContent = "🌐 " + code;
  var pLBtn = document.getElementById("pair-lang-btn");
  if (pLBtn) pLBtn.textContent = "🌐 " + code;
  setText("pair-step-lbl", tr("pairStep"));
  setText("pair-desc-lbl", tr("pairDesc"));
  setText("standby-btn", tr("night"));
  var autoBtn = document.getElementById("auto-btn");
  if (autoBtn) autoBtn.textContent = autoProfileLocked ? tr("autoFixed") : tr("autoOn");
  refreshAwakeButtonUI();
  if (wsConnected) setConnBadge(true, tr("live"));
}

var knownServerBuildId = "";
var needsPinPairing = false;

/* Continuous Fader Dragging, Auto-Profile, StandBy, Dial & Trackpad State */
var activeFaderDrag = null;
var volDragLockUntil = 0;
var micDragLockUntil = 0;
var lastFaderSendMs = 0;
var lastDetentStep = -1;

var autoProfileLocked = false;
var manualBasePageId = null;
var lastAutoFrontAppPath = "";

var standbyActive = false;
var manualStandbyForced = false;
var lastLocalTouchMs = new Date().getTime();

var dialStates = {};
var tpDragLock = false;
var tpTouchState = { active: false, moved: false, startX: 0, startY: 0, lastX: 0, lastY: 0, startMs: 0, twoFinger: false, lastSendMs: 0 };
var tpStripState = { active: false, lastY: 0 };
var clipPlainMode = false;

/* Live Screen Mirror + Mobile Zoom/Pan State */
var mirrorDisplayIdx = 0;
var mirrorTouchMode = "click"; /* "click", "rightClick", "doubleClick", "drag", "pan" */
var mirrorFullscreen = false;
var mirrorZoom = 1;
var mirrorPanX = 0, mirrorPanY = 0;
var mirrorInFlight = false;
var mirrorPumpTimer = null;
var mirrorPausedUntilManual = false;
var mirrorDragActive = false;
var mirrorQualityMode = "auto"; /* "auto", "mjpeg", "hd", "lowData" */
var mirrorLastRttMs = 35;
var mjpegStreamActiveKey = "";
var midiCCValues = { 1: 64, 7: 100, 11: 96, 74: 64 };
var rappHoldTimer = null;
var rappHoldConsumed = false;
var sfsGesture = { active: false, moved: false, startX: 0, startY: 0, lastX: 0, lastY: 0, startMs: 0, twoFinger: false };

/* Mobile Vertical <-> Horizontal Adaptive Viewport State */
var viewportLayoutMode = "tablet"; /* "tablet", "phone-portrait", "phone-landscape" */
var chromeHidden = false;
var resizeDebounceTimer = null;
var lastSeenToastId = "";
var toastHideTimer = null;
var dimDragLockUntil = 0;
var pendingUploadMode = "auto";
var spotlightHits = [];
var spotlightStatus = "";

function computeViewportLayoutMode() {
  var w = window.innerWidth || document.documentElement.clientWidth || 1024;
  var h = window.innerHeight || document.documentElement.clientHeight || 768;
  if (w < 620 && h > w) return "phone-portrait";
  if (h <= 500 && w > h && w <= 980) return "phone-landscape";
  return "tablet";
}

function syncAppRootClasses() {
  var themeId = activeThemeId();
  var cls = "theme-" + themeId + " mode-" + viewportLayoutMode;
  if (chromeHidden) cls += " chrome-hidden";
  if (appConfig && appConfig.pinnedGlobalColumnEnabled) cls += " has-pinned-col";
  var appEl = document.getElementById("app");
  if (appEl) appEl.className = cls;
}

function toggleMobileChrome() {
  chromeHidden = !chromeHidden;
  playClickBeep(600);
  syncAppRootClasses();
}

function handleViewportOrientationChange() {
  var nextMode = computeViewportLayoutMode();
  if (nextMode !== viewportLayoutMode) {
    viewportLayoutMode = nextMode;
    /* Auto-maximize screen space on horizontal phone! */
    syncAppRootClasses();
    if (appConfig) renderCurrentPageGrid();
  } else {
    syncAppRootClasses();
  }
}

window.addEventListener("resize", function() {
  if (resizeDebounceTimer) clearTimeout(resizeDebounceTimer);
  resizeDebounceTimer = setTimeout(handleViewportOrientationChange, 90);
}, false);

window.addEventListener("orientationchange", function() {
  setTimeout(handleViewportOrientationChange, 140);
}, false);

var SVG_PATHS = {
  "play": '<polygon points="6 4 20 12 6 20 6 4"/>',
  "pause": '<rect x="6" y="4" width="4" height="16"/><rect x="14" y="4" width="4" height="16"/>',
  "prev": '<polygon points="19 20 9 12 19 4 19 20"/><line x1="5" y1="19" x2="5" y2="5"/>',
  "next": '<polygon points="5 4 15 12 5 20 5 4"/><line x1="19" y1="5" x2="19" y2="19"/>',
  "mic": '<path d="M12 2a3 3 0 0 0-3 3v7a3 3 0 0 0 6 0V5a3 3 0 0 0-3-3Z"/><path d="M19 10v2a7 7 0 0 1-14 0v-2"/><line x1="12" y1="19" x2="12" y2="22"/>',
  "mic-off": '<line x1="2" y1="2" x2="22" y2="22"/><path d="M18.89 13.23A7.12 7.12 0 0 0 19 12v-2"/><path d="M5 10v2a7 7 0 0 0 12 5"/><path d="M15 9.34V5a3 3 0 0 0-5.68-1.33"/><line x1="12" y1="19" x2="12" y2="22"/>',
  "vol": '<polygon points="11 5 6 9 2 9 2 15 6 15 11 19 11 5"/><path d="M15.54 8.46a5 5 0 0 1 0 7.07"/><path d="M19.07 4.93a10 10 0 0 1 0 14.14"/>',
  "vol-mute": '<polygon points="11 5 6 9 2 9 2 15 6 15 11 19 11 5"/><line x1="22" y1="9" x2="16" y2="15"/><line x1="16" y1="9" x2="22" y2="15"/>',
  "headphones": '<path d="M3 14h3a2 2 0 0 1 2 2v3a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-7a9 9 0 0 1 18 0v7a2 2 0 0 1-2 2h-1a2 2 0 0 1-2-2v-3a2 2 0 0 1 2-2h3"/>',
  "music": '<path d="M9 18V5l12-2v13"/><circle cx="6" cy="18" r="3"/><circle cx="18" cy="16" r="3"/>',
  "activity": '<polyline points="22 12 18 12 15 21 9 3 6 12 2 12"/>',
  "video": '<path d="m22 8-6 4 6 4V8Z"/><rect width="14" height="12" x="2" y="6" rx="2" ry="2"/>',
  "share": '<rect width="20" height="14" x="2" y="3" rx="2"/><line x1="8" x2="16" y1="21" y2="21"/><line x1="12" x2="12" y1="17" y2="21"/><polyline points="9 10 12 7 15 10"/>',
  "hand": '<path d="M18 11V6a2 2 0 0 0-2-2a2 2 0 0 0-2 2"/><path d="M14 10V4a2 2 0 0 0-2-2a2 2 0 0 0-2 2v2"/><path d="M10 10.5V6a2 2 0 0 0-2-2a2 2 0 0 0-2 2v8"/><path d="M18 8a2 2 0 1 1 4 0v6a8 8 0 0 1-8 8h-2c-2.8 0-4.5-.86-5.99-2.34l-3.6-3.6a2 2 0 0 1 2.83-2.82L7 15"/>',
  "phone-off": '<path d="M10.68 13.31a16 16 0 0 0 3.41 2.6l1.27-1.27a2 2 0 0 1 2.11-.45c.9.34 1.85.57 2.81.7A2 2 0 0 1 22 16.92v3a2 2 0 0 1-2.18 2A19.79 19.79 0 0 1 3.08 5.18A2 2 0 0 1 5.08 3h3a2 2 0 0 1 2 1.72c.13.96.36 1.9.7 2.81a2 2 0 0 1-.45 2.11L9.06 10.9"/><line x1="22" y1="2" x2="2" y2="22"/>',
  "users": '<path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/>',
  "camera": '<path d="M14.5 4h-5L7 7H4a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2V9a2 2 0 0 0-2-2h-3l-2.5-3z"/><circle cx="12" cy="13" r="3"/>',
  "scissors": '<circle cx="6" cy="6" r="3"/><circle cx="6" cy="18" r="3"/><line x1="20" x2="8.12" y1="4" y2="15.88"/><line x1="14.47" x2="20" y1="14.48" y2="20"/><line x1="8.12" x2="12" y1="8.12" y2="12"/>',
  "copy": '<rect width="14" height="14" x="8" y="8" rx="2" ry="2"/><path d="M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2"/>',
  "paste": '<rect width="8" height="4" x="8" y="2" rx="1" ry="1"/><path d="M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2"/>',
  "undo": '<path d="M3 7v6h6"/><path d="M21 17a9 9 0 0 0-9-9 9 9 0 0 0-6 2.3L3 13"/>',
  "redo": '<path d="M21 7v6h-6"/><path d="M3 17a9 9 0 0 1 9-9 9 9 0 0 1 6 2.3l3 2.7"/>',
  "trash": '<polyline points="3 6 5 6 21 6"/><path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/>',
  "plus": '<line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/>',
  "folder": '<path d="M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2Z"/>',
  "back": '<polyline points="15 18 9 12 15 6"/>',
  "coffee": '<path d="M17 8h1a4 4 0 1 1 0 8h-1"/><path d="M3 8h14v9a4 4 0 0 1-4 4H7a4 4 0 0 1-4-4Z"/><line x1="6" y1="2" x2="6" y2="4"/><line x1="10" y1="2" x2="10" y2="4"/><line x1="14" y1="2" x2="14" y2="4"/>',
  "toggle": '<rect width="20" height="12" x="2" y="6" rx="6"/><circle cx="16" cy="12" r="3"/>',
  "power": '<path d="M12 2v10"/><path d="M18.4 6.6a9 9 0 1 1-12.77.04"/>',
  "moon": '<path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z"/>',
  "contrast": '<circle cx="12" cy="12" r="10"/><path d="M12 18a6 6 0 0 0 0-12v12z"/>',
  "display-off": '<rect width="20" height="14" x="2" y="3" rx="2"/><line x1="8" x2="16" y1="21" y2="21"/><line x1="12" x2="12" y1="17" y2="21"/>',
  "lock": '<rect width="18" height="11" x="3" y="11" rx="2" ry="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/>',
  "eye": '<path d="M2 12s3-7 10-7 10 7 10 7-3 7-10 7-10-7-10-7Z"/><circle cx="12" cy="12" r="3"/>',
  "bell": '<path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9"/><path d="M10.3 21a1.94 1.94 0 0 0 3.4 0"/>',
  "grid": '<rect width="7" height="7" x="3" y="3" rx="1"/><rect width="7" height="7" x="14" y="3" rx="1"/><rect width="7" height="7" x="14" y="14" rx="1"/><rect width="7" height="7" x="3" y="14" rx="1"/>',
  "sidebar": '<rect width="18" height="18" x="3" y="3" rx="2"/><line x1="9" y1="3" x2="9" y2="21"/>',
  "search": '<circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/>',
  "save": '<path d="M19 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11l5 5v11a2 2 0 0 1-2 2z"/><polyline points="17 21 17 13 7 13 7 21"/><polyline points="7 3 7 8 15 8"/>',
  "export": '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="17 8 12 3 7 8"/><line x1="12" x2="12" y1="3" y2="15"/>',
  "refresh": '<path d="M21 12a9 9 0 1 1-9-9c2.52 0 4.93 1 6.74 2.74L21 8"/><polyline points="21 3 21 8 16 8"/>',
  "link": '<path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"/><polyline points="15 3 21 3 21 9"/><line x1="10" y1="14" x2="21" y2="3"/>',
  "globe": '<circle cx="12" cy="12" r="10"/><line x1="2" y1="12" x2="22" y2="12"/><path d="M12 2a15.3 15.3 0 0 1 4 10 15.3 15.3 0 0 1-4 10 15.3 15.3 0 0 1-4-10 15.3 15.3 0 0 1 4-10z"/>',
  "sliders": '<line x1="4" x2="4" y1="21" y2="14"/><line x1="4" x2="4" y1="10" y2="3"/><line x1="12" x2="12" y1="21" y2="12"/><line x1="12" x2="12" y1="8" y2="3"/><line x1="20" x2="20" y1="21" y2="16"/><line x1="20" x2="20" y1="12" y2="3"/><line x1="2" x2="6" y1="14" y2="14"/><line x1="10" x2="14" y1="8" y2="8"/><line x1="18" x2="22" y1="16" y2="16"/>',
  "filter": '<polygon points="22 3 2 3 10 12.46 10 19 14 21 14 12.46 22 3"/>',
  "palette": '<circle cx="13.5" cy="6.5" r=".5"/><circle cx="17.5" cy="10.5" r=".5"/><circle cx="8.5" cy="7.5" r=".5"/><circle cx="6.5" cy="12.5" r=".5"/><path d="M12 2C6.5 2 2 6.5 2 12s4.5 10 10 10c.926 0 1.648-.746 1.648-1.688 0-.437-.18-.835-.437-1.125-.29-.289-.438-.652-.438-1.125a1.64 1.64 0 0 1 1.668-1.668h1.996c3.051 0 5.555-2.503 5.555-5.554C21.965 6.012 17.461 2 12 2z"/>',
  "crop": '<path d="M6 2v14a2 2 0 0 0 2 2h14"/><path d="M18 22V8a2 2 0 0 0-2-2H2"/>',
  "layers": '<polygon points="12 2 2 7 12 12 22 7 12 2"/><polyline points="2 17 12 22 22 17"/><polyline points="2 12 12 17 22 12"/>',
  "sparkles": '<path d="m12 3-1.9 5.8a2 2 0 0 1-1.3 1.3L3 12l5.8 1.9a2 2 0 0 1 1.3 1.3L12 21l1.9-5.8a2 2 0 0 1 1.3-1.3L21 12l-5.8-1.9a2 2 0 0 1-1.3-1.3L12 3Z"/>',
  "wand": '<path d="m15 4-1 1 4 4 1-1a2.83 2.83 0 1 0-4-4Z"/><path d="m13 6-9 9a2.83 2.83 0 1 0 4 4l9-9"/>',
  "pen": '<path d="M12 19l7-7 3 3-7 7-3-3z"/><path d="M18 13l-1.5-7.5L2 2l3.5 14.5L13 18l5-5z"/>',
  "type": '<polyline points="4 7 4 4 20 4 20 7"/><line x1="9" y1="20" x2="15" y2="20"/><line x1="12" y1="4" x2="12" y2="20"/>',
  "record": '<circle cx="12" cy="12" r="7"/>',
  "loop": '<polyline points="17 1 21 5 17 9"/><path d="M3 11V9a4 4 0 0 1 4-4h14"/><polyline points="7 23 3 19 7 15"/><path d="M21 13v2a4 4 0 0 1-4 4H3"/>',
  "numpad": '<rect width="18" height="18" x="3" y="3" rx="2"/><circle cx="8" cy="8" r="1"/><circle cx="12" cy="8" r="1"/><circle cx="16" cy="8" r="1"/><circle cx="8" cy="12" r="1"/><circle cx="12" cy="12" r="1"/><circle cx="16" cy="12" r="1"/><circle cx="8" cy="16" r="1"/><line x1="12" x2="16" y1="16" y2="16"/>',
  "terminal": '<polyline points="4 17 10 11 4 5"/><line x1="12" y1="19" x2="20" y2="19"/>',
  "code": '<polyline points="16 18 22 12 16 6"/><polyline points="8 6 2 12 8 18"/>',
  "git": '<line x1="6" y1="3" x2="6" y2="15"/><circle cx="18" cy="6" r="3"/><circle cx="6" cy="18" r="3"/><path d="M18 9a9 9 0 0 1-9 9"/>',
  "cpu": '<rect x="4" y="4" width="16" height="16" rx="2"/><rect x="9" y="9" width="6" height="6"/><line x1="9" y1="1" x2="9" y2="4"/><line x1="15" y1="1" x2="15" y2="4"/><line x1="9" y1="20" x2="9" y2="23"/><line x1="15" y1="20" x2="15" y2="23"/>',
  "battery": '<rect x="2" y="7" width="16" height="10" rx="2"/><line x1="22" y1="11" x2="22" y2="13"/>',
  "wifi": '<path d="M5 12.55a11 11 0 0 1 14.08 0"/><path d="M1.42 9a16 16 0 0 1 21.16 0"/><path d="M8.53 16.11a6 6 0 0 1 6.95 0"/><circle cx="12" cy="20" r="1"/>',
  "bluetooth": '<polyline points="6.5 6.5 17.5 17.5 12 23 12 1 17.5 6.5 6.5 17.5"/>',
  "clock": '<circle cx="12" cy="12" r="10"/><polyline points="12 6 12 12 16 14"/>',
  "timer": '<line x1="10" y1="2" x2="14" y2="2"/><line x1="12" y1="14" x2="15" y2="11"/><circle cx="12" cy="14" r="8"/>',
  "sun-up": '<circle cx="12" cy="12" r="4"/><path d="M12 2v2"/><path d="M12 20v2"/><path d="m4.93 4.93 1.41 1.41"/><path d="m17.66 17.66 1.41 1.41"/><path d="M2 12h2"/><path d="M20 12h2"/><path d="m6.34 17.66-1.41 1.41"/><path d="m19.07 4.93-1.41 1.41"/>',
  "sun-down": '<circle cx="12" cy="12" r="3"/><path d="M12 4v1"/><path d="M12 19v1"/><path d="M4 12h1"/><path d="M19 12h1"/>',
  "cloud": '<path d="M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9Z"/>',
  "wth-sun": '<circle cx="12" cy="12" r="4.5"/><path d="M12 2v2.5"/><path d="M12 19.5V22"/><path d="m4.93 4.93 1.8 1.8"/><path d="m17.27 17.27 1.8 1.8"/><path d="M2 12h2.5"/><path d="M19.5 12H22"/><path d="m6.73 17.27-1.8 1.8"/><path d="m19.07 4.93-1.8 1.8"/>',
  "wth-moon": '<path d="M12 3a6.5 6.5 0 0 0 9 9 9 9 0 1 1-9-9Z"/>',
  "wth-cloud-sun": '<path d="M12 2v2"/><path d="m4.93 4.93 1.41 1.41"/><path d="M20 12h2"/><path d="m19.07 4.93-1.41 1.41"/><path d="M15.95 11.25a4 4 0 0 0-5.92-3.52"/><path d="M13 22H7a5 5 0 1 1 4.9-6H13a3 3 0 0 1 0 6Z"/>',
  "wth-rain": '<path d="M4 14.899A7 7 0 1 1 15.71 8h1.79a4.5 4.5 0 0 1 2.5 8.242"/><path d="M16 14v6"/><path d="M8 14v6"/><path d="M12 16v6"/>',
  "wth-storm": '<path d="M19 16.9A5 5 0 0 0 18 7h-1.26a8 8 0 1 0-11.62 9"/><polyline points="13 11 9 17 15 17 11 23"/>',
  "wth-snow": '<path d="M4 14.899A7 7 0 1 1 15.71 8h1.79a4.5 4.5 0 0 1 2.5 8.242"/><path d="M8 15h.01"/><path d="M8 19h.01"/><path d="M12 17h.01"/><path d="M12 21h.01"/><path d="M16 15h.01"/><path d="M16 19h.01"/>',
  "wth-fog": '<path d="M4 14.899A7 7 0 1 1 15.71 8h1.79a4.5 4.5 0 0 1 2.5 8.242"/><line x1="6" y1="18" x2="18" y2="18"/><line x1="8" y1="21" x2="16" y2="21"/>',
  "fullscreen": '<polyline points="15 3 21 3 21 9"/><polyline points="9 21 3 21 3 15"/><line x1="21" x2="14" y1="3" y2="10"/><line x1="3" x2="10" y1="21" y2="14"/>',
  "chat": '<path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z"/>',
  "book": '<path d="M4 19.5A2.5 2.5 0 0 1 6.5 17H20"/><path d="M6.5 2H20v20H6.5A2.5 2.5 0 0 1 4 19.5v-15A2.5 2.5 0 0 1 6.5 2z"/>',
  "hash": '<line x1="4" y1="9" x2="20" y2="9"/><line x1="4" y1="15" x2="20" y2="15"/><line x1="10" y1="3" x2="8" y2="21"/><line x1="16" y1="3" x2="14" y2="21"/>',
  "star": '<polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"/>',
  "flag": '<path d="M4 15s1-1 4-1 5 2 8 2 4-1 4-1V3s-1 1-4 1-5-2-8-2-4 1-4 1z"/><line x1="4" y1="22" x2="4" y2="15"/>',
  "dial": '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="3"/><line x1="12" y1="3" x2="12" y2="6"/>',
  "trackpad": '<rect x="2" y="4" width="20" height="16" rx="3"/><line x1="2" y1="15" x2="22" y2="15"/><line x1="12" y1="15" x2="12" y2="20"/>',
  "clipboard": '<path d="M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2"/><rect x="8" y="2" width="8" height="4" rx="1"/>',
  "win-left": '<rect x="3" y="4" width="18" height="16" rx="2"/><rect x="5" y="6" width="7" height="12" fill="currentColor"/>',
  "win-right": '<rect x="3" y="4" width="18" height="16" rx="2"/><rect x="12" y="6" width="7" height="12" fill="currentColor"/>',
  "win-max": '<rect x="3" y="4" width="18" height="16" rx="2"/><rect x="5" y="6" width="14" height="12" fill="currentColor"/>',
  "webhook": '<circle cx="12" cy="6" r="3"/><circle cx="6" cy="18" r="3"/><circle cx="18" cy="18" r="3"/><line x1="10.5" y1="8.5" x2="7.5" y2="15.5"/><line x1="13.5" y1="8.5" x2="16.5" y2="15.5"/>',
  "monitor": '<rect x="2" y="3" width="20" height="14" rx="2"/><line x1="8" y1="21" x2="16" y2="21"/><line x1="12" y1="17" x2="12" y2="21"/>',
  "turtle": '<path d="M12 10c-4.4 0-8 2.7-8 6h16c0-3.3-3.6-6-8-6Z"/><circle cx="19" cy="13" r="2"/><line x1="7" y1="16" x2="6" y2="19"/><line x1="17" y1="16" x2="18" y2="19"/>',
  "magnet": '<path d="m6 15-4-4 6.75-6.77a7.79 7.79 0 0 1 11 11L13 22l-4-4 6.39-6.36a2.14 2.14 0 0 0-3-3L6 15"/><path d="m5 8 4 4"/><path d="m12 15 4 4"/>',
  "film": '<rect width="18" height="18" x="3" y="3" rx="2"/><path d="M7 3v18"/><path d="M17 3v18"/><path d="M3 7.5h4"/><path d="M3 12h18"/><path d="M3 16.5h4"/><path d="M17 7.5h4"/><path d="M17 16.5h4"/>',
  "drive": '<rect x="2" y="6" width="20" height="12" rx="2"/><line x1="6" y1="12" x2="6.01" y2="12"/><line x1="10" y1="12" x2="10.01" y2="12"/>',
  "upload": '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="17 8 12 3 7 8"/><line x1="12" y1="3" x2="12" y2="15"/>',
  "piano": '<rect x="2" y="4" width="20" height="16" rx="2"/><line x1="7" y1="4" x2="7" y2="20"/><line x1="12" y1="4" x2="12" y2="20"/><line x1="17" y1="4" x2="17" y2="20"/><rect x="5.5" y="4" width="3" height="9" fill="currentColor"/><rect x="15.5" y="4" width="3" height="9" fill="currentColor"/>',
  "apps": '<rect x="3" y="4" width="5" height="5" rx="1"/><rect x="9.5" y="4" width="5" height="5" rx="1"/><rect x="16" y="4" width="5" height="5" rx="1"/><rect x="3" y="13" width="5" height="5" rx="1"/><rect x="9.5" y="13" width="5" height="5" rx="1"/><rect x="16" y="13" width="5" height="5" rx="1"/>',
  "bolt": '<polygon points="13 2 3 14 12 14 11 22 21 10 12 10 13 2"/>'
};

function renderVectorOrEmoji(iconToken) {
  if (!iconToken) return renderSVG("bolt");
  if (iconToken.indexOf("svg:") === 0) return renderSVG(iconToken.substring(4));
  if (iconToken.indexOf("img:") === 0) {
    return '<img src="' + iconToken.substring(4) + '" alt="" style="width:40px; height:40px; border-radius:9px; object-fit:contain;">';
  }
  if (iconToken.indexOf("app:") === 0) {
    var appPath = iconToken.substring(4);
    var src = "/api/app-icon?path=" + encodeURIComponent(appPath) + "&token=" + encodeURIComponent(authToken);
    return '<img src="' + src + '" alt="" onerror="this.outerHTML=renderSVG(\'music\')">';
  }
  return escapeHTML(iconToken);
}

function renderSVG(name) {
  var body = SVG_PATHS[name] || SVG_PATHS["bolt"];
  return '<svg viewBox="0 0 24 24">' + body + '</svg>';
}

function normalizeThemeKey(raw) {
  if (!raw) return "obsidian";
  var map = {
    "dots": "obsidian",
    "paperCut": "terracota",
    "cyberdeck": "neontokyo",
    "cockpit": "telemetria",
    "bauhaus": "atelier",
    "terminal": "fosforo",
    "airport": "solari",
    "nixie": "valvula",
    "sunset": "horizonte",
    "retro1984": "casete"
  };
  return map[raw] || raw;
}

function activeThemeId() {
  if (!appConfig) return "obsidian";
  var page = findPage(currentPageId);
  var raw = (page && page.themeOverride) ? page.themeOverride : appConfig.activeTheme;
  return normalizeThemeKey(raw);
}

function initToken() {
  try { localLangOverride = localStorage.getItem("tacto_lang_override") || ""; } catch (el) {}
  var hostEl = document.getElementById("host-url");
  if (hostEl && window.location && window.location.host) {
    hostEl.textContent = window.location.host;
  }
  var q = window.location.search || "";
  if (q.indexOf("token=") !== -1) {
    var parts = q.substring(1).split("&");
    for (var i = 0; i < parts.length; i++) {
      var kv = parts[i].split("=");
      if (kv[0] === "token" && kv[1]) {
        authToken = decodeURIComponent(kv[1]);
        try { localStorage.setItem(TOKEN_KEY, authToken); } catch (e) {}
      }
    }
    /* Security hardening: strip token from address bar & history immediately */
    try {
      if (window.history && window.history.replaceState) {
        window.history.replaceState({}, document.title, window.location.pathname);
      }
    } catch (eh) {}
  }
  if (!authToken) {
    try { authToken = localStorage.getItem(TOKEN_KEY) || ""; } catch (e2) {}
  }
  refreshLocalizedChrome();
}

function playClickBeep(freq, soft) {
  if (!appConfig || !appConfig.soundFeedbackOnPad) return;
  var pack = appConfig.soundPack || "thock";
  if (pack === "silent") return;
  if (navigator.vibrate && !soft) { try { navigator.vibrate(8); } catch (ve) {} }
  try {
    var AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return;
    if (!audioCtx) audioCtx = new AC();
    if (audioCtx.state === "suspended" && audioCtx.resume) audioCtx.resume();
    var t0 = audioCtx.currentTime;
    var volScale = soft ? 0.45 : 1.0;

    if (pack === "thock") {
      if (!noiseBuffer) {
        var sr = audioCtx.sampleRate || 44100;
        var len = Math.floor(sr * 0.04);
        noiseBuffer = audioCtx.createBuffer(1, len, sr);
        var ch = noiseBuffer.getChannelData(0);
        for (var i = 0; i < len; i++) ch[i] = (Math.random() * 2 - 1) * Math.exp(-i / (sr * 0.008));
      }
      var nSrc = audioCtx.createBufferSource();
      nSrc.buffer = noiseBuffer;
      var lp = audioCtx.createBiquadFilter();
      lp.type = "lowpass";
      lp.frequency.value = soft ? 620 : 880;
      var ng = audioCtx.createGain();
      ng.gain.value = 0.09 * volScale;
      nSrc.connect(lp); lp.connect(ng); ng.connect(audioCtx.destination);
      nSrc.start(t0);

      var body = audioCtx.createOscillator();
      var bg = audioCtx.createGain();
      body.type = "sine";
      body.frequency.setValueAtTime(soft ? 190 : 160, t0);
      body.frequency.exponentialRampToValueAtTime(58, t0 + 0.036);
      bg.gain.setValueAtTime(0.08 * volScale, t0);
      bg.gain.exponentialRampToValueAtTime(0.001, t0 + 0.038);
      body.connect(bg); bg.connect(audioCtx.destination);
      body.start(t0); body.stop(t0 + 0.04);
      return;
    }

    if (pack === "clicky") {
      var cOsc = audioCtx.createOscillator();
      var cGain = audioCtx.createGain();
      cOsc.type = "square";
      cOsc.frequency.setValueAtTime(2150, t0);
      cOsc.frequency.exponentialRampToValueAtTime(780, t0 + 0.016);
      cGain.gain.setValueAtTime(0.042 * volScale, t0);
      cGain.gain.exponentialRampToValueAtTime(0.001, t0 + 0.018);
      cOsc.connect(cGain); cGain.connect(audioCtx.destination);
      cOsc.start(t0); cOsc.stop(t0 + 0.02);
      return;
    }

    if (pack === "analog") {
      var aOsc = audioCtx.createOscillator();
      var aGain = audioCtx.createGain();
      aOsc.type = "sine";
      aOsc.frequency.setValueAtTime(340, t0);
      aOsc.frequency.exponentialRampToValueAtTime(110, t0 + 0.022);
      aGain.gain.setValueAtTime(0.06 * volScale, t0);
      aGain.gain.exponentialRampToValueAtTime(0.001, t0 + 0.024);
      aOsc.connect(aGain); aGain.connect(audioCtx.destination);
      aOsc.start(t0); aOsc.stop(t0 + 0.026);
      return;
    }

    var osc = audioCtx.createOscillator();
    var gain = audioCtx.createGain();
    osc.type = "triangle";
    osc.frequency.value = freq || 520;
    gain.gain.value = 0.038 * volScale;
    osc.connect(gain);
    gain.connect(audioCtx.destination);
    osc.start(0);
    osc.stop(t0 + 0.024);
  } catch (e) {}
}

function requestScreenWakeLockIfSupported() {
  if (!keepAwakeActive || !isClientOnLocalNetwork()) return;
  if (navigator.wakeLock && navigator.wakeLock.request) {
    try {
      navigator.wakeLock.request("screen").then(function(lock) {
        wakeLockSentinel = lock;
      })["catch"](function() {});
    } catch (e) {}
  }
}

function enableKeepAwakeInternal(silent) {
  if (!isClientOnLocalNetwork()) {
    disableKeepAwakeInternal();
    refreshAwakeButtonUI();
    if (!silent) showToastBanner(tr("awakeBlockedMsg"));
    return;
  }
  keepAwakeActive = true;
  requestScreenWakeLockIfSupported();
  if (awakeInterval) clearInterval(awakeInterval);
  awakeInterval = setInterval(function() {
    if (!isClientOnLocalNetwork()) {
      disableKeepAwakeInternal();
      refreshAwakeButtonUI();
      return;
    }
    try {
      var AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return;
      if (!audioCtx) audioCtx = new AC();
      if (audioCtx.state === "suspended" && audioCtx.resume) audioCtx.resume();
      var osc = audioCtx.createOscillator();
      var g = audioCtx.createGain();
      g.gain.value = 0.0001;
      osc.connect(g); g.connect(audioCtx.destination);
      osc.start(0); osc.stop(audioCtx.currentTime + 0.01);
    } catch (e) {}
  }, 15000);
  refreshAwakeButtonUI();
  if (!silent) showToastBanner(tr("awakeEnabledMsg"));
}

function disableKeepAwakeInternal() {
  keepAwakeActive = false;
  if (wakeLockSentinel && wakeLockSentinel.release) {
    try { wakeLockSentinel.release(); } catch (e) {}
    wakeLockSentinel = null;
  }
  if (awakeInterval) { clearInterval(awakeInterval); awakeInterval = null; }
}

function toggleKeepAwake() {
  playClickBeep(620);
  if (!isClientOnLocalNetwork()) {
    disableKeepAwakeInternal();
    refreshAwakeButtonUI();
    showToastBanner(tr("awakeBlockedMsg"));
    return;
  }
  if (keepAwakeActive) {
    disableKeepAwakeInternal();
    refreshAwakeButtonUI();
    showToastBanner(tr("awakeDisabledMsg"));
  } else {
    enableKeepAwakeInternal(false);
  }
}

document.addEventListener("visibilitychange", function() {
  if (document.visibilityState === "hidden") {
    stopMJPEGStreamIfActive();
    if (mirrorPumpTimer) { clearTimeout(mirrorPumpTimer); mirrorPumpTimer = null; }
  } else if (document.visibilityState === "visible") {
    if (keepAwakeActive && isClientOnLocalNetwork()) {
      requestScreenWakeLockIfSupported();
    }
    updateLiveWidgetsInPlace();
  }
}, false);

function toggleFullScreen() {
  var doc = window.document;
  var el = doc.documentElement;
  var req = el.requestFullscreen || el.webkitRequestFullscreen || el.mozRequestFullScreen;
  var exit = doc.exitFullscreen || doc.webkitExitFullscreen || doc.mozCancelFullScreen;
  if (!doc.fullscreenElement && !doc.webkitFullscreenElement) {
    if (req) req.call(el);
  } else {
    if (exit) exit.call(doc);
  }
}

/* =====================================================================
   PAIRING & TRANSPORT
   ===================================================================== */
function showPairOverlay(show) {
  var el = document.getElementById("pair-overlay");
  el.style.display = show ? "-webkit-flex" : "none";
  if (show) el.style.display = "flex";
}
function renderPinSlots() {
  for (var i = 0; i < 6; i++) {
    var slot = document.getElementById("ps" + i);
    slot.textContent = i < pinBuffer.length ? pinBuffer.charAt(i) : "";
  }
}
function pinTap(digit) {
  if (pinBuffer.length >= 6) return;
  pinBuffer += digit;
  document.getElementById("pair-err").textContent = "";
  renderPinSlots();
  if (pinBuffer.length === 6) submitPin(pinBuffer);
}
function pinBack() {
  if (pinBuffer.length > 0) {
    pinBuffer = pinBuffer.substring(0, pinBuffer.length - 1);
    renderPinSlots();
  }
}
function pinClear() { pinBuffer = ""; renderPinSlots(); }

function submitPin(code) {
  xhrJSON("POST", "/api/pair", { pin: code }, function(status, res) {
    if (status === 200 && res && res.ok && res.token) {
      authToken = res.token;
      needsPinPairing = false;
      try { localStorage.setItem(TOKEN_KEY, authToken); } catch (e) {}
      pinBuffer = ""; renderPinSlots();
      showPairOverlay(false);
      fetchBootstrap();
    } else {
      document.getElementById("pair-err").textContent = (res && res.error) ? res.error : "Código PIN incorrecto";
      pinBuffer = ""; renderPinSlots();
    }
  });
}

function checkServerBuildVersion(st) {
  if (!st || !st.serverBuildId) return;
  if (!knownServerBuildId) {
    knownServerBuildId = st.serverBuildId;
  } else if (knownServerBuildId !== st.serverBuildId) {
    knownServerBuildId = st.serverBuildId;
    window.location.reload(true);
  }
}

function xhrJSON(method, url, bodyObj, cb) {
  var xhr = new XMLHttpRequest();
  var fullUrl = url;
  if (authToken) fullUrl += (url.indexOf("?") === -1 ? "?" : "&") + "token=" + encodeURIComponent(authToken);
  xhr.open(method, fullUrl, true);
  xhr.setRequestHeader("Content-Type", "application/json");
  if (authToken) xhr.setRequestHeader("Authorization", "Bearer " + authToken);
  xhr.onreadystatechange = function() {
    if (xhr.readyState === 4) {
      var parsed = null;
      try { parsed = JSON.parse(xhr.responseText); } catch (e) {}
      if (cb) cb(xhr.status, parsed);
    }
  };
  xhr.send(bodyObj ? JSON.stringify(bodyObj) : null);
}

function setConnBadge(online, text) {
  var dot = document.getElementById("conn-dot");
  var lbl = document.getElementById("conn-label");
  dot.className = online ? "sig-led online" : "sig-led";
  lbl.textContent = text;
}

function fetchBootstrap() {
  xhrJSON("GET", "/api/bootstrap", null, function(status, data) {
    if (status === 401) {
      needsPinPairing = true;
      try { if (ws) { ws.close(); ws = null; } } catch (e) {}
      wsConnected = false;
      showPairOverlay(true);
      setConnBadge(false, "VINCULAR PIN");
      return;
    }
    if (status === 200 && data && data.config) {
      needsPinPairing = false;
      showPairOverlay(false);
      checkServerBuildVersion(data.state);
      applyBootstrap(data.config, data.state);
      if (!wsConnected) {
        setConnBadge(true, "VINCULADO · MAC");
        connectWebSocket();
      }
    } else if (status === 0 && !wsConnected) {
      setConnBadge(false, "RECONECTANDO");
      if (reconnectTimer) clearTimeout(reconnectTimer);
      reconnectTimer = setTimeout(fetchBootstrap, 2200);
    }
  });
}

function connectWebSocket() {
  if (!window.WebSocket || needsPinPairing) return;
  if (ws && (ws.readyState === 0 || ws.readyState === 1)) return;
  try { if (ws) { ws.close(); ws = null; } } catch (e) {}
  var proto = window.location.protocol === "https:" ? "wss:" : "ws:";
  var wsUrl = proto + "//" + window.location.host + "/ws?token=" + encodeURIComponent(authToken || "");
  try { ws = new WebSocket(wsUrl); } catch (err) { return; }

  ws.onopen = function() {
    wsConnected = true;
    setConnBadge(true, "VINCULADO · EN VIVO");
  };
  ws.onmessage = function(ev) {
    try {
      var msg = JSON.parse(ev.data);
      if (msg.type === "bootstrap" && msg.bootstrap) {
        checkServerBuildVersion(msg.bootstrap.state);
        applyBootstrap(msg.bootstrap.config, msg.bootstrap.state);
      } else if (msg.type === "state" && msg.state) {
        checkServerBuildVersion(msg.state);
        mergeIncomingLiveState(msg.state);
        evaluateAutoProfileSwitch();
        evaluateStandbyState();
        updateLiveWidgetsInPlace();
      }
    } catch (e) {}
  };
  ws.onclose = function() {
    wsConnected = false;
    ws = null;
    if (needsPinPairing) {
      setConnBadge(false, "VINCULAR PIN");
      return;
    }
    setConnBadge(false, "RECONECTANDO");
    if (reconnectTimer) clearTimeout(reconnectTimer);
    reconnectTimer = setTimeout(function() { fetchBootstrap(); }, 2000);
  };
}

function mergeIncomingLiveState(incoming) {
  var nowMs = new Date().getTime();
  var keepOutVol = (nowMs < volDragLockUntil);
  var keepMicVol = (nowMs < micDragLockUntil);
  var keepDim = (nowMs < dimDragLockUntil);
  var keepAppVol = (nowMs < appVolLockUntil);
  var prevOut = liveState.outputVolume;
  var prevOutMute = liveState.outputMuted;
  var prevMic = liveState.inputVolume;
  var prevMicMute = liveState.inputMuted;
  var prevDim = liveState.monitorSoftwareBrightness;
  var prevSpVol = liveState.spotifyVolume;
  var prevMuVol = liveState.musicVolume;

  if (incoming.latestToastId && incoming.latestToastId.length > 0) {
    if (lastSeenToastId === "") {
      lastSeenToastId = incoming.latestToastId;
    } else if (incoming.latestToastId !== lastSeenToastId) {
      lastSeenToastId = incoming.latestToastId;
      showToastBanner(incoming.latestToastMessage || "Listo");
    }
  }

  liveState = incoming;
  if (!isClientOnLocalNetwork() && keepAwakeActive) {
    disableKeepAwakeInternal();
  }
  refreshAwakeButtonUI();
  if (keepOutVol && typeof prevOut === "number") {
    liveState.outputVolume = prevOut;
    liveState.outputMuted = prevOutMute;
  }
  if (keepMicVol && typeof prevMic === "number") {
    liveState.inputVolume = prevMic;
    liveState.inputMuted = prevMicMute;
  }
  if (keepDim && typeof prevDim === "number") {
    liveState.monitorSoftwareBrightness = prevDim;
  }
  if (keepAppVol) {
    if (typeof prevSpVol === "number") liveState.spotifyVolume = prevSpVol;
    if (typeof prevMuVol === "number") liveState.musicVolume = prevMuVol;
  }
  if (liveState.appVersion) {
    setText("ver-badge", "v" + liveState.appVersion);
  }
}

function showToastBanner(msg) {
  var el = document.getElementById("toast-banner");
  if (!el || !msg) return;
  el.textContent = msg;
  el.style.display = "block";
  if (toastHideTimer) clearTimeout(toastHideTimer);
  toastHideTimer = setTimeout(function() { el.style.display = "none"; }, 4200);
}

function sendCommand(payload) {
  if (wsConnected && ws && ws.readyState === 1) {
    try { ws.send(JSON.stringify(payload)); return; } catch (e) {}
  }
  xhrJSON("POST", "/api/action", payload, function(status) {
    if (status === 401) showPairOverlay(true);
  });
}

/* =====================================================================
   RENDERING ENGINE: THEMES, DOCK & 3-ZONE INSTRUMENT TILES
   ===================================================================== */
function applyBootstrap(cfg, st) {
  appConfig = cfg;
  if (cfg && cfg.mirrorQualityMode) mirrorQualityMode = cfg.mirrorQualityMode;
  if (st) mergeIncomingLiveState(st);
  if (!autoAwakeAppliedOnce && cfg && cfg.keepAwakeOnPad && isClientOnLocalNetwork()) {
    autoAwakeAppliedOnce = true;
    enableKeepAwakeInternal(true);
  }
  refreshLocalizedChrome();
  var curP = findPage(currentPageId);
  if (!currentPageId || !curP || curP.isHidden) {
    var roots = getTopLevelPages();
    currentPageId = roots.length > 0 ? roots[0].id : (cfg.pages[0] ? cfg.pages[0].id : null);
    manualBasePageId = currentPageId;
  }
  updateAutoProfileBadge();
  applyThemeForCurrentPage();
  renderBottomDock();
  renderPinnedGlobalColumn();
  renderCurrentPageGrid();
  evaluateAutoProfileSwitch();
}

function toggleAutoProfileLock() {
  autoProfileLocked = !autoProfileLocked;
  if (!autoProfileLocked) {
    lastAutoFrontAppPath = "";
    evaluateAutoProfileSwitch();
  } else {
    manualBasePageId = currentPageId;
  }
  playClickBeep(620);
  updateAutoProfileBadge();
}

function updateAutoProfileBadge() {
  var btn = document.getElementById("auto-btn");
  if (!btn) return;
  var enabled = (!appConfig || appConfig.autoSwitchPagesByApp !== false) && !autoProfileLocked;
  btn.className = enabled ? "pb-btn lit" : "pb-btn";
  btn.textContent = enabled ? "AUTO" : "FIJO";
}

function evaluateAutoProfileSwitch() {
  if (!appConfig || appConfig.autoSwitchPagesByApp === false || autoProfileLocked) return;
  var frontPath = (liveState.frontmostAppPath || "") + "";
  var frontName = (liveState.frontmostApp || "") + "";
  var frontSig = frontPath + "|" + frontName;
  if ((!frontPath && !frontName) || frontSig === lastAutoFrontAppPath) return;
  lastAutoFrontAppPath = frontSig;

  var pLow = frontPath.toLowerCase();
  var nLow = frontName.toLowerCase();
  var matchedPage = null;
  for (var i = 0; i < appConfig.pages.length; i++) {
    var p = appConfig.pages[i];
    if (!p.isHidden && !p.parentId && p.autoSwitchAppPath && p.autoSwitchAppPath.length > 0) {
      var parts = p.autoSwitchAppPath.split(",");
      for (var k = 0; k < parts.length; k++) {
        var tok = parts[k].replace(/^\s+|\s+$/g, "").toLowerCase();
        if (!tok) continue;
        if (pLow && (pLow === tok || pLow.indexOf(tok) !== -1)) { matchedPage = p; break; }
        var baseTok = tok.replace(/\.app$/i, "").split("/").pop();
        if (nLow && baseTok && (nLow === baseTok || nLow.indexOf(baseTok) !== -1)) { matchedPage = p; break; }
      }
      if (matchedPage) break;
    }
  }

  if (matchedPage) {
    var cur = findPage(currentPageId);
    if (cur && (!cur.autoSwitchAppPath || cur.autoSwitchAppPath.length === 0)) {
      manualBasePageId = cur.id;
    }
    if (matchedPage.id !== currentPageId) {
      switchToPage(matchedPage.id, 1, true);
    }
  } else if (manualBasePageId && findPage(manualBasePageId)) {
    var curPage = findPage(currentPageId);
    if (curPage && curPage.autoSwitchAppPath && curPage.autoSwitchAppPath.length > 0 && manualBasePageId !== currentPageId) {
      switchToPage(manualBasePageId, -1, true);
    }
  }
}

function enterStandbyManual() {
  manualStandbyForced = true;
  setStandbyVisible(true);
}

function wakeFromStandby() {
  lastLocalTouchMs = new Date().getTime();
  if (!standbyActive) return;
  manualStandbyForced = false;
  setStandbyVisible(false);
  playClickBeep(640, true);
  sendCommand({ kind: "wakeMac" });
}

function setStandbyVisible(vis) {
  standbyActive = vis;
  var ov = document.getElementById("standby-overlay");
  if (!ov) return;
  ov.style.display = vis ? "-webkit-flex" : "none";
  if (vis) {
    ov.style.display = "flex";
    renderStandbyClock();
  }
}

function evaluateStandbyState() {
  if (manualStandbyForced) {
    if (!standbyActive) setStandbyVisible(true);
    return;
  }
  if (!appConfig || appConfig.standbyEnabled === false) {
    if (standbyActive) setStandbyVisible(false);
    return;
  }
  var limitSec = Math.max(60, (appConfig.standbyTimeoutMinutes || 10) * 60);
  var trigMode = appConfig.standbyTriggerMode || "pad";
  var macIdle = liveState.macIdleSeconds || 0;
  var localIdle = Math.floor((new Date().getTime() - lastLocalTouchMs) / 1000);
  if (trigMode === "mac") {
    if (!standbyActive && macIdle >= limitSec && localIdle >= 30) {
      setStandbyVisible(true);
    } else if (standbyActive && macIdle < 4) {
      setStandbyVisible(false);
    }
  } else {
    /* Default v1.2.0: Clock + Weather screensaver activates when the tablet/pad itself is untouched for X minutes */
    if (!standbyActive && localIdle >= limitSec) {
      setStandbyVisible(true);
    }
  }
}

function renderStandbyClock() {
  if (!standbyActive) return;
  var now = new Date();
  var h = (now.getHours() < 10 ? "0" : "") + now.getHours();
  var m = (now.getMinutes() < 10 ? "0" : "") + now.getMinutes();
  setText("sb-clock", h + ":" + m);
  var days = ["DOMINGO", "LUNES", "MARTES", "MIÉRCOLES", "JUEVES", "VIERNES", "SÁBADO"];
  var months = ["ENE", "FEB", "MAR", "ABR", "MAY", "JUN", "JUL", "AGO", "SEP", "OCT", "NOV", "DIC"];
  setText("sb-date", days[now.getDay()] + " · " + now.getDate() + " " + months[now.getMonth()]);
  var wCity = liveState.weatherCity || "Clima";
  var wTemp = (typeof liveState.weatherTemp === "number") ? Math.round(liveState.weatherTemp) + "°" : "";
  var wCond = liveState.weatherCondition || "";
  setText("sb-sub", wCity + " " + wTemp + (wCond ? (" · " + wCond) : ""));
  var evs = liveState.calendarEvents || [];
  setText("sb-agenda", evs.length > 0 ? ("📅 " + evs[0].timeLabel + " · " + evs[0].title) : "");

  /* «Pantalla de Salón»: Large Album Artwork Card whenever music / YouTube is active */
  var npCard = document.getElementById("sb-nowplaying-card");
  var hasTrack = !!(liveState.nowPlayingTitle && liveState.nowPlayingTitle !== "Not Playing" && liveState.nowPlayingTitle !== "Sin reproducción" && liveState.nowPlayingTitle !== "Listo para reproducir" && (liveState.isPlaying || (liveState.nowPlayingArtworkURL && liveState.nowPlayingArtworkURL.length > 5)));
  if (npCard) {
    if (hasTrack) {
      npCard.style.display = "-webkit-flex";
      npCard.style.display = "flex";
      var srcApp = (liveState.nowPlayingApp || "SONANDO").toUpperCase();
      var srcEl = document.getElementById("sb-np-source");
      if (srcEl) {
        srcEl.textContent = (liveState.isPlaying ? "● AHORA SUENA · " : "❚❚ EN PAUSA · ") + srcApp;
        srcEl.style.color = (srcApp.indexOf("YOUTUBE") !== -1) ? "#FF3B1F" : "#1ED760";
      }
      setText("sb-np-title", liveState.nowPlayingTitle || "");
      setText("sb-np-artist", liveState.nowPlayingArtist || srcApp);
      var artWrap = document.getElementById("sb-art-wrap");
      var artUrl = liveState.nowPlayingArtworkURL || "";
      if (artWrap) {
        if (artUrl.length > 5 && artWrap.getAttribute("data-art") !== artUrl) {
          artWrap.setAttribute("data-art", artUrl);
          artWrap.innerHTML = '<img src="' + escapeAttr(artUrl) + '" alt="">';
        } else if (!artUrl && artWrap.getAttribute("data-art") !== "fallback") {
          artWrap.setAttribute("data-art", "fallback");
          artWrap.innerHTML = '<div style="width:76px;height:76px;color:' + (srcApp.indexOf("YOUTUBE") !== -1 ? "#FF3B1F" : "#1ED760") + ';">' + renderSVG(srcApp.indexOf("YOUTUBE") !== -1 ? "video" : "music") + '</div>';
        }
      }
      var barFill = document.getElementById("sb-np-bar-fill");
      if (barFill) {
        var dur = liveState.trackDuration || 0, pos = liveState.trackPosition || 0;
        var pct = dur > 0 ? Math.max(0, Math.min(100, Math.round((pos / dur) * 100))) : (liveState.isPlaying ? 100 : 0);
        barFill.style.width = pct + "%";
        barFill.style.background = (srcApp.indexOf("YOUTUBE") !== -1) ? "#FF3B1F" : "#1ED760";
      }
    } else {
      npCard.style.display = "none";
    }
  }

  var inner = document.getElementById("sb-inner");
  if (inner) {
    var shiftX = ((now.getMinutes() % 5) - 2) * 5;
    var shiftY = ((Math.floor(now.getMinutes() / 5) % 5) - 2) * 4;
    inner.style.webkitTransform = "translate(" + shiftX + "px," + shiftY + "px)";
    inner.style.transform = "translate(" + shiftX + "px," + shiftY + "px)";
  }
}

function findPage(id) {
  if (!appConfig || !appConfig.pages) return null;
  for (var i = 0; i < appConfig.pages.length; i++) {
    if (appConfig.pages[i].id === id) return appConfig.pages[i];
  }
  return null;
}

function getTopLevelPages() {
  var list = [];
  if (!appConfig || !appConfig.pages) return list;
  for (var i = 0; i < appConfig.pages.length; i++) {
    if (!appConfig.pages[i].parentId && !appConfig.pages[i].isHidden) list.push(appConfig.pages[i]);
  }
  return list;
}

function applyThemeForCurrentPage() {
  if (!appConfig) return;
  viewportLayoutMode = computeViewportLayoutMode();
  var themeId = activeThemeId();
  syncAppRootClasses();

  var styleEl = document.getElementById("custom-theme-style");
  var brandEl = document.getElementById("brand-logo");

  if (themeId === "custom" && appConfig.customTheme) {
    var ct = appConfig.customTheme;
    var sh = ct.shadowIntensity || 0.35;
    styleEl.innerHTML = ""
      + ".theme-custom { background: linear-gradient(135deg, " + ct.backgroundColor + ", " + ct.backgroundSecondary + "); color: " + ct.textColor + "; font-family: " + ct.fontFamily + ", sans-serif; }"
      + ".theme-custom .cell-wrap { padding: " + Math.round((ct.keyGap || 12) / 2) + "px; }"
      + ".theme-custom .pad-card { background: " + ct.keyBackground + "; border: " + ct.borderWidth + "px solid " + ct.keyBorderColor + "; border-radius: " + ct.cornerRadius + "px; color: " + ct.textColor + "; box-shadow: 0 8px 22px rgba(0,0,0," + sh + "); }"
      + ".theme-custom .page-pill.active { background: " + ct.accentColor + "; color: #0A0A0A; border-color: " + ct.accentColor + "; }";

    var bHTML = "";
    if (ct.logoDataURL) bHTML += '<img src="' + ct.logoDataURL + '" style="height:16px; vertical-align:middle; margin-right:5px; border-radius:3px;">';
    if (ct.brandTitle) bHTML += escapeHTML(ct.brandTitle);
    brandEl.innerHTML = bHTML;
  } else {
    styleEl.innerHTML = "";
    brandEl.innerHTML = "";
  }
}

function renderBottomDock() {
  var dotsEl = document.getElementById("page-dots");
  var backEl = document.getElementById("back-btn");
  var page = findPage(currentPageId);

  if (page && page.parentId) {
    var parent = findPage(page.parentId);
    backEl.style.display = "inline-block";
    backEl.innerHTML = "&#8592; " + escapeHTML(parent ? parent.name : "Volver");
  } else {
    backEl.style.display = "none";
  }

  var roots = getTopLevelPages();
  var activeRootId = currentPageId;
  var cursor = page;
  while (cursor && cursor.parentId) {
    activeRootId = cursor.parentId;
    cursor = findPage(cursor.parentId);
  }

  var html = "";
  for (var i = 0; i < roots.length; i++) {
    var p = roots[i];
    var isActive = (p.id === activeRootId);
    var cls = isActive ? "page-pill active" : "page-pill";
    var numLbl = (i + 1) < 10 ? ("0" + (i + 1)) : ("" + (i + 1));
    html += '<div class="' + cls + '" id="ppill-' + p.id + '" onclick="switchToPage(\'' + p.id + '\', 0)">'
          + escapeHTML(numLbl + " " + p.name) + '</div>';
  }
  if (page && page.parentId) {
    html += '<div class="page-pill active" id="ppill-sub">&#8250; ' + escapeHTML(page.name) + '</div>';
  }
  dotsEl.innerHTML = html;
  /* Auto-center active page pill inside the horizontally-scrollable dock */
  setTimeout(function() {
    var actEl = document.getElementById(page && page.parentId ? "ppill-sub" : ("ppill-" + activeRootId));
    if (actEl && dotsEl && dotsEl.scrollWidth > dotsEl.clientWidth) {
      var targetLeft = actEl.offsetLeft - Math.round((dotsEl.clientWidth - actEl.offsetWidth) / 2);
      dotsEl.scrollLeft = Math.max(0, targetLeft);
    }
  }, 20);
}

function switchToPage(targetId, dir, fromAuto) {
  if (!targetId || targetId === currentPageId || !findPage(targetId)) return;
  if (!fromAuto) {
    var dest = findPage(targetId);
    if (dest && !dest.parentId && (!dest.autoSwitchAppPath || dest.autoSwitchAppPath.length === 0)) {
      manualBasePageId = targetId;
    }
    playClickBeep(640);
  }
  var stage = document.getElementById("grid-stage");
  var style = (appConfig && appConfig.transitionStyle) ? appConfig.transitionStyle : "slide";

  if (style === "none") {
    currentPageId = targetId;
    applyThemeForCurrentPage(); renderBottomDock(); renderCurrentPageGrid();
    return;
  }
  stage.className = (style === "slide") ? ((dir < 0) ? "anim-slide-right" : "anim-slide-left") : "anim-fade-out";
  setTimeout(function() {
    currentPageId = targetId;
    applyThemeForCurrentPage(); renderBottomDock(); renderCurrentPageGrid();
    stage.className = "";
  }, 135);
}

function goParentPage() {
  var page = findPage(currentPageId);
  if (page && page.parentId) switchToPage(page.parentId, -1);
}

function mobilePortraitBoxForItem(item) {
  if (item.kind === "widget" && item.widget) {
    var wt = item.widget.type;
    if (wt === "screenMirror" || wt === "remoteTrackpad" || wt === "qbittorrent" || wt === "dropAndSearch" || wt === "obsStudio") return { w: "100%", h: "284px" };
    if (wt === "mediaHub" || wt === "homeAssistant" || wt === "calendarAgenda" || wt === "macReminders" || wt === "audioMixer" || wt === "runningApps" || wt === "midiFaderBank") return { w: "100%", h: "236px" };
    if (wt === "plexNowPlaying" || wt === "storageDisks" || wt === "rotaryDial" || wt === "clipboardHistory" || wt === "numpad" || wt === "systemStats" || wt === "worldClock" || wt === "photoSlideshow") return { w: "100%", h: "198px" };
    if (wt === "clock" || wt === "nowPlaying" || wt === "volume" || wt === "monitorDimmer" || wt === "levelMeter" || wt === "timer" || wt === "pomodoro") return { w: "100%", h: "114px" };
    return { w: "50%", h: "112px" };
  }
  return { w: "50%", h: "96px" };
}

/* Global Pinned Split-Deck Column Renderer (Stays permanent across page/app switches!) */
function getEffectivePinnedItems() {
  if (appConfig && appConfig.pinnedGlobalItems && appConfig.pinnedGlobalItems.length > 0) {
    return appConfig.pinnedGlobalItems;
  }
  return [
    { label: "Micro", subtitle: "FIJO", icon: "svg:mic", action: { type: "mediaControl", mediaCommand: "muteMic" } },
    { label: "Salida", subtitle: "AUDIO", icon: "svg:headphones", liveBadgeMode: "audioDevice", action: { type: "switchAudioOutput" } },
    { label: "Play/Pausa", subtitle: "MEDIA", icon: "svg:play", action: { type: "mediaControl", mediaCommand: "playPause" }, holdAction: { type: "launchApp", appName: "Spotify" }, holdLabel: "Abrir Spotify" }
  ];
}

function renderPinnedGlobalColumn() {
  var colEl = document.getElementById("pinned-col");
  if (!colEl) return;
  if (!appConfig || !appConfig.pinnedGlobalColumnEnabled) {
    colEl.style.display = "none";
    colEl.innerHTML = "";
    syncAppRootClasses();
    return;
  }
  syncAppRootClasses();
  var items = getEffectivePinnedItems();
  var h = "";
  for (var i = 0; i < Math.min(items.length, 3); i++) {
    var it = items[i];
    var isMic = it.action && it.action.type === "mediaControl" && it.action.mediaCommand === "muteMic";
    h += '<div class="pinned-slot-wrap span-1x1">'
       + '  <div class="pad-card" id="pin-card-' + i + '"'
       + '   ontouchstart="pinPress(this,' + i + ')" ontouchend="cardRelease(this)" ontouchcancel="cardRelease(this)" onmousedown="pinPress(this,' + i + ')" onmouseup="cardRelease(this)"'
       + '   onclick="triggerPinnedSlot(' + i + ', false)">'
       + '    <div class="tl"><span>📌</span><span id="pin-bdg-' + i + '">' + escapeHTML(it.subtitle || "FIJO") + '</span></div>'
       + (isMic
            ? '<div class="mic-state-row" style="font-size:13px;"><span class="mic-ring open-green" id="pin-mring-' + i + '"></span><span id="pin-mtxt-' + i + '">ABIERTO</span></div>'
            : '<div class="glyph-wrap">' + renderVectorOrEmoji(it.icon) + '</div>')
       + '    <div class="kname" id="pin-lbl-' + i + '">' + escapeHTML(it.label) + (it.holdAction ? '<span class="hold-pip">&#9201;</span>' : '') + '</div>'
       + '  </div>'
       + '</div>';
  }
  colEl.innerHTML = h;
  updatePinnedGlobalColumnInPlace();
}

function pinPress(el, slotIdx) {
  if (el.className.indexOf("pressed") === -1) el.className += " pressed";
  if (holdPressTimer) { clearTimeout(holdPressTimer); holdPressTimer = null; }
  var items = getEffectivePinnedItems();
  var it = items[slotIdx];
  if (it && it.holdAction) {
    holdPressTimer = setTimeout(function() {
      holdPressTimer = null;
      holdConsumedClickId = "pin-" + slotIdx;
      el.className = el.className.replace(" pressed", "");
      playClickBeep(780);
      triggerPinnedSlot(slotIdx, true);
    }, 580);
  }
}

function triggerPinnedSlot(slotIdx, isHold) {
  if (!isHold && holdConsumedClickId === ("pin-" + slotIdx)) {
    holdConsumedClickId = "";
    return;
  }
  if (!isHold) playClickBeep(560);
  sendCommand({ kind: "pinnedButton", slot: slotIdx, longPress: !!isHold });
}

function updatePinnedGlobalColumnInPlace() {
  if (!appConfig || !appConfig.pinnedGlobalColumnEnabled) return;
  var items = getEffectivePinnedItems();
  var isMicMuted = !!liveState.inputMuted || liveState.inputVolume === 0;
  for (var i = 0; i < Math.min(items.length, 3); i++) {
    var it = items[i];
    var card = document.getElementById("pin-card-" + i);
    var bdg = document.getElementById("pin-bdg-" + i);
    if (!card) continue;
    if (it.action && it.action.type === "mediaControl" && it.action.mediaCommand === "muteMic") {
      card.className = isMicMuted ? "pad-card mic-muted-alert" : "pad-card mic-open-ok";
      var ring = document.getElementById("pin-mring-" + i);
      var txt = document.getElementById("pin-mtxt-" + i);
      if (ring) ring.className = isMicMuted ? "mic-ring muted-red" : "mic-ring open-green";
      if (txt) txt.textContent = isMicMuted ? "MUTE" : "ABIERTO";
    } else if (it.liveBadgeMode === "audioDevice" || (it.action && it.action.type === "switchAudioOutput")) {
      var dev = (liveState.currentAudioDevice || "AUDIO").substring(0, 11);
      if (bdg) bdg.textContent = dev;
      card.className = (dev.toLowerCase().indexOf("airpods") !== -1) ? "pad-card toggle-on-card" : "pad-card";
    } else if (it.action && it.action.type === "mediaControl" && it.action.mediaCommand === "playPause") {
      if (bdg) bdg.textContent = liveState.isPlaying ? "● PLAY" : "PAUSA";
      card.className = liveState.isPlaying ? "pad-card toggle-on-card" : "pad-card";
    }
  }
}

function spanGeometryClass(cs, rs) {
  if (cs === 1 && rs === 1) return "span-1x1";
  if (cs >= 2 && rs === 1) return "span-horiz";
  if (cs === 1 && rs >= 2) return "span-vert";
  return "span-large";
}

function renderCurrentPageGrid() {
  stopMJPEGStreamIfActive();
  var stage = document.getElementById("grid-stage");
  var page = findPage(currentPageId);
  if (!page) { stage.innerHTML = ""; return; }

  viewportLayoutMode = computeViewportLayoutMode();
  syncAppRootClasses();
  var isPortraitPhone = (viewportLayoutMode === "phone-portrait");

  var cols = Math.max(1, page.columns || 5);
  var rows = Math.max(1, page.rows || 3);
  var html = "";

  if (isPortraitPhone) {
    /* Sort items in natural reading order (row by row, left to right) for vertical phone layout */
    var sorted = page.items.slice(0);
    sorted.sort(function(a, b) {
      if (a.row !== b.row) return a.row - b.row;
      return a.col - b.col;
    });
    for (var pi = 0; pi < sorted.length; pi++) {
      var pItem = sorted[pi];
      var box = mobilePortraitBoxForItem(pItem);
      var pSpanCls = (pItem.kind === "button") ? "span-1x1" : (box.h === "114px" ? "span-horiz" : "span-large");
      html += '<div class="cell-wrap ' + pSpanCls + '" style="width:' + box.w + '; height:' + box.h + ';">';
      if (pItem.kind === "widget" && pItem.widget) {
        html += renderWidgetCard(pItem);
      } else {
        html += renderButtonCard(pItem);
      }
      html += '</div>';
    }
  } else {
    for (var i = 0; i < page.items.length; i++) {
      var item = page.items[i];
      var cs = Math.max(1, Math.min(cols - item.col, item.colSpan || 1));
      var rs = Math.max(1, Math.min(rows - item.row, item.rowSpan || 1));
      if (item.col >= cols || item.row >= rows) continue;

      var leftPct = (item.col / cols) * 100;
      var topPct = (item.row / rows) * 100;
      var widthPct = (cs / cols) * 100;
      var heightPct = (rs / rows) * 100;
      var sCls = spanGeometryClass(cs, rs);

      html += '<div class="cell-wrap ' + sCls + '" style="left:' + leftPct + '%; top:' + topPct + '%; width:' + widthPct + '%; height:' + heightPct + '%;">';
      if (item.kind === "widget" && item.widget) {
        html += renderWidgetCard(item);
      } else {
        html += renderButtonCard(item);
      }
      html += '</div>';
    }
  }

  stage.innerHTML = html;
  updateLiveWidgetsInPlace();
}

function actionCategoryLabel(item) {
  if (!item.action) return "TECLA";
  var t = item.action.type;
  if (t === "mediaControl") return (item.action.mediaCommand === "muteMic") ? "MIC" : "MEDIOS";
  if (t === "windowSnap") return "VENTANA";
  if (t === "qbitControl") return "QBIT";
  if (t === "plexControl") return "PLEX";
  if (t === "httpWebhook") return "WEBHOOK";
  if (t === "openPage") return "CARPETA";
  if (t === "goBack") return "NAVEGAR";
  if (t === "launchApp") return "ABRIR";
  if (t === "openURL") return "ENLACE";
  if (t === "systemAction") return "SISTEMA";
  if (t === "switchAudioOutput") return "AUDIO";
  if (t === "runShortcut") return "ATAJOS";
  if (t === "obsControl") return "OBS";
  if (t === "homeAssistant") return "CASA";
  if (t === "quickNote") return "NOTA";
  if (t === "midiMessage") return "MIDI";
  return "MACRO";
}

function renderButtonCard(item) {
  var isMicToggle = item.action && item.action.type === "mediaControl" && item.action.mediaCommand === "muteMic" && (!item.liveBadgeMode || item.liveBadgeMode === "auto");
  var cat = actionCategoryLabel(item);
  var badge = item.subtitle ? escapeHTML(item.subtitle) : (item.action && item.action.type === "openPage" ? "DIR ›" : "");
  var hasHold = !!item.holdAction;

  var borderStyle = "";
  var extraClass = "";
  if (item.colorOverride && item.colorOverride.length > 0 && !isMicToggle) {
    borderStyle = ' style="border-color:' + escapeAttr(item.colorOverride) + ';"';
    var lc = item.colorOverride.toLowerCase();
    if (lc === "#ef4444" || lc === "#dc2626" || lc === "#ff3b1f") extraClass = " hazard-tile";
  }

  if (isMicToggle) {
    return '<div class="pad-card mic-live-card" id="card-' + item.id + '"'
         + ' ontouchstart="cardPress(this,\'' + item.id + '\')" ontouchend="cardRelease(this)" ontouchcancel="cardRelease(this)" onmousedown="cardPress(this,\'' + item.id + '\')" onmouseup="cardRelease(this)"'
         + ' onclick="triggerButton(\'' + item.id + '\', false)">'
         + '  <div class="tl"><span>MIC</span><span>' + (badge || "GLOBAL") + (hasHold ? '<span class="hold-pip">&#9201;</span>' : '') + '</span></div>'
         + '  <div class="mic-state-row"><span class="mic-ring live" id="mring-' + item.id + '"></span><span id="mtxt-' + item.id + '">ABIERTO</span></div>'
         + '  <div class="kname" id="msub-' + item.id + '">Silenciar</div>'
         + '</div>';
  }

  var th = activeThemeId();
  var labelDisp = (th === "fosforo") ? ("[" + item.label.toLowerCase() + "]") : item.label;

  return '<div class="pad-card' + extraClass + '" id="card-' + item.id + '"' + borderStyle
       + ' ontouchstart="cardPress(this,\'' + item.id + '\')" ontouchend="cardRelease(this)" ontouchcancel="cardRelease(this)" onmousedown="cardPress(this,\'' + item.id + '\')" onmouseup="cardRelease(this)"'
       + ' onclick="triggerButton(\'' + item.id + '\', false)">'
       + '  <div class="tl"><span>' + cat + '</span><span id="bbadge-' + item.id + '">' + badge + '</span></div>'
       + '  <div class="glyph-wrap" id="bicon-' + item.id + '">' + renderVectorOrEmoji(item.icon) + '</div>'
       + '  <div style="position:relative; z-index:2; width:100%;">'
       + '    <div class="kname" id="bname-' + item.id + '">' + escapeHTML(labelDisp) + (hasHold ? '<span class="hold-pip" title="Mantener 0,6s">&#9201;</span>' : '') + '</div>'
       + '    <div class="live-key-meter" id="bmeter-wrap-' + item.id + '" style="display:none;"><div class="live-key-meter-fill" id="bmeter-' + item.id + '" style="width:0%;"></div></div>'
       + '  </div>'
       + '</div>';
}

function findItemInCurrentPage(itemId) {
  var page = findPage(currentPageId);
  if (!page) return null;
  for (var i = 0; i < page.items.length; i++) {
    if (page.items[i].id === itemId) return page.items[i];
  }
  return null;
}

function cardPress(el, itemId) {
  if (el.className.indexOf("pressed") === -1) el.className += " pressed";
  if (holdPressTimer) { clearTimeout(holdPressTimer); holdPressTimer = null; }
  var item = itemId ? findItemInCurrentPage(itemId) : null;
  if (item && item.holdAction) {
    holdPressTimer = setTimeout(function() {
      holdPressTimer = null;
      holdConsumedClickId = itemId;
      el.className = el.className.replace(" pressed", "");
      if (navigator.vibrate) { try { navigator.vibrate([14, 24, 18]); } catch (e) {} }
      playClickBeep(780);
      triggerButton(itemId, true);
    }, 580);
  }
}
function cardRelease(el) {
  el.className = el.className.replace(" pressed", "");
  if (holdPressTimer) { clearTimeout(holdPressTimer); holdPressTimer = null; }
}

function triggerButton(itemId, isHold) {
  if (!isHold && holdConsumedClickId === itemId) {
    holdConsumedClickId = "";
    return;
  }
  var item = findItemInCurrentPage(itemId);
  if (!item) return;
  var act = (isHold && item.holdAction) ? item.holdAction : item.action;
  if (!isHold) playClickBeep(540);

  if (act) {
    if (!isHold && act.type === "openPage" && act.targetPageId) {
      switchToPage(act.targetPageId, 1);
      return;
    }
    if (!isHold && act.type === "goBack") {
      goParentPage();
      return;
    }
    if (act.type === "quickNote" && (!act.text || act.text.replace(/^\s+|\s+$/g, "") === "")) {
      openQuickNoteModal(act.noteTarget || "appleNotes");
      return;
    }
  }
  if (isHold) {
    var hTitle = item.holdLabel && item.holdLabel.length > 0 ? item.holdLabel : (item.label + " (Mantener)");
    showToastBanner("⏱ " + hTitle);
  }
  sendCommand({ kind: "button", itemId: item.id, longPress: !!isHold });
}

/* =====================================================================
   ALL 11 VISUAL INSTRUMENT WIDGETS
   ===================================================================== */
function buildSegmentsHTML(prefix, count) {
  var s = "";
  for (var i = 0; i < count; i++) {
    s += '<i id="' + prefix + '-' + i + '"></i>';
  }
  return s;
}

function renderWidgetCard(item) {
  var w = item.widget;
  var id = item.id;
  var inner = "";
  var isTallVol = (viewportLayoutMode !== "phone-portrait") && (w.type === "volume" && (item.rowSpan || 1) > (item.colSpan || 1));

  if (w.type === "clock") {
    if (w.visualStyle === "analog") {
      inner = '<div class="tl"><span id="w-clk-date-' + id + '">---</span><span>ANALÓGICO</span></div>'
            + '<div style="margin:auto; width:82px; height:82px;" id="w-clk-analog-' + id + '"></div>';
    } else {
      inner = '<div class="tl"><span id="w-clk-date-' + id + '">---</span><span id="w-clk-zone-' + id + '">LOCAL</span></div>'
            + '<div class="clk-display" id="w-clk-time-' + id + '">--:--</div>';
    }

  } else if (w.type === "weather") {
    var cityTitle = (!w.weatherAutoLocate && w.weatherCity) ? w.weatherCity : (liveState.weatherCity || "Clima");
    inner = '<div class="tl"><span id="w-wth-city-' + id + '">' + escapeHTML(cityTitle) + '</span><span id="w-wth-hl-' + id + '"></span></div>'
          + '<div class="wth-row">'
          + '  <div class="wth-big" id="w-wth-temp-' + id + '">--&deg;</div>'
          + '  <div class="wth-icon-box" id="w-wth-ico-' + id + '">' + renderSVG("wth-sun") + '</div>'
          + '</div>'
          + '<div class="tl"><span id="w-wth-cond-' + id + '">Despejado</span><span id="w-wth-hum-' + id + '"></span></div>';

  } else if (w.type === "nowPlaying") {
    inner = '<div class="tl"><span id="w-np-app-' + id + '">' + escapeHTML(tr("playing")) + '</span><span id="w-np-time-' + id + '">LIVE</span></div>'
          + '<div class="np-main">'
          + '  <div class="np-art-box" id="w-np-art-' + id + '" onclick="sendMedia(\'playPause\')" style="overflow:hidden;"></div>'
          + '  <div class="np-meta">'
          + '    <div class="np-title" id="w-np-title-' + id + '">' + escapeHTML(tr("readyPlay")) + '</div>'
          + '    <div class="np-artist" id="w-np-artist-' + id + '">Spotify · YouTube · Music</div>'
          + '  </div>'
          + '  <div class="np-ctrls">'
          + '    <div class="np-cbtn" onclick="sendMedia(\'previousTrack\')">' + renderSVG("prev") + '</div>'
          + '    <div class="np-cbtn" onclick="sendMedia(\'playPause\')">' + renderSVG("play") + '</div>'
          + '    <div class="np-cbtn" onclick="sendMedia(\'nextTrack\')">' + renderSVG("next") + '</div>'
          + '  </div>'
          + '</div>'
          + '<div class="np-prog-segs" ontouchstart="startFaderDrag(event, this, \'seek\')" onmousedown="startFaderDrag(event, this, \'seek\')" style="cursor:pointer; padding:6px 0; touch-action:none;">' + buildSegmentsHTML("w-np-seg-" + id, 20) + '</div>';

  } else if (w.type === "mediaHub") {
    if (!mediaHubSourceMap[id]) mediaHubSourceMap[id] = "auto";
    var curSrc = mediaHubSourceMap[id];
    inner = '<div class="tl">'
          + '  <span id="w-mh-badge-' + id + '">SPOTIFY &amp; YOUTUBE</span>'
          + '  <span>'
          + '    <span class="mini-btn" id="w-mh-src-auto-' + id + '" onclick="setMediaHubSource(\'' + id + '\', \'auto\')" style="padding:2px 6px; font-size:9px;' + (curSrc === "auto" ? " background:#EDEBE4; color:#0A0A0A;" : "") + '">AUTO</span> '
          + '    <span class="mini-btn" id="w-mh-src-sp-' + id + '" onclick="setMediaHubSource(\'' + id + '\', \'spotify\')" style="padding:2px 6px; font-size:9px;' + (curSrc === "spotify" ? " background:#1ED760; color:#0A0A0A; border-color:#1ED760;" : "") + '">&#9679; SPOTIFY</span> '
          + '    <span class="mini-btn" id="w-mh-src-yt-' + id + '" onclick="setMediaHubSource(\'' + id + '\', \'youtube\')" style="padding:2px 6px; font-size:9px;' + (curSrc === "youtube" ? " background:#FF3B1F; color:#0A0A0A; border-color:#FF3B1F;" : "") + '">&#9654; YOUTUBE</span>'
          + '  </span>'
          + '</div>'
          + '<div class="np-main" style="margin-top:4px;">'
          + '  <div class="np-art-box" id="w-mh-art-' + id + '" onclick="sendMediaHub(\'' + id + '\', \'playPause\', 0)" style="overflow:hidden; width:46px; height:46px;"></div>'
          + '  <div class="np-meta">'
          + '    <div class="np-title" id="w-mh-title-' + id + '" style="font-size:14px;">' + escapeHTML(tr("readyPlay")) + '</div>'
          + '    <div class="np-artist" id="w-mh-sub-' + id + '">Spotify · YouTube · Apple Music</div>'
          + '  </div>'
          + '  <div id="w-mh-time-' + id + '" style="font-family:var(--f-mono); font-size:10.5px; opacity:0.75;">--:--</div>'
          + '</div>'
          + '<div class="np-prog-segs" ontouchstart="startFaderDrag(event, this, \'seek\')" onmousedown="startFaderDrag(event, this, \'seek\')" style="cursor:pointer; padding:5px 0; touch-action:none;">' + buildSegmentsHTML("w-mh-seg-" + id, 24) + '</div>'
          + '<div style="display:-webkit-flex; display:flex; -webkit-justify-content:space-between; justify-content:space-between; gap:5px; margin-top:4px;">'
          + '  <span class="mini-btn" onclick="sendMediaHub(\'' + id + '\', \'prev\', 0)" style="flex:1; text-align:center; padding:7px 0;">&#9198; PREV</span>'
          + '  <span class="mini-btn" onclick="sendMediaHub(\'' + id + '\', \'back10\', 0)" style="flex:1; text-align:center; padding:7px 0;">&#8630; &minus;10s</span>'
          + '  <span class="mini-btn" id="w-mh-play-' + id + '" onclick="sendMediaHub(\'' + id + '\', \'playPause\', 0)" style="flex:1.4; text-align:center; padding:7px 0; background:#EDEBE4; color:#0A0A0A; font-weight:800;">&#9199; PLAY / PAUSE</span>'
          + '  <span class="mini-btn" onclick="sendMediaHub(\'' + id + '\', \'fwd10\', 0)" style="flex:1; text-align:center; padding:7px 0;">+10s &#8631;</span>'
          + '  <span class="mini-btn" onclick="sendMediaHub(\'' + id + '\', \'next\', 0)" style="flex:1; text-align:center; padding:7px 0;">NEXT &#9197;</span>'
          + '</div>'
          + '<div id="w-mh-extras-' + id + '" style="display:-webkit-flex; display:flex; -webkit-justify-content:space-between; justify-content:space-between; gap:5px; margin-top:5px;"></div>';

  } else if (w.type === "levelMeter") {
    inner = '<div class="tl"><span>MEDIDOR VU</span><span id="w-vu-val-' + id + '">0 dB</span></div>'
          + '<div class="vu-segs" onclick="toggleMic()" style="cursor:pointer;">' + buildSegmentsHTML("w-vu-seg-" + id, 16) + '</div>'
          + '<div class="tl"><span id="w-vu-state-' + id + '">ENTRADA EN VIVO</span><span>TOCA = MUTE</span></div>';

  } else if (w.type === "volume") {
    if (isTallVol) {
      inner = '<div class="tl"><span>VOL</span><span onclick="cycleAudioDevice()" style="cursor:pointer;">&#8635;</span></div>'
            + '<div class="vol-step-btn" onclick="stepVolume(5)">+</div>'
            + '<div class="vol-seg-vert" ontouchstart="startFaderDrag(event, this, \'volVert\')" onmousedown="startFaderDrag(event, this, \'volVert\')">' + buildSegmentsHTML("w-vol-seg-" + id, 12) + '</div>'
            + '<div style="display:-webkit-flex; display:flex; -webkit-align-items:center; align-items:center; -webkit-justify-content:space-between; justify-content:space-between;">'
            + '  <div class="vol-step-btn" style="width:28px; padding:0;" onclick="stepVolume(-5)">&minus;</div>'
            + '  <div class="vol-num" id="w-vol-num-' + id + '" onclick="sendMedia(\'muteOutput\')" style="text-align:right; cursor:pointer;">64</div>'
            + '</div>';
    } else {
      inner = '<div class="tl"><span id="w-vol-dev-' + id + '">VOLUMEN</span><span onclick="cycleAudioDevice()" style="cursor:pointer;">SALIDA &#8635;</span></div>'
            + '<div class="vol-seg-horiz" ontouchstart="startFaderDrag(event, this, \'volHoriz\')" onmousedown="startFaderDrag(event, this, \'volHoriz\')">' + buildSegmentsHTML("w-vol-seg-" + id, 14) + '</div>'
            + '<div style="display:-webkit-flex; display:flex; -webkit-justify-content:space-between; justify-content:space-between; -webkit-align-items:center; align-items:center;">'
            + '  <span class="vol-num" id="w-vol-num-' + id + '">64</span>'
            + '  <div style="display:-webkit-flex; display:flex; -webkit-align-items:center; align-items:center;">'
            + '    <span class="vol-step-btn" onclick="stepVolume(-5)" style="margin-right:5px;">&minus;</span>'
            + '    <span class="vol-step-btn" onclick="stepVolume(5)" style="margin-right:5px;">+</span>'
            + '    <span class="mini-btn" onclick="sendMedia(\'muteOutput\')" id="w-vol-mute-' + id + '">MUTE</span>'
            + '  </div>'
            + '</div>';
    }

  } else if (w.type === "micLevel") {
    inner = '<div class="tl"><span>MICRO</span><span id="w-mic-pct-' + id + '">75%</span></div>'
          + '<div class="mic-state-row" onclick="toggleMic()" style="cursor:pointer;">'
          + '  <span class="mic-ring live" id="w-mic-ring-' + id + '"></span>'
          + '  <span id="w-mic-badge-' + id + '">ABIERTO</span>'
          + '</div>'
          + '<div class="np-prog-segs" ontouchstart="startFaderDrag(event, this, \'micHoriz\')" onmousedown="startFaderDrag(event, this, \'micHoriz\')" style="cursor:pointer; height:12px; padding:2px 0; touch-action:none;">' + buildSegmentsHTML("w-mic-seg-" + id, 10) + '</div>';

  } else if (w.type === "rotaryDial") {
    if (!dialStates[id]) {
      dialStates[id] = { mode: w.dialMode || "brush", angleDeg: 0, dragging: false, lastRad: 0, accumRad: 0 };
    }
    inner = '<div class="tl"><span>RUEDA DIAL</span><span id="w-dial-tag-' + id + '">' + dialModeLabel(dialStates[id].mode) + '</span></div>'
          + '<div class="dial-stage">'
          + '  <div class="dial-wheel" id="w-dial-wheel-' + id + '" ontouchstart="startDialSpin(event, \'' + id + '\')" onmousedown="startDialSpin(event, \'' + id + '\')">'
          + '    <div class="dial-dot"></div>'
          + '  </div>'
          + '  <div class="dial-cap" onclick="cycleDialMode(\'' + id + '\')">'
          + '    <span id="w-dial-cap-' + id + '">' + dialModeShort(dialStates[id].mode) + '</span>'
          + '    <span style="font-size:7px; opacity:0.55; margin-top:2px;">MODO</span>'
          + '  </div>'
          + '</div>'
          + '<div class="tl"><span>&#8634; GIRA DEDO</span><span onclick="stepDialManual(\'' + id + '\', -1)" style="cursor:pointer;">&minus;</span><span onclick="stepDialManual(\'' + id + '\', 1)" style="cursor:pointer;">+</span></div>';

  } else if (w.type === "remoteTrackpad") {
    inner = '<div class="tl"><span>TRACKPAD MULTITÁCTIL</span><span id="w-tp-drag-' + id + '" onclick="toggleTrackpadDragLock(\'' + id + '\')" style="cursor:pointer;">ARRASTRAR: OFF</span></div>'
          + '<div class="tp-body">'
          + '  <div class="tp-surface" id="w-tp-surf-' + id + '" ontouchstart="tpStart(event, \'' + id + '\')" ontouchmove="tpMove(event, \'' + id + '\')" ontouchend="tpEnd(event, \'' + id + '\')" onmousedown="tpMouseDown(event, \'' + id + '\')">'
          + '    <div class="tp-ripple" id="w-tp-rip-' + id + '"></div>'
          + '    <div class="mir-perm-box" id="w-tp-perm-' + id + '" style="display:none; top:16px;" onclick="requestMacAccessibilityPerm(event)">'
          + '      <div style="color:#FF3B1F; font-weight:700; margin-bottom:3px;">PERMISO DE ACCESIBILIDAD PENDIENTE</div>'
          + '      <div>Toca aquí para abrir Ajustes &rarr; Accesibilidad en tu Mac y permitir que Tacto mueva el cursor. (Si ya sale marcado, apágalo y enciéndelo).</div>'
          + '    </div>'
          + '  </div>'
          + '  <div class="tp-scroll-strip" ontouchstart="tpStripStart(event)" ontouchmove="tpStripMove(event)" ontouchend="tpStripEnd(event)">'
          + '    <span>&#9650;</span><span style="font-size:7.5px; -webkit-writing-mode:vertical-rl; writing-mode:vertical-rl;">SCROLL</span><span>&#9660;</span>'
          + '  </div>'
          + '</div>'
          + '<div class="mini-row">'
          + '  <div class="mini-btn" onclick="tpClick(\'left\', false)">CLIC IZQ</div>'
          + '  <div class="mini-btn" onclick="tpClick(\'left\', true)">DOBLE</div>'
          + '  <div class="mini-btn" onclick="tpClick(\'right\', false)">CLIC DER</div>'
          + '  <div class="mini-btn" onclick="openRemoteKeyboard()" style="border-color:rgba(46,230,214,0.6); color:#2EE6D6;">&#9000; TEXTO</div>'
          + '</div>';

  } else if (w.type === "clipboardHistory") {
    inner = '<div class="tl"><span>PORTAPAPELES EN VIVO</span>'
          + '  <span><span id="w-clip-mode-' + id + '" onclick="toggleClipPlainMode()" style="cursor:pointer; margin-right:8px;">' + (clipPlainMode ? 'TEXTO LIMPIO' : 'ORIGINAL') + '</span>'
          + '  <span onclick="clearClipRemote()" style="cursor:pointer; color:#FF3B1F;">VACIAR</span></span>'
          + '</div>'
          + '<div class="clip-list" id="w-clip-list-' + id + '"></div>';

  } else if (w.type === "screenMirror") {
    if (typeof w.defaultDisplayIndex === "number" && mirrorDisplayIdx === 0) {
      mirrorDisplayIdx = w.defaultDisplayIndex;
    }
    inner = '<div class="tl">'
          + '  <span id="w-mir-mon-' + id + '" onclick="cycleMirrorDisplay()" style="cursor:pointer; color:#2EE6D6;">MONITOR ' + (mirrorDisplayIdx + 1) + ' &#8635;</span>'
          + '  <span>'
          + '    <span id="w-mir-qual-' + id + '" onclick="cycleMirrorQuality()" style="cursor:pointer; margin-right:8px; color:#3DDC84;">' + mirrorQualityLabel() + '</span>'
          + '    <span id="w-mir-mode-' + id + '" onclick="cycleMirrorTouchMode()" style="cursor:pointer; margin-right:8px;">' + mirrorModeLabel() + '</span>'
          + '    <span onclick="openRemoteKeyboard()" style="cursor:pointer; margin-right:8px;">&#9000;</span>'
          + '    <span onclick="openFullscreenMirror()" style="cursor:pointer; color:#FF3B1F;">&#9974; AMPLIAR</span>'
          + '  </span>'
          + '</div>'
          + '<div class="mir-stage" id="w-mir-stage-' + id + '" ontouchstart="mirTileTouchStart(event, \'' + id + '\')" ontouchmove="mirTileTouchMove(event, \'' + id + '\')" ontouchend="mirTileTouchEnd(event, \'' + id + '\')" onmousedown="mirTileMouseDown(event, \'' + id + '\')">'
          + '  <img class="mir-img" id="w-mir-img-' + id + '" alt="">'
          + '  <div class="mir-perm-box" id="w-mir-perm-' + id + '" style="display:none;" onclick="retryMirrorOrOpenPerm(event)">'
          + '    <div style="color:#FF3B1F; font-weight:700; margin-bottom:4px;">CONECTAR CAPTURA DE PANTALLA</div>'
          + '    <div>En macOS, tras actualizar una app hay que apagar y volver a encender el interruptor de <b>Tacto</b> en <i>Ajustes &rarr; Grabación de pantalla</i> y tocar aquí para reconectar.</div>'
          + '  </div>'
          + '</div>'
          + '<div class="mini-row">'
          + '  <div class="mini-btn" onclick="cycleMirrorDisplay()">CAMBIAR MONITOR</div>'
          + '  <div class="mini-btn" onclick="cycleMirrorTouchMode()">MODO TOQUE</div>'
          + '  <div class="mini-btn" onclick="openFullscreenMirror()" style="border-color:rgba(46,230,214,0.6); color:#2EE6D6;">PANTALLA COMPLETA &#9974;</div>'
          + '</div>';

  } else if (w.type === "qbittorrent") {
    inner = '<div class="tl">'
          + '  <span id="w-qb-title-' + id + '">QBITTORRENT</span>'
          + '  <span>'
          + '    <span id="w-qb-spd-' + id + '" style="color:#3DDC84; margin-right:8px;">&darr;0 &uarr;0</span>'
          + '    <span onclick="openMagnetModal()" style="cursor:pointer; color:#2EE6D6;">+ MAGNET</span>'
          + '  </span>'
          + '</div>'
          + '<div class="qb-list" id="w-qb-list-' + id + '"></div>';

  } else if (w.type === "plexNowPlaying") {
    inner = '<div class="tl">'
          + '  <span id="w-px-status-' + id + '">PLEX MEDIA SERVER</span>'
          + '  <span onclick="triggerPlexQuick(\'scanAllLibraries\')" style="cursor:pointer; color:#FFB000;">&#8635; ESCANEAR</span>'
          + '</div>'
          + '<div class="qb-list" id="w-px-list-' + id + '"></div>';

  } else if (w.type === "storageDisks") {
    inner = '<div class="tl"><span>DISCOS Y ESPACIO LIBRE</span><span id="w-dsk-cnt-' + id + '">MAC</span></div>'
          + '<div class="qb-list" id="w-dsk-list-' + id + '"></div>';

  } else if (w.type === "monitorDimmer") {
    inner = '<div class="tl"><span>BRILLO MONITORES</span><span id="w-dim-pct-' + id + '">100%</span></div>'
          + '<div class="vol-seg-horiz" ontouchstart="startFaderDrag(event, this, \'dimHoriz\')" onmousedown="startFaderDrag(event, this, \'dimHoriz\')">' + buildSegmentsHTML("w-dim-seg-" + id, 12) + '</div>'
          + '<div class="mini-row">'
          + '  <div class="mini-btn" id="w-dim-m2-' + id + '" onclick="toggleMon2Blackout()">MON 2: ON</div>'
          + '  <div class="mini-btn" id="w-dim-slp-' + id + '" onclick="cycleRemoteSleepTimer()">SLEEP OFF</div>'
          + '</div>';

  } else if (w.type === "dropAndSearch") {
    inner = '<div class="tl"><span>TACTO DROP &amp; BUSCADOR MAC</span><span id="w-drp-stat-' + id + '" style="color:#3DDC84;">LISTO</span></div>'
          + '<div style="display:-webkit-flex; display:flex; -webkit-flex-wrap:wrap; flex-wrap:wrap; -webkit-justify-content:space-between; justify-content:space-between; margin-top:4px;">'
          + '  <div class="mini-btn" style="width:49%; text-align:center; margin-bottom:4px;" onclick="triggerTactoUpload(\'auto\')">&#8593; .TORRENT / ARCH.</div>'
          + '  <div class="mini-btn" style="width:49%; text-align:center; margin-bottom:4px; border-color:rgba(46,230,214,0.55); color:#2EE6D6;" onclick="triggerTactoUpload(\'photocraft\')">&#8593; FOTO A EDITAR</div>'
          + '  <div class="mini-btn" style="width:49%; text-align:center;" onclick="grabFromMac(\'finder\')">&#8595; FINDER A MÓVIL</div>'
          + '  <div class="mini-btn" style="width:49%; text-align:center;" onclick="grabFromMac(\'screen\')">&#8595; CAPTURA MAC</div>'
          + '</div>'
          + '<div style="display:-webkit-flex; display:flex; margin-top:6px;">'
          + '  <input class="drop-search-input" id="w-sp-inp-' + id + '" type="text" placeholder="Buscar peli, foto o archivo..." onkeydown="if(event.keyCode===13){runSpotlightSearch(\'' + id + '\');}">'
          + '  <span class="mini-btn" style="margin-left:5px; line-height:18px;" onclick="runSpotlightSearch(\'' + id + '\')">IR</span>'
          + '</div>'
          + '<div class="qb-list" id="w-sp-list-' + id + '"></div>';

  } else if (w.type === "numpad") {
    inner = buildThematicNumpadHTML(id, w.numpadIncludeOperators !== false);

  } else if (w.type === "timer") {
    if (!timersState[id]) {
      var defSec = w.timerDefaultSeconds || 300;
      timersState[id] = { remaining: defSec, total: defSec, running: false };
    }
    inner = '<div class="tl"><span>CUENTA ATRÁS</span><span id="w-tmr-status-' + id + '">LISTO</span></div>'
          + '<div style="font-family:var(--f-dot); font-size:36px; font-weight:800;" id="w-tmr-disp-' + id + '">05:00</div>'
          + '<div class="mini-row">'
          + '  <div class="mini-btn" onclick="timerToggle(\'' + id + '\')" id="w-tmr-btn-' + id + '">INICIAR</div>'
          + '  <div class="mini-btn" onclick="timerAdd(\'' + id + '\', 60)">+1M</div>'
          + '  <div class="mini-btn" onclick="timerReset(\'' + id + '\', ' + (w.timerDefaultSeconds || 300) + ')">RST</div>'
          + '</div>';

  } else if (w.type === "pomodoro") {
    if (!pomoState[id]) {
      var workSec = (w.pomodoroWorkMinutes || 25) * 60;
      pomoState[id] = { mode: "FOCUS", remaining: workSec, workSec: workSec, breakSec: (w.pomodoroBreakMinutes || 5) * 60, running: false, count: 0 };
    }
    inner = '<div class="tl"><span id="w-pomo-mode-' + id + '">POMODORO</span><span id="w-pomo-cnt-' + id + '">#0</span></div>'
          + '<div style="font-family:var(--f-dot); font-size:36px; font-weight:800;" id="w-pomo-disp-' + id + '">25:00</div>'
          + '<div class="mini-row">'
          + '  <div class="mini-btn" onclick="pomoToggle(\'' + id + '\')" id="w-pomo-btn-' + id + '">INICIAR</div>'
          + '  <div class="mini-btn" onclick="pomoSwitch(\'' + id + '\')">FASE</div>'
          + '  <div class="mini-btn" onclick="pomoReset(\'' + id + '\')">RST</div>'
          + '</div>';

  } else if (w.type === "worldClock") {
    inner = '<div class="tl"><span>HUSOS HORARIOS</span><span>UTC</span></div>'
          + '<div id="w-wc-list-' + id + '" style="display:-webkit-flex; display:flex; -webkit-flex-direction:column; flex-direction:column; -webkit-justify-content:space-around; justify-content:space-around; -webkit-flex:1; flex:1; margin-top:4px;"></div>';

  } else if (w.type === "photoSlideshow") {
    inner = '<img class="slide-img" id="w-photo-img-' + id + '" style="display:none;" alt="">'
          + '<div class="tl" style="position:relative; z-index:2;" onclick="nextSlideManual()"><span style="background:rgba(0,0,0,0.55); color:#fff; padding:2px 6px; border-radius:4px;" id="w-photo-cap-' + id + '">FOTOS</span></div>'
          + '<div id="w-photo-empty-' + id + '" style="font-size:11px; opacity:0.65; margin:auto 0;">Elige carpeta de fotos en Studio</div>';

  } else if (w.type === "systemStats") {
    inner = '<div class="tl"><span>ESTADO DEL MAC</span><span id="w-sys-bat-' + id + '">100%</span></div>'
          + '<div style="margin:auto 0;">'
          + '  <div class="stat-row"><span>CPU</span><div class="stat-segs">' + buildSegmentsHTML("w-cpu-seg-" + id, 10) + '</div><span id="w-sys-cpu-' + id + '">0%</span></div>'
          + '  <div class="stat-row"><span>RAM</span><div class="stat-segs">' + buildSegmentsHTML("w-ram-seg-" + id, 10) + '</div><span id="w-sys-ram-' + id + '">0%</span></div>'
          + '  <div class="stat-row"><span>RED</span><span id="w-sys-net-' + id + '">0 KB/s</span></div>'
          + '</div>'
          + '<div class="tl"><span id="w-sys-acc-' + id + '">MAC</span></div>';

  } else if (w.type === "obsStudio") {
    inner = '<div class="tl">'
          + '  <span id="w-obs-hdr-' + id + '">OBS STUDIO</span>'
          + '  <span id="w-obs-live-' + id + '" style="color:#3DDC84;">ESPERA</span>'
          + '</div>'
          + '<div class="qb-list" id="w-obs-body-' + id + '"></div>';

  } else if (w.type === "homeAssistant") {
    inner = '<div class="tl">'
          + '  <span>HOME ASSISTANT</span>'
          + '  <span id="w-ha-stat-' + id + '" style="color:#FFB000;">DOMÓTICA</span>'
          + '</div>'
          + '<div class="qb-list" id="w-ha-list-' + id + '"></div>';

  } else if (w.type === "calendarAgenda") {
    inner = '<div class="tl">'
          + '  <span>CALENDARIO MACOS</span>'
          + '  <span onclick="sendAgendaOp(\'openCalendarApp\',\'\',\'\')" style="cursor:pointer; color:#0A84FF;">ABRIR &#8599;</span>'
          + '</div>'
          + '<div class="qb-list" id="w-cal-list-' + id + '"></div>';

  } else if (w.type === "macReminders") {
    inner = '<div class="tl">'
          + '  <span>RECORDATORIOS</span>'
          + '  <span id="w-rem-cnt-' + id + '" style="color:#3DDC84;">MAC</span>'
          + '</div>'
          + '<div style="display:-webkit-flex; display:flex; margin-top:4px;">'
          + '  <input class="drop-search-input" id="w-rem-inp-' + id + '" type="text" placeholder="+ Nuevo recordatorio..." onkeydown="if(event.keyCode===13){submitQuickReminder(\'' + id + '\');}">'
          + '  <span class="mini-btn" style="margin-left:5px; line-height:18px;" onclick="submitQuickReminder(\'' + id + '\')">+</span>'
          + '</div>'
          + '<div class="qb-list" id="w-rem-list-' + id + '"></div>';

  } else if (w.type === "audioMixer") {
    inner = '<div class="tl">'
          + '  <span>AUDIO &amp; AIRPODS</span>'
          + '  <span onclick="cycleAudioDevice()" style="cursor:pointer; color:#0A84FF;">CAMBIAR &#8635;</span>'
          + '</div>'
          + '<div id="w-mix-devs-' + id + '" style="display:-webkit-flex; display:flex; -webkit-flex-wrap:wrap; flex-wrap:wrap; gap:4px; margin:5px 0;"></div>'
          + '<div style="margin:auto 0;">'
          + '  <div class="tl" style="margin-bottom:2px;"><span>&#128266; MAC GENERAL</span><span id="w-mix-macv-' + id + '">50%</span></div>'
          + '  <div class="np-prog-segs" ontouchstart="startFaderDrag(event, this, \'volHoriz\')" onmousedown="startFaderDrag(event, this, \'volHoriz\')" style="cursor:pointer; height:11px; padding:2px 0; touch-action:none;">' + buildSegmentsHTML("w-mix-macs-" + id, 14) + '</div>'
          + '  <div class="tl" style="margin:6px 0 2px 0;"><span>&#127925; SPOTIFY</span><span id="w-mix-spv-' + id + '">80%</span></div>'
          + '  <div class="np-prog-segs" ontouchstart="startFaderDrag(event, this, \'spVolHoriz\')" onmousedown="startFaderDrag(event, this, \'spVolHoriz\')" style="cursor:pointer; height:11px; padding:2px 0; touch-action:none;">' + buildSegmentsHTML("w-mix-sps-" + id, 14) + '</div>'
          + '  <div class="tl" style="margin:6px 0 2px 0;"><span>&#127911; APPLE MUSIC</span><span id="w-mix-muv-' + id + '">80%</span></div>'
          + '  <div class="np-prog-segs" ontouchstart="startFaderDrag(event, this, \'muVolHoriz\')" onmousedown="startFaderDrag(event, this, \'muVolHoriz\')" style="cursor:pointer; height:11px; padding:2px 0; touch-action:none;">' + buildSegmentsHTML("w-mix-mus-" + id, 14) + '</div>'
          + '</div>'
          + '<div class="mini-row" style="margin-top:4px;">'
          + '  <span class="mini-btn" onclick="openQuickNoteModal(\'appleNotes\')">&#128210; NOTA MAC</span>'
          + '  <span class="mini-btn" onclick="openQuickNoteModal(\'obsidian\')">&#128142; OBSIDIAN</span>'
          + '</div>';

  } else if (w.type === "runningApps") {
    inner = '<div class="tl">'
          + '  <span>APPS ABIERTAS EN MAC</span>'
          + '  <span id="w-rapp-cnt-' + id + '" style="color:#2EE6D6;">EN VIVO</span>'
          + '</div>'
          + '<div class="rapp-grid" id="w-rapp-grid-' + id + '"></div>'
          + '<div class="tl" style="margin-top:2px;"><span>TOCA = ENFOCAR</span><span>MANTENER = OCULTAR</span></div>';

  } else if (w.type === "midiFaderBank") {
    var midiCols = [
      { cc: 1, name: "MOD CC1" },
      { cc: 7, name: "VOL CC7" },
      { cc: 11, name: "EXP CC11" },
      { cc: 74, name: "FILT CC74" }
    ];
    var fadersHTML = "";
    for (var mi = 0; mi < midiCols.length; mi++) {
      var mc = midiCols[mi];
      var initVal = midiCCValues[mc.cc] || 64;
      var initPct = Math.round((initVal / 127) * 100);
      fadersHTML += '<div class="midi-ch-col">'
                  + '  <div class="midi-fader-track" ontouchstart="startFaderDrag(event, this, \'midiCC:' + mc.cc + '\')" onmousedown="startFaderDrag(event, this, \'midiCC:' + mc.cc + '\')">'
                  + '    <div class="midi-fader-fill" id="w-midi-fill-' + id + '-' + mc.cc + '" style="height:' + initPct + '%;"></div>'
                  + '    <div class="midi-fader-val" id="w-midi-val-' + id + '-' + mc.cc + '">' + initVal + '</div>'
                  + '  </div>'
                  + '  <div style="font-family:var(--f-mono); font-size:8.5px; margin-top:4px; opacity:0.75;">' + mc.name + '</div>'
                  + '</div>';
    }
    inner = '<div class="tl">'
          + '  <span>TACTO VIRTUAL MIDI</span>'
          + '  <span id="w-midi-stat-' + id + '" style="color:#3DDC84;">● COREMIDI</span>'
          + '</div>'
          + '<div class="midi-faders-row">' + fadersHTML + '</div>'
          + '<div class="mini-row">'
          + '  <span class="mini-btn" onclick="sendMIDINoteQuick(60)">PAD C3</span>'
          + '  <span class="mini-btn" onclick="sendMIDINoteQuick(64)">PAD E3</span>'
          + '  <span class="mini-btn" onclick="sendMIDINoteQuick(67)">PAD G3</span>'
          + '  <span class="mini-btn" onclick="sendMIDINoteQuick(72)">PAD C4</span>'
          + '</div>';
  }

  return '<div class="pad-card widget-card wtype-' + w.type + '" id="wcard-' + id + '">' + inner + '</div>';
}

function buildThematicNumpadHTML(id, withOps) {
  var rows = withOps
    ? [["CLR", "BACK", "/", "*"], ["7", "8", "9", "-"], ["4", "5", "6", "+"], ["1", "2", "3", "TAB"], ["0", "00", ".", "ENTER"]]
    : [["7", "8", "9"], ["4", "5", "6"], ["1", "2", "3"], ["CLR", "0", "ENTER"]];
  var rCount = rows.length, cCount = rows[0].length, keysHTML = "";
  for (var r = 0; r < rCount; r++) {
    for (var c = 0; c < cCount; c++) {
      var token = rows[r][c];
      var disp = token === "BACK" ? "&#9003;" : (token === "ENTER" ? "&#9166;" : token);
      var isOp = (token === "/" || token === "*" || token === "-" || token === "+" || token === "ENTER" || token === "CLR" || token === "BACK" || token === "TAB");
      keysHTML += '<div class="np-key-cell" style="left:' + ((c / cCount) * 100) + '%; top:' + ((r / rCount) * 100) + '%; width:' + ((1 / cCount) * 100) + '%; height:' + ((1 / rCount) * 100) + '%;">'
                + '  <div class="np-key' + (isOp ? ' np-op' : '') + '" onclick="tapNumpadKey(\'' + token + '\', \'' + id + '\')">' + disp + '</div>'
                + '</div>';
    }
  }
  return '<div class="numpad-wrap">'
       + '  <div class="numpad-lcd"><span style="font-family:var(--f-mono); font-size:9px; opacity:0.6;">NUM</span><span id="np-lcd-' + id + '">' + escapeHTML(numpadDisplay) + '</span></div>'
       + '  <div class="numpad-keys">' + keysHTML + '</div>'
       + '</div>';
}

function tapNumpadKey(token, widgetId) {
  playClickBeep(700);
  if (token === "CLR") numpadDisplay = "0";
  else if (token === "BACK") numpadDisplay = numpadDisplay.length > 1 ? numpadDisplay.substring(0, numpadDisplay.length - 1) : "0";
  else if (token === "ENTER" || token === "TAB") numpadDisplay = "0";
  else {
    if (numpadDisplay === "0" && token !== ".") numpadDisplay = token;
    else if (numpadDisplay.length < 14) numpadDisplay += token;
  }
  var lcd = document.getElementById("np-lcd-" + widgetId);
  if (lcd) lcd.textContent = numpadDisplay;
  sendCommand({ kind: "numpad", key: token });
}

function sendMedia(cmd) { playClickBeep(560); sendCommand({ kind: "media", cmd: cmd }); }

function extractPointerXY(ev) {
  if (ev.touches && ev.touches.length > 0) return { x: ev.touches[0].clientX, y: ev.touches[0].clientY };
  if (ev.changedTouches && ev.changedTouches.length > 0) return { x: ev.changedTouches[0].clientX, y: ev.changedTouches[0].clientY };
  return { x: ev.clientX || 0, y: ev.clientY || 0 };
}

function startFaderDrag(ev, el, mode) {
  if (ev.stopPropagation) ev.stopPropagation();
  if (ev.cancelable !== false && ev.preventDefault) ev.preventDefault();
  lastLocalTouchMs = new Date().getTime();
  activeFaderDrag = { el: el, mode: mode, lastVal: -1 };
  lastDetentStep = -1;
  applyFaderPointer(ev, true);
}

function applyFaderPointer(ev, forceSend) {
  if (!activeFaderDrag || !activeFaderDrag.el) return;
  var pt = extractPointerXY(ev);
  var rect = activeFaderDrag.el.getBoundingClientRect();
  var mode = activeFaderDrag.mode;
  var nowMs = new Date().getTime();

  if (mode === "seek") {
    var frac = Math.max(0, Math.min(1, (pt.x - rect.left) / Math.max(1, rect.width)));
    if (liveState.trackDuration > 0) {
      liveState.trackPosition = frac * liveState.trackDuration;
      updateLiveWidgetsInPlace();
    }
    if (forceSend || (nowMs - lastFaderSendMs > 90)) {
      lastFaderSendMs = nowMs;
      playClickBeep(600, !forceSend);
      sendCommand({ kind: "seekTrack", fraction: frac });
    }
    return;
  }

  if (mode && mode.indexOf("midiCC:") === 0) {
    var ccNum = parseInt(mode.split(":")[1], 10) || 1;
    var ccVal = Math.max(0, Math.min(127, Math.round(((rect.bottom - pt.y) / Math.max(1, rect.height)) * 127)));
    midiCCValues[ccNum] = ccVal;
    var mDetent = Math.floor(ccVal / 10);
    if (mDetent !== lastDetentStep) {
      lastDetentStep = mDetent;
      playClickBeep(500 + Math.round(ccVal * 2), true);
    }
    updateLiveWidgetsInPlace();
    if (forceSend || (ccVal !== activeFaderDrag.lastVal && (nowMs - lastFaderSendMs > 30))) {
      activeFaderDrag.lastVal = ccVal;
      lastFaderSendMs = nowMs;
      sendCommand({ kind: "midiOp", op: "cc", channel: 1, number: ccNum, value: ccVal });
    }
    return;
  }

  var pct = 0;
  if (mode === "volVert") {
    pct = Math.max(0, Math.min(100, Math.round(((rect.bottom - pt.y) / Math.max(1, rect.height)) * 100)));
  } else {
    pct = Math.max(0, Math.min(100, Math.round(((pt.x - rect.left) / Math.max(1, rect.width)) * 100)));
  }

  var detent = Math.floor(pct / 7);
  if (detent !== lastDetentStep) {
    lastDetentStep = detent;
    playClickBeep(520 + Math.round(pct * 2.2), !forceSend);
  }

  if (mode === "dimHoriz") {
    var dPct = Math.max(15, Math.min(100, Math.round(15 + ((pt.x - rect.left) / Math.max(1, rect.width)) * 85)));
    dimDragLockUntil = nowMs + 550;
    liveState.monitorSoftwareBrightness = dPct;
    updateLiveWidgetsInPlace();
    if (forceSend || (dPct !== activeFaderDrag.lastVal && (nowMs - lastFaderSendMs > 48))) {
      activeFaderDrag.lastVal = dPct;
      lastFaderSendMs = nowMs;
      sendCommand({ kind: "monitorBrightness", value: dPct });
    }
    return;
  }

  if (mode === "spVolHoriz" || mode === "muVolHoriz") {
    var targetApp = (mode === "spVolHoriz") ? "spotify" : "music";
    appVolLockUntil = nowMs + 600;
    if (targetApp === "spotify") liveState.spotifyVolume = pct;
    else liveState.musicVolume = pct;
    updateLiveWidgetsInPlace();
    if (forceSend || (pct !== activeFaderDrag.lastVal && (nowMs - lastFaderSendMs > 55))) {
      activeFaderDrag.lastVal = pct;
      lastFaderSendMs = nowMs;
      sendCommand({ kind: "appVolume", app: targetApp, value: pct });
    }
    return;
  }

  if (mode === "micHoriz") {
    micDragLockUntil = nowMs + 550;
    liveState.inputVolume = pct;
    liveState.inputMuted = (pct === 0);
    updateLiveWidgetsInPlace();
    if (forceSend || (pct !== activeFaderDrag.lastVal && (nowMs - lastFaderSendMs > 45))) {
      activeFaderDrag.lastVal = pct;
      lastFaderSendMs = nowMs;
      sendCommand({ kind: "micVolume", value: pct });
    }
  } else {
    volDragLockUntil = nowMs + 550;
    liveState.outputVolume = pct;
    liveState.outputMuted = (pct === 0);
    updateLiveWidgetsInPlace();
    if (forceSend || (pct !== activeFaderDrag.lastVal && (nowMs - lastFaderSendMs > 42))) {
      activeFaderDrag.lastVal = pct;
      lastFaderSendMs = nowMs;
      sendCommand({ kind: "volume", value: pct });
    }
  }
}

function stepVolume(delta) {
  var cur = (typeof liveState.outputVolume === "number") ? liveState.outputVolume : 50;
  var next = Math.max(0, Math.min(100, cur + delta));
  volDragLockUntil = new Date().getTime() + 480;
  liveState.outputVolume = next;
  liveState.outputMuted = (next === 0);
  playClickBeep(delta > 0 ? 640 : 480);
  updateLiveWidgetsInPlace();
  sendCommand({ kind: "volumeStep", delta: delta });
}

document.addEventListener("touchmove", function(ev) {
  if (activeFaderDrag) {
    if (ev.cancelable !== false && ev.preventDefault) ev.preventDefault();
    if (ev.stopPropagation) ev.stopPropagation();
    applyFaderPointer(ev, false);
  }
  if (activeDialDragId) {
    if (ev.cancelable !== false && ev.preventDefault) ev.preventDefault();
    if (ev.stopPropagation) ev.stopPropagation();
    moveDialSpin(ev);
  }
}, { passive: false });

document.addEventListener("touchend", function(ev) {
  if (activeFaderDrag) {
    applyFaderPointer(ev, true);
    activeFaderDrag = null;
  }
  if (activeDialDragId) activeDialDragId = null;
}, false);

document.addEventListener("mousemove", function(ev) {
  if (activeFaderDrag) applyFaderPointer(ev, false);
  if (activeDialDragId) moveDialSpin(ev);
  if (tpMouseActive) tpMouseMove(ev);
}, false);

document.addEventListener("mouseup", function(ev) {
  if (activeFaderDrag) {
    applyFaderPointer(ev, true);
    activeFaderDrag = null;
  }
  if (activeDialDragId) activeDialDragId = null;
  if (tpMouseActive) tpMouseUp(ev);
}, false);

/* =====================================================================
   ROTARY JOG DIAL CONTROLLER
   ===================================================================== */
var activeDialDragId = null;
var DIAL_MODES_ORDER = ["brush", "zoom", "volume", "scrub", "scroll", "midi"];

function dialModeLabel(m) {
  if (m === "brush") return "PINCEL [ / ]";
  if (m === "zoom") return "ZOOM ⌘±";
  if (m === "volume") return "VOLUMEN";
  if (m === "scrub") return "FOTOGRAMA";
  if (m === "scroll") return "SCROLL";
  if (m === "midi") return "MIDI CC1";
  return "CUSTOM";
}
function dialModeShort(m) {
  if (m === "brush") return "PINCEL";
  if (m === "zoom") return "ZOOM";
  if (m === "volume") return "VOL";
  if (m === "scrub") return "FRAME";
  if (m === "scroll") return "SCROLL";
  if (m === "midi") return "MIDI";
  return "TECLA";
}

function findWidgetItemById(id) {
  var page = findPage(currentPageId);
  if (!page) return null;
  for (var i = 0; i < page.items.length; i++) {
    if (page.items[i].id === id) return page.items[i];
  }
  return null;
}

function cycleDialMode(id) {
  var st = dialStates[id];
  if (!st) return;
  var idx = 0;
  for (var i = 0; i < DIAL_MODES_ORDER.length; i++) {
    if (DIAL_MODES_ORDER[i] === st.mode) { idx = i; break; }
  }
  st.mode = DIAL_MODES_ORDER[(idx + 1) % DIAL_MODES_ORDER.length];
  playClickBeep(690);
  setText("w-dial-tag-" + id, dialModeLabel(st.mode));
  setText("w-dial-cap-" + id, dialModeShort(st.mode));
}

function startDialSpin(ev, id) {
  if (ev.stopPropagation) ev.stopPropagation();
  if (ev.cancelable !== false && ev.preventDefault) ev.preventDefault();
  var wheel = document.getElementById("w-dial-wheel-" + id);
  var st = dialStates[id];
  if (!wheel || !st) return;
  var pt = extractPointerXY(ev);
  var rect = wheel.getBoundingClientRect();
  var cx = rect.left + rect.width / 2;
  var cy = rect.top + rect.height / 2;
  st.lastRad = Math.atan2(pt.y - cy, pt.x - cx);
  st.accumRad = 0;
  activeDialDragId = id;
}

function moveDialSpin(ev) {
  if (!activeDialDragId) return;
  var id = activeDialDragId;
  var wheel = document.getElementById("w-dial-wheel-" + id);
  var st = dialStates[id];
  if (!wheel || !st) return;
  var pt = extractPointerXY(ev);
  var rect = wheel.getBoundingClientRect();
  var cx = rect.left + rect.width / 2;
  var cy = rect.top + rect.height / 2;
  var rad = Math.atan2(pt.y - cy, pt.x - cx);
  var delta = rad - st.lastRad;
  if (delta > Math.PI) delta -= Math.PI * 2;
  if (delta < -Math.PI) delta += Math.PI * 2;
  st.lastRad = rad;
  st.angleDeg += (delta * 180 / Math.PI);
  wheel.style.webkitTransform = "rotate(" + Math.round(st.angleDeg) + "deg)";
  wheel.style.transform = "rotate(" + Math.round(st.angleDeg) + "deg)";

  st.accumRad += delta;
  var stepRad = 0.27;
  if (Math.abs(st.accumRad) >= stepRad) {
    var steps = Math.floor(Math.abs(st.accumRad) / stepRad);
    var dir = st.accumRad > 0 ? 1 : -1;
    st.accumRad -= dir * steps * stepRad;
    emitDialStep(id, dir, Math.min(4, steps));
  }
}

function stepDialManual(id, dir) {
  var st = dialStates[id];
  var wheel = document.getElementById("w-dial-wheel-" + id);
  if (st && wheel) {
    st.angleDeg += dir * 18;
    wheel.style.webkitTransform = "rotate(" + Math.round(st.angleDeg) + "deg)";
    wheel.style.transform = "rotate(" + Math.round(st.angleDeg) + "deg)";
  }
  emitDialStep(id, dir, 1);
}

function emitDialStep(id, dir, steps) {
  var st = dialStates[id];
  if (!st) return;
  playClickBeep(dir > 0 ? 660 : 500, true);
  var item = findWidgetItemById(id);
  var w = (item && item.widget) ? item.widget : {};
  if (st.mode === "volume") {
    var cur = (typeof liveState.outputVolume === "number") ? liveState.outputVolume : 50;
    volDragLockUntil = new Date().getTime() + 450;
    liveState.outputVolume = Math.max(0, Math.min(100, cur + dir * 3 * steps));
    updateLiveWidgetsInPlace();
  }
  sendCommand({
    kind: "dialTick",
    mode: st.mode,
    dir: dir,
    steps: steps,
    targetAppPath: w.dialTargetAppPath || "",
    leftKey: w.dialLeftKey || "[",
    leftMods: w.dialLeftMods || [],
    rightKey: w.dialRightKey || "]",
    rightMods: w.dialRightMods || []
  });
}

/* =====================================================================
   REMOTE MULTI-TOUCH TRACKPAD & KEYBOARD
   ===================================================================== */
var tpMouseActive = false;
var tpActiveWidgetId = null;

function tpGetSensitivity(id) {
  var item = findWidgetItemById(id);
  return (item && item.widget && item.widget.trackpadSensitivity) ? item.widget.trackpadSensitivity : 1.6;
}

function showTpRipple(id, clientX, clientY) {
  var surf = document.getElementById("w-tp-surf-" + id);
  var rip = document.getElementById("w-tp-rip-" + id);
  if (!surf || !rip) return;
  var r = surf.getBoundingClientRect();
  rip.style.left = (clientX - r.left) + "px";
  rip.style.top = (clientY - r.top) + "px";
  rip.style.display = "block";
}
function hideTpRipple(id) {
  var rip = document.getElementById("w-tp-rip-" + id);
  if (rip) rip.style.display = "none";
}

function tpStart(ev, id) {
  if (ev.stopPropagation) ev.stopPropagation();
  if (ev.cancelable !== false && ev.preventDefault) ev.preventDefault();
  lastLocalTouchMs = new Date().getTime();
  tpActiveWidgetId = id;
  if (ev.touches && ev.touches.length >= 2) {
    tpTouchState.twoFinger = true;
    tpTouchState.moved = false;
    tpTouchState.lastX = (ev.touches[0].clientX + ev.touches[1].clientX) / 2;
    tpTouchState.lastY = (ev.touches[0].clientY + ev.touches[1].clientY) / 2;
    tpTouchState.startMs = new Date().getTime();
    return;
  }
  var pt = extractPointerXY(ev);
  tpTouchState = { active: true, moved: false, startX: pt.x, startY: pt.y, lastX: pt.x, lastY: pt.y, startMs: new Date().getTime(), twoFinger: false, lastSendMs: 0 };
  showTpRipple(id, pt.x, pt.y);
}

function tpMove(ev, id) {
  if (ev.stopPropagation) ev.stopPropagation();
  if (ev.cancelable !== false && ev.preventDefault) ev.preventDefault();
  if (ev.touches && ev.touches.length >= 2) {
    var mx = (ev.touches[0].clientX + ev.touches[1].clientX) / 2;
    var my = (ev.touches[0].clientY + ev.touches[1].clientY) / 2;
    var sdx = mx - tpTouchState.lastX;
    var sdy = my - tpTouchState.lastY;
    tpTouchState.lastX = mx; tpTouchState.lastY = my;
    if (Math.abs(sdx) > 1 || Math.abs(sdy) > 1) {
      tpTouchState.moved = true;
      sendCommand({ kind: "mouseScroll", dx: Math.round(sdx * 2.2), dy: Math.round(sdy * 2.6) });
    }
    return;
  }
  if (!tpTouchState.active) return;
  var pt = extractPointerXY(ev);
  showTpRipple(id, pt.x, pt.y);
  var rawDx = pt.x - tpTouchState.lastX;
  var rawDy = pt.y - tpTouchState.lastY;
  tpTouchState.lastX = pt.x; tpTouchState.lastY = pt.y;
  if (Math.abs(pt.x - tpTouchState.startX) > 6 || Math.abs(pt.y - tpTouchState.startY) > 6) {
    tpTouchState.moved = true;
  }
  var speed = Math.sqrt(rawDx * rawDx + rawDy * rawDy);
  var accel = (1.05 + Math.min(2.0, speed * 0.085)) * tpGetSensitivity(id);
  sendCommand({ kind: "mouseMove", dx: Math.round(rawDx * accel * 10) / 10, dy: Math.round(rawDy * accel * 10) / 10, drag: tpDragLock });
}

function tpEnd(ev, id) {
  if (ev.stopPropagation) ev.stopPropagation();
  hideTpRipple(id);
  var elapsed = new Date().getTime() - tpTouchState.startMs;
  if (tpTouchState.twoFinger) {
    if (!tpTouchState.moved && elapsed < 260) tpClick("right", false);
    tpTouchState.twoFinger = false;
    return;
  }
  if (!tpTouchState.moved && elapsed < 230 && !tpDragLock) {
    tpClick("left", false);
  }
  tpTouchState.active = false;
}

function tpMouseDown(ev, id) {
  tpMouseActive = true;
  tpActiveWidgetId = id;
  tpTouchState = { active: true, moved: false, startX: ev.clientX, startY: ev.clientY, lastX: ev.clientX, lastY: ev.clientY, startMs: new Date().getTime(), twoFinger: false, lastSendMs: 0 };
}
function tpMouseMove(ev) {
  if (!tpMouseActive || !tpActiveWidgetId) return;
  var dx = (ev.clientX - tpTouchState.lastX) * tpGetSensitivity(tpActiveWidgetId) * 1.4;
  var dy = (ev.clientY - tpTouchState.lastY) * tpGetSensitivity(tpActiveWidgetId) * 1.4;
  tpTouchState.lastX = ev.clientX; tpTouchState.lastY = ev.clientY;
  if (Math.abs(ev.clientX - tpTouchState.startX) > 4 || Math.abs(ev.clientY - tpTouchState.startY) > 4) tpTouchState.moved = true;
  sendCommand({ kind: "mouseMove", dx: Math.round(dx * 10) / 10, dy: Math.round(dy * 10) / 10, drag: tpDragLock });
}
function tpMouseUp() {
  if (!tpTouchState.moved && (new Date().getTime() - tpTouchState.startMs < 220)) tpClick("left", false);
  tpMouseActive = false;
}

function tpStripStart(ev) {
  if (ev.stopPropagation) ev.stopPropagation();
  if (ev.cancelable !== false && ev.preventDefault) ev.preventDefault();
  tpStripState.active = true;
  tpStripState.lastY = extractPointerXY(ev).y;
}
function tpStripMove(ev) {
  if (ev.stopPropagation) ev.stopPropagation();
  if (ev.cancelable !== false && ev.preventDefault) ev.preventDefault();
  if (!tpStripState.active) return;
  var y = extractPointerXY(ev).y;
  var dy = y - tpStripState.lastY;
  tpStripState.lastY = y;
  if (Math.abs(dy) >= 1) sendCommand({ kind: "mouseScroll", dx: 0, dy: Math.round(-dy * 3.2) });
}
function tpStripEnd(ev) {
  if (ev.stopPropagation) ev.stopPropagation();
  tpStripState.active = false;
}

function toggleTrackpadDragLock(id) {
  tpDragLock = !tpDragLock;
  playClickBeep(600);
  setText("w-tp-drag-" + id, tpDragLock ? "ARRASTRAR: ON ●" : "ARRASTRAR: OFF");
  if (!tpDragLock) sendCommand({ kind: "mouseDragEnd" });
}

function tpClick(btn, dbl) {
  playClickBeep(btn === "right" ? 500 : 620);
  sendCommand({ kind: "mouseClick", button: btn, double: !!dbl });
}

function openRemoteKeyboard() {
  playClickBeep(640);
  var m = document.getElementById("kbd-modal");
  var inp = document.getElementById("kbd-input");
  if (m) { m.style.display = "-webkit-flex"; m.style.display = "flex"; }
  if (inp) { setTimeout(function() { inp.focus(); }, 60); }
}
function closeRemoteKeyboard() {
  var m = document.getElementById("kbd-modal");
  if (m) m.style.display = "none";
}
function sendRemoteKeyboardText(withEnter) {
  var inp = document.getElementById("kbd-input");
  if (!inp) return;
  var val = inp.value || "";
  playClickBeep(680);
  if (val.length > 0) {
    sendCommand({ kind: "typeRemoteText", text: val, submit: !!withEnter });
    inp.value = "";
  } else if (withEnter) {
    sendCommand({ kind: "typeRemoteText", specialKey: "return" });
  }
  if (withEnter) closeRemoteKeyboard();
}
function sendRemoteSpecialKey(k) {
  playClickBeep(560);
  sendCommand({ kind: "typeRemoteText", specialKey: k });
}

/* =====================================================================
   LIVE CLIPBOARD DECK
   ===================================================================== */
function toggleClipPlainMode() {
  clipPlainMode = !clipPlainMode;
  playClickBeep(610);
  renderCurrentPageGrid();
}
function pasteClipItem(entryId, rowEl) {
  playClickBeep(680);
  if (rowEl) {
    var orig = rowEl.style.borderColor;
    rowEl.style.borderColor = "#3DDC84";
    setTimeout(function() { rowEl.style.borderColor = orig; }, 350);
  }
  sendCommand({ kind: "pasteClipboard", entryId: entryId, plain: clipPlainMode });
}
function clearClipRemote() {
  playClickBeep(460);
  liveState.clipboardItems = [];
  updateLiveWidgetsInPlace();
  sendCommand({ kind: "clearClipboard" });
}

/* =====================================================================
   LIVE MAC MULTI-MONITOR MIRROR + MOBILE ZOOM & TOUCH MAPPING
   ===================================================================== */
var MIRROR_MODES = ["click", "rightClick", "doubleClick", "drag"];
var MIRROR_QUALITIES = ["auto", "mjpeg", "hd", "lowData"];

function mirrorQualityLabel() {
  if (mirrorQualityMode === "mjpeg") return "MJPEG FLUIDO";
  if (mirrorQualityMode === "hd") return "HD LAN";
  if (mirrorQualityMode === "lowData") return "4G AHORRO";
  return "RED: AUTO";
}

function stopMJPEGStreamIfActive() {
  if (!mjpegStreamActiveKey) return;
  mjpegStreamActiveKey = "";
  var fsImg = document.getElementById("sfs-img");
  if (fsImg && fsImg.src && fsImg.src.indexOf("/api/screen-stream") !== -1) fsImg.src = "";
  var wid = activeMirrorWidgetIdOnCurrentPage();
  if (wid) {
    var tImg = document.getElementById("w-mir-img-" + wid);
    if (tImg && tImg.src && tImg.src.indexOf("/api/screen-stream") !== -1) tImg.src = "";
  }
}

function cycleMirrorQuality() {
  var idx = 0;
  for (var i = 0; i < MIRROR_QUALITIES.length; i++) {
    if (MIRROR_QUALITIES[i] === mirrorQualityMode) { idx = i; break; }
  }
  mirrorQualityMode = MIRROR_QUALITIES[(idx + 1) % MIRROR_QUALITIES.length];
  if (appConfig) appConfig.mirrorQualityMode = mirrorQualityMode;
  playClickBeep(650);
  stopMJPEGStreamIfActive();
  syncMirrorHeaderLabels();
  sendCommand({ kind: "setMirrorQuality", mode: mirrorQualityMode });
  pumpNextMirrorFrame(true);
}

function mirrorModeLabel() {
  if (mirrorTouchMode === "rightClick") return "CLIC DER";
  if (mirrorTouchMode === "doubleClick") return "DOBLE CLIC";
  if (mirrorTouchMode === "drag") return "ARRASTRAR";
  if (mirrorTouchMode === "pan") return "MOVER VISTA";
  return "CLIC IZQ";
}

function cycleMirrorDisplay() {
  var total = Math.max(1, liveState.displayCount || 1);
  mirrorDisplayIdx = (mirrorDisplayIdx + 1) % total;
  playClickBeep(640);
  stopMJPEGStreamIfActive();
  syncMirrorHeaderLabels();
  pumpNextMirrorFrame(true);
}

function cycleMirrorTouchMode() {
  var list = (mirrorFullscreen && mirrorZoom > 1) ? ["click", "rightClick", "doubleClick", "drag", "pan"] : MIRROR_MODES;
  var idx = 0;
  for (var i = 0; i < list.length; i++) { if (list[i] === mirrorTouchMode) { idx = i; break; } }
  mirrorTouchMode = list[(idx + 1) % list.length];
  playClickBeep(600);
  syncMirrorHeaderLabels();
}

function cycleMirrorZoom() {
  if (mirrorZoom === 1) mirrorZoom = 2;
  else if (mirrorZoom === 2) mirrorZoom = 3;
  else { mirrorZoom = 1; mirrorPanX = 0; mirrorPanY = 0; if (mirrorTouchMode === "pan") mirrorTouchMode = "click"; }
  playClickBeep(670);
  applyFullscreenMirrorTransform();
  syncMirrorHeaderLabels();
}

function applyFullscreenMirrorTransform() {
  var img = document.getElementById("sfs-img");
  if (!img) return;
  if (mirrorZoom <= 1) {
    img.style.webkitTransformOrigin = "50% 50%";
    img.style.transformOrigin = "50% 50%";
    img.style.webkitTransform = "none";
    img.style.transform = "none";
  } else {
    img.style.webkitTransformOrigin = "50% 50%";
    img.style.transformOrigin = "50% 50%";
    var tr = "translate(" + Math.round(mirrorPanX) + "px," + Math.round(mirrorPanY) + "px) scale(" + mirrorZoom + ")";
    img.style.webkitTransform = tr;
    img.style.transform = tr;
  }
}

function syncMirrorHeaderLabels() {
  var monTxt = "MON " + (mirrorDisplayIdx + 1) + "/" + Math.max(1, liveState.displayCount || 1);
  setText("sfs-mon-btn", monTxt);
  setText("sfs-qual-btn", mirrorQualityLabel());
  setText("sfs-mode-btn", mirrorModeLabel());
  setText("sfs-zoom-btn", "ZOOM " + mirrorZoom + "×");
  var page = findPage(currentPageId);
  if (!page) return;
  for (var i = 0; i < page.items.length; i++) {
    if (page.items[i].widget && page.items[i].widget.type === "screenMirror") {
      setText("w-mir-mon-" + page.items[i].id, "MONITOR " + (mirrorDisplayIdx + 1) + " ↻");
      setText("w-mir-qual-" + page.items[i].id, mirrorQualityLabel());
      setText("w-mir-mode-" + page.items[i].id, mirrorModeLabel());
    }
  }
}

function openFullscreenMirror() {
  mirrorFullscreen = true;
  mirrorZoom = 1; mirrorPanX = 0; mirrorPanY = 0;
  playClickBeep(660);
  var ov = document.getElementById("screen-fs-overlay");
  if (ov) { ov.style.display = "-webkit-flex"; ov.style.display = "flex"; }
  applyFullscreenMirrorTransform();
  syncMirrorHeaderLabels();
  pumpNextMirrorFrame(true);
}

function closeFullscreenMirror() {
  mirrorFullscreen = false;
  mirrorZoom = 1; mirrorPanX = 0; mirrorPanY = 0;
  if (mirrorTouchMode === "pan") mirrorTouchMode = "click";
  stopMJPEGStreamIfActive();
  playClickBeep(500);
  var ov = document.getElementById("screen-fs-overlay");
  if (ov) ov.style.display = "none";
  pumpNextMirrorFrame(true);
}

function requestMacScreenPerm(ev) {
  if (ev && ev.stopPropagation) ev.stopPropagation();
  playClickBeep(620);
  showToastBanner("Abriendo Ajustes de Grabación de Pantalla en tu Mac...");
  sendCommand({ kind: "requestScreenPerm" });
}

function requestMacAccessibilityPerm(ev) {
  if (ev && ev.stopPropagation) ev.stopPropagation();
  playClickBeep(620);
  showToastBanner("Abriendo Ajustes de Accesibilidad en tu Mac...");
  sendCommand({ kind: "requestAccessibilityPerm" });
}

function enableQBitRemote() {
  playClickBeep(680);
  showToastBanner("Activando WebUI (:8080) y reiniciando qBittorrent...");
  sendCommand({ kind: "enableQBitWebUI" });
}

function activeMirrorWidgetIdOnCurrentPage() {
  var page = findPage(currentPageId);
  if (!page) return null;
  for (var i = 0; i < page.items.length; i++) {
    if (page.items[i].kind === "widget" && page.items[i].widget && page.items[i].widget.type === "screenMirror") {
      return page.items[i].id;
    }
  }
  return null;
}

function retryMirrorOrOpenPerm(ev) {
  if (ev && ev.stopPropagation) ev.stopPropagation();
  playClickBeep(640);
  mirrorPausedUntilManual = false;
  sendCommand({ kind: "requestScreenPerm" });
  setTimeout(function() { pumpNextMirrorFrame(true); }, 350);
}

function pumpNextMirrorFrame(immediate) {
  if (mirrorPumpTimer) { clearTimeout(mirrorPumpTimer); mirrorPumpTimer = null; }
  if (standbyActive || needsPinPairing || !authToken) { stopMJPEGStreamIfActive(); return; }
  if (mirrorPausedUntilManual && !immediate) return;
  var wid = activeMirrorWidgetIdOnCurrentPage();
  if (!wid && !mirrorFullscreen) { stopMJPEGStreamIfActive(); return; }

  var onLAN = isClientOnLocalNetwork();

  /* Mode 1: Continuous Multipart MJPEG Stream (/api/screen-stream) */
  if (mirrorQualityMode === "mjpeg") {
    var streamW = onLAN ? 1280 : 840;
    var streamQ = onLAN ? "0.60" : "0.42";
    var streamFps = onLAN ? 12 : 6;
    var streamKey = mirrorDisplayIdx + ":" + (mirrorFullscreen ? "fs" : "tile") + ":" + streamW;
    if (mjpegStreamActiveKey !== streamKey || immediate) {
      mjpegStreamActiveKey = streamKey;
      var sUrl = "/api/screen-stream?d=" + mirrorDisplayIdx + "&w=" + streamW + "&q=" + streamQ + "&fps=" + streamFps + "&token=" + encodeURIComponent(authToken) + "&t=" + (new Date().getTime());
      if (mirrorFullscreen) {
        var fsEl = document.getElementById("sfs-img");
        if (fsEl) fsEl.src = sUrl;
      } else if (wid) {
        var tEl = document.getElementById("w-mir-img-" + wid);
        var pBox = document.getElementById("w-mir-perm-" + wid);
        if (pBox) pBox.style.display = "none";
        if (tEl) {
          tEl.onerror = function() {
            mjpegStreamActiveKey = "";
            mirrorPausedUntilManual = true;
            if (pBox) pBox.style.display = "block";
          };
          tEl.src = sUrl;
        }
      }
    }
    return;
  }

  stopMJPEGStreamIfActive();
  if (mirrorInFlight && !immediate) return;

  /* Adaptive Bandwidth / RTT Selector (AUTO vs HD LAN vs 4G AHORRO) */
  var reqW = 1120, reqQ = "0.62", nextDelay = 135;
  if (mirrorQualityMode === "hd") {
    reqW = (mirrorFullscreen && mirrorZoom > 1) ? 1680 : 1440;
    reqQ = "0.75";
    nextDelay = 105;
  } else if (mirrorQualityMode === "lowData") {
    reqW = 720;
    reqQ = "0.40";
    nextDelay = 270;
  } else {
    /* AUTO: Measure real RTT + LAN vs Tailscale 4G/5G */
    if (!onLAN || mirrorLastRttMs > 155) {
      reqW = 760; reqQ = "0.42"; nextDelay = 250;
    } else if (mirrorLastRttMs > 65) {
      reqW = 1024; reqQ = "0.55"; nextDelay = 165;
    } else {
      reqW = (mirrorFullscreen && mirrorZoom > 1) ? 1520 : 1280;
      reqQ = "0.68";
      nextDelay = 105;
    }
  }

  mirrorInFlight = true;
  var tStart = new Date().getTime();
  var url = "/api/screen?d=" + mirrorDisplayIdx + "&w=" + reqW + "&q=" + reqQ + "&token=" + encodeURIComponent(authToken) + "&t=" + tStart;
  var loader = new Image();
  loader.onload = function() {
    mirrorLastRttMs = Math.max(10, new Date().getTime() - tStart);
    mirrorInFlight = false;
    mirrorPausedUntilManual = false;
    liveState.screenCaptureAuthorized = true;
    if (wid) {
      var tileImg = document.getElementById("w-mir-img-" + wid);
      var permBox = document.getElementById("w-mir-perm-" + wid);
      if (tileImg) tileImg.src = loader.src;
      if (permBox) permBox.style.display = "none";
    }
    if (mirrorFullscreen) {
      var fsImg = document.getElementById("sfs-img");
      if (fsImg) fsImg.src = loader.src;
    }
    mirrorPumpTimer = setTimeout(function() { pumpNextMirrorFrame(false); }, nextDelay);
  };
  loader.onerror = function() {
    mirrorInFlight = false;
    /* CRITICAL: Stop automatic polling on error so macOS NEVER spams Screen Recording popups! */
    mirrorPausedUntilManual = true;
    if (wid) {
      var permBox = document.getElementById("w-mir-perm-" + wid);
      if (permBox) permBox.style.display = "block";
    }
  };
  loader.src = url;
}

/* Computes exact normalized (0..1) Mac monitor coordinates accounting for object-fit:contain letterbox & zoom! */
function mapClientPointToDisplayNorm(imgEl, clientX, clientY) {
  if (!imgEl) return null;
  var rect = imgEl.getBoundingClientRect();
  if (rect.width < 4 || rect.height < 4) return null;
  var natW = imgEl.naturalWidth || 16;
  var natH = imgEl.naturalHeight || 9;
  var boxAspect = rect.width / rect.height;
  var imgAspect = natW / natH;
  var drawW = rect.width, drawH = rect.height, offX = 0, offY = 0;
  if (imgAspect > boxAspect) {
    drawH = rect.width / imgAspect;
    offY = (rect.height - drawH) / 2;
  } else {
    drawW = rect.height * imgAspect;
    offX = (rect.width - drawW) / 2;
  }
  var nx = (clientX - (rect.left + offX)) / Math.max(1, drawW);
  var ny = (clientY - (rect.top + offY)) / Math.max(1, drawH);
  return { x: Math.max(0, Math.min(1, Math.round(nx * 10000) / 10000)), y: Math.max(0, Math.min(1, Math.round(ny * 10000) / 10000)) };
}

function mirTileTouchStart(ev, id) {
  if (ev.stopPropagation) ev.stopPropagation();
  if (ev.cancelable !== false && ev.preventDefault) ev.preventDefault();
  var img = document.getElementById("w-mir-img-" + id);
  handleMirrorGestureStart(ev, img, false);
}
function mirTileTouchMove(ev, id) {
  if (ev.stopPropagation) ev.stopPropagation();
  if (ev.cancelable !== false && ev.preventDefault) ev.preventDefault();
  var img = document.getElementById("w-mir-img-" + id);
  handleMirrorGestureMove(ev, img, false);
}
function mirTileTouchEnd(ev, id) {
  if (ev.stopPropagation) ev.stopPropagation();
  var img = document.getElementById("w-mir-img-" + id);
  handleMirrorGestureEnd(ev, img, false);
}
function mirTileMouseDown(ev, id) {
  var img = document.getElementById("w-mir-img-" + id);
  var norm = mapClientPointToDisplayNorm(img, ev.clientX, ev.clientY);
  if (!norm) return;
  playClickBeep(600, true);
  sendCommand({ kind: "screenInput", display: mirrorDisplayIdx, x: norm.x, y: norm.y, act: mirrorTouchMode === "drag" ? "click" : mirrorTouchMode });
}

function sfsTouchStart(ev) {
  if (ev.stopPropagation) ev.stopPropagation();
  if (ev.cancelable !== false && ev.preventDefault) ev.preventDefault();
  handleMirrorGestureStart(ev, document.getElementById("sfs-img"), true);
}
function sfsTouchMove(ev) {
  if (ev.stopPropagation) ev.stopPropagation();
  if (ev.cancelable !== false && ev.preventDefault) ev.preventDefault();
  handleMirrorGestureMove(ev, document.getElementById("sfs-img"), true);
}
function sfsTouchEnd(ev) {
  if (ev.stopPropagation) ev.stopPropagation();
  handleMirrorGestureEnd(ev, document.getElementById("sfs-img"), true);
}
function sfsMouseDown(ev) {
  var norm = mapClientPointToDisplayNorm(document.getElementById("sfs-img"), ev.clientX, ev.clientY);
  if (!norm) return;
  playClickBeep(600, true);
  sendCommand({ kind: "screenInput", display: mirrorDisplayIdx, x: norm.x, y: norm.y, act: mirrorTouchMode === "pan" ? "click" : mirrorTouchMode });
}

function handleMirrorGestureStart(ev, imgEl, allowPan) {
  lastLocalTouchMs = new Date().getTime();
  if (ev.touches && ev.touches.length >= 2) {
    sfsGesture.twoFinger = true;
    sfsGesture.moved = false;
    sfsGesture.lastX = (ev.touches[0].clientX + ev.touches[1].clientX) / 2;
    sfsGesture.lastY = (ev.touches[0].clientY + ev.touches[1].clientY) / 2;
    sfsGesture.startMs = new Date().getTime();
    return;
  }
  var pt = extractPointerXY(ev);
  sfsGesture = { active: true, moved: false, startX: pt.x, startY: pt.y, lastX: pt.x, lastY: pt.y, startMs: new Date().getTime(), twoFinger: false };
  if (mirrorTouchMode === "drag" && !(allowPan && mirrorTouchMode === "pan")) {
    var norm = mapClientPointToDisplayNorm(imgEl, pt.x, pt.y);
    if (norm) {
      mirrorDragActive = true;
      sendCommand({ kind: "screenInput", display: mirrorDisplayIdx, x: norm.x, y: norm.y, act: "dragStart" });
    }
  }
}

function handleMirrorGestureMove(ev, imgEl, allowPan) {
  if (ev.touches && ev.touches.length >= 2) {
    var mx = (ev.touches[0].clientX + ev.touches[1].clientX) / 2;
    var my = (ev.touches[0].clientY + ev.touches[1].clientY) / 2;
    var dx = mx - sfsGesture.lastX;
    var dy = my - sfsGesture.lastY;
    sfsGesture.lastX = mx; sfsGesture.lastY = my;
    if (Math.abs(dx) > 1 || Math.abs(dy) > 1) {
      sfsGesture.moved = true;
      if (allowPan && mirrorZoom > 1) {
        mirrorPanX += dx; mirrorPanY += dy;
        applyFullscreenMirrorTransform();
      } else {
        var norm2 = mapClientPointToDisplayNorm(imgEl, mx, my) || { x: 0.5, y: 0.5 };
        sendCommand({ kind: "screenInput", display: mirrorDisplayIdx, x: norm2.x, y: norm2.y, act: "scroll", dx: Math.round(dx * 2.5), dy: Math.round(dy * 2.8) });
      }
    }
    return;
  }
  if (!sfsGesture.active) return;
  var pt = extractPointerXY(ev);
  var rdx = pt.x - sfsGesture.lastX;
  var rdy = pt.y - sfsGesture.lastY;
  sfsGesture.lastX = pt.x; sfsGesture.lastY = pt.y;
  if (Math.abs(pt.x - sfsGesture.startX) > 7 || Math.abs(pt.y - sfsGesture.startY) > 7) sfsGesture.moved = true;

  if (allowPan && mirrorZoom > 1 && mirrorTouchMode === "pan") {
    mirrorPanX += rdx; mirrorPanY += rdy;
    applyFullscreenMirrorTransform();
    return;
  }
  var norm = mapClientPointToDisplayNorm(imgEl, pt.x, pt.y);
  if (!norm) return;
  if (mirrorDragActive) {
    sendCommand({ kind: "screenInput", display: mirrorDisplayIdx, x: norm.x, y: norm.y, act: "dragMove" });
  } else if (sfsGesture.moved) {
    sendCommand({ kind: "screenInput", display: mirrorDisplayIdx, x: norm.x, y: norm.y, act: "move" });
  }
}

function handleMirrorGestureEnd(ev, imgEl) {
  if (sfsGesture.twoFinger) {
    if (!sfsGesture.moved && (new Date().getTime() - sfsGesture.startMs < 260)) {
      var pt2 = extractPointerXY(ev);
      var normR = mapClientPointToDisplayNorm(imgEl, pt2.x, pt2.y);
      if (normR) {
        playClickBeep(510);
        sendCommand({ kind: "screenInput", display: mirrorDisplayIdx, x: normR.x, y: normR.y, act: "rightClick" });
      }
    }
    sfsGesture.twoFinger = false;
    return;
  }
  var pt = extractPointerXY(ev);
  var norm = mapClientPointToDisplayNorm(imgEl, pt.x, pt.y);
  if (mirrorDragActive) {
    mirrorDragActive = false;
    if (norm) sendCommand({ kind: "screenInput", display: mirrorDisplayIdx, x: norm.x, y: norm.y, act: "dragEnd" });
  } else if (!sfsGesture.moved && mirrorTouchMode !== "pan" && norm) {
    playClickBeep(610, true);
    sendCommand({ kind: "screenInput", display: mirrorDisplayIdx, x: norm.x, y: norm.y, act: mirrorTouchMode });
    setTimeout(function() { pumpNextMirrorFrame(true); }, 95);
  }
  sfsGesture.active = false;
}

/* =====================================================================
   QBITTORRENT & PLEX CLIENT HELPERS
   ===================================================================== */
function formatSpeedHuman(kbps) {
  var k = kbps || 0;
  if (k >= 1024) return (Math.round((k / 1024) * 10) / 10) + " MB/s";
  return Math.round(k) + " KB/s";
}

function toggleSingleTorrent(hash, isPaused) {
  playClickBeep(620);
  sendCommand({ kind: "qbitToggleHash", hash: hash, paused: !!isPaused });
}

function openMagnetModal() {
  playClickBeep(640);
  var m = document.getElementById("magnet-modal");
  var inp = document.getElementById("magnet-input");
  if (m) { m.style.display = "-webkit-flex"; m.style.display = "flex"; }
  if (inp) setTimeout(function() { inp.focus(); }, 60);
}
function closeMagnetModal() {
  var m = document.getElementById("magnet-modal");
  if (m) m.style.display = "none";
}
function submitMagnetModal() {
  var inp = document.getElementById("magnet-input");
  if (!inp) return;
  var val = (inp.value || "").replace(/^\s+|\s+$/g, "");
  if (val.length > 0) {
    playClickBeep(700);
    sendCommand({ kind: "qbitAddMagnet", magnet: val });
    inp.value = "";
    closeMagnetModal();
  }
}
function sendClipboardMagnetDirect() {
  playClickBeep(680);
  sendCommand({ kind: "qbitAction", cmd: "addClipboardMagnet" });
  closeMagnetModal();
}
function triggerPlexQuick(cmd) {
  playClickBeep(660);
  sendCommand({ kind: "plexAction", cmd: cmd });
}

/* =====================================================================
   DUAL-MONITOR DIMMER, SLEEP TIMER, DISKS, TACTO DROP & SPOTLIGHT
   ===================================================================== */
function toggleMon2Blackout() {
  playClickBeep(620);
  sendCommand({ kind: "toggleMonitor2Blackout" });
}
function cycleRemoteSleepTimer() {
  playClickBeep(640);
  sendCommand({ kind: "setSleepTimer" });
}
function ejectRemoteDisk(path) {
  playClickBeep(520);
  sendCommand({ kind: "ejectDisk", path: path });
}

function triggerTactoUpload(mode) {
  pendingUploadMode = mode || "auto";
  playClickBeep(640);
  var inp = document.getElementById("tacto-file-input");
  if (inp) {
    inp.value = "";
    inp.click();
  }
}

function handleTactoFilePicked(inputEl) {
  if (!inputEl || !inputEl.files || inputEl.files.length === 0) return;
  var file = inputEl.files[0];
  if (file.size > 32000000) {
    showToastBanner("Archivo mayor de 32 MB");
    return;
  }
  showToastBanner("Subiendo " + file.name + "...");
  var reader = new FileReader();
  reader.onload = function(ev) {
    var dataUrl = ev.target.result || "";
    xhrJSON("POST", "/api/upload", { filename: file.name, base64: dataUrl, mode: pendingUploadMode }, function(status, res) {
      if (status === 200 && res && res.ok) {
        playClickBeep(740);
        showToastBanner(res.message || ("Recibido: " + file.name));
      } else {
        showToastBanner("Error al subir archivo");
      }
    });
  };
  reader.readAsDataURL(file);
}

function grabFromMac(what) {
  playClickBeep(650);
  var endpoint = (what === "finder") ? "/api/grab-finder" : ("/api/grab-screenshot?d=" + mirrorDisplayIdx);
  var url = endpoint + (endpoint.indexOf("?") === -1 ? "?" : "&") + "token=" + encodeURIComponent(authToken) + "&t=" + (new Date().getTime());
  window.open(url, "_blank");
}

function runSpotlightSearch(widgetId) {
  var inp = document.getElementById("w-sp-inp-" + widgetId);
  if (!inp) return;
  var q = (inp.value || "").replace(/^\s+|\s+$/g, "");
  if (q.length < 2) return;
  playClickBeep(630);
  spotlightStatus = "Buscando...";
  renderSpotlightList(widgetId);
  xhrJSON("GET", "/api/search?q=" + encodeURIComponent(q), null, function(status, res) {
    if (status === 200 && res && res.results) {
      spotlightHits = res.results;
      spotlightStatus = spotlightHits.length === 0 ? "Sin resultados" : (spotlightHits.length + " encontrados");
    } else {
      spotlightStatus = "Error búsqueda";
    }
    renderSpotlightList(widgetId);
  });
}

function renderSpotlightList(widgetId) {
  setText("w-drp-stat-" + widgetId, spotlightStatus || "LISTO");
  var box = document.getElementById("w-sp-list-" + widgetId);
  if (!box) return;
  if (spotlightHits.length === 0) {
    box.innerHTML = '<div style="font-size:10px; opacity:0.56; margin:auto 0; text-align:center;">' + escapeHTML(spotlightStatus || "Sube un .torrent o foto arriba, o busca cualquier archivo de tu Mac.") + '</div>';
    return;
  }
  var h = "";
  for (var i = 0; i < spotlightHits.length; i++) {
    var it = spotlightHits[i];
    h += '<div class="qb-row">'
       + '  <div class="qb-top">'
       + '    <span class="qb-name">[' + escapeHTML(it.kind) + '] ' + escapeHTML(it.name) + '</span>'
       + '    <span style="opacity:0.65; font-size:9px;">' + escapeHTML(it.size) + '</span>'
       + '  </div>'
       + '  <div style="display:-webkit-flex; display:flex; -webkit-justify-content:space-between; justify-content:space-between; margin-top:4px;">'
       + '    <span style="font-size:8.5px; opacity:0.55; overflow:hidden; text-overflow:ellipsis; white-space:nowrap; max-width:52%;">' + escapeHTML(it.parent || "") + '</span>'
       + '    <div>'
       + '      <span class="mini-btn" style="padding:2px 6px;" onclick="openFoundOnMac(\'' + escapeAttr(it.path) + '\', false)">ABRIR MAC</span>'
       + (it.canDownload ? (' <span class="mini-btn" style="padding:2px 6px;" onclick="downloadFoundToPhone(\'' + escapeAttr(it.path) + '\')">&#8595; MÓVIL</span>') : '')
       + '    </div>'
       + '  </div>'
       + '</div>';
  }
  box.innerHTML = h;
}

function openFoundOnMac(path, inPC) {
  playClickBeep(660);
  sendCommand({ kind: "openRemoteFile", path: path, photocraft: !!inPC });
}
function downloadFoundToPhone(path) {
  playClickBeep(660);
  var url = "/api/download-file?path=" + encodeURIComponent(path) + "&token=" + encodeURIComponent(authToken);
  window.open(url, "_blank");
}

function cycleAudioDevice() { playClickBeep(610); sendCommand({ kind: "switchAudio", device: "" }); }
function toggleMic() { playClickBeep(460); sendCommand({ kind: "muteMic" }); }

function timerToggle(id) { var t = timersState[id]; if (!t) return; playClickBeep(600); t.running = !t.running; updateLiveWidgetsInPlace(); }
function timerAdd(id, sec) { var t = timersState[id]; if (!t) return; playClickBeep(640); t.remaining += sec; t.total = Math.max(t.total, t.remaining); updateLiveWidgetsInPlace(); }
function timerReset(id, defSec) { var t = timersState[id]; if (!t) return; playClickBeep(480); t.running = false; t.remaining = defSec; t.total = defSec; updateLiveWidgetsInPlace(); }
function pomoToggle(id) { var p = pomoState[id]; if (!p) return; playClickBeep(600); p.running = !p.running; updateLiveWidgetsInPlace(); }
function pomoSwitch(id) {
  var p = pomoState[id]; if (!p) return; playClickBeep(660); p.running = false;
  if (p.mode === "FOCUS") { p.mode = "BREAK"; p.remaining = p.breakSec; }
  else { p.mode = "FOCUS"; p.remaining = p.workSec; }
  updateLiveWidgetsInPlace();
}
function pomoReset(id) { var p = pomoState[id]; if (!p) return; playClickBeep(480); p.running = false; p.remaining = (p.mode === "FOCUS") ? p.workSec : p.breakSec; updateLiveWidgetsInPlace(); }
function nextSlideManual() { slideIndex++; lastSlideTick = 0; updateLiveWidgetsInPlace(); }

function setSegmentsLit(prefix, total, activeCount) {
  for (var i = 0; i < total; i++) {
    var seg = document.getElementById(prefix + "-" + i);
    if (seg) seg.className = (i < activeCount) ? "on" : "";
  }
}

function formatMMSS(sec) {
  var s = Math.max(0, Math.floor(sec));
  var m = Math.floor(s / 60), r = s % 60;
  return (m < 10 ? "0" + m : "" + m) + ":" + (r < 10 ? "0" + r : "" + r);
}

function renderThemedClockMarkup(hStr, mStr, sStr, showSec) {
  var th = activeThemeId();
  if (th === "solari") {
    return '<span class="flap-digit">' + hStr.charAt(0) + '</span><span class="flap-digit">' + hStr.charAt(1) + '</span>'
         + '<span class="flap-sep">:</span>'
         + '<span class="flap-digit">' + mStr.charAt(0) + '</span><span class="flap-digit">' + mStr.charAt(1) + '</span>';
  }
  if (th === "valvula") {
    return '<span class="cathode-tube">' + hStr.charAt(0) + '</span><span class="cathode-tube">' + hStr.charAt(1) + '</span>'
         + '<span style="margin:0 3px; color:#FF8A2A;">:</span>'
         + '<span class="cathode-tube">' + mStr.charAt(0) + '</span><span class="cathode-tube">' + mStr.charAt(1) + '</span>';
  }
  if (th === "fosforo") {
    return hStr + ":" + mStr + (showSec ? (":" + sStr) : "") + '<span class="blink-c">_</span>';
  }
  var sep = (th === "atelier") ? "." : '<span class="blink-c">:</span>';
  var secPart = showSec ? ('<span class="clk-sec">' + sStr + '</span>') : '';
  return hStr + sep + mStr + secPart;
}

function updateLiveWidgetsInPlace() {
  updatePinnedGlobalColumnInPlace();
  var page = findPage(currentPageId);
  if (!page) return;
  var now = new Date();
  var isMicMuted = !!liveState.inputMuted || liveState.inputVolume === 0;

  for (var i = 0; i < page.items.length; i++) {
    var item = page.items[i];
    var id = item.id;

    /* Dynamic Mic Tile, v1.3.0 Expressive Live Button Telemetry & Stateful Toggle (Sí/No) Update */
    if (item.kind === "button") {
      var act = item.action;
      var lMode = item.liveBadgeMode || "auto";
      var bMeterWrap = document.getElementById("bmeter-wrap-" + id);
      var bMeterFill = document.getElementById("bmeter-" + id);
      var bBadgeEl = document.getElementById("bbadge-" + id);
      var bCardEl = document.getElementById("card-" + id);

      if (lMode === "cpu" || lMode === "ram" || lMode === "cpuRam" || lMode === "battery" || lMode === "micState" || lMode === "obsRecStream" || lMode === "audioDevice" || lMode === "trashState" || lMode === "vpnTailscale") {
        var cpuV = liveState.cpuUsage || 0, ramV = liveState.memoryUsage || 0;
        if (lMode === "cpu") {
          if (bBadgeEl) bBadgeEl.textContent = (cpuV >= 80 ? "⚠ CPU " : "CPU ") + cpuV + "%";
          if (bMeterWrap && bMeterFill) { bMeterWrap.style.display = "block"; bMeterFill.style.width = cpuV + "%"; bMeterFill.style.background = cpuV >= 80 ? "#FF3B1F" : "#2EE6D6"; }
          if (bCardEl) {
            var cc0 = bCardEl.className.replace(" cpu-high-alert", "");
            bCardEl.className = cpuV >= 80 ? (cc0 + " cpu-high-alert") : cc0;
          }
        } else if (lMode === "ram") {
          if (bBadgeEl) bBadgeEl.textContent = "RAM " + ramV + "%";
          if (bMeterWrap && bMeterFill) { bMeterWrap.style.display = "block"; bMeterFill.style.width = ramV + "%"; bMeterFill.style.background = ramV > 85 ? "#FFB000" : "#A78BFA"; }
        } else if (lMode === "cpuRam") {
          if (bBadgeEl) bBadgeEl.textContent = cpuV + "% · " + ramV + "%";
          if (bMeterWrap && bMeterFill) { bMeterWrap.style.display = "block"; bMeterFill.style.width = Math.max(cpuV, ramV) + "%"; bMeterFill.style.background = cpuV >= 80 ? "#FF3B1F" : "#2EE6D6"; }
          if (bCardEl) {
            var cc1 = bCardEl.className.replace(" cpu-high-alert", "");
            bCardEl.className = cpuV >= 80 ? (cc1 + " cpu-high-alert") : cc1;
          }
        } else if (lMode === "battery") {
          var batV = (typeof liveState.macBatteryPercent === "number") ? liveState.macBatteryPercent : 100;
          if (bBadgeEl) bBadgeEl.textContent = (liveState.macBatteryCharging ? "⚡ " : "") + batV + "%";
          if (bMeterWrap && bMeterFill) { bMeterWrap.style.display = "block"; bMeterFill.style.width = batV + "%"; bMeterFill.style.background = "#3DDC84"; }
        } else if (lMode === "micState") {
          if (bBadgeEl) bBadgeEl.textContent = isMicMuted ? "SILENCIADO" : "ABIERTO";
          if (bCardEl) {
            var mc = bCardEl.className.replace(" mic-live-card", "").replace(" mic-muted-alert", "").replace(" mic-open-ok", "");
            bCardEl.className = isMicMuted ? (mc + " mic-muted-alert") : (mc + " mic-open-ok");
          }
        } else if (lMode === "vpnTailscale") {
          var vpnOn = !!liveState.tailscaleConnected;
          if (bBadgeEl) bBadgeEl.textContent = vpnOn ? "● VPN ACTIVA" : "SOLO LAN";
          if (bCardEl) {
            var vc = bCardEl.className.replace(" vpn-active-card", "");
            bCardEl.className = vpnOn ? (vc + " vpn-active-card") : vc;
          }
        } else if (lMode === "obsRecStream") {
          var isLiveOBS = !!(liveState.obsStreaming || liveState.obsRecording);
          var obsTag = liveState.obsStreaming ? ("LIVE " + (liveState.obsStreamTimecode || "")) : (liveState.obsRecording ? ("REC " + (liveState.obsRecordTimecode || "")) : "EN ESPERA");
          if (bBadgeEl) bBadgeEl.textContent = obsTag;
          if (bCardEl) {
            var oc = bCardEl.className.replace(" obs-rec-card", "");
            bCardEl.className = isLiveOBS ? (oc + " obs-rec-card") : oc;
          }
        } else if (lMode === "audioDevice") {
          var devName = (liveState.currentAudioDevice || "Mac").substring(0, 14);
          if (bBadgeEl) bBadgeEl.textContent = devName;
          if (bCardEl) {
            var ac = bCardEl.className.replace(" toggle-on-card", "");
            bCardEl.className = (devName.toLowerCase().indexOf("airpods") !== -1) ? (ac + " toggle-on-card") : ac;
          }
        } else if (lMode === "trashState") {
          var trCnt = liveState.trashItemCount || 0;
          if (bBadgeEl) bBadgeEl.textContent = liveState.trashSizeLabel || (trCnt > 0 ? (trCnt + " ÍTEMS") : "VACÍA");
        }
      } else if (act && act.type === "mediaControl" && act.mediaCommand === "muteMic") {
        var card = document.getElementById("card-" + id);
        var ring = document.getElementById("mring-" + id);
        var txt = document.getElementById("mtxt-" + id);
        var sub = document.getElementById("msub-" + id);
        /* Expressive v1.3.0: Muted Microphone glows solid unmistakable crimson alert; Open Mic shows emerald ready indicator */
        if (card) card.className = isMicMuted ? "pad-card mic-muted-alert" : "pad-card mic-open-ok";
        if (ring) ring.className = isMicMuted ? "mic-ring muted-red" : "mic-ring open-green";
        if (txt) txt.textContent = isMicMuted ? "SILENCIADO" : "ABIERTO";
        if (sub) sub.textContent = isMicMuted ? "Toca para activar" : "Micro activo";
      } else if (act && act.type === "obsControl") {
        var oCard = document.getElementById("card-" + id);
        var oBdg = document.getElementById("bbadge-" + id);
        var oActive = false, oTxt = item.subtitle || "OBS";
        if (act.obsCommand === "toggleStream") { oActive = !!liveState.obsStreaming; oTxt = oActive ? ("LIVE " + (liveState.obsStreamTimecode || "")) : "STREAM"; }
        else if (act.obsCommand === "toggleRecord") { oActive = !!liveState.obsRecording; oTxt = oActive ? ("REC " + (liveState.obsRecordTimecode || "")) : "REC"; }
        else if (act.obsCommand === "toggleVirtualCam") { oActive = !!liveState.obsVirtualCam; oTxt = oActive ? "CAM ON" : "CAM OFF"; }
        else if (act.obsCommand === "switchScene" && act.obsSceneName) { oActive = (liveState.obsCurrentScene === act.obsSceneName); oTxt = oActive ? "● EN AIRE" : "ESCENA"; }
        if (oBdg) oBdg.textContent = oTxt;
        if (oCard) {
          var obBase = oCard.className.replace(" obs-rec-card", "").replace(" toggle-on-card", "");
          oCard.className = oActive ? (obBase + (act.obsCommand === "switchScene" ? " toggle-on-card" : " obs-rec-card")) : obBase;
        }
      } else if (act && act.type === "homeAssistant" && act.haEntityId) {
        var haEnts = liveState.haEntities || [];
        var foundEnt = null;
        for (var hi = 0; hi < haEnts.length; hi++) {
          if (haEnts[hi].entityId === act.haEntityId) { foundEnt = haEnts[hi]; break; }
        }
        if (foundEnt) {
          if (bBadgeEl) bBadgeEl.textContent = foundEnt.isOn ? (typeof foundEnt.brightnessPct === "number" ? (foundEnt.brightnessPct + "%") : "ON") : "OFF";
          if (bCardEl) {
            var hc = bCardEl.className.replace(" ha-lit-card", "");
            bCardEl.className = foundEnt.isOn ? (hc + " ha-lit-card") : hc;
          }
        }
      } else if (act) {
        var isToggle = false, isOn = false, onTxt = "ACTIVO", offTxt = "APAGADO";
        if (act.isToggleButton) {
          isToggle = true; isOn = !!act.toggleStateOn;
          onTxt = act.toggleOnLabel || "ACTIVO"; offTxt = act.toggleOffLabel || "APAGADO";
        } else if (act.type === "systemAction") {
          if (act.systemCommand === "keepMacAwake") { isToggle = true; isOn = !!liveState.keepMacAwakeActive; onTxt = "DESPIERTO"; offTxt = "NORMAL"; }
          else if (act.systemCommand === "toggleDarkMode") { isToggle = true; isOn = !!liveState.darkModeEnabled; onTxt = "OSCURO"; offTxt = "CLARO"; }
          else if (act.systemCommand === "toggleFocusDND") { isToggle = true; isOn = !!liveState.focusModeActive; onTxt = "ACTIVO"; offTxt = "OFF"; }
          else if (act.systemCommand === "toggleDesktopIcons") { isToggle = true; isOn = (liveState.desktopIconsVisible !== false); onTxt = "VISIBLES"; offTxt = "OCULTOS"; }
          else if (act.systemCommand === "toggleSecondMonitorBlackout") { isToggle = true; isOn = !!liveState.secondMonitorBlackout; onTxt = "MON 2 OFF"; offTxt = "MON 2 ON"; }
          else if (act.systemCommand === "toggleAutoPlexScan") { isToggle = true; isOn = (!appConfig || appConfig.autoScanPlexOnTorrentComplete !== false); onTxt = "AUTO ON"; offTxt = "OFF"; }
          else if (act.systemCommand === "toggleSleepOnDownloadsDone") { isToggle = true; isOn = !!(appConfig && appConfig.sleepDisplaysWhenTorrentsFinish); onTxt = "DORMIR ON"; offTxt = "OFF"; }
          else if (act.systemCommand === "cycleSleepTimer") {
            var slpSec = liveState.sleepTimerRemainingSec || 0;
            isToggle = true; isOn = slpSec > 0;
            onTxt = Math.ceil(slpSec / 60) + " MIN"; offTxt = "OFF";
          }
        } else if (act.type === "qbitControl" && act.qbitCommand === "toggleAltSpeed") {
          isToggle = true; isOn = !!liveState.qbitAltSpeedEnabled; onTxt = "TORTUGA ON"; offTxt = "VEL. MÁX";
        }
        if (isToggle) {
          var tCard = document.getElementById("card-" + id);
          var bEl = document.getElementById("bbadge-" + id);
          if (tCard) {
            var baseCls = tCard.className.replace(" toggle-on-card", "");
            tCard.className = isOn ? (baseCls + " toggle-on-card") : baseCls;
          }
          if (bEl) {
            bEl.innerHTML = '<span class="toggle-pill-dot' + (isOn ? ' on' : '') + '"></span>' + escapeHTML(isOn ? onTxt : offTxt);
          }
        }
      }
    }

    if (item.kind !== "widget" || !item.widget) continue;
    var w = item.widget;

    if (w.type === "clock") {
      var hrs = now.getHours();
      var zoneTxt = "LOCAL";
      if (!w.use24Hour) {
        zoneTxt = hrs >= 12 ? "PM" : "AM";
        hrs = hrs % 12; if (hrs === 0) hrs = 12;
      }
      var hStr = (hrs < 10 ? "0" + hrs : "" + hrs);
      var mStr = (now.getMinutes() < 10 ? "0" + now.getMinutes() : "" + now.getMinutes());
      var sStr = (now.getSeconds() < 10 ? "0" + now.getSeconds() : "" + now.getSeconds());
      if (w.visualStyle === "analog") {
        var anEl = document.getElementById("w-clk-analog-" + id);
        if (anEl) {
          var hDeg = ((now.getHours() % 12) + now.getMinutes() / 60) * 30;
          var mDeg = (now.getMinutes() + now.getSeconds() / 60) * 6;
          var sDeg = now.getSeconds() * 6;
          anEl.innerHTML = '<svg viewBox="0 0 100 100" style="width:100%;height:100%;">'
            + '<circle cx="50" cy="50" r="46" fill="none" stroke="currentColor" stroke-width="2.5" opacity="0.45"/>'
            + '<line x1="50" y1="50" x2="50" y2="24" stroke="currentColor" stroke-width="4" stroke-linecap="round" transform="rotate(' + hDeg + ' 50 50)"/>'
            + '<line x1="50" y1="50" x2="50" y2="14" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" transform="rotate(' + mDeg + ' 50 50)"/>'
            + '<line x1="50" y1="56" x2="50" y2="12" stroke="#FF3B1F" stroke-width="1.6" stroke-linecap="round" transform="rotate(' + sDeg + ' 50 50)"/>'
            + '<circle cx="50" cy="50" r="3.5" fill="#FF3B1F"/></svg>';
        }
      } else {
        var clkEl = document.getElementById("w-clk-time-" + id);
        if (clkEl) clkEl.innerHTML = renderThemedClockMarkup(hStr, mStr, sStr, w.showSeconds);
        setText("w-clk-zone-" + id, activeThemeId() === "telemetria" ? "LOCAL · Z" : zoneTxt);
      }
      if (w.showDate) {
        var days = ["DOM", "LUN", "MAR", "MIÉ", "JUE", "VIE", "SÁB"];
        var months = ["ENE", "FEB", "MAR", "ABR", "MAY", "JUN", "JUL", "AGO", "SEP", "OCT", "NOV", "DIC"];
        setText("w-clk-date-" + id, days[now.getDay()] + " " + (now.getDate() < 10 ? "0" : "") + now.getDate() + " " + months[now.getMonth()]);
      }

    } else if (w.type === "weather") {
      var cTemp = (typeof liveState.weatherTemp === "number") ? liveState.weatherTemp : 19;
      var cMax = (typeof liveState.weatherTempMax === "number") ? liveState.weatherTempMax : (cTemp + 3);
      var cMin = (typeof liveState.weatherTempMin === "number") ? liveState.weatherTempMin : (cTemp - 4);
      var conv = function(v) { return w.useFahrenheit ? Math.round(v * 9 / 5 + 32) : Math.round(v); };
      setText("w-wth-temp-" + id, conv(cTemp) + "°");
      setText("w-wth-hl-" + id, "↑" + conv(cMax) + "° ↓" + conv(cMin) + "°");
      setText("w-wth-cond-" + id, liveState.weatherCondition || "Despejado");
      var dispCity = (!w.weatherAutoLocate && w.weatherCity) ? w.weatherCity : (liveState.weatherCity || "Clima");
      setText("w-wth-city-" + id, dispCity);
      if (typeof liveState.weatherHumidity === "number") {
        setText("w-wth-hum-" + id, liveState.weatherHumidity + "%");
      }
      var icoBox = document.getElementById("w-wth-ico-" + id);
      if (icoBox) {
        var wCode = liveState.weatherIconCode || "sun";
        var svgKey = "wth-" + wCode;
        if (!SVG_PATHS[svgKey]) svgKey = (wCode === "cloud" ? "cloud" : "wth-sun");
        icoBox.innerHTML = renderSVG(svgKey);
      }

    } else if (w.type === "nowPlaying") {
      setText("w-np-app-" + id, (liveState.nowPlayingApp || tr("playing")).toUpperCase());
      var pos = liveState.trackPosition || 0, dur = liveState.trackDuration || 0;
      setText("w-np-time-" + id, dur > 0 ? (formatMMSS(pos) + " / " + formatMMSS(dur)) : (liveState.isPlaying ? "LIVE" : "PAUSE"));
      setText("w-np-title-" + id, liveState.nowPlayingTitle || tr("noPlay"));
      setText("w-np-artist-" + id, liveState.nowPlayingArtist || "Spotify · YouTube · Music");
      var artBox = document.getElementById("w-np-art-" + id);
      if (artBox) {
        var artUrl = liveState.nowPlayingArtworkURL || "";
        if (artUrl.length > 5 && artBox.getAttribute("data-art") !== artUrl) {
          artBox.setAttribute("data-art", artUrl);
          artBox.innerHTML = '<img src="' + escapeAttr(artUrl) + '" style="width:100%;height:100%;object-fit:cover;display:block;" alt="">';
        } else if (!artUrl && artBox.getAttribute("data-art")) {
          artBox.removeAttribute("data-art");
          artBox.innerHTML = "";
        }
      }
      var litCount = dur > 0 ? Math.round((pos / dur) * 20) : (liveState.isPlaying ? 9 : 0);
      setSegmentsLit("w-np-seg-" + id, 20, litCount);

    } else if (w.type === "mediaHub") {
      var mhSrc = mediaHubSourceMap[id] || "auto";
      var effMode = mhSrc;
      if (mhSrc === "auto") {
        if (liveState.nowPlayingApp === "YouTube" || (!liveState.spotifyPlaying && liveState.youtubeActive)) effMode = "youtube";
        else effMode = "spotify";
      }
      var mhTitle = liveState.nowPlayingTitle || tr("noPlay");
      var mhSub = liveState.nowPlayingArtist || "Spotify · YouTube";
      if (effMode === "youtube" && liveState.youtubeActive) {
        mhTitle = liveState.youtubeTitle || mhTitle;
        mhSub = "YouTube · " + (liveState.youtubeBrowser || "Browser");
      }
      setText("w-mh-badge-" + id, effMode === "youtube" ? "YOUTUBE STUDIO · EN VIVO" : "SPOTIFY STUDIO · EN VIVO");
      setText("w-mh-title-" + id, mhTitle);
      setText("w-mh-sub-" + id, mhSub);
      var mPos = liveState.trackPosition || 0, mDur = liveState.trackDuration || 0;
      setText("w-mh-time-" + id, (effMode === "spotify" && mDur > 0) ? (formatMMSS(mPos) + " / " + formatMMSS(mDur)) : (liveState.isPlaying ? "LIVE" : "PAUSE"));
      var mhArt = document.getElementById("w-mh-art-" + id);
      if (mhArt) {
        var mArtUrl = (effMode === "spotify") ? (liveState.nowPlayingArtworkURL || "") : "";
        if (mArtUrl.length > 5 && mhArt.getAttribute("data-art") !== mArtUrl) {
          mhArt.setAttribute("data-art", mArtUrl);
          mhArt.innerHTML = '<img src="' + escapeAttr(mArtUrl) + '" style="width:100%;height:100%;object-fit:cover;display:block;" alt="">';
        } else if (!mArtUrl) {
          mhArt.removeAttribute("data-art");
          mhArt.innerHTML = '<div style="width:100%;height:100%;display:-webkit-flex;display:flex;-webkit-align-items:center;align-items:center;-webkit-justify-content:center;justify-content:center;color:' + (effMode === "youtube" ? "#FF3B1F" : "#1ED760") + ';">' + renderSVG(effMode === "youtube" ? "video" : "music") + '</div>';
        }
      }
      var mhLit = (effMode === "spotify" && mDur > 0) ? Math.round((mPos / mDur) * 24) : (liveState.isPlaying ? 12 : 0);
      setSegmentsLit("w-mh-seg-" + id, 24, mhLit);

      var exEl = document.getElementById("w-mh-extras-" + id);
      if (exEl) {
        var exKey = effMode + ":" + (!!liveState.spotifyShuffle) + ":" + (!!liveState.spotifyRepeat) + ":" + (liveState.spotifyVolume || 80) + ":" + ytSpeedCycle;
        if (exEl.getAttribute("data-key") !== exKey) {
          exEl.setAttribute("data-key", exKey);
          if (effMode === "youtube") {
            exEl.innerHTML = ''
              + '<span class="mini-btn" onclick="sendMediaHub(\'' + id + '\', \'ytCaptions\', 0)" style="flex:1; text-align:center;">CC SUBS</span>'
              + '<span class="mini-btn" onclick="sendMediaHub(\'' + id + '\', \'ytTheater\', 0)" style="flex:1; text-align:center;">TEATRO</span>'
              + '<span class="mini-btn" onclick="sendMediaHub(\'' + id + '\', \'ytFullscreen\', 0)" style="flex:1; text-align:center;">FULL</span>'
              + '<span class="mini-btn" onclick="cycleYTSpeed(\'' + id + '\')" style="flex:1; text-align:center;">' + ytSpeedCycle + '&times; VEL</span>'
              + '<span class="mini-btn" onclick="sendMediaHub(\'' + id + '\', \'openYouTube\', 0)" style="flex:1.1; text-align:center; border-color:#FF3B1F; color:#FF3B1F;">YOUTUBE &#8599;</span>';
          } else {
            var shOn = !!liveState.spotifyShuffle;
            var rpOn = !!liveState.spotifyRepeat;
            var sVol = (typeof liveState.spotifyVolume === "number") ? liveState.spotifyVolume : 80;
            exEl.innerHTML = ''
              + '<span class="mini-btn" onclick="sendMediaHub(\'' + id + '\', \'toggleShuffle\', 0)" style="flex:1; text-align:center;' + (shOn ? ' background:#1ED760; color:#0A0A0A; border-color:#1ED760;' : '') + '">SHUFFLE</span>'
              + '<span class="mini-btn" onclick="sendMediaHub(\'' + id + '\', \'toggleRepeat\', 0)" style="flex:1; text-align:center;' + (rpOn ? ' background:#1ED760; color:#0A0A0A; border-color:#1ED760;' : '') + '">REPEAT</span>'
              + '<span class="mini-btn" onclick="sendMediaHub(\'' + id + '\', \'spotifyVolDelta\', -10)" style="flex:0.8; text-align:center;">VOL &minus;</span>'
              + '<span class="mini-btn" onclick="sendMediaHub(\'' + id + '\', \'spotifyVolDelta\', 10)" style="flex:1; text-align:center;">VOL+ ' + sVol + '%</span>'
              + '<span class="mini-btn" onclick="sendMediaHub(\'' + id + '\', \'openSpotify\', 0)" style="flex:1.1; text-align:center; border-color:#1ED760; color:#1ED760;">SPOTIFY &#8599;</span>';
          }
        }
      }

    } else if (w.type === "levelMeter") {
      var peak = isMicMuted ? 0 : (liveState.micPeakLevel || 0);
      var litVU = Math.round((peak / 100) * 16);
      for (var v = 0; v < 16; v++) {
        var vs = document.getElementById("w-vu-seg-" + id + "-" + v);
        if (vs) {
          if (v >= litVU) vs.className = "";
          else if (v < 10) vs.className = "on-g";
          else if (v < 13) vs.className = "on-y";
          else vs.className = "on-r";
        }
      }
      setText("w-vu-val-" + id, isMicMuted ? "MUTE" : (peak + "%"));
      setText("w-vu-state-" + id, isMicMuted ? "MICRO SILENCIADO" : "ENTRADA EN VIVO");

    } else if (w.type === "volume") {
      var vol = (typeof liveState.outputVolume === "number") ? liveState.outputVolume : 50;
      var muted = !!liveState.outputMuted;
      var isTall = (viewportLayoutMode !== "phone-portrait") && ((item.rowSpan || 1) > (item.colSpan || 1));
      var segTotal = isTall ? 12 : 14;
      setText("w-vol-dev-" + id, (liveState.currentAudioDevice || "VOLUMEN").substring(0, 16));
      setText("w-vol-num-" + id, muted ? "--" : ("" + vol));
      setSegmentsLit("w-vol-seg-" + id, segTotal, muted ? 0 : Math.round((vol / 100) * segTotal));
      var mBtn = document.getElementById("w-vol-mute-" + id);
      if (mBtn) mBtn.textContent = muted ? "ACTIVAR" : "MUTE";

    } else if (w.type === "micLevel") {
      var mVol = (typeof liveState.inputVolume === "number") ? liveState.inputVolume : 75;
      setText("w-mic-pct-" + id, isMicMuted ? "OFF" : (mVol + "%"));
      var mRing = document.getElementById("w-mic-ring-" + id);
      if (mRing) mRing.className = isMicMuted ? "mic-ring" : "mic-ring live";
      setText("w-mic-badge-" + id, isMicMuted ? "SILENCIADO" : "ABIERTO");
      var wCard = document.getElementById("wcard-" + id);
      if (wCard) {
        wCard.className = isMicMuted ? "pad-card widget-card wtype-micLevel" : "pad-card widget-card wtype-micLevel mic-live-card";
      }
      setSegmentsLit("w-mic-seg-" + id, 10, isMicMuted ? 0 : Math.round((mVol / 100) * 10));

    } else if (w.type === "timer") {
      var t = timersState[id];
      if (t) {
        setText("w-tmr-disp-" + id, formatMMSS(t.remaining));
        setText("w-tmr-status-" + id, t.running ? "ACTIVO" : (t.remaining === 0 ? "¡FIN!" : "PAUSA"));
        setText("w-tmr-btn-" + id, t.running ? "PAUSA" : "INICIAR");
      }

    } else if (w.type === "pomodoro") {
      var p = pomoState[id];
      if (p) {
        setText("w-pomo-disp-" + id, formatMMSS(p.remaining));
        setText("w-pomo-mode-" + id, p.mode === "FOCUS" ? "POMODORO · FOCO" : "DESCANSO");
        setText("w-pomo-cnt-" + id, "x" + p.count);
        setText("w-pomo-btn-" + id, p.running ? "PAUSA" : "INICIAR");
      }

    } else if (w.type === "worldClock") {
      var listEl = document.getElementById("w-wc-list-" + id);
      if (listEl && w.worldClocks) {
        var wcParts = [];
        for (var wk = 0; wk < w.worldClocks.length; wk++) {
          wcParts.push(w.worldClocks[wk].label + "=" + formatTimeForZone(now, w.worldClocks[wk].timeZoneId));
        }
        var wcSig = wcParts.join("|");
        if (listEl.getAttribute("data-sig") !== wcSig) {
          listEl.setAttribute("data-sig", wcSig);
          var wcHTML = "";
          for (var k = 0; k < w.worldClocks.length; k++) {
            var entry = w.worldClocks[k];
            wcHTML += '<div class="stat-row"><span style="opacity:0.7;">' + escapeHTML(entry.label) + '</span><span style="font-family:var(--f-dot); font-weight:800; font-size:17px;">' + formatTimeForZone(now, entry.timeZoneId) + '</span></div>';
          }
          listEl.innerHTML = wcHTML;
        }
      }

    } else if (w.type === "photoSlideshow") {
      var pCount = liveState.photoCount || 0;
      var imgEl = document.getElementById("w-photo-img-" + id);
      var emptyEl = document.getElementById("w-photo-empty-" + id);
      var capEl = document.getElementById("w-photo-cap-" + id);
      if (pCount > 0 && imgEl) {
        if (emptyEl) emptyEl.style.display = "none";
        imgEl.style.display = "block";
        var intervalMs = Math.max(4, w.slideshowIntervalSec || 10) * 1000;
        if (now.getTime() - lastSlideTick > intervalMs) {
          lastSlideTick = now.getTime();
          slideIndex = (slideIndex + 1) % pCount;
          imgEl.src = "/api/photo?i=" + slideIndex + "&token=" + encodeURIComponent(authToken) + "&t=" + Math.floor(lastSlideTick / 1000);
        }
        if (capEl) capEl.textContent = "FOTO " + ((slideIndex % pCount) + 1) + "/" + pCount;
      }

    } else if (w.type === "systemStats") {
      var cpu = liveState.cpuUsage || 0, ram = liveState.memoryUsage || 0;
      var rx = liveState.netRxKBps || 0, tx = liveState.netTxKBps || 0;
      var bat = (typeof liveState.macBatteryPercent === "number") ? liveState.macBatteryPercent : 100;
      setText("w-sys-bat-" + id, (liveState.macBatteryCharging ? "⚡ " : "BAT ") + bat + "%");
      setText("w-sys-cpu-" + id, cpu + "%");
      setText("w-sys-ram-" + id, ram + "%");
      setSegmentsLit("w-cpu-seg-" + id, 10, Math.round(cpu / 10));
      setSegmentsLit("w-ram-seg-" + id, 10, Math.round(ram / 10));
      setText("w-sys-net-" + id, "↓" + rx + " ↑" + tx + " KB/s");
      var accs = liveState.accessories || [];
      if (accs.length > 0) {
        var parts = [];
        for (var a = 0; a < accs.length; a++) parts.push(accs[a].name + " " + accs[a].percent + "%");
        setText("w-sys-acc-" + id, parts.join(" · "));
      } else {
        setText("w-sys-acc-" + id, "APP · " + (liveState.frontmostApp || "macOS"));
      }

    } else if (w.type === "clipboardHistory") {
      var cList = document.getElementById("w-clip-list-" + id);
      setText("w-clip-mode-" + id, clipPlainMode ? "TEXTO LIMPIO" : "ORIGINAL");
      if (cList) {
        var clips = liveState.clipboardItems || [];
        var sig = clips.length + ":" + (clips[0] ? clips[0].id : "");
        if (cList.getAttribute("data-sig") !== sig) {
          cList.setAttribute("data-sig", sig);
          if (clips.length === 0) {
            cList.innerHTML = '<div style="font-size:11px; opacity:0.58; margin:auto 0; text-align:center;">Copia cualquier texto o enlace en tu Mac y aparecerá aquí al instante para pegarlo con un toque.</div>';
          } else {
            var ch = "";
            for (var ci = 0; ci < clips.length; ci++) {
              var cl = clips[ci];
              ch += '<div class="clip-row" onclick="pasteClipItem(\'' + escapeAttr(cl.id) + '\', this)">'
                  + '  <span class="clip-txt">' + escapeHTML(cl.preview) + '</span>'
                  + '  <span style="opacity:0.48; font-size:9px;">' + escapeHTML(cl.timeLabel) + '</span>'
                  + '</div>';
            }
            cList.innerHTML = ch;
          }
        }
      }

    } else if (w.type === "remoteTrackpad") {
      var tpPerm = document.getElementById("w-tp-perm-" + id);
      if (tpPerm) {
        tpPerm.style.display = (liveState.accessibilityTrusted === false) ? "block" : "none";
      }

    } else if (w.type === "screenMirror") {
      setText("w-mir-mon-" + id, "MONITOR " + (mirrorDisplayIdx + 1) + "/" + Math.max(1, liveState.displayCount || 1) + " ↻");
      setText("w-mir-mode-" + id, mirrorModeLabel());
      var permEl = document.getElementById("w-mir-perm-" + id);
      if (permEl) permEl.style.display = (liveState.screenCaptureAuthorized === false || mirrorPausedUntilManual) ? "block" : "none";
      if (!mirrorInFlight && !mirrorPumpTimer && !mirrorPausedUntilManual && liveState.screenCaptureAuthorized !== false) {
        pumpNextMirrorFrame(false);
      }

    } else if (w.type === "qbittorrent") {
      var qbOnline = !!liveState.qbitOnline;
      var turtle = !!liveState.qbitAltSpeedEnabled;
      setText("w-qb-title-" + id, qbOnline ? (turtle ? "QBIT · TORTUGA ON" : "QBITTORRENT · " + (liveState.qbitActiveCount || 0) + " ACT") : "QBITTORRENT (WEBUI OFF)");
      setText("w-qb-spd-" + id, "↓" + formatSpeedHuman(liveState.qbitDlSpeedKBps) + " ↑" + formatSpeedHuman(liveState.qbitUpSpeedKBps));
      var qbList = document.getElementById("w-qb-list-" + id);
      if (qbList) {
        var tors = liveState.qbitTorrents || [];
        var qbSigParts = [qbOnline ? "1" : "0", liveState.qbitAuthRequired ? "1" : "0", liveState.qbitInstalled === false ? "0" : "1", liveState.qbitWebUIDisabledInIni ? "1" : "0"];
        for (var qsi = 0; qsi < tors.length; qsi++) {
          qbSigParts.push(tors[qsi].hash + ":" + tors[qsi].progressPct + ":" + (tors[qsi].isPaused ? "P" : "R") + ":" + tors[qsi].etaLabel);
        }
        var qbSig = qbSigParts.join("|");
        if (qbList.getAttribute("data-sig") !== qbSig) {
          qbList.setAttribute("data-sig", qbSig);
          if (liveState.qbitAuthRequired) {
            qbList.innerHTML = '<div style="padding:10px; border-radius:8px; border:1px solid rgba(255,176,0,0.45); background:rgba(255,176,0,0.1); font-size:11px;">Tu WebUI de qBittorrent (:8080) pide contraseña. Introdúcela en <b>Tacto Studio &rarr; 04 · CONEXIÓN Y AJUSTES</b> o toca abajo para acceso local directo:<br><br><span class="mini-btn" onclick="enableQBitRemote()" style="background:#3DDC84; color:#0A0A0A; border-color:#3DDC84;">&#9889; CONFIGURAR ACCESO LOCAL</span></div>';
          } else if (!qbOnline) {
            if (liveState.qbitInstalled === false) {
              qbList.innerHTML = '<div style="margin:auto 0; text-align:center; padding:10px; font-size:11px; opacity:0.75;">qBittorrent no está instalado en este Mac.<br><span style="opacity:0.8;">Puedes ocultar esta pestaña con &#128065; en Tacto Studio si no lo utilizas.</span></div>';
            } else if (liveState.qbitWebUIDisabledInIni) {
              qbList.innerHTML = '<div style="margin:auto 0; text-align:center; padding:8px;">'
                + '<div style="font-size:11px; opacity:0.78; margin-bottom:10px;">qBittorrent trae su Interfaz Web desactivada por defecto tras instalarlo.</div>'
                + '<span class="mini-btn" onclick="enableQBitRemote()" style="background:#3DDC84; color:#0A0A0A; border-color:#3DDC84; padding:7px 12px;">&#9889; ACTIVAR WEBUI (:8080) EN 1 CLIC</span>'
                + '</div>';
            } else {
              qbList.innerHTML = '<div style="margin:auto 0; text-align:center; padding:8px;">'
                + '<div style="font-size:11px; opacity:0.78; margin-bottom:10px;">qBittorrent está cerrado actualmente en el Mac.</div>'
                + '<span class="mini-btn" onclick="sendCommand({kind:\'qbitAction\', cmd:\'openWebUI\'})" style="background:#EDEBE4; color:#0A0A0A; border-color:#EDEBE4; padding:7px 12px;">&#128640; ABRIR QBITTORRENT</span> '
                + '<span class="mini-btn" onclick="enableQBitRemote()" style="padding:7px 10px;">&#9889; RECONFIGURAR WEBUI</span>'
                + '</div>';
            }
          } else if (tors.length === 0) {
            qbList.innerHTML = '<div style="font-size:11px; opacity:0.62; margin:auto 0; text-align:center;">Sin torrents en cola · Toca + MAGNET para añadir una descarga.</div>';
          } else {
            var qh = "";
            for (var qi = 0; qi < tors.length; qi++) {
              var tr = tors[qi];
              var barCol = tr.isPaused ? "#8C8A84" : (tr.progressPct >= 100 ? "#2EE6D6" : "#3DDC84");
              qh += '<div class="qb-row">'
                  + '  <div class="qb-top">'
                  + '    <span class="qb-name">' + escapeHTML(tr.name) + '</span>'
                  + '    <span style="opacity:0.75; margin-right:6px;">' + tr.progressPct + '% · ' + escapeHTML(tr.etaLabel) + '</span>'
                  + '    <span class="mini-btn" style="padding:2px 7px;" onclick="toggleSingleTorrent(\'' + escapeAttr(tr.hash) + '\', ' + (tr.isPaused ? 'true' : 'false') + ')">' + (tr.isPaused ? '&#9654;' : '&#10074;&#10074;') + '</span>'
                  + '  </div>'
                  + '  <div class="qb-bar-bg"><div class="qb-bar-fill" style="width:' + tr.progressPct + '%; background:' + barCol + ';"></div></div>'
                  + '</div>';
            }
            qbList.innerHTML = qh;
          }
        }
      }

    } else if (w.type === "plexNowPlaying") {
      var pxOn = !!liveState.plexOnline;
      var scanTxt = liveState.plexScanning ? " · ESCANEANDO..." : (" · " + (liveState.plexLibraryCount || 0) + " BIBLIOTECAS");
      setText("w-px-status-" + id, pxOn ? ("PLEX SERVER" + scanTxt) : "PLEX SERVER (:32400)");
      var pxList = document.getElementById("w-px-list-" + id);
      if (pxList) {
        var sess = liveState.plexSessions || [];
        var pxSigParts = [pxOn ? "1" : "0"];
        for (var psi = 0; psi < sess.length; psi++) pxSigParts.push(sess[psi].id + ":" + sess[psi].progressPct + ":" + sess[psi].state);
        var pxSig = pxSigParts.join("|");
        if (pxList.getAttribute("data-sig") !== pxSig) {
          pxList.setAttribute("data-sig", pxSig);
          if (!pxOn) {
            pxList.innerHTML = '<div style="font-size:11px; opacity:0.62; margin:auto 0; text-align:center;">Conectando con Plex Media Server (:32400)...</div>';
          } else if (sess.length === 0) {
            pxList.innerHTML = '<div style="margin:auto 0; text-align:center;">'
              + '<div style="font-size:12px; opacity:0.75; margin-bottom:10px;">Servidor Plex en línea · Sin reproducciones activas ahora mismo</div>'
              + '<span class="mini-btn" onclick="triggerPlexQuick(\'openPlexApp\')" style="margin-right:8px;">ABRIR PLEX</span>'
              + '<span class="mini-btn" onclick="triggerPlexQuick(\'cinemaMode\')" style="border-color:#FFB000; color:#FFB000;">&#127871; MODO CINE</span>'
              + '</div>';
          } else {
            var ph = "";
            for (var pi = 0; pi < sess.length; pi++) {
              var ps = sess[pi];
              ph += '<div class="plex-card">'
                  + '  <div class="qb-top"><span class="qb-name">&#127871; ' + escapeHTML(ps.title) + '</span><span style="color:#FFB000;">' + escapeHTML(ps.qualityLabel) + '</span></div>'
                  + '  <div style="font-size:10px; opacity:0.72; margin-top:2px;">' + escapeHTML(ps.subtitle) + ' · ' + ps.progressPct + '%</div>'
                  + '  <div class="qb-bar-bg"><div class="qb-bar-fill" style="width:' + ps.progressPct + '%; background:#FFB000;"></div></div>'
                  + '</div>';
            }
            pxList.innerHTML = ph;
          }
        }
      }

    } else if (w.type === "storageDisks") {
      var disks = liveState.mountedDisks || [];
      setText("w-dsk-cnt-" + id, disks.length + " UNIDAD(ES)");
      var dBox = document.getElementById("w-dsk-list-" + id);
      if (dBox) {
        var dSigParts = [];
        for (var dsi = 0; dsi < disks.length; dsi++) {
          dSigParts.push(disks[dsi].path + ":" + disks[dsi].freeLabel + ":" + disks[dsi].usedPct);
        }
        var dSig = dSigParts.join("|");
        if (dBox.getAttribute("data-sig") !== dSig) {
          dBox.setAttribute("data-sig", dSig);
          var dh = "";
          for (var di = 0; di < disks.length; di++) {
            var dk = disks[di];
            var dCol = dk.usedPct >= 90 ? "#FF3B1F" : (dk.usedPct >= 75 ? "#FFB000" : "#3DDC84");
            dh += '<div class="qb-row">'
                + '  <div class="qb-top">'
                + '    <span class="qb-name">&#128190; ' + escapeHTML(dk.name) + '</span>'
                + '    <span style="margin-right:6px;">' + escapeHTML(dk.freeLabel) + ' libres / ' + escapeHTML(dk.totalLabel) + '</span>'
                + (dk.ejectable ? ('<span class="mini-btn" style="padding:2px 6px;" onclick="ejectRemoteDisk(\'' + escapeAttr(dk.path) + '\')">&#9167;</span>') : '')
                + '  </div>'
                + '  <div class="qb-bar-bg"><div class="qb-bar-fill" style="width:' + dk.usedPct + '%; background:' + dCol + ';"></div></div>'
                + '</div>';
          }
          dBox.innerHTML = dh || '<div style="font-size:11px; opacity:0.6; margin:auto 0; text-align:center;">Leyendo discos...</div>';
        }
      }

    } else if (w.type === "monitorDimmer") {
      var bPct = (typeof liveState.monitorSoftwareBrightness === "number") ? liveState.monitorSoftwareBrightness : 100;
      var m2Off = !!liveState.secondMonitorBlackout;
      var sRem = liveState.sleepTimerRemainingSec || 0;
      setText("w-dim-pct-" + id, bPct + "%");
      setSegmentsLit("w-dim-seg-" + id, 12, Math.round((bPct / 100) * 12));
      var m2Btn = document.getElementById("w-dim-m2-" + id);
      if (m2Btn) {
        m2Btn.textContent = m2Off ? "MON 2: OSCURO ●" : "OSCURECER MON 2";
        m2Btn.style.borderColor = m2Off ? "#3DDC84" : "";
        m2Btn.style.color = m2Off ? "#3DDC84" : "";
      }
      setText("w-dim-slp-" + id, sRem > 0 ? ("SLEEP " + Math.ceil(sRem / 60) + "M") : "SLEEP CINE");

    } else if (w.type === "dropAndSearch") {
      var spBox = document.getElementById("w-sp-list-" + id);
      if (spBox && !spBox.getAttribute("data-init")) {
        spBox.setAttribute("data-init", "1");
        renderSpotlightList(id);
      }

    } else if (w.type === "obsStudio") {
      var obsConn = !!liveState.obsConnected;
      setText("w-obs-hdr-" + id, obsConn ? ("OBS · " + (liveState.obsCurrentScene || "ESTUDIO")) : "OBS STUDIO (:4455)");
      var obsLiveEl = document.getElementById("w-obs-live-" + id);
      if (obsLiveEl) {
        if (liveState.obsStreaming) { obsLiveEl.textContent = "● LIVE " + (liveState.obsStreamTimecode || ""); obsLiveEl.style.color = "#FF3B1F"; }
        else if (liveState.obsRecording) { obsLiveEl.textContent = "● REC " + (liveState.obsRecordTimecode || ""); obsLiveEl.style.color = "#FF3B1F"; }
        else { obsLiveEl.textContent = obsConn ? "EN LÍNEA" : "DESCONECTADO"; obsLiveEl.style.color = obsConn ? "#3DDC84" : "#8C8A84"; }
      }
      var obsBody = document.getElementById("w-obs-body-" + id);
      if (obsBody) {
        if (!obsConn) {
          obsBody.innerHTML = '<div style="margin:auto 0; text-align:center; padding:8px;">'
            + '<div style="font-size:11px; opacity:0.78; margin-bottom:10px;">'
            + (liveState.obsInstalled === false ? 'OBS Studio no está instalado en /Applications.' : (liveState.obsAuthFailed ? 'OBS pide contraseña WebSocket. Pulsa abajo para vincularlo automáticamente:' : 'Abre OBS Studio o activa su servidor WebSocket (:4455) en 1 clic:'))
            + '</div>'
            + '<span class="mini-btn" onclick="sendOBSOp(\'openOBS\',\'\',0,true)" style="margin-right:6px;">ABRIR OBS</span>'
            + '<span class="mini-btn" onclick="sendOBSOp(\'autoEnableWS\',\'\',0,true)" style="background:#3DDC84; color:#0A0A0A; border-color:#3DDC84;">&#9889; ACTIVAR WEBSOCKET</span>'
            + '</div>';
        } else {
          var scenes = liveState.obsScenes || [];
          var sources = liveState.obsSources || [];
          var prevUrl = liveState.obsPreviewDataURL || "";
          var obsSig = (liveState.obsCurrentScene || "") + "|" + (!!liveState.obsStreaming) + "|" + (!!liveState.obsRecording) + "|" + (!!liveState.obsVirtualCam) + "|" + scenes.join(",") + "|" + sources.length + "|" + (prevUrl.length);
          if (obsBody.getAttribute("data-sig") !== obsSig) {
            obsBody.setAttribute("data-sig", obsSig);
            var oh = "";
            if (prevUrl.length > 30) {
              oh += '<div style="position:relative; height:84px; border-radius:10px; overflow:hidden; margin-bottom:6px; background:#050505; border:1px solid rgba(255,255,255,0.14);">'
                  + '  <img id="w-obs-prev-' + id + '" src="' + prevUrl + '" style="width:100%; height:100%; object-fit:cover; display:block;" alt="">'
                  + '  <span style="position:absolute; left:6px; bottom:5px; padding:2px 6px; border-radius:6px; background:rgba(0,0,0,0.68); color:#fff; font-size:8.5px; font-family:var(--f-mono);">VISTA PREVIA · ' + escapeHTML(liveState.obsCurrentScene || "PROGRAMA") + '</span>'
                  + '</div>';
            }
            oh += '<div style="display:-webkit-flex; display:flex; gap:4px; margin-bottom:6px;">'
                + '  <span class="mini-btn" onclick="sendOBSOp(\'toggleStream\',\'\',0,true)" style="flex:1; text-align:center;' + (liveState.obsStreaming ? ' background:#FF3B1F; color:#fff; border-color:#FF3B1F;' : '') + '">' + (liveState.obsStreaming ? '&#9632; FIN LIVE' : '&#9679; DIRECTO') + '</span>'
                + '  <span class="mini-btn" onclick="sendOBSOp(\'toggleRecord\',\'\',0,true)" style="flex:1; text-align:center;' + (liveState.obsRecording ? ' background:#FF3B1F; color:#fff; border-color:#FF3B1F;' : '') + '">' + (liveState.obsRecording ? '&#9632; FIN REC' : '&#9210; GRABAR') + '</span>'
                + '  <span class="mini-btn" onclick="sendOBSOp(\'saveReplay\',\'\',0,true)" style="flex:0.8; text-align:center;">REPLAY</span>'
                + '  <span class="mini-btn" onclick="sendOBSOp(\'toggleVirtualCam\',\'\',0,true)" style="flex:0.8; text-align:center;' + (liveState.obsVirtualCam ? ' border-color:#3DDC84; color:#3DDC84;' : '') + '">VCAM</span>'
                + '</div>';
            if (scenes.length > 0) {
              oh += '<div style="display:-webkit-flex; display:flex; -webkit-flex-wrap:wrap; flex-wrap:wrap; gap:4px; margin-bottom:6px;">';
              for (var sci = 0; sci < scenes.length; sci++) {
                var scName = scenes[sci];
                var isCurSc = (scName === liveState.obsCurrentScene);
                oh += '<span class="mini-btn" onclick="sendOBSOp(\'setScene\',\'' + escapeAttr(scName) + '\',0,true)" style="' + (isCurSc ? 'background:#0A84FF; color:#fff; border-color:#0A84FF;' : '') + '">' + escapeHTML(scName) + '</span>';
              }
              oh += '</div>';
            }
            for (var sri = 0; sri < Math.min(sources.length, 6); sri++) {
              var srcItem = sources[sri];
              oh += '<div class="qb-row" style="display:-webkit-flex; display:flex; -webkit-justify-content:space-between; justify-content:space-between; -webkit-align-items:center; align-items:center; padding:5px 8px;" onclick="sendOBSOp(\'setSourceEnabled\',\'\',' + srcItem.itemId + ',' + (srcItem.enabled ? 'false' : 'true') + ')">'
                  + '  <span style="font-size:10.5px; font-weight:600;">' + escapeHTML(srcItem.name) + '</span>'
                  + '  <span style="font-size:9.5px; color:' + (srcItem.enabled ? '#3DDC84' : '#8C8A84') + ';">' + (srcItem.enabled ? '&#128065; VISIBLE' : 'OCULTA') + '</span>'
                  + '</div>';
            }
            obsBody.innerHTML = oh;
          } else if (prevUrl.length > 30) {
            var pImg = document.getElementById("w-obs-prev-" + id);
            if (pImg && pImg.src !== prevUrl) pImg.src = prevUrl;
          }
        }
      }

    } else if (w.type === "homeAssistant") {
      var haOn = !!liveState.haOnline;
      var ents = liveState.haEntities || [];
      setText("w-ha-stat-" + id, haOn ? (ents.length + " DISPOSITIVOS") : "CONFIGURAR EN STUDIO");
      var haBox = document.getElementById("w-ha-list-" + id);
      if (haBox) {
        var haSigParts = [haOn ? "1" : "0"];
        for (var hsi = 0; hsi < Math.min(ents.length, 10); hsi++) {
          haSigParts.push(ents[hsi].entityId + ":" + (ents[hsi].isOn ? "1" : "0") + ":" + (ents[hsi].brightnessPct || 0));
        }
        var haSig = haSigParts.join("|");
        if (haBox.getAttribute("data-sig") !== haSig) {
          haBox.setAttribute("data-sig", haSig);
          if (!haOn) {
            haBox.innerHTML = '<div style="margin:auto 0; text-align:center; padding:10px; font-size:11px; opacity:0.75;">Introduce la URL de tu <b>Home Assistant</b> (ej. <i>http://homeassistant.local:8123</i>) y tu Token en <b>Tacto Studio &rarr; 04 · CONEXIÓN Y AJUSTES</b> para controlar luces, brillo y enchufes desde aquí.</div>';
          } else {
            var hh = "";
            for (var hei = 0; hei < Math.min(ents.length, 10); hei++) {
              var e = ents[hei];
              var briTxt = (typeof e.brightnessPct === "number" && e.isOn) ? (" · " + e.brightnessPct + "%") : "";
              hh += '<div class="qb-row" style="padding:6px 9px;">'
                  + '  <div class="qb-top" onclick="sendHAOp(\'' + escapeAttr(e.entityId) + '\', \'toggle\', null)" style="cursor:pointer;">'
                  + '    <span class="qb-name">' + (e.domain === "light" ? "&#128161; " : (e.domain === "scene" ? "&#10024; " : "&#128268; ")) + escapeHTML(e.name) + briTxt + '</span>'
                  + '    <span class="mini-btn" style="padding:2px 8px;' + (e.isOn ? ' background:#FFB000; color:#0A0A0A; border-color:#FFB000;' : '') + '">' + (e.isOn ? 'ON' : 'OFF') + '</span>'
                  + '  </div>';
              if (e.domain === "light" && e.isOn) {
                var curBri = (typeof e.brightnessPct === "number") ? e.brightnessPct : 100;
                hh += '<div style="display:-webkit-flex; display:flex; gap:4px; margin-top:5px;">';
                var steps = [25, 50, 75, 100];
                for (var bi = 0; bi < steps.length; bi++) {
                  var stVal = steps[bi];
                  hh += '<span class="mini-btn" onclick="sendHAOp(\'' + escapeAttr(e.entityId) + '\', \'turnOn\', ' + stVal + ')" style="flex:1; text-align:center; padding:2px 0; font-size:8.5px;' + (Math.abs(curBri - stVal) <= 13 ? ' border-color:#FFB000; color:#FFB000;' : '') + '">' + stVal + '%</span>';
                }
                hh += '</div>';
              }
              hh += '</div>';
            }
            haBox.innerHTML = hh || '<div style="font-size:11px; opacity:0.65; margin:auto 0; text-align:center;">Conectado a Home Assistant · Sin entidades visibles.</div>';
          }
        }
      }

    } else if (w.type === "calendarAgenda") {
      var calBox = document.getElementById("w-cal-list-" + id);
      if (calBox) {
        var cevs = liveState.calendarEvents || [];
        var calSig = (liveState.calendarAuthState || "") + "|" + cevs.length + ":" + (cevs[0] ? (cevs[0].id + ":" + cevs[0].relativeLabel) : "");
        if (calBox.getAttribute("data-sig") !== calSig) {
          calBox.setAttribute("data-sig", calSig);
          if (liveState.calendarAuthState !== "authorized") {
            calBox.innerHTML = '<div style="margin:auto 0; text-align:center; padding:10px;">'
              + '<div style="font-size:11px; opacity:0.78; margin-bottom:10px;">Concede permiso a Calendario en macOS para ver tus próximas citas y entrar a reuniones con un toque.</div>'
              + '<span class="mini-btn" onclick="sendAgendaOp(\'requestCalPerm\',\'\',\'\')" style="background:#0A84FF; color:#fff; border-color:#0A84FF; padding:7px 12px;">CONECTAR CALENDARIO</span>'
              + '</div>';
          } else if (cevs.length === 0) {
            calBox.innerHTML = '<div style="margin:auto 0; text-align:center; font-size:11.5px; opacity:0.68;">Agenda despejada · Sin citas en las próximas 72 horas.</div>';
          } else {
            var ch2 = "";
            for (var ci2 = 0; ci2 < cevs.length; ci2++) {
              var ev = cevs[ci2];
              ch2 += '<div class="qb-row" style="border-left:3px solid ' + escapeAttr(ev.colorHex || "#0A84FF") + ';">'
                   + '  <div class="qb-top"><span class="qb-name">' + escapeHTML(ev.title) + '</span><span style="font-size:9.5px; color:#0A84FF;">' + escapeHTML(ev.relativeLabel) + '</span></div>'
                   + '  <div style="display:-webkit-flex; display:flex; -webkit-justify-content:space-between; justify-content:space-between; -webkit-align-items:center; align-items:center; margin-top:3px;">'
                   + '    <span style="font-size:10px; opacity:0.72;">' + escapeHTML(ev.timeLabel) + '</span>'
                   + (ev.meetingURL ? ('<span class="mini-btn" style="padding:2px 8px; background:#0A84FF; color:#fff; border-color:#0A84FF;" onclick="sendAgendaOp(\'openMeetingURL\',\'\',\'' + escapeAttr(ev.meetingURL) + '\')">ENTRAR &#8599;</span>') : '')
                   + '  </div>'
                   + '</div>';
            }
            calBox.innerHTML = ch2;
          }
        }
      }

    } else if (w.type === "macReminders") {
      var remBox = document.getElementById("w-rem-list-" + id);
      var rItems = liveState.reminderItems || [];
      setText("w-rem-cnt-" + id, liveState.remindersAuthState === "authorized" ? (rItems.length + " PEND.") : "PERMISOS");
      if (remBox) {
        var remSigParts = [liveState.remindersAuthState || ""];
        for (var rsi = 0; rsi < rItems.length; rsi++) remSigParts.push(rItems[rsi].id + ":" + rItems[rsi].title);
        var remSig = remSigParts.join("|");
        if (remBox.getAttribute("data-sig") !== remSig) {
          remBox.setAttribute("data-sig", remSig);
          if (liveState.remindersAuthState !== "authorized") {
            remBox.innerHTML = '<div style="margin:auto 0; text-align:center; padding:10px;">'
              + '<div style="font-size:11px; opacity:0.78; margin-bottom:10px;">Concede permiso a Recordatorios en macOS para marcar tareas y añadir nuevas desde tu tablet.</div>'
              + '<span class="mini-btn" onclick="sendAgendaOp(\'requestRemPerm\',\'\',\'\')" style="background:#3DDC84; color:#0A0A0A; border-color:#3DDC84; padding:7px 12px;">CONECTAR RECORDATORIOS</span>'
              + '</div>';
          } else if (rItems.length === 0) {
            remBox.innerHTML = '<div style="margin:auto 0; text-align:center; font-size:11.5px; opacity:0.68;">&#10003; Todo al día · Escribe arriba para añadir un recordatorio rápido.</div>';
          } else {
            var rh = "";
            for (var ri = 0; ri < rItems.length; ri++) {
              var rm = rItems[ri];
              rh += '<div class="qb-row" onclick="sendAgendaOp(\'completeReminder\',\'' + escapeAttr(rm.id) + '\',\'\')" style="cursor:pointer; display:-webkit-flex; display:flex; -webkit-align-items:center; align-items:center; -webkit-justify-content:space-between; justify-content:space-between;">'
                  + '  <span style="font-size:11.5px; font-weight:600; overflow:hidden; text-overflow:ellipsis; white-space:nowrap;">&#9711; ' + escapeHTML(rm.title) + '</span>'
                  + '  <span style="font-size:9px; opacity:0.65; margin-left:6px; white-space:nowrap;">' + escapeHTML(rm.dueLabel || rm.listName) + '</span>'
                  + '</div>';
            }
            remBox.innerHTML = rh;
          }
        }
      }

    } else if (w.type === "audioMixer") {
      var mOutVol = liveState.outputMuted ? 0 : ((typeof liveState.outputVolume === "number") ? liveState.outputVolume : 50);
      var mSpVol = (typeof liveState.spotifyVolume === "number") ? liveState.spotifyVolume : 80;
      var mMuVol = (typeof liveState.musicVolume === "number") ? liveState.musicVolume : 80;
      setText("w-mix-macv-" + id, mOutVol + "%");
      setText("w-mix-spv-" + id, mSpVol + "%");
      setText("w-mix-muv-" + id, mMuVol + "%");
      setSegmentsLit("w-mix-macs-" + id, 14, Math.round((mOutVol / 100) * 14));
      setSegmentsLit("w-mix-sps-" + id, 14, Math.round((mSpVol / 100) * 14));
      setSegmentsLit("w-mix-mus-" + id, 14, Math.round((mMuVol / 100) * 14));

      var devWrap = document.getElementById("w-mix-devs-" + id);
      if (devWrap) {
        var devs = liveState.audioDevices || [];
        var curDev = liveState.currentAudioDevice || "";
        var devSig = curDev + "|" + devs.join(",");
        if (devWrap.getAttribute("data-sig") !== devSig) {
          devWrap.setAttribute("data-sig", devSig);
          var dvh = "";
          for (var dvi = 0; dvi < Math.min(devs.length, 4); dvi++) {
            var dn = devs[dvi];
            var isCurD = (dn === curDev);
            var isAir = (dn.toLowerCase().indexOf("airpods") !== -1 || dn.toLowerCase().indexOf("headphone") !== -1);
            dvh += '<span class="mini-btn" onclick="selectAudioDeviceDirect(\'' + escapeAttr(dn) + '\')" style="font-size:9px; padding:3px 8px;' + (isCurD ? ' background:#0A84FF; color:#fff; border-color:#0A84FF;' : '') + '">' + (isAir ? '&#127911; ' : '&#128266; ') + escapeHTML(dn.substring(0, 16)) + '</span>';
          }
          devWrap.innerHTML = dvh;
        }
      }

    } else if (w.type === "runningApps") {
      var rApps = liveState.runningApps || [];
      setText("w-rapp-cnt-" + id, rApps.length + " APPS");
      var rGrid = document.getElementById("w-rapp-grid-" + id);
      if (rGrid) {
        var rSigParts = [];
        for (var rs = 0; rs < rApps.length; rs++) {
          rSigParts.push(rApps[rs].bundleId + ":" + (rApps[rs].isActive ? "1" : "0"));
        }
        var rSig = rSigParts.join("|");
        if (rGrid.getAttribute("data-sig") !== rSig) {
          rGrid.setAttribute("data-sig", rSig);
          var rHTML = "";
          for (var rai = 0; rai < Math.min(rApps.length, 8); rai++) {
            var ra = rApps[rai];
            var icoSrc = "/api/app-icon?path=" + encodeURIComponent(ra.path || "") + "&token=" + encodeURIComponent(authToken);
            rHTML += '<div class="rapp-tile' + (ra.isActive ? ' active' : '') + '"'
                  + ' ontouchstart="rappTouchStart(\'' + escapeAttr(ra.path || "") + '\',\'' + escapeAttr(ra.bundleId || "") + '\')"'
                  + ' ontouchend="rappTouchEnd()" ontouchcancel="rappTouchEnd()"'
                  + ' onclick="rappTap(\'' + escapeAttr(ra.path || "") + '\',\'' + escapeAttr(ra.bundleId || "") + '\')">'
                  + '  <img src="' + icoSrc + '" alt="">'
                  + '  <div class="rapp-name">' + escapeHTML(ra.name) + '</div>'
                  + '</div>';
          }
          rGrid.innerHTML = rHTML || '<div style="font-size:11px; opacity:0.6; margin:auto;">Leyendo aplicaciones abiertas...</div>';
        }
      }

    } else if (w.type === "midiFaderBank") {
      setText("w-midi-stat-" + id, liveState.midiReady === false ? "COREMIDI OFF" : "● COREMIDI ON");
      var ccs = [1, 7, 11, 74];
      for (var mci = 0; mci < ccs.length; mci++) {
        var ccN = ccs[mci];
        var vCC = (typeof midiCCValues[ccN] === "number") ? midiCCValues[ccN] : 64;
        var fEl = document.getElementById("w-midi-fill-" + id + "-" + ccN);
        if (fEl) fEl.style.height = Math.round((vCC / 127) * 100) + "%";
        setText("w-midi-val-" + id + "-" + ccN, "" + vCC);
      }
    }
  }
}

function formatTimeForZone(dateObj, tz) {
  try {
    if (window.Intl && Intl.DateTimeFormat) {
      return new Intl.DateTimeFormat([], { hour: "2-digit", minute: "2-digit", hour12: false, timeZone: tz }).format(dateObj);
    }
  } catch (e) {}
  return (dateObj.getUTCHours() < 10 ? "0" : "") + dateObj.getUTCHours() + ":" + (dateObj.getUTCMinutes() < 10 ? "0" : "") + dateObj.getUTCMinutes();
}

function setText(id, val) {
  var el = document.getElementById(id);
  if (el && el.textContent !== val) el.textContent = val;
}
function escapeHTML(str) {
  if (!str) return "";
  return String(str).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}
function escapeAttr(str) { return escapeHTML(str).replace(/'/g, "&#39;"); }

var touchStartX = 0, touchStartY = 0, swipeBlocked = false;
document.addEventListener("touchstart", function(e) {
  lastLocalTouchMs = new Date().getTime();
  if (!e.touches || e.touches.length !== 1) { swipeBlocked = true; return; }
  var tgt = e.target;
  var insideDock = false;
  while (tgt && tgt !== document.body) {
    if (tgt.id === "page-dots" || tgt.id === "bottom-dock") { insideDock = true; break; }
    tgt = tgt.parentNode;
  }
  swipeBlocked = !!(insideDock || activeFaderDrag || activeDialDragId || tpTouchState.active);
  touchStartX = e.touches[0].clientX; touchStartY = e.touches[0].clientY;
}, false);
document.addEventListener("touchend", function(e) {
  if (swipeBlocked || activeFaderDrag || activeDialDragId || standbyActive) { swipeBlocked = false; return; }
  if (!e.changedTouches || e.changedTouches.length !== 1) return;
  var dx = e.changedTouches[0].clientX - touchStartX;
  var dy = e.changedTouches[0].clientY - touchStartY;
  if (Math.abs(dx) > 95 && Math.abs(dx) > Math.abs(dy) * 2.2) {
    var page = findPage(currentPageId);
    if (page && page.parentId) { if (dx > 0) goParentPage(); return; }
    var roots = getTopLevelPages(), idx = -1;
    for (var i = 0; i < roots.length; i++) { if (roots[i].id === currentPageId) { idx = i; break; } }
    if (idx !== -1) {
      if (dx < 0 && idx + 1 < roots.length) switchToPage(roots[idx + 1].id, 1);
      else if (dx > 0 && idx - 1 >= 0) switchToPage(roots[idx - 1].id, -1);
    }
  }
}, false);

function tickLocalClocksAndTimersOnly() {
  var page = findPage(currentPageId);
  if (!page) return;
  var now = new Date();
  for (var i = 0; i < page.items.length; i++) {
    var item = page.items[i];
    if (item.kind !== "widget" || !item.widget) continue;
    var w = item.widget, id = item.id;
    if (w.type === "clock") {
      var hrs = now.getHours(), zoneTxt = "LOCAL";
      if (!w.use24Hour) { zoneTxt = hrs >= 12 ? "PM" : "AM"; hrs = hrs % 12; if (hrs === 0) hrs = 12; }
      var hStr = (hrs < 10 ? "0" + hrs : "" + hrs);
      var mStr = (now.getMinutes() < 10 ? "0" + now.getMinutes() : "" + now.getMinutes());
      var sStr = (now.getSeconds() < 10 ? "0" + now.getSeconds() : "" + now.getSeconds());
      if (w.visualStyle === "analog") {
        var anEl = document.getElementById("w-clk-analog-" + id);
        if (anEl) {
          var hDeg = ((now.getHours() % 12) + now.getMinutes() / 60) * 30;
          var mDeg = (now.getMinutes() + now.getSeconds() / 60) * 6;
          var sDeg = now.getSeconds() * 6;
          anEl.innerHTML = '<svg viewBox="0 0 100 100" style="width:100%;height:100%;">'
            + '<circle cx="50" cy="50" r="46" fill="none" stroke="currentColor" stroke-width="2.5" opacity="0.45"/>'
            + '<line x1="50" y1="50" x2="50" y2="24" stroke="currentColor" stroke-width="4" stroke-linecap="round" transform="rotate(' + hDeg + ' 50 50)"/>'
            + '<line x1="50" y1="50" x2="50" y2="14" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" transform="rotate(' + mDeg + ' 50 50)"/>'
            + '<line x1="50" y1="56" x2="50" y2="12" stroke="#FF3B1F" stroke-width="1.6" stroke-linecap="round" transform="rotate(' + sDeg + ' 50 50)"/>'
            + '<circle cx="50" cy="50" r="3.5" fill="#FF3B1F"/></svg>';
        }
      } else {
        var clkEl = document.getElementById("w-clk-time-" + id);
        if (clkEl) clkEl.innerHTML = renderThemedClockMarkup(hStr, mStr, sStr, w.showSeconds);
        setText("w-clk-zone-" + id, activeThemeId() === "telemetria" ? "LOCAL · Z" : zoneTxt);
      }
    } else if (w.type === "timer" && timersState[id]) {
      var t = timersState[id];
      setText("w-tmr-disp-" + id, formatMMSS(t.remaining));
      setText("w-tmr-status-" + id, t.running ? "ACTIVO" : (t.remaining === 0 ? "¡FIN!" : "PAUSA"));
      setText("w-tmr-btn-" + id, t.running ? "PAUSA" : "INICIAR");
    } else if (w.type === "pomodoro" && pomoState[id]) {
      var p = pomoState[id];
      setText("w-pomo-disp-" + id, formatMMSS(p.remaining));
      setText("w-pomo-mode-" + id, p.mode === "FOCUS" ? "POMODORO · FOCO" : "DESCANSO");
      setText("w-pomo-cnt-" + id, "x" + p.count);
      setText("w-pomo-btn-" + id, p.running ? "PAUSA" : "INICIAR");
    } else if (w.type === "worldClock" && now.getSeconds() === 0) {
      updateLiveWidgetsInPlace();
    } else if (w.type === "photoSlideshow" && (liveState.photoCount || 0) > 0) {
      var intervalMs = Math.max(4, w.slideshowIntervalSec || 10) * 1000;
      if (now.getTime() - lastSlideTick > intervalMs) updateLiveWidgetsInPlace();
    }
  }
}

var pollCounter = 0;
setInterval(function() {
  if (document.visibilityState === "hidden") return;
  for (var tid in timersState) {
    if (timersState.hasOwnProperty(tid) && timersState[tid].running && timersState[tid].remaining > 0) {
      timersState[tid].remaining--;
      if (timersState[tid].remaining === 0) { timersState[tid].running = false; playClickBeep(880); }
    }
  }
  for (var pid in pomoState) {
    if (pomoState.hasOwnProperty(pid) && pomoState[pid].running && pomoState[pid].remaining > 0) {
      pomoState[pid].remaining--;
      if (pomoState[pid].remaining === 0) {
        playClickBeep(920);
        if (pomoState[pid].mode === "FOCUS") {
          pomoState[pid].count++;
          pomoState[pid].mode = "BREAK";
          pomoState[pid].remaining = pomoState[pid].breakSec;
        } else {
          pomoState[pid].mode = "FOCUS";
          pomoState[pid].remaining = pomoState[pid].workSec;
        }
      }
    }
  }
  evaluateStandbyState();
  if (standbyActive) renderStandbyClock();
  else tickLocalClocksAndTimersOnly();
  pollCounter++;
  if (!wsConnected && !needsPinPairing && authToken && pollCounter % 3 === 0) {
    xhrJSON("GET", "/api/state", null, function(status, st) {
      if (status === 200 && st) {
        checkServerBuildVersion(st);
        mergeIncomingLiveState(st);
        evaluateAutoProfileSwitch();
        updateLiveWidgetsInPlace();
        if (!wsConnected) {
          setConnBadge(true, "CONECTADO · MAC");
          connectWebSocket();
        }
      }
    });
  }
}, 1000);

function setMediaHubSource(id, src) {
  mediaHubSourceMap[id] = src;
  playClickBeep(610);
  renderCurrentPageGrid();
}

function sendMediaHub(id, op, val) {
  playClickBeep(560);
  var src = mediaHubSourceMap[id] || "auto";
  sendCommand({ kind: "mediaHub", source: src, op: op, value: val || 0 });
}

function cycleYTSpeed(id) {
  var order = [1.0, 1.25, 1.5, 2.0];
  var next = 1.0;
  for (var i = 0; i < order.length; i++) {
    if (order[i] === ytSpeedCycle) { next = order[(i + 1) % order.length]; break; }
  }
  ytSpeedCycle = next;
  sendMediaHub(id, "ytSpeed", next);
  updateLiveWidgetsInPlace();
}

function sendOBSOp(op, scene, itemId, enabled) {
  playClickBeep(600);
  sendCommand({ kind: "obsOp", op: op, scene: scene || "", itemId: itemId || 0, enabled: !!enabled });
}

function sendHAOp(entityId, op, brightnessPct) {
  playClickBeep(620);
  var payload = { kind: "haOp", entityId: entityId, op: op };
  if (typeof brightnessPct === "number") payload.brightnessPct = brightnessPct;
  sendCommand(payload);
}

function sendAgendaOp(op, remId, urlStr) {
  playClickBeep(620);
  sendCommand({ kind: "agendaOp", op: op, id: remId || "", url: urlStr || "" });
}

function submitQuickReminder(widgetId) {
  var inp = document.getElementById("w-rem-inp-" + widgetId);
  if (!inp) return;
  var title = (inp.value || "").replace(/^\s+|\s+$/g, "");
  if (!title) return;
  playClickBeep(700);
  inp.value = "";
  sendCommand({ kind: "agendaOp", op: "addReminder", title: title });
}

function selectAudioDeviceDirect(devName) {
  playClickBeep(650);
  liveState.currentAudioDevice = devName;
  updateLiveWidgetsInPlace();
  sendCommand({ kind: "switchAudio", device: devName });
}

function openQuickNoteModal(target) {
  playClickBeep(640);
  setQuickNoteTarget(target || (liveState.obsidianInstalled ? "obsidian" : "appleNotes"));
  var m = document.getElementById("note-modal");
  var inp = document.getElementById("note-input");
  if (m) { m.style.display = "-webkit-flex"; m.style.display = "flex"; }
  if (inp) setTimeout(function() { inp.focus(); }, 60);
}

function closeQuickNoteModal() {
  var m = document.getElementById("note-modal");
  if (m) m.style.display = "none";
}

function setQuickNoteTarget(tgt) {
  activeQuickNoteTarget = (tgt === "obsidian") ? "obsidian" : "appleNotes";
  var btnA = document.getElementById("note-tgt-apple");
  var btnO = document.getElementById("note-tgt-obs");
  var ttl = document.getElementById("note-modal-title");
  if (btnA) {
    btnA.style.background = (activeQuickNoteTarget === "appleNotes") ? "#FFB000" : "";
    btnA.style.color = (activeQuickNoteTarget === "appleNotes") ? "#0A0A0A" : "";
    btnA.style.borderColor = (activeQuickNoteTarget === "appleNotes") ? "#FFB000" : "";
  }
  if (btnO) {
    btnO.style.background = (activeQuickNoteTarget === "obsidian") ? "#A78BFA" : "";
    btnO.style.color = (activeQuickNoteTarget === "obsidian") ? "#0A0A0A" : "";
    btnO.style.borderColor = (activeQuickNoteTarget === "obsidian") ? "#A78BFA" : "";
  }
  if (ttl) {
    ttl.textContent = (activeQuickNoteTarget === "obsidian") ? "NOTA / DICTADO → OBSIDIAN" : "NOTA / DICTADO → NOTAS DE APPLE";
  }
}

function submitQuickNoteModal() {
  var inp = document.getElementById("note-input");
  if (!inp) return;
  var txt = (inp.value || "").replace(/^\s+|\s+$/g, "");
  if (!txt) return;
  playClickBeep(740);
  sendCommand({ kind: "quickNote", target: activeQuickNoteTarget, text: txt });
  inp.value = "";
  closeQuickNoteModal();
  showToastBanner(activeQuickNoteTarget === "obsidian" ? "📝 Guardado en Obsidian" : "📝 Guardado en Notas de Apple");
}

function rappTouchStart(path, bundleId) {
  rappHoldConsumed = false;
  if (rappHoldTimer) { clearTimeout(rappHoldTimer); rappHoldTimer = null; }
  rappHoldTimer = setTimeout(function() {
    rappHoldTimer = null;
    rappHoldConsumed = true;
    playClickBeep(480);
    showToastBanner("Ocultando app en el Mac...");
    sendCommand({ kind: "runningAppOp", path: path, bundleId: bundleId, op: "hide" });
  }, 560);
}

function rappTouchEnd() {
  if (rappHoldTimer) { clearTimeout(rappHoldTimer); rappHoldTimer = null; }
}

function rappTap(path, bundleId) {
  if (rappHoldConsumed) {
    rappHoldConsumed = false;
    return;
  }
  playClickBeep(640);
  sendCommand({ kind: "runningAppOp", path: path, bundleId: bundleId, op: "focus" });
}

function sendMIDINoteQuick(noteNum) {
  playClickBeep(520 + (noteNum - 60) * 18);
  sendCommand({ kind: "midiOp", op: "note", channel: 1, number: noteNum, value: 112 });
}

initToken();
fetchBootstrap();
