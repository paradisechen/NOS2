// skylineOS 2 — BrowserScreen.qml (Netflix Streaming Hub: LaMovie 630+ pages + Fanpelis.to merged, Separate YouTube/Dailymotion HLS, 2-Line Season/Episode, Grid Zoom 4x4/3x3/2x1, Flat Switch OSD Player)
import QtQuick 2.12
import QtQuick.Layouts 1.3
import QtMultimedia 5.9
import QtGraphicalEffects 1.0

FocusScope {
    id: browserRoot
    anchors.fill: parent

    property string homeUrl: "https://lamovie.org"
    property string currentUrl: homeUrl
    property string pageTitle: "Netflix"
    property string searchQuery: ""
    property string inputUrl: searchQuery !== "" ? searchQuery : currentUrl
    property bool isLoading: false
    property bool editingUrl: false
    property string activeTab: "forme" // "forme" | "favorites" | "downloads" | "movies" | "series" | "estrenos" | "tendencias" | "genre" | "search" | "external"
    property string selectedGenre: ""
    property bool categoriesExpanded: false
    property int tabFocusIdx: 0
    property int genreFocusIdx: 0
    property int gridIndex: 0
    property int gridCols: 4 // 4 = 4x4, 3 = 3x3, 2 = 2x1 carousel
    property string focusZone: "grid" // "search" | "tabs" | "genres" | "grid" | "detail" | "seasonPicker" | "episodePicker" | "fullscreenVideo"

    // A-Z Alphabet + Dynamic Pagination & Full LaMovie + Fanpelis + Watched.cx + BingeBang + Fli.cx + Levidia Catalog
    property var alphabetLetters: ["All", "#", "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z"]
    property string activeLetter: "All"
    property int itemsPerPage: gridCols === 4 ? 16 : (gridCols === 3 ? 9 : 2)
    property int currentPage: 0
    property int pendingGridIdx: -1
    property var tabMemory: ({})
    property int moviesApiPage: 1
    property int seriesApiPage: 1
    property int fanMoviesApiPage: 1
    property int fanSeriesApiPage: 1
    property int tmdbMoviesPage: 1
    property int tmdbSeriesPage: 1
    property int tmdbEstrenosPage: 1
    property int tmdbTendenciasPage: 1
    property int lamovieMaxPages: 700
    property int fanpelisMaxPages: 500
    property int tmdbMaxMoviePages: 500
    property int tmdbMaxSeriesPages: 500
    property bool hasMoreMovies: true
    property bool hasMoreSeries: true
    property bool hasMoreFanMovies: true
    property bool hasMoreFanSeries: true
    property bool hasMoreTmdbMovies: true
    property bool hasMoreTmdbSeries: true
    property bool hasMoreTmdbEstrenos: true
    property bool hasMoreTmdbTendencias: true
    property bool feedBusy: false

    // Detail + Preview Pause/Play + Audio (es default / en) + CC Subtitles (off/en/es) + Resume Prompt + Fullscreen Switch Player
    property bool detailOpen: false
    property var detailItem: ({})
    property string detailSynopsis: ""
    property string detailPreviewUrl: ""
    property string detailPreviewDirectUrl: ""
    property string detailPlayUrl: ""
    property string detailBackdrop: ""
    property bool previewPaused: false
    property bool previewMuted: false
    property bool streamsLoading: false
    property bool fullscreenPending: false
    property bool fullscreenVideo: false
    property bool fsVideoReady: false
    property bool fsTitleOverlayVisible: true
    property bool fsLogoOverlayVisible: true
    property string fullscreenStatusText: ""
    property string activeFullscreenStream: ""
    property int detailBtnIdx: 1 // 0=Preview, 1=Watch, 2=Favorite, 3=Download, 4=Back, 5=Español, 6=English, 7=Season, 8=Episode
    property int aspectMode: 0 // 0=16:9 Normal (default), 1=Stretch to Fit, 2=Top/Bottom Frosted Bars, 3=1:1 Square
    property string audioPrefLang: "es" // "es" (default) | "en"
    property string ccMode: "off" // "off" | "en" | "es"
    property var subtitleTracks: []
    property var activeSubtitleCues: []
    property string activeSubtitleText: ""
    property bool resumePromptOpen: false
    property int resumePromptIdx: 1 // 0=No (Start Over), 1=Yes (Resume)
    property int pendingResumeMs: 0
    property int seekOnReadyMs: 0
    property real lastProgressSavedAt: 0
    property bool osdVisible: false
    property int fsControlIdx: 2 // 0=PrevEp, 1=Rewind, 2=PlayPause, 3=FastForward, 4=NextEp, 5=CC, 6=Aspect
    property int seasonPickerIdx: 0
    property int episodePickerIdx: 0
    property real gridAnimOffset: 0
    property int scrubDirection: 0 // -1=rewind, 0=idle, 1=fast-forward
    property string detailLogoUrl: ""
    property string selectedAnimeGenre: ""
    property string selectedLiveGenre: "all"
    property var animeItems: []
    property int animeApiPage: 1
    property bool hasMoreAnime: true
    property var liveChannelsAll: []
    property bool liveChannelsBusy: false
    property bool liveTvNeedsAuth: false
    property bool liveTvFullscreen: false
    property bool liveZapTransition: false
    property bool liveBannerVisible: true
    property bool liveChannelReady: false
    property int liveChannelIdx: 0
    property var activeLiveChannel: ({})
    property string activeLiveStream: ""
    property var liveRecentIds: []
    property var liveFavoriteIds: []
    property var liveEpgData: ({})
    property int preferredStreamBw: 0
    property int liveStallCount: 0
    property double liveStallWindowStart: 0

    property var inlineWebView: null
    property var fullWebView: null
    property var nativeWebView: null

    property var savedFavorites: []
    property var savedDownloads: []
    property var continueWatching: []
    property var customSources: []
    property var pendingDeleteSource: null
    property int deleteConfirmIdx: 0
    property var allStreamItems: []
    ListModel { id: filteredStreamModel }
    ListModel { id: pageStreamModel }
    ListModel { id: liveChannelModel }
    ListModel { id: seasonsModel }
    ListModel { id: episodesModel }
    ListModel { id: playerSourcesModel }
    ListModel { id: customSourcesModel }
    property int activeSeason: 1
    property int selectedEpisodeIdx: 0
    property int selectedPlayerIdx: 0
    property bool seasonDropdownOpen: false
    property bool episodeDropdownOpen: false

    // Live LaMovie genre ID mapping
    property var lamovieGenreMap: ({
        "32": "Acción",
        "705": "Action & Adventure",
        "520": "Animación",
        "130": "Aventura",
        "3056": "Bélica",
        "131": "Ciencia Ficción",
        "18": "Comedia",
        "180": "Crimen",
        "164": "Documental",
        "17": "Drama",
        "398": "Familia",
        "229": "Fantasía",
        "165": "Historia",
        "703": "Kids",
        "97": "Misterio",
        "8": "Música",
        "6787": "Película de TV",
        "12485": "Reality",
        "115": "Romance",
        "704": "Sci-Fi & Fantasy",
        "19824": "Soap",
        "33": "Suspense",
        "9532": "Talk",
        "96": "Terror",
        "786": "War & Politics",
        "674": "Western"
    })

    // Live Fanpelis.to genre ID mapping
    property var fanpelisGenreMap: ({
        "52": "Acción",
        "49": "Action & Adventure",
        "47": "Animación",
        "51": "Aventura",
        "224": "Bélica",
        "53": "Ciencia Ficción",
        "104": "Comedia",
        "607": "Crimen",
        "4899": "Documental",
        "50": "Drama",
        "80": "Familia",
        "203": "Fantasía",
        "489": "Historia",
        "46": "Kids",
        "127": "Misterio",
        "365": "Música",
        "105": "Romance",
        "48": "Sci-Fi & Fantasy",
        "318": "Suspense",
        "1263": "Terror",
        "376": "War & Politics",
        "249": "Western"
    })

    property var estrenosItems: []
    property var tendenciasItems: []

    property var topNavItems: [
        { id: "forme",      label: "For Me",      kind: "tab",        icon: "" },
        { id: "movies",     label: "Movies",      kind: "tab",        icon: "" },
        { id: "series",     label: "Series",      kind: "tab",        icon: "" },
        { id: "anime",      label: "Anime",       kind: "tab",        icon: "" },
        { id: "livetv",     label: "Live TV",     kind: "tab",        icon: "" },
        { id: "estrenos",   label: "Estrenos",    kind: "tab",        icon: "" },
        { id: "tendencias", label: "Tendencias",  kind: "tab",        icon: "../assets/images/navigation/flame.svg" },
        { id: "categories", label: "Categorías",  kind: "categories", icon: "" },
        { id: "favorites",  label: "★ Favorites", kind: "tab",        icon: "" },
        { id: "history",    label: "History",     kind: "tab",        icon: "" },
        { id: "downloads",  label: "↓ Downloads", kind: "tab",        icon: "" }
    ]

    property var animeGenreNavItems: [
        { id: "ag_all",          label: "All Anime",    genre: "" },
        { id: "ag_action",       label: "Action",       genre: "Action" },
        { id: "ag_adventure",    label: "Adventure",    genre: "Adventure" },
        { id: "ag_comedy",       label: "Comedy",       genre: "Comedy" },
        { id: "ag_drama",        label: "Drama",        genre: "Drama" },
        { id: "ag_fantasy",      label: "Fantasy",      genre: "Fantasy" },
        { id: "ag_mystery",      label: "Mystery",      genre: "Mystery" },
        { id: "ag_romance",      label: "Romance",      genre: "Romance" },
        { id: "ag_scifi",        label: "Sci-Fi",       genre: "Sci-Fi" },
        { id: "ag_sliceoflife",  label: "Slice of Life",genre: "Slice of Life" },
        { id: "ag_sports",       label: "Sports",       genre: "Sports" },
        { id: "ag_supernatural", label: "Supernatural", genre: "Supernatural" },
        { id: "ag_thriller",     label: "Thriller",     genre: "Thriller" }
    ]

    property var liveTvGenreNavItems: [
        { id: "lg_all",           label: "All Channels",    genre: "all" },
        { id: "lg_fav",           label: "Favorites",       genre: "favorites" },
        { id: "lg_live_sports",   label: "Live Sports",     genre: "Live Sports" },
        { id: "lg_sports",        label: "Sports",          genre: "Sports" },
        { id: "lg_news",          label: "News",            genre: "News" },
        { id: "lg_kids",          label: "Cartoons & Kids", genre: "Kids & Cartoons" },
        { id: "lg_entertainment", label: "Entertainment",   genre: "Entertainment" },
        { id: "lg_networks",      label: "Networks",        genre: "Networks" },
        { id: "lg_247",           label: "24/7 Channels",   genre: "24/7" }
    ]

    property var genreNavItems: [
        { id: "g_action",    label: "Acción",             genre: "acción|action",               lmIds: "32,705",   fpIds: "52,49" },
        { id: "g_actadv",    label: "Action & Adventure", genre: "action & adventure|aventura", lmIds: "705",      fpIds: "49" },
        { id: "g_anime",     label: "Animación",          genre: "animación|anime",             lmIds: "520",      fpIds: "47" },
        { id: "g_adventure", label: "Aventura",           genre: "aventura|adventure",          lmIds: "130",      fpIds: "51" },
        { id: "g_war",       label: "Bélica",             genre: "bélica|war|guerra",           lmIds: "3056,786", fpIds: "224,376" },
        { id: "g_scifi",     label: "Ciencia Ficción",    genre: "ciencia ficción|sci-fi",      lmIds: "131,704",  fpIds: "53,48" },
        { id: "g_comedy",    label: "Comedia",            genre: "comedia|comedy",              lmIds: "18",       fpIds: "104" },
        { id: "g_crime",     label: "Crimen",             genre: "crimen|crime",                lmIds: "180",      fpIds: "607" },
        { id: "g_doc",       label: "Documental",         genre: "documental|documentary",      lmIds: "164",      fpIds: "4899" },
        { id: "g_drama",     label: "Drama",              genre: "drama",                       lmIds: "17",       fpIds: "50" },
        { id: "g_family",    label: "Familia",            genre: "familia|family|kids",         lmIds: "398,703",  fpIds: "80,46" },
        { id: "g_fantasy",   label: "Fantasía",           genre: "fantasía|fantasy",            lmIds: "229,704",  fpIds: "203,48" },
        { id: "g_history",   label: "Historia",           genre: "historia|history",            lmIds: "165",      fpIds: "489" },
        { id: "g_mystery",   label: "Misterio",           genre: "misterio|mystery",            lmIds: "97",       fpIds: "127" },
        { id: "g_romance",   label: "Romance",            genre: "romance",                     lmIds: "115",      fpIds: "105" },
        { id: "g_suspense",  label: "Suspense",           genre: "suspense|suspenso|thriller",  lmIds: "33",       fpIds: "318" },
        { id: "g_horror",    label: "Terror",             genre: "terror|horror",               lmIds: "96",       fpIds: "1263" },
        { id: "g_western",   label: "Western",            genre: "western",                     lmIds: "674",      fpIds: "249" }
    ]

    property var fallbackCatalog: [
        { id: "102990", slug: "lm-movie-102990", apiSlug: "goldeneye-el-regreso-del-agente", mediaType: "movie", source: "LaMovie", sourceProvider: "lamovie", altId: "", altSlug: "", altProvider: "", feedTag: "", title: "007: GoldenEye", year: "1995", rating: "7.2", genre: "Acción / Aventura", thumb: "https://lamovie.org/wp-content/uploads/2026/11/t7529053159d5e2df0e0c6b3b34fd1e6f.jpg", backdrop: "https://lamovie.org/wp-content/uploads/2026/11/b7529053159d5e2df0e0c6b3b34fd1e6f.jpg", overview: "Bond intenta interceptar el arma espacial GoldenEye antes de que caiga en manos enemigas.", trailerId: "", dmId: "", pageUrl: "https://lamovie.org/peliculas/goldeneye-el-regreso-del-agente/" },
        { id: "14552", slug: "lm-series-14552", apiSlug: "csi-miami-2002", mediaType: "series", source: "LaMovie", sourceProvider: "lamovie", altId: "", altSlug: "", altProvider: "", feedTag: "", title: "CSI: Miami", year: "2002", rating: "7.5", genre: "Crimen / Drama", thumb: "https://lamovie.org/wp-content/uploads/thumbs/806beafe154032a5b818e97b4420ad98_hd.webp", backdrop: "https://lamovie.org/wp-content/uploads/backdrops/806beafe154032a5b818e97b4420ad98.webp", overview: "El equipo forense de Miami investiga casos complejos combinando ciencia avanzada y trabajo de campo.", trailerId: "", dmId: "", pageUrl: "https://lamovie.org/series/csi-miami-2002/" }
    ]

    function decodeEntities(str) {
        return String(str || "")
            .replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, "$1")
            .replace(/&#(\d+);/g, function(_, dec) { return String.fromCharCode(parseInt(dec, 10)); })
            .replace(/&#x([0-9a-fA-F]+);/g, function(_, hex) { return String.fromCharCode(parseInt(hex, 16)); })
            .replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
            .replace(/&quot;/g, "\"").replace(/&#0?39;|&apos;/g, "'").replace(/&nbsp;/g, " ");
    }

    function normalizeMediaTitleKey(title) {
        return String(title || "")
            .toLowerCase()
            .replace(/[áàäâã]/g, "a")
            .replace(/[éèëê]/g, "e")
            .replace(/[íìïî]/g, "i")
            .replace(/[óòöôõ]/g, "o")
            .replace(/[úùüû]/g, "u")
            .replace(/ñ/g, "n")
            .replace(/\(.*?\)/g, " ")
            .replace(/[^a-z0-9]/g, "");
    }

    function normalizeSearchCompact(text) {
        return String(text || "")
            .toLowerCase()
            .replace(/[áàäâã]/g, "a")
            .replace(/[éèëê]/g, "e")
            .replace(/[íìïî]/g, "i")
            .replace(/[óòöôõ]/g, "o")
            .replace(/[úùüû]/g, "u")
            .replace(/ñ/g, "n")
            .replace(/[^a-z0-9]/g, "");
    }

    function normalizeSearchSpaced(text) {
        return String(text || "")
            .toLowerCase()
            .replace(/[áàäâã]/g, "a")
            .replace(/[éèëê]/g, "e")
            .replace(/[íìïî]/g, "i")
            .replace(/[óòöôõ]/g, "o")
            .replace(/[úùüû]/g, "u")
            .replace(/ñ/g, "n")
            .replace(/[^a-z0-9]+/g, " ")
            .replace(/\s+/g, " ")
            .trim();
    }

    function scoreMediaSearchRelevance(item, rawQuery) {
        var qCompact = normalizeSearchCompact(rawQuery);
        var qSpaced = normalizeSearchSpaced(rawQuery);
        if (!qCompact && !qSpaced) return 1;

        var rawToks = qSpaced.split(" ");
        var qTokens = [];
        var i;
        for (i = 0; i < rawToks.length; i++) {
            if (rawToks[i] && rawToks[i].length >= 1) qTokens.push(rawToks[i]);
        }
        var tCompact = normalizeSearchCompact(item.title || "");
        var tSpaced = normalizeSearchSpaced(item.title || "");
        var tWords = tSpaced !== "" ? tSpaced.split(" ") : [];

        var score = 0;
        if (qCompact !== "" && tCompact === qCompact) {
            score = 1200;
        } else if ((qCompact !== "" && tCompact.indexOf(qCompact) === 0) || (qSpaced !== "" && tSpaced.indexOf(qSpaced) === 0)) {
            score = 850;
        } else if (qSpaced !== "" && (" " + tSpaced + " ").indexOf(" " + qSpaced + " ") >= 0) {
            score = 720;
        } else if (qSpaced !== "" && tSpaced.indexOf(qSpaced) >= 0) {
            score = 540;
        } else if (qCompact !== "" && tCompact.indexOf(qCompact) >= 0) {
            score = 460;
        } else if (qTokens.length > 0) {
            var allMatched = true;
            var partialCnt = 0;
            for (i = 0; i < qTokens.length; i++) {
                var tok = qTokens[i];
                var tokHit = (tCompact.indexOf(tok) >= 0);
                var startHit = false;
                for (var w = 0; w < tWords.length; w++) {
                    if (tWords[w].indexOf(tok) === 0) { startHit = true; break; }
                    if (tWords[w].indexOf(tok) >= 0) tokHit = true;
                }
                if (startHit || tCompact.indexOf(tok) >= 0) partialCnt++;
                else if (!tokHit) allMatched = false;
                if (!startHit && tCompact.indexOf(tok) < 0) allMatched = false;
            }
            if (allMatched) {
                score = 340;
            } else if (qTokens.length > 1 && partialCnt >= Math.ceil(qTokens.length * 0.6)) {
                score = 150 + partialCnt * 20;
            }
        }

        if (score === 0) {
            var oCompact = normalizeSearchCompact(item.overview || "");
            var oSpaced = normalizeSearchSpaced(item.overview || "");
            var gSpaced = normalizeSearchSpaced(item.genre || "");
            if (qCompact !== "" && oCompact.indexOf(qCompact) >= 0) {
                score = 45;
            } else if (qTokens.length > 0) {
                var ovOk = true;
                for (i = 0; i < qTokens.length; i++) {
                    if (oSpaced.indexOf(qTokens[i]) < 0 && gSpaced.indexOf(qTokens[i]) < 0) { ovOk = false; break; }
                }
                if (ovOk) score = 25;
            }
        }

        if (score > 0 && qCompact !== "" && tCompact.length > qCompact.length) {
            score += Math.max(0, 30 - Math.min(30, tCompact.length - qCompact.length));
        }
        return score;
    }

    function getTabMemoryKey() {
        return String(activeTab || "forme") + "::" + String(selectedGenre || "");
    }

    function saveTabMemory() {
        var k = getTabMemoryKey();
        var nextMem = {};
        for (var p in tabMemory) {
            if (Object.prototype.hasOwnProperty.call(tabMemory, p)) nextMem[p] = tabMemory[p];
        }
        nextMem[k] = {
            page: currentPage,
            letter: activeLetter,
            idx: gridIndex
        };
        tabMemory = nextMem;
    }

    function restoreTabMemory(targetTab, targetGenre) {
        var k = String(targetTab || "forme") + "::" + String(targetGenre || "");
        var m = tabMemory[k];
        if (m) {
            activeLetter = m.letter || "All";
            currentPage = Math.max(0, parseInt(m.page, 10) || 0);
            pendingGridIdx = Math.max(0, parseInt(m.idx, 10) || 0);
        } else {
            activeLetter = "All";
            currentPage = 0;
            pendingGridIdx = 0;
        }
    }

    function formatMsTime(ms) {
        var totalSec = Math.max(0, Math.floor((Number(ms) || 0) / 1000));
        var h = Math.floor(totalSec / 3600);
        var m = Math.floor((totalSec % 3600) / 60);
        var s = totalSec % 60;
        var msStr = (m < 10 && h > 0 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
        return h > 0 ? (h + ":" + msStr) : msStr;
    }

    function showFullscreenIntroOverlays() {
        fsTitleOverlayVisible = true;
        fsLogoOverlayVisible = true;
        if (fsVideoReady) {
            fsTitleTimer.restart();
            fsLogoTimer.restart();
        }
    }

    function markFsVideoReady() {
        if (!fullscreenVideo) return;
        if (!fsVideoReady) {
            fsVideoReady = true;
            fsTitleOverlayVisible = true;
            fsLogoOverlayVisible = true;
            fsTitleTimer.restart();
            fsLogoTimer.restart();
        }
    }

    Timer {
        id: fsTitleTimer
        interval: 5000
        repeat: false
        onTriggered: {
            if (browserRoot.fullscreenVideo && browserRoot.fsVideoReady && fullscreenVideoPlayer.playbackState === MediaPlayer.PlayingState) {
                browserRoot.fsTitleOverlayVisible = false;
            }
        }
    }

    Timer {
        id: fsLogoTimer
        interval: 10000
        repeat: false
        onTriggered: {
            if (browserRoot.fullscreenVideo && browserRoot.fsVideoReady && fullscreenVideoPlayer.playbackState === MediaPlayer.PlayingState) {
                browserRoot.fsLogoOverlayVisible = false;
            }
        }
    }

    Timer {
        id: fsWebReadyFallbackTimer
        interval: 1400
        repeat: false
        onTriggered: {
            if (browserRoot.fullscreenVideo) browserRoot.markFsVideoReady();
        }
    }

    Timer {
        id: fsLiveRepeatTimer
        interval: 900000
        repeat: true
        running: browserRoot.fullscreenVideo && browserRoot.fsVideoReady && fullscreenVideoPlayer.playbackState === MediaPlayer.PlayingState
        onTriggered: {
            if (browserRoot.fullscreenVideo) {
                browserRoot.showFullscreenIntroOverlays();
            }
        }
    }

    function wakePlayerOsd() {
        osdVisible = true;
        osdHideTimer.restart();
        if (fullscreenVideo) {
            fsTitleOverlayVisible = true;
            fsLogoOverlayVisible = true;
            if (fsVideoReady) {
                fsTitleTimer.restart();
                fsLogoTimer.restart();
            }
        }
    }

    function getVisibleFsControls() {
        return episodesModel.count > 1 ? [0, 1, 2, 3, 4, 5, 6] : [1, 2, 3, 5, 6];
    }

    function moveFsControlFocus(dir) {
        var list = getVisibleFsControls();
        if (!osdVisible) {
            fsControlIdx = 2;
            wakePlayerOsd();
            return;
        }
        var pos = list.indexOf(fsControlIdx);
        if (pos < 0) pos = list.indexOf(2);
        var nextPos = (pos + dir + list.length) % list.length;
        fsControlIdx = list[nextPos];
        wakePlayerOsd();
    }

    function activateFsFocusedControl() {
        if (fsControlIdx === 0) playEpisodeOffset(-1);
        else if (fsControlIdx === 1) seekFullscreenRelative(-10000);
        else if (fsControlIdx === 2) toggleFullscreenPlayPause();
        else if (fsControlIdx === 3) seekFullscreenRelative(10000);
        else if (fsControlIdx === 4) playEpisodeOffset(1);
        else if (fsControlIdx === 5) cycleCcMode();
        else if (fsControlIdx === 6) cycleAspectMode();
    }

    function loadSavedAudioAndAspectPrefs() {
        if (typeof api !== "undefined" && api.memory) {
            if (api.memory.has("NETFLIX_AUDIO_PREF")) {
                var ap = String(api.memory.get("NETFLIX_AUDIO_PREF"));
                audioPrefLang = (ap === "en") ? "en" : "es";
            }
            if (api.memory.has("NETFLIX_ASPECT_MODE_V2")) {
                var am = parseInt(api.memory.get("NETFLIX_ASPECT_MODE_V2"), 10);
                if (!isNaN(am) && am >= 0 && am <= 3) aspectMode = am;
            }
            if (api.memory.has("LIVE_RECENT_IDS_V1")) {
                try {
                    var lr = JSON.parse(String(api.memory.get("LIVE_RECENT_IDS_V1")));
                    if (Array.isArray(lr)) liveRecentIds = lr;
                } catch (eLr) {}
            }
            if (api.memory.has("LIVE_FAVORITES_V1")) {
                try {
                    var lf = JSON.parse(String(api.memory.get("LIVE_FAVORITES_V1")));
                    if (Array.isArray(lf)) liveFavoriteIds = lf;
                } catch (eLf) {}
            }
            if (api.memory.has("PREFERRED_STREAM_QUALITY_V1")) {
                var pbw = parseInt(String(api.memory.get("PREFERRED_STREAM_QUALITY_V1")), 10);
                if (!isNaN(pbw) && pbw > 0) preferredStreamBw = pbw;
            }
        }
    }

    function setAudioPrefLang(lang) {
        var next = (lang === "en") ? "en" : "es";
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        audioPrefLang = next;
        if (typeof api !== "undefined" && api.memory) {
            try { api.memory.set("NETFLIX_AUDIO_PREF", next); } catch (eA) {}
        }
        if (detailOpen && detailItem && detailItem.id) {
            detailPlayUrl = "";
            loadPlayerSourcesByPostId(detailItem.id, detailItem.title || "", false, detailItem.sourceProvider || "lamovie");
        }
    }

    function parseVttTimestampToMs(rawTs) {
        var clean = String(rawTs || "").trim().replace(",", ".");
        var parts = clean.split(":");
        if (parts.length < 2 || parts.length > 3) return NaN;
        var h = 0;
        var m = 0;
        var s = 0;
        if (parts.length === 3) {
            h = parseInt(parts[0], 10);
            m = parseInt(parts[1], 10);
            s = parseFloat(parts[2]);
        } else {
            m = parseInt(parts[0], 10);
            s = parseFloat(parts[1]);
        }
        if (isNaN(h) || isNaN(m) || isNaN(s)) return NaN;
        return Math.round((h * 3600 + m * 60 + s) * 1000);
    }

    function parseVttAndSrtCues(rawText) {
        var out = [];
        var normalized = String(rawText || "").replace(/\r\n/g, "\n").replace(/\r/g, "\n");
        var blocks = normalized.split(/\n{2,}/);
        for (var b = 0; b < blocks.length; b++) {
            var lines = blocks[b].split("\n");
            var timeIdx = -1;
            for (var li = 0; li < lines.length; li++) {
                if (lines[li].indexOf("-->") >= 0) { timeIdx = li; break; }
            }
            if (timeIdx < 0) continue;
            var timeParts = lines[timeIdx].split("-->");
            if (timeParts.length < 2) continue;
            var startMs = parseVttTimestampToMs(timeParts[0]);
            var endToken = String(timeParts[1]).trim().split(/\s+/)[0] || "";
            var endMs = parseVttTimestampToMs(endToken);
            if (isNaN(startMs) || isNaN(endMs) || endMs <= startMs) continue;
            var txtLines = [];
            for (var ti = timeIdx + 1; ti < lines.length; ti++) {
                var cleanedLine = decodeEntities(String(lines[ti] || "").replace(/<[^>]+>/g, "")).trim();
                if (cleanedLine !== "") txtLines.push(cleanedLine);
            }
            var cueText = txtLines.join("\n").trim();
            if (cueText !== "") out.push({ startMs: startMs, endMs: endMs, text: cueText });
        }
        return out;
    }

    function updateSubtitleCueForPosition(posMs) {
        if (ccMode === "off" || !Array.isArray(activeSubtitleCues) || activeSubtitleCues.length === 0) {
            if (activeSubtitleText !== "") activeSubtitleText = "";
            return;
        }
        var found = "";
        for (var i = 0; i < activeSubtitleCues.length; i++) {
            var c = activeSubtitleCues[i];
            if (c && posMs >= c.startMs && posMs <= c.endMs) {
                found = c.text;
                break;
            }
        }
        if (activeSubtitleText !== found) activeSubtitleText = found;
    }

    function loadActiveCcTrack(langCode) {
        activeSubtitleCues = [];
        activeSubtitleText = "";
        if (langCode === "off") return;
        var pickedUrl = "";
        var i;
        for (i = 0; i < subtitleTracks.length; i++) {
            var trk = subtitleTracks[i];
            if (trk && trk.lang === langCode && trk.url) {
                pickedUrl = String(trk.url);
                break;
            }
        }
        if (pickedUrl === "") return;
        var xhrSub = new XMLHttpRequest();
        xhrSub.onreadystatechange = function() {
            if (xhrSub.readyState !== XMLHttpRequest.DONE) return;
            if (xhrSub.status >= 200 && xhrSub.status < 400 && xhrSub.responseText) {
                if (browserRoot.ccMode === langCode) {
                    browserRoot.activeSubtitleCues = parseVttAndSrtCues(xhrSub.responseText);
                    browserRoot.updateSubtitleCueForPosition(fullscreenVideoPlayer.position || 0);
                }
            }
        };
        xhrSub.open("GET", pickedUrl);
        xhrSub.send();
    }

    function cycleCcMode() {
        var next = (ccMode === "off") ? "en" : (ccMode === "en" ? "es" : "off");
        ccMode = next;
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        if (next === "off") {
            activeSubtitleCues = [];
            activeSubtitleText = "";
        } else {
            loadActiveCcTrack(next);
        }
        wakePlayerOsd();
    }

    function fetchSubtitlesForCurrentDetail(tmdbOrNumericId, isSer, seasonN, epN) {
        var cleanId = String(tmdbOrNumericId || "").trim();
        if (!/^\d+$/.test(cleanId)) return;
        var url = isSer
            ? ("https://sub.vdrk.site/v2/tv/" + cleanId + "/" + Math.max(1, seasonN || 1) + "/" + Math.max(1, epN || 1))
            : ("https://sub.vdrk.site/v2/movie/" + cleanId);
        var expectedT = detailItem ? detailItem.title : "";
        var xhrVdrk = new XMLHttpRequest();
        xhrVdrk.onreadystatechange = function() {
            if (xhrVdrk.readyState !== XMLHttpRequest.DONE || !detailOpen || (detailItem && detailItem.title !== expectedT)) return;
            if (xhrVdrk.status >= 200 && xhrVdrk.status < 400 && xhrVdrk.responseText) {
                try {
                    var arr = JSON.parse(xhrVdrk.responseText);
                    if (!Array.isArray(arr)) return;
                    var nextTracks = subtitleTracks.slice(0);
                    var hasEn = false;
                    var hasEs = false;
                    var k;
                    for (k = 0; k < nextTracks.length; k++) {
                        if (nextTracks[k].lang === "en") hasEn = true;
                        if (nextTracks[k].lang === "es") hasEs = true;
                    }
                    for (k = 0; k < arr.length; k++) {
                        var subObj = arr[k];
                        if (!subObj || !subObj.file) continue;
                        var lbl = String(subObj.label || subObj.lang || "").toLowerCase();
                        if (!hasEn && (lbl.indexOf("english") >= 0 || lbl === "en" || lbl === "eng")) {
                            hasEn = true;
                            nextTracks.push({ lang: "en", label: "English", url: String(subObj.file) });
                        } else if (!hasEs && (lbl.indexOf("spanish") >= 0 || lbl.indexOf("español") >= 0 || lbl.indexOf("latino") >= 0 || lbl === "es" || lbl === "spa")) {
                            hasEs = true;
                            nextTracks.push({ lang: "es", label: "Español", url: String(subObj.file) });
                        }
                    }
                    subtitleTracks = nextTracks;
                    if (ccMode !== "off" && activeSubtitleCues.length === 0) {
                        loadActiveCcTrack(ccMode);
                    }
                } catch (eV) {}
            }
        };
        xhrVdrk.open("GET", url);
        xhrVdrk.send();
    }

    function readProgressMap() {
        var raw = (typeof api !== "undefined" && api.memory && api.memory.has("NETFLIX_PROGRESS_V1")) ? String(api.memory.get("NETFLIX_PROGRESS_V1")) : "{}";
        try {
            var p = JSON.parse(raw);
            if (p && typeof p === "object") return p;
        } catch (e) {}
        return {};
    }

    function getSavedResumePositionMs(item) {
        if (!item) return 0;
        var key = String(item.slug || item.pageUrl || item.title || "");
        if (key === "") return 0;
        var map = readProgressMap();
        var rec = map[key];
        if (rec && typeof rec.posMs === "number" && rec.posMs >= 15000) {
            return Math.floor(rec.posMs);
        }
        return 0;
    }

    function saveItemPlaybackProgress(item, posMs, durMs) {
        if (!item || !item.title || typeof api === "undefined" || !api.memory) return;
        var key = String(item.slug || item.pageUrl || item.title || "");
        if (key === "") return;
        var map = readProgressMap();
        if (durMs > 0 && posMs > durMs - 15000) {
            delete map[key];
        } else if (posMs >= 15000) {
            map[key] = { posMs: Math.floor(posMs), durMs: Math.floor(durMs || 0), updatedAt: Date.now() };
        }
        try { api.memory.set("NETFLIX_PROGRESS_V1", JSON.stringify(map)); } catch (eP) {}
    }

    Timer {
        id: osdHideTimer
        interval: 3000
        repeat: false
        onTriggered: {
            if (browserRoot.fullscreenVideo && fullscreenVideoPlayer.playbackState === MediaPlayer.PlayingState && browserRoot.scrubDirection === 0) {
                browserRoot.osdVisible = false;
            }
        }
    }

    function triggerGridSoftSlide(dirSign) {
        gridAnimOffset = dirSign * vpx(46);
        gridSlideBackAnim.restart();
    }

    NumberAnimation {
        id: gridSlideBackAnim
        target: browserRoot
        property: "gridAnimOffset"
        to: 0
        duration: 210
        easing.type: Easing.OutCubic
    }

    function cycleGridZoom() {
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        if (gridCols === 4) gridCols = 3;
        else if (gridCols === 3) gridCols = 2;
        else gridCols = 4;
        currentPage = 0;
        gridIndex = 0;
        triggerGridSoftSlide(1);
        rebuildPageSlice();
    }

    function cycleAspectMode() {
        aspectMode = (aspectMode + 1) % 4;
        if (typeof api !== "undefined" && api.memory) {
            try { api.memory.set("NETFLIX_ASPECT_MODE_V2", String(aspectMode)); } catch (eM) {}
        }
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        if (typeof markUserActivity === "function") markUserActivity();
        if (liveTvFullscreen) showLiveChannelBanner();
        else wakePlayerOsd();
    }

    Timer {
        id: liveBannerTimer
        interval: 3800
        repeat: false
        onTriggered: browserRoot.liveBannerVisible = false
    }

    Timer {
        id: liveZapTimer
        interval: 280
        repeat: false
        onTriggered: browserRoot.liveZapTransition = false
    }

    function showLiveChannelBanner() {
        liveBannerVisible = true;
        liveBannerTimer.restart();
    }

    function isNbaLiveChannelQml(titleStr, subStr) {
        var combined = (String(titleStr || "") + " " + String(subStr || "")).toLowerCase();
        if (/\bnba\b/.test(combined) || combined.indexOf("basketball") >= 0) return true;
        var nbaTeams = [
            "lakers", "celtics", "warriors", "knicks", "bulls", "heat", "bucks", "nuggets",
            "suns", "mavericks", "thunder", "clippers", "sixers", "76ers", "spurs", "rockets",
            "cavaliers", "timberwolves", "pacers", "magic", "grizzlies", "pelicans", "kings",
            "hawks", "nets", "raptors", "hornets", "pistons", "wizards", "blazers", "jazz"
        ];
        for (var t = 0; t < nbaTeams.length; t++) {
            if (combined.indexOf(nbaTeams[t]) >= 0) return true;
        }
        return false;
    }

    function isLiveChannelFavorite(cid) {
        var key = String(cid || "");
        if (key === "") return false;
        for (var i = 0; i < liveFavoriteIds.length; i++) {
            if (String(liveFavoriteIds[i]) === key) return true;
        }
        return false;
    }

    function toggleLiveChannelFavorite(ch) {
        if (!ch || !ch.id) return;
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        var key = String(ch.id);
        var next = [];
        var existed = false;
        for (var i = 0; i < liveFavoriteIds.length; i++) {
            if (String(liveFavoriteIds[i]) === key) { existed = true; }
            else { next.push(String(liveFavoriteIds[i])); }
        }
        if (!existed) next.unshift(key);
        liveFavoriteIds = next;
        if (typeof api !== "undefined" && api.memory) {
            try { api.memory.set("LIVE_FAVORITES_V1", JSON.stringify(next)); } catch (eFavL) {}
        }
        if (liveTvFullscreen) showLiveChannelBanner();
        if (activeTab === "livetv") rebuildFilteredStream();
    }

    function recordLiveRecentChannel(cid) {
        var key = String(cid || "");
        if (key === "") return;
        var next = [key];
        for (var i = 0; i < liveRecentIds.length && next.length < 40; i++) {
            if (String(liveRecentIds[i]) !== key) next.push(String(liveRecentIds[i]));
        }
        liveRecentIds = next;
        if (typeof api !== "undefined" && api.memory) {
            try { api.memory.set("LIVE_RECENT_IDS_V1", JSON.stringify(next)); } catch (eRecL) {}
        }
    }

    function sortLiveTvChannelsQml(list) {
        if (!Array.isArray(list) || list.length === 0) return [];
        var recentRank = {};
        for (var r = 0; r < liveRecentIds.length; r++) {
            recentRank[String(liveRecentIds[r])] = r;
        }
        var copy = list.slice(0);
        copy.sort(function(a, b) {
            var ra = (a && a.id && recentRank[String(a.id)] !== undefined) ? recentRank[String(a.id)] : 999999;
            var rb = (b && b.id && recentRank[String(b.id)] !== undefined) ? recentRank[String(b.id)] : 999999;
            if (ra !== rb) return ra - rb;
            var nbaA = isNbaLiveChannelQml(a.title, a.subtitle);
            var nbaB = isNbaLiveChannelQml(b.title, b.subtitle);
            if (nbaA !== nbaB) return nbaA ? -1 : 1;
            var fa = Boolean(a && a.isFeaturedHeadline);
            var fb = Boolean(b && b.isFeaturedHeadline);
            if (fa !== fb) return fa ? -1 : 1;
            var sa = Boolean(a && a.isLiveSport);
            var sb = Boolean(b && b.isLiveSport);
            if (sa !== sb) return sa ? -1 : 1;
            var ta = String((a && a.title) || "").toLowerCase();
            var tb = String((b && b.title) || "").toLowerCase();
            return ta < tb ? -1 : (ta > tb ? 1 : 0);
        });
        return copy;
    }

    function fetchLiveChannelEpgQml(ch) {
        if (!ch || !ch.title) return;
        var expectedId = String(ch.id || "");
        liveEpgData = {
            title: String(ch.epgTitle || ""),
            timeRange: String(ch.epgTimeRange || ""),
            description: String(ch.epgDescription || ""),
            posterUrl: String(ch.epgPosterUrl || ch.backdropUrl || ch.logoUrl || "")
        };
        var enrichArtFallback = function(progTitle, timeR, descStr, curPoster) {
            if (!activeLiveChannel || String(activeLiveChannel.id || "") !== expectedId) return;
            var cleanProg = String(progTitle || ch.title || "").replace(/\b(HD|FHD|4K|US|UK|EAST|WEST|LIVE|TV)\b/gi, "").trim();
            liveEpgData = {
                title: String(progTitle || ""),
                timeRange: String(timeR || ""),
                description: String(descStr || ""),
                posterUrl: String(curPoster || ch.epgPosterUrl || ch.backdropUrl || ch.logoUrl || "")
            };
            if (curPoster && curPoster !== "") return;
            if (cleanProg.length < 2) return;
            var xhrTm = new XMLHttpRequest();
            xhrTm.onreadystatechange = function() {
                if (xhrTm.readyState !== XMLHttpRequest.DONE) return;
                if (!activeLiveChannel || String(activeLiveChannel.id || "") !== expectedId) return;
                if (xhrTm.status >= 200 && xhrTm.status < 400 && xhrTm.responseText) {
                    try {
                        var tj = JSON.parse(xhrTm.responseText);
                        var resArr = (tj && Array.isArray(tj.results)) ? tj.results : [];
                        for (var ti = 0; ti < resArr.length; ti++) {
                            var trItem = resArr[ti];
                            if (trItem && (trItem.backdrop_path || trItem.poster_path)) {
                                var artPath = trItem.backdrop_path ? ("https://image.tmdb.org/t/p/w780" + trItem.backdrop_path) : ("https://image.tmdb.org/t/p/w500" + trItem.poster_path);
                                liveEpgData = {
                                    title: String(liveEpgData.title || ""),
                                    timeRange: String(liveEpgData.timeRange || ""),
                                    description: String(liveEpgData.description || ""),
                                    posterUrl: artPath
                                };
                                break;
                            }
                        }
                    } catch (eTm) {}
                }
            };
            xhrTm.open("GET", "https://api.themoviedb.org/3/search/multi?api_key=4803cc94c4172a32fc2851dda48d254f&language=en-US&query=" + encodeURIComponent(cleanProg));
            xhrTm.send();
        };
        var runTvmazeEpg = function() {
            var xhrTv = new XMLHttpRequest();
            xhrTv.onreadystatechange = function() {
                if (xhrTv.readyState !== XMLHttpRequest.DONE) return;
                if (!activeLiveChannel || String(activeLiveChannel.id || "") !== expectedId) return;
                if (xhrTv.status >= 200 && xhrTv.status < 400 && xhrTv.responseText) {
                    try {
                        var entries = JSON.parse(xhrTv.responseText);
                        if (Array.isArray(entries)) {
                            var normCh = String(ch.title || "").toLowerCase().replace(/\([^)]*\)/g, "").replace(/\[[^\]]*\]/g, "").replace(/\b(hd|fhd|uhd|4k|sd|us|uk|live|east|west|channel|tv|network)\b/g, "").replace(/[^a-z0-9]/g, "");
                            var nowMs = Date.now();
                            var best = null;
                            for (var ei = 0; ei < entries.length; ei++) {
                                var e = entries[ei];
                                if (!e || !e.show) continue;
                                var netName = String((e.show.network && e.show.network.name) || (e.show.webChannel && e.show.webChannel.name) || "").toLowerCase().replace(/[^a-z0-9]/g, "");
                                if (netName === "" || normCh === "") continue;
                                if (netName === normCh || netName.indexOf(normCh) >= 0 || normCh.indexOf(netName) >= 0) {
                                    var st = e.airstamp ? Date.parse(e.airstamp) : 0;
                                    var en = st + ((parseInt(e.runtime || 60, 10) || 60) * 60000);
                                    if (st > 0 && nowMs >= st && nowMs <= en) { best = e; break; }
                                    if (!best) best = e;
                                }
                            }
                            if (best && best.show) {
                                var pTitle = String(best.show.name || "");
                                if (best.name && best.name !== pTitle) pTitle = pTitle + " · " + best.name;
                                var pImg = (best.image && (best.image.original || best.image.medium)) || (best.show.image && (best.show.image.original || best.show.image.medium)) || "";
                                var pDesc = String(best.summary || best.show.summary || "").replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim();
                                enrichArtFallback(pTitle, String(best.airtime || ""), pDesc, pImg);
                                return;
                            }
                        }
                    } catch (eTv) {}
                }
                enrichArtFallback(ch.epgTitle || "", ch.epgTimeRange || "", ch.epgDescription || "", ch.epgPosterUrl || "");
            };
            xhrTv.onerror = function() {
                enrichArtFallback(ch.epgTitle || "", ch.epgTimeRange || "", ch.epgDescription || "", ch.epgPosterUrl || "");
            };
            xhrTv.open("GET", "https://api.tvmaze.com/schedule?country=US");
            xhrTv.send();
        };
        var xhrLocalEpg = new XMLHttpRequest();
        xhrLocalEpg.onreadystatechange = function() {
            if (xhrLocalEpg.readyState !== XMLHttpRequest.DONE) return;
            if (!activeLiveChannel || String(activeLiveChannel.id || "") !== expectedId) return;
            if (xhrLocalEpg.status >= 200 && xhrLocalEpg.status < 400 && xhrLocalEpg.responseText) {
                try {
                    var ej = JSON.parse(xhrLocalEpg.responseText);
                    var ejProg = String((ej && (ej.programTitle || ej.epgTitle)) || "");
                    var ejDesc = String((ej && (ej.programDescription || ej.description || ej.epgDescription)) || "");
                    var ejPoster = String((ej && ej.posterUrl) || "");
                    if (ej && (ejProg !== "" || ejPoster !== "" || ejDesc !== "")) {
                        liveEpgData = {
                            title: String(ejProg || ch.epgTitle || ""),
                            timeRange: String((ej && ej.timeRange) || ch.epgTimeRange || ""),
                            description: String(ejDesc || ch.epgDescription || ""),
                            posterUrl: String(ejPoster || ch.epgPosterUrl || ch.backdropUrl || ch.logoUrl || "")
                        };
                        return;
                    }
                } catch (eLe) {}
            }
            runTvmazeEpg();
        };
        xhrLocalEpg.onerror = function() { runTvmazeEpg(); };
        xhrLocalEpg.open("GET", "http://127.0.0.1:3000/api/watched/epg?title=" + encodeURIComponent(String(ch.title || "")) + "&epgTitle=" + encodeURIComponent(String(ch.epgTitle || "")));
        xhrLocalEpg.send();
    }

    function recordLiveBufferStallAndMaybeStepDown() {
        var now = Date.now();
        if (liveStallWindowStart === 0 || (now - liveStallWindowStart) > 10000) {
            liveStallWindowStart = now;
            liveStallCount = 1;
            return;
        }
        liveStallCount += 1;
        if (liveStallCount >= 2) {
            liveStallCount = 0;
            liveStallWindowStart = now;
            var nextCap = preferredStreamBw > 1800000 ? 1800000 : (preferredStreamBw > 900000 ? 900000 : 1200000);
            preferredStreamBw = nextCap;
            if (typeof api !== "undefined" && api.memory) {
                try { api.memory.set("PREFERRED_STREAM_QUALITY_V1", String(nextCap)); } catch (eQ) {}
            }
        }
    }

    function openLiveChannelFullscreen(ch, fastZap) {
        if (!ch || !ch.title) return;
        if (typeof triggerHaptic === "function") triggerHaptic(fastZap ? "toggle" : "launch");
        destroyPreviewPlayer();
        destroyFullscreenPlayer();
        fullscreenVideo = false;
        liveChannelReady = false;
        liveStallCount = 0;
        liveStallWindowStart = 0;
        if (fastZap) {
            liveZapTransition = true;
            liveZapTimer.restart();
        } else {
            liveZapTransition = false;
        }
        activeLiveChannel = ch;
        activeLiveStream = String(ch.streamUrl || ch.proxyHlsUrl || "");
        liveTvFullscreen = true;
        focusZone = "liveTvPlayer";
        recordLiveRecentChannel(ch.id);
        fetchLiveChannelEpgQml(ch);
        showLiveChannelBanner();
        if (typeof api !== "undefined" && api.memory && ch.id) {
            try { api.memory.set("LAST_LIVE_CHANNEL_ID", String(ch.id)); } catch (eLc) {}
        }
        try { liveTvPlayer.play(); } catch (eLp) {}
        if (activeTab === "livetv") rebuildFilteredStream();
    }

    function closeLiveTvFullscreen() {
        if (typeof triggerHaptic === "function") triggerHaptic("bump");
        liveTvFullscreen = false;
        liveZapTransition = false;
        liveChannelReady = false;
        activeLiveStream = "";
        liveBannerTimer.stop();
        liveZapTimer.stop();
        try { liveTvPlayer.stop(); } catch (eLs) {}
        focusZone = "grid";
    }

    function getFilteredLiveChannels() {
        var out = [];
        var g = String(selectedLiveGenre || "all").toLowerCase();
        for (var i = 0; i < liveChannelsAll.length; i++) {
            var ch = liveChannelsAll[i];
            if (!ch) continue;
            if (g === "favorites") {
                if (!isLiveChannelFavorite(ch.id)) continue;
            } else if (g !== "" && g !== "all" && String(ch.genre || "").toLowerCase() !== g) {
                continue;
            }
            if (!matchesLetter(ch.title || "", activeLetter)) continue;
            out.push(ch);
        }
        return sortLiveTvChannelsQml(out);
    }

    function stepLiveChannel(delta) {
        var pool = getFilteredLiveChannels();
        if (pool.length === 0) pool = liveChannelsAll;
        if (pool.length === 0 || !activeLiveChannel) return;
        var curIdx = 0;
        for (var i = 0; i < pool.length; i++) {
            if (pool[i] && pool[i].id === activeLiveChannel.id) { curIdx = i; break; }
        }
        var next = pool[(curIdx + delta + pool.length) % pool.length];
        if (next) openLiveChannelFullscreen(next, true);
    }

    function enterLiveTvMode() {
        if (typeof triggerHaptic === "function") triggerHaptic("launch");
        if (liveChannelsAll.length === 0) {
            fetchWatchedLiveChannels(function(chs) {
                if (chs && chs.length > 0) {
                    var lastId = (typeof api !== "undefined" && api.memory && api.memory.has("LAST_LIVE_CHANNEL_ID")) ? String(api.memory.get("LAST_LIVE_CHANNEL_ID")) : "";
                    var picked = chs[0];
                    if (lastId !== "") {
                        for (var k = 0; k < chs.length; k++) {
                            if (chs[k] && chs[k].id === lastId) { picked = chs[k]; break; }
                        }
                    }
                    openLiveChannelFullscreen(picked, false);
                } else {
                    activeTab = "livetv";
                    categoriesExpanded = false;
                    focusZone = "grid";
                    rebuildFilteredStream();
                }
            });
            return;
        }
        var savedId = (typeof api !== "undefined" && api.memory && api.memory.has("LAST_LIVE_CHANNEL_ID")) ? String(api.memory.get("LAST_LIVE_CHANNEL_ID")) : "";
        var target = liveChannelsAll[0];
        if (savedId !== "") {
            for (var i = 0; i < liveChannelsAll.length; i++) {
                if (liveChannelsAll[i] && liveChannelsAll[i].id === savedId) { target = liveChannelsAll[i]; break; }
            }
        }
        openLiveChannelFullscreen(target, false);
    }

    function fetchAniListAnimeFeed(pageNum, genreName, queryStr, onDone) {
        var vars = { page: Math.max(1, pageNum || 1), perPage: 24 };
        var gql = "query ($page: Int, $perPage: Int" + (genreName ? ", $genre: String" : "") + (queryStr ? ", $search: String" : "") + ") { Page(page: $page, perPage: $perPage) { pageInfo { hasNextPage } media(type: ANIME, sort: POPULARITY_DESC" + (genreName ? ", genre: $genre" : "") + (queryStr ? ", search: $search" : "") + ") { id title { english romaji native } format episodes seasonYear averageScore genres description coverImage { extraLarge large } bannerImage } } }";
        if (genreName) vars.genre = genreName;
        if (queryStr) vars.search = queryStr;
        var xhrA = new XMLHttpRequest();
        xhrA.onreadystatechange = function() {
            if (xhrA.readyState !== XMLHttpRequest.DONE) return;
            var added = [];
            if (xhrA.status >= 200 && xhrA.status < 400 && xhrA.responseText) {
                try {
                    var aj = JSON.parse(xhrA.responseText);
                    var pg = aj && aj.data && aj.data.Page ? aj.data.Page : null;
                    if (pg && pg.pageInfo) hasMoreAnime = Boolean(pg.pageInfo.hasNextPage);
                    var arr = pg && Array.isArray(pg.media) ? pg.media : [];
                    for (var i = 0; i < arr.length; i++) {
                        var n = arr[i];
                        if (!n || !n.id) continue;
                        var t = decodeEntities((n.title && (n.title.english || n.title.romaji || n.title.native)) || "Anime");
                        var poster = (n.coverImage && (n.coverImage.extraLarge || n.coverImage.large)) || "";
                        var back = n.bannerImage || poster;
                        var gs = ["Anime"];
                        if (Array.isArray(n.genres)) {
                            for (var gi = 0; gi < Math.min(2, n.genres.length); gi++) gs.push(String(n.genres[gi]));
                        }
                        var isMov = String(n.format || "").toUpperCase() === "MOVIE";
                        added.push({
                            id: String(n.id),
                            slug: "anime-" + String(n.id),
                            apiSlug: String(n.id),
                            mediaType: isMov ? "movie" : "series",
                            source: "Watched.cx Anime",
                            sourceProvider: "watched",
                            altId: "",
                            altSlug: "",
                            altProvider: "",
                            feedTag: "anime",
                            title: t,
                            year: n.seasonYear ? String(n.seasonYear) : "",
                            rating: n.averageScore ? (Number(n.averageScore) / 10).toFixed(1) : "",
                            genre: gs.join(" / "),
                            thumb: poster || back,
                            backdrop: back || poster,
                            overview: decodeEntities(String(n.description || "").replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim() || (t + " streaming via Watched.cx Anime.")),
                            trailerId: "",
                            dmId: "",
                            pageUrl: "https://watched.cx/anime"
                        });
                    }
                    if (added.length > 0) {
                        var nextAni = animeItems.slice(0);
                        var seenAni = {};
                        var k;
                        for (k = 0; k < nextAni.length; k++) {
                            if (nextAni[k] && nextAni[k].slug) seenAni[nextAni[k].slug] = true;
                        }
                        for (k = 0; k < added.length; k++) {
                            if (added[k] && !seenAni[added[k].slug]) {
                                seenAni[added[k].slug] = true;
                                nextAni.push(added[k]);
                            }
                        }
                        animeItems = nextAni;
                        mergeStreamItems(added);
                    }
                } catch (eA) {}
            }
            if (typeof onDone === "function") onDone(added.length);
        };
        xhrA.onerror = function() { if (typeof onDone === "function") onDone(0); };
        xhrA.open("POST", "https://graphql.anilist.co");
        xhrA.setRequestHeader("Content-Type", "application/json");
        xhrA.setRequestHeader("Accept", "application/json");
        xhrA.send(JSON.stringify({ query: gql, variables: vars }));
    }

    function extractBalancedJsonBlock(text, openPos, openChar, closeChar) {
        if (!text || openPos < 0 || text.charAt(openPos) !== openChar) return "";
        var depth = 0;
        var inStr = false;
        var esc = false;
        for (var i = openPos; i < text.length; i++) {
            var ch = text.charAt(i);
            if (esc) { esc = false; continue; }
            if (ch === "\\" && inStr) { esc = true; continue; }
            if (ch === "\"") { inStr = !inStr; continue; }
            if (!inStr) {
                if (ch === openChar) depth++;
                else if (ch === closeChar) {
                    depth--;
                    if (depth === 0) return text.slice(openPos, i + 1);
                }
            }
        }
        return "";
    }

    function extractJsonAfterMarker(rscText, marker, openChar, closeChar) {
        if (!rscText || !marker) return null;
        var searchFrom = 0;
        while (searchFrom < rscText.length) {
            var idx = rscText.indexOf(marker, searchFrom);
            if (idx < 0) return null;
            var p = idx + marker.length;
            while (p < rscText.length && (rscText.charAt(p) === " " || rscText.charAt(p) === "\t" || rscText.charAt(p) === "\n" || rscText.charAt(p) === "\r")) p++;
            if (rscText.charAt(p) === openChar) {
                var slice = extractBalancedJsonBlock(rscText, p, openChar, closeChar);
                if (slice !== "") {
                    try { return JSON.parse(slice); } catch (eJ2) {}
                }
            }
            searchFrom = idx + marker.length;
        }
        return null;
    }

    function parseM3uPlaylistText(body, outList, seenUrls) {
        if (!body || body.indexOf("#EXTINF") < 0) return;
        var lines = String(body).split(/\r?\n/);
        var curTitle = "";
        var curLogo = "";
        var curGroup = "";
        var curTvgId = "";
        for (var i = 0; i < lines.length && outList.length < 5000; i++) {
            var ln = String(lines[i] || "").trim();
            if (ln.indexOf("#EXTINF:") === 0) {
                var commaPos = ln.lastIndexOf(",");
                curTitle = commaPos >= 0 ? ln.slice(commaPos + 1).trim() : "";
                var logoM = ln.match(/tvg-logo=["']([^"']+)["']/i);
                curLogo = logoM && logoM[1] ? logoM[1].trim() : "";
                var idM = ln.match(/tvg-id=["']([^"']+)["']/i);
                curTvgId = idM && idM[1] ? idM[1].trim() : "";
                var grpM = ln.match(/group-title=["']([^"']+)["']/i);
                curGroup = grpM && grpM[1] ? grpM[1].trim() : "";
            } else if (ln !== "" && ln.indexOf("#") !== 0 && (ln.indexOf("http://") === 0 || ln.indexOf("https://") === 0)) {
                if (!seenUrls[ln]) {
                    seenUrls[ln] = true;
                    var cleanT = decodeEntities(curTitle || ("Live Channel #" + (outList.length + 1)))
                        .replace(/\(\s*\d+p\s*\)/gi, "")
                        .replace(/\[\s*Not 24\/7\s*\]/gi, "")
                        .replace(/\[\s*Geo-blocked\s*\]/gi, "")
                        .replace(/\s+/g, " ")
                        .trim();
                    var tl = (cleanT + " " + curGroup).toLowerCase();
                    var gName = "Entertainment";
                    if (isNbaLiveChannelQml(cleanT, curGroup) || tl.indexOf("sport") >= 0 || tl.indexOf("espn") >= 0 || tl.indexOf("fox sports") >= 0 || tl.indexOf("nfl") >= 0 || tl.indexOf("nba") >= 0 || tl.indexOf("deport") >= 0 || tl.indexOf("futbol") >= 0 || tl.indexOf("fútbol") >= 0 || tl.indexOf("tudn") >= 0) gName = "Sports";
                    else if (tl.indexOf("news") >= 0 || tl.indexOf("cnn") >= 0 || tl.indexOf("bbc") >= 0 || tl.indexOf("notic") >= 0 || tl.indexOf("telemundo") >= 0 || tl.indexOf("univision") >= 0) gName = "News";
                    else if (tl.indexOf("kid") >= 0 || tl.indexOf("cartoon") >= 0 || tl.indexOf("disney") >= 0 || tl.indexOf("nick") >= 0 || tl.indexOf("infant") >= 0) gName = "Kids & Cartoons";
                    outList.push({
                        id: "m3u-" + outList.length,
                        tvgId: curTvgId,
                        title: cleanT,
                        subtitle: decodeEntities(curGroup || gName) + " · LIVE TV",
                        genre: gName,
                        isLiveSport: gName === "Sports",
                        logoUrl: curLogo,
                        backdropUrl: curLogo,
                        epgTitle: "",
                        epgTimeRange: "",
                        epgDescription: "",
                        epgPosterUrl: "",
                        streamUrl: ln,
                        proxyHlsUrl: ln
                    });
                }
                curTitle = ""; curLogo = ""; curGroup = ""; curTvgId = "";
            }
        }
    }

    function fetchWatchedLiveChannels(onDone) {
        if (liveChannelsBusy) return;
        liveChannelsBusy = true;
        var finished = false;
        var finishLive = function(list) {
            if (finished) return;
            finished = true;
            liveChannelsBusy = false;
            var sorted = sortLiveTvChannelsQml(Array.isArray(list) ? list : []);
            if (sorted.length > 0) {
                liveChannelsAll = sorted;
                liveTvNeedsAuth = false;
                if (activeTab === "livetv") rebuildFilteredStream();
            }
            if (typeof onDone === "function") onDone(sorted);
        };
        var parseSchedulePayload = function(txt) {
            var outSports = [];
            var outChannels = [];
            try {
                var j = JSON.parse(txt);
                if (j && Array.isArray(j.items)) {
                    for (var ji = 0; ji < j.items.length; ji++) {
                        var ch = j.items[ji];
                        if (!ch) continue;
                        if (ch.isLiveSport) outSports.push(ch);
                        else outChannels.push(ch);
                    }
                    return outSports.concat(outChannels);
                }
            } catch (eJ) {}
            return [];
        };
        var runPublicM3uLiveTvFallback = function(seedItems) {
            var playlists = [
                "https://iptv-org.github.io/iptv/countries/us.m3u",
                "https://iptv-org.github.io/iptv/languages/spa.m3u"
            ];
            var pendingM3u = playlists.length;
            var collected = Array.isArray(seedItems) ? seedItems.slice(0) : [];
            var seenStreams = {};
            for (var si0 = 0; si0 < collected.length; si0++) {
                if (collected[si0] && collected[si0].title) {
                    seenStreams[String(collected[si0].title).toLowerCase()] = true;
                }
            }
            var doneOneM3u = function() {
                pendingM3u--;
                if (pendingM3u <= 0) {
                    if (collected.length > 0) {
                        finishLive(collected);
                    } else {
                        liveTvNeedsAuth = true;
                        finishLive([]);
                    }
                }
            };
            for (var pi = 0; pi < playlists.length; pi++) {
                (function(m3uUrl) {
                    var xhrM = new XMLHttpRequest();
                    xhrM.onreadystatechange = function() {
                        if (xhrM.readyState !== XMLHttpRequest.DONE) return;
                        if (xhrM.status >= 200 && xhrM.status < 400 && xhrM.responseText) {
                            parseM3uPlaylistText(xhrM.responseText, collected, seenStreams);
                        }
                        doneOneM3u();
                    };
                    xhrM.onerror = function() { doneOneM3u(); };
                    xhrM.open("GET", m3uUrl);
                    xhrM.send();
                })(playlists[pi]);
            }
        };
        var runDirectWatchedLiveFallback = function() {
            var xhrW = new XMLHttpRequest();
            xhrW.onreadystatechange = function() {
                if (xhrW.readyState !== XMLHttpRequest.DONE) return;
                var seedCombined = [];
                if (xhrW.status >= 200 && xhrW.status < 400 && xhrW.responseText && xhrW.responseText.indexOf("\"leases\"") >= 0) {
                    var body = xhrW.responseText;
                    try {
                        var sched = extractJsonAfterMarker(body, "\"schedule\":", "[", "]") || [];
                        var leases = extractJsonAfterMarker(body, "\"leases\":", "{", "}") || {};
                        var featArr = extractJsonAfterMarker(body, "\"featured\":", "[", "]") || [];
                        var featIds = {};
                        for (var fi = 0; fi < featArr.length; fi++) {
                            if (featArr[fi] && featArr[fi].event && featArr[fi].event.id) {
                                featIds[String(featArr[fi].event.id)] = featArr[fi].event;
                            }
                        }
                        var spItems = [];
                        var tvItems = [];
                        for (var i = 0; i < sched.length; i++) {
                            var ev = sched[i];
                            if (!ev || !Array.isArray(ev.sources)) continue;
                            var streamUrl = "";
                            var logoHint = "";
                            for (var si = 0; si < ev.sources.length; si++) {
                                var srcObj = ev.sources[si];
                                var pk = srcObj && (srcObj.playbackId !== undefined ? String(srcObj.playbackId) : String(srcObj.streamUrl || ""));
                                if (pk && leases[pk] && leases[pk].url) {
                                    streamUrl = String(leases[pk].url);
                                    logoHint = String(srcObj.logo || "");
                                    break;
                                }
                            }
                            if (streamUrl === "") continue;
                            var sg = String(ev.sportGroup || ev.sport || "").toLowerCase();
                            var isTv = (sg === "all" || String(ev.id || "").indexOf("live-") === 0);
                            if (!isTv) {
                                if (!ev.isLive && String(ev.status || "").toLowerCase() !== "in") continue;
                                var featEv = featIds[String(ev.id || "")];
                                var spArt = (featEv && featEv.eventArtUrl) ? String(featEv.eventArtUrl) : "";
                                var spLogo = String((ev.home && ev.home.logo) || (ev.away && ev.away.logo) || spArt || "");
                                if (spLogo.indexOf("/") === 0) spLogo = "https://watched.cx" + spLogo;
                                spItems.push({
                                    id: "sport-" + String(ev.id),
                                    title: decodeEntities(ev.title || ev.shortName || "Live Sports"),
                                    subtitle: String(ev.league || ev.sportGroup || "LIVE SPORTS").toUpperCase() + (ev.statusDetail ? (" · " + ev.statusDetail) : ""),
                                    genre: "Live Sports",
                                    isLiveSport: true,
                                    isFeaturedHeadline: Boolean(featEv),
                                    logoUrl: spLogo,
                                    backdropUrl: spArt.indexOf("/") === 0 ? ("https://watched.cx" + spArt) : (spArt || spLogo),
                                    streamUrl: streamUrl,
                                    proxyHlsUrl: streamUrl
                                });
                            } else {
                                var titleStr = decodeEntities(ev.title || (ev.home && ev.home.name) || ev.shortName || "Live Channel");
                                var tl = titleStr.toLowerCase();
                                var gName = "Entertainment";
                                if (tl.indexOf("cartoon") >= 0 || tl.indexOf("disney") >= 0 || tl.indexOf("nick") >= 0) gName = "Kids & Cartoons";
                                else if (tl.indexOf("news") >= 0 || tl.indexOf("cnn") >= 0 || tl.indexOf("msnbc") >= 0 || tl.indexOf("bbc") >= 0) gName = "News";
                                else if (tl.indexOf("espn") >= 0 || tl.indexOf("sport") >= 0 || tl.indexOf("nfl") >= 0 || tl.indexOf("nba") >= 0 || tl.indexOf("fs1") >= 0) gName = "Sports";
                                var chLogo = String((ev.home && ev.home.logo) || logoHint || "");
                                if (chLogo.indexOf("/") === 0) chLogo = "https://watched.cx" + chLogo;
                                tvItems.push({
                                    id: "tv-" + String(ev.id),
                                    title: titleStr,
                                    subtitle: gName + " · LIVE",
                                    genre: gName,
                                    isLiveSport: false,
                                    logoUrl: chLogo,
                                    backdropUrl: chLogo,
                                    streamUrl: streamUrl,
                                    proxyHlsUrl: streamUrl
                                });
                            }
                        }
                        spItems.sort(function(a, b) {
                            if (a.isFeaturedHeadline !== b.isFeaturedHeadline) return a.isFeaturedHeadline ? -1 : 1;
                            return 0;
                        });
                        seedCombined = spItems.concat(tvItems);
                    } catch (eW) {}
                }
                runPublicM3uLiveTvFallback(seedCombined);
            };
            xhrW.onerror = function() { runPublicM3uLiveTvFallback([]); };
            xhrW.open("GET", "https://watched.cx/live");
            xhrW.setRequestHeader("RSC", "1");
            xhrW.send();
        };
        // Attempt local SuperNS2 backend first if running on localhost preview, then Watched live RSC + iptv-org public M3U fallback for .zip on device
        var xhrLocal = new XMLHttpRequest();
        xhrLocal.onreadystatechange = function() {
            if (xhrLocal.readyState !== XMLHttpRequest.DONE) return;
            if (xhrLocal.status >= 200 && xhrLocal.status < 400 && xhrLocal.responseText) {
                var parsedLocal = parseSchedulePayload(xhrLocal.responseText);
                if (parsedLocal.length > 0) { finishLive(parsedLocal); return; }
            }
            runDirectWatchedLiveFallback();
        };
        xhrLocal.onerror = function() {
            runDirectWatchedLiveFallback();
        };
        xhrLocal.open("GET", "http://127.0.0.1:3000/api/watched/live");
        xhrLocal.send();
    }

    function seekFullscreenRelative(deltaMs) {
        if (!fullscreenVideo) return;
        wakePlayerOsd();
        try {
            if (fullscreenVideoPlayer && fullscreenVideoPlayer.seekable && fullscreenVideoPlayer.duration > 0) {
                var nextPos = Math.max(0, Math.min(fullscreenVideoPlayer.duration - 500, fullscreenVideoPlayer.position + deltaMs));
                fullscreenVideoPlayer.seek(nextPos);
            }
        } catch (e) {}
    }

    function toggleFullscreenPlayPause() {
        if (!fullscreenVideo) return;
        wakePlayerOsd();
        try {
            if (fullscreenVideoPlayer.playbackState === MediaPlayer.PlayingState) {
                fullscreenVideoPlayer.pause();
            } else {
                fullscreenVideoPlayer.play();
            }
        } catch (e) {}
    }

    function startCassetteScrub(dir) {
        if (!fullscreenVideo) return;
        scrubDirection = dir;
        wakePlayerOsd();
        if (dir !== 0 && !cassetteScrubTimer.running) cassetteScrubTimer.start();
        else if (dir === 0) cassetteScrubTimer.stop();
    }

    function stopCassetteScrub() {
        scrubDirection = 0;
        cassetteScrubTimer.stop();
    }

    Timer {
        id: cassetteScrubTimer
        interval: 65
        repeat: true
        onTriggered: {
            if (!browserRoot.fullscreenVideo || browserRoot.scrubDirection === 0) {
                stop();
                return;
            }
            browserRoot.wakePlayerOsd();
            try {
                if (fullscreenVideoPlayer && fullscreenVideoPlayer.seekable && fullscreenVideoPlayer.duration > 0) {
                    var step = browserRoot.scrubDirection * 2400;
                    var nextP = Math.max(0, Math.min(fullscreenVideoPlayer.duration - 400, fullscreenVideoPlayer.position + step));
                    fullscreenVideoPlayer.seek(nextP);
                }
            } catch (e) {}
        }
    }

    function playEpisodeOffset(delta) {
        if (!episodesModel || episodesModel.count === 0) return;
        var nextIdx = selectedEpisodeIdx + delta;
        if (nextIdx < 0 || nextIdx >= episodesModel.count) return;
        var ep = episodesModel.get(nextIdx);
        if (!ep || !ep.eid) return;
        selectedEpisodeIdx = nextIdx;
        detailPlayUrl = "";
        streamsLoading = true;
        fullscreenPending = true;
        fullscreenStatusText = tr("Loading episode ") + (nextIdx + 1) + "...";
        stopCassetteScrub();
        wakePlayerOsd();
        loadPlayerSourcesByPostId(ep.eid, detailItem.title, true, detailItem.sourceProvider || "lamovie");
    }

    function loadSavedFavorites() {
        var raw = (typeof api !== "undefined" && api.memory && api.memory.has("BROWSER_FAVORITES")) ? String(api.memory.get("BROWSER_FAVORITES")) : "[]";
        var arr = [];
        try {
            var parsed = JSON.parse(raw);
            if (Array.isArray(parsed)) arr = parsed;
        } catch (e) { arr = []; }
        savedFavorites = arr;
    }

    function loadSavedDownloads() {
        var raw = (typeof api !== "undefined" && api.memory && api.memory.has("NETFLIX_DOWNLOADS")) ? String(api.memory.get("NETFLIX_DOWNLOADS")) : "[]";
        var arr = [];
        try {
            var parsed = JSON.parse(raw);
            if (Array.isArray(parsed)) arr = parsed;
        } catch (e) { arr = []; }
        savedDownloads = arr;
    }

    function isDownloadedItem(slugOrUrl) {
        for (var i = 0; i < savedDownloads.length; i++) {
            var it = savedDownloads[i];
            if (it && (it.slug === slugOrUrl || it.url === slugOrUrl)) return true;
        }
        return false;
    }

    function toggleDownloadItem() {
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        var target = detailOpen ? detailItem : (pageStreamModel.count > 0 && gridIndex < pageStreamModel.count ? pageStreamModel.get(gridIndex) : null);
        if (!target) return;
        var key = String(target.slug || target.pageUrl || target.title || "");
        if (key === "") return;
        var dlDir = (typeof settings !== "undefined" && settings.downloadsLocation) ? String(settings.downloadsLocation) : "/storage/emulated/0/Download/ParadiseTV";
        var next = [];
        var found = false;
        for (var i = 0; i < savedDownloads.length; i++) {
            var d = savedDownloads[i];
            if (!d) continue;
            if (d.slug === key || d.url === key) { found = true; }
            else { next.push(d); }
        }
        if (!found) {
            next.unshift({
                id: String(target.id || ""),
                slug: String(target.slug || key),
                apiSlug: String(target.apiSlug || ""),
                url: String(target.pageUrl || key),
                label: String(target.title || key),
                title: String(target.title || key),
                mediaType: String(target.mediaType || "movie"),
                source: String(target.source || "LaMovie"),
                sourceProvider: String(target.sourceProvider || "lamovie"),
                altId: String(target.altId || ""),
                altSlug: String(target.altSlug || ""),
                altProvider: String(target.altProvider || ""),
                year: String(target.year || ""),
                rating: String(target.rating || ""),
                genre: String(target.genre || ""),
                thumb: String(target.thumb || ""),
                backdrop: String(target.backdrop || target.thumb || ""),
                overview: String(target.overview || ""),
                trailerId: String(target.trailerId || ""),
                dmId: String(target.dmId || ""),
                pageUrl: String(target.pageUrl || key),
                savedDir: dlDir,
                savedAt: Date.now()
            });
        }
        savedDownloads = next;
        if (typeof api !== "undefined" && api.memory) {
            try { api.memory.set("NETFLIX_DOWNLOADS", JSON.stringify(next)); } catch (eD) {}
        }
        if (activeTab === "downloads") rebuildFilteredStream();
    }

    function loadContinueWatching() {
        var raw = (typeof api !== "undefined" && api.memory && api.memory.has("NETFLIX_HISTORY")) ? String(api.memory.get("NETFLIX_HISTORY")) : "[]";
        var arr = [];
        try {
            var parsed = JSON.parse(raw);
            if (Array.isArray(parsed)) arr = parsed;
        } catch (e) { arr = []; }
        continueWatching = arr;
    }

    function recordContinueWatching(item) {
        if (!item || !item.title) return;
        var key = String(item.slug || item.pageUrl || item.title);
        var next = [{
            id: String(item.id || ""),
            slug: key,
            apiSlug: String(item.apiSlug || ""),
            mediaType: String(item.mediaType || "movie"),
            source: String(item.source || "LaMovie"),
            sourceProvider: String(item.sourceProvider || "lamovie"),
            altId: String(item.altId || ""),
            altSlug: String(item.altSlug || ""),
            altProvider: String(item.altProvider || ""),
            title: String(item.title || ""),
            year: String(item.year || ""),
            rating: String(item.rating || ""),
            genre: String(item.genre || ""),
            thumb: String(item.thumb || item.backdrop || ""),
            backdrop: String(item.backdrop || item.thumb || ""),
            overview: String(item.overview || ""),
            trailerId: String(item.trailerId || ""),
            dmId: String(item.dmId || ""),
            pageUrl: String(item.pageUrl || "https://lamovie.org")
        }];
        for (var i = 0; i < continueWatching.length && next.length < 24; i++) {
            var cur = continueWatching[i];
            if (cur && cur.slug !== key) next.push(cur);
        }
        continueWatching = next;
        if (typeof api !== "undefined" && api.memory) {
            try { api.memory.set("NETFLIX_HISTORY", JSON.stringify(next)); } catch (e) {}
        }
    }

    function isFavoriteItem(slugOrUrl) {
        for (var i = 0; i < savedFavorites.length; i++) {
            var it = savedFavorites[i];
            if (it && (it.slug === slugOrUrl || it.url === slugOrUrl)) return true;
        }
        return false;
    }

    function toggleFavorite() {
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        var target = detailOpen ? detailItem : (pageStreamModel.count > 0 && gridIndex < pageStreamModel.count ? pageStreamModel.get(gridIndex) : null);
        if (!target) return;
        var key = String(target.slug || target.pageUrl || target.title || "");
        if (key === "") return;
        var next = [];
        var found = false;
        for (var i = 0; i < savedFavorites.length; i++) {
            var f = savedFavorites[i];
            if (!f) continue;
            if (f.slug === key || f.url === key) { found = true; }
            else { next.push(f); }
        }
        if (!found) {
            next.unshift({
                id: String(target.id || ""),
                slug: String(target.slug || key),
                apiSlug: String(target.apiSlug || ""),
                url: String(target.pageUrl || key),
                label: String(target.title || key),
                title: String(target.title || key),
                mediaType: String(target.mediaType || "movie"),
                source: String(target.source || "LaMovie"),
                sourceProvider: String(target.sourceProvider || "lamovie"),
                altId: String(target.altId || ""),
                altSlug: String(target.altSlug || ""),
                altProvider: String(target.altProvider || ""),
                year: String(target.year || ""),
                rating: String(target.rating || ""),
                genre: String(target.genre || ""),
                thumb: String(target.thumb || ""),
                backdrop: String(target.backdrop || target.thumb || ""),
                overview: String(target.overview || ""),
                trailerId: String(target.trailerId || ""),
                dmId: String(target.dmId || ""),
                pageUrl: String(target.pageUrl || key)
            });
        }
        savedFavorites = next;
        if (typeof api !== "undefined" && api.memory) {
            api.memory.set("BROWSER_FAVORITES", JSON.stringify(next));
        }
        if (activeTab === "favorites") rebuildFilteredStream();
    }

    function normalizeMediaImage(rawPath, siteOrigin) {
        var p = String(rawPath || "").trim();
        if (p === "") return "";
        if (p.indexOf("http://") === 0 || p.indexOf("https://") === 0) return p;
        if (p.indexOf("//") === 0) return "https:" + p;
        if (siteOrigin === "fanpelis") {
            return "https://fanpelis.to/wp-content/uploads" + (p.indexOf("/") === 0 ? p : "/" + p);
        }
        return "https://lamovie.org/wp-content/uploads" + (p.indexOf("/") === 0 ? p : "/" + p);
    }

    function parseProviderList(jsonText, mediaType, providerName) {
        var out = [];
        var isFp = (providerName === "fanpelis");
        var totalPagesOut = 0;
        try {
            var parsed = JSON.parse(jsonText);
            if (parsed && parsed.data && parsed.data.pagination) {
                var pg = parsed.data.pagination;
                totalPagesOut = parseInt(pg.last_page || pg.totalPages || pg.total_pages || 0, 10) || 0;
            }
            var posts = (parsed && parsed.data && Array.isArray(parsed.data.posts)) ? parsed.data.posts
                      : (parsed && Array.isArray(parsed.posts) ? parsed.posts
                      : (Array.isArray(parsed) ? parsed : []));
            for (var i = 0; i < posts.length; i++) {
                var p = posts[i];
                if (!p) continue;
                var pid = String(p._id || p.id || p.slug || i);
                var title = decodeEntities(p.title || p.name || "");
                if (title === "") continue;
                var rawType = String(p.type || p.post_type || "").toLowerCase();
                var resolvedType = (rawType === "tvshows" || rawType === "series" || mediaType === "series") ? "series" : "movie";
                var imgs = p.images || {};
                var poster = normalizeMediaImage(imgs.poster || p.poster || p.image || "", providerName);
                var back = normalizeMediaImage(imgs.backdrop || p.backdrop || imgs.poster || p.poster || "", providerName);
                var yr = p.release_date ? String(p.release_date).slice(0, 4) : (p.year ? String(p.year) : "");
                var rate = p.rating ? String(p.rating) : (p.vote_average ? Number(p.vote_average).toFixed(1) : "");
                var gmap = isFp ? fanpelisGenreMap : lamovieGenreMap;
                var genreStr = resolvedType === "series" ? "Series" : "Películas";
                if (Array.isArray(p.genres) && p.genres.length > 0) {
                    var gnames = [];
                    for (var g = 0; g < Math.min(3, p.genres.length); g++) {
                        var gv = p.genres[g];
                        var gName = "";
                        if (typeof gv === "number" || typeof gv === "string") {
                            gName = gmap[String(gv)] || lamovieGenreMap[String(gv)] || (typeof gv === "string" && isNaN(Number(gv)) ? gv : "");
                        } else if (gv && gv.name) {
                            gName = String(gv.name);
                        }
                        if (gName !== "") gnames.push(gName);
                    }
                    if (gnames.length > 0) genreStr = gnames.join(" / ");
                }
                var slugVal = String(p.slug || pid);
                var prefix = isFp ? "fp-" : "lm-";
                var originBase = isFp ? "https://fanpelis.to/" : "https://lamovie.org/";
                out.push({
                    id: pid,
                    slug: prefix + resolvedType + "-" + pid,
                    apiSlug: slugVal,
                    mediaType: resolvedType,
                    source: isFp ? "Fanpelis" : "LaMovie",
                    sourceProvider: isFp ? "fanpelis" : "lamovie",
                    altId: "",
                    altSlug: "",
                    altProvider: "",
                    feedTag: "",
                    title: title,
                    year: yr,
                    rating: rate,
                    genre: genreStr,
                    thumb: poster || back,
                    backdrop: back || poster,
                    overview: decodeEntities(p.overview || p.description || (title + " disponible en streaming HD.")),
                    trailerId: String(p.trailer || p.youtube_id || ""),
                    dmId: "",
                    pageUrl: originBase + (resolvedType === "series" ? "series/" : "peliculas/") + slugVal + "/"
                });
            }
        } catch (e) {}
        return { items: out, totalPages: totalPagesOut };
    }

    function buildMovieDeckImage(rel, isBackdrop) {
        var clean = String(rel || "").trim();
        if (clean === "") return "";
        if (clean.indexOf("http://") === 0 || clean.indexOf("https://") === 0) return clean;
        if (clean.indexOf("//") === 0) return "https:" + clean;
        return (isBackdrop ? "https://image.tmdb.org/t/p/w780" : "https://image.tmdb.org/t/p/w500") + (clean.indexOf("/") === 0 ? clean : "/" + clean);
    }

    function parseTmdbList(jsonText, fallbackType, feedTagName, sourceOverride) {
        var out = [];
        var totalPagesOut = 0;
        var isBinge = (sourceOverride === "bingebang");
        var srcName = isBinge ? "BingeBang" : "Watched.cx";
        var provName = isBinge ? "bingebang" : "watched";
        var slugPref = isBinge ? "bb-" : "wt-";
        var originBase = isBinge ? "https://bingebang.sx/" : "https://watched.cx/browse/";
        var tmdbGenreNames = {
            "28": "Acción", "12": "Aventura", "16": "Animación", "35": "Comedia", "80": "Crimen",
            "99": "Documental", "18": "Drama", "10751": "Familia", "14": "Fantasía", "36": "Historia",
            "27": "Terror", "10402": "Música", "9648": "Misterio", "10749": "Romance", "878": "Ciencia Ficción",
            "53": "Suspense", "10752": "Bélica", "37": "Western", "10759": "Action & Adventure",
            "10762": "Kids", "10765": "Sci-Fi & Fantasy"
        };
        try {
            var parsed = JSON.parse(jsonText);
            var posts = (parsed && Array.isArray(parsed.results)) ? parsed.results : (Array.isArray(parsed) ? parsed : []);
            totalPagesOut = parseInt(parsed && parsed.total_pages ? parsed.total_pages : 0, 10) || 0;
            for (var i = 0; i < posts.length; i++) {
                var p = posts[i];
                if (!p || p.media_type === "person") continue;
                var pid = String(p.id || "");
                var title = decodeEntities(p.title || p.name || p.original_title || p.original_name || "");
                if (title === "" || pid === "") continue;
                var isSer = (p.media_type === "tv") || (!p.title && Boolean(p.name)) || (fallbackType === "series");
                var resolvedType = isSer ? "series" : "movie";
                var poster = buildMovieDeckImage(p.poster_path || "", false);
                var back = buildMovieDeckImage(p.backdrop_path || p.poster_path || "", true);
                var relStr = String(p.release_date || p.first_air_date || "");
                var ym = relStr.match(/(19|20)\d{2}/) || title.match(/(19|20)\d{2}/);
                var yr = ym ? ym[0] : "";
                var rate = (p.vote_average !== undefined && p.vote_average !== null && Number(p.vote_average) > 0) ? Number(p.vote_average).toFixed(1) : "";
                var genreStr = (feedTagName === "anime") ? "Anime" : (isSer ? "Series" : "Películas");
                if (Array.isArray(p.genre_ids) && p.genre_ids.length > 0) {
                    var gn = feedTagName === "anime" ? ["Anime"] : [];
                    for (var g = 0; g < Math.min(3, p.genre_ids.length); g++) {
                        var gLbl = tmdbGenreNames[String(p.genre_ids[g])];
                        if (gLbl && gn.indexOf(gLbl) < 0) gn.push(gLbl);
                    }
                    if (gn.length > 0) genreStr = gn.join(" / ");
                }
                var absPage = originBase + (isSer ? "tv/" : "movie/") + pid;
                out.push({
                    id: pid,
                    slug: slugPref + resolvedType + "-" + pid,
                    apiSlug: pid,
                    mediaType: resolvedType,
                    source: srcName,
                    sourceProvider: provName,
                    altId: "",
                    altSlug: "",
                    altProvider: "",
                    feedTag: String(feedTagName || ""),
                    title: title,
                    year: yr,
                    rating: rate,
                    genre: genreStr,
                    thumb: poster || back,
                    backdrop: back || poster,
                    overview: decodeEntities(p.overview || (title + " available on " + srcName + ".")),
                    trailerId: "",
                    dmId: "",
                    pageUrl: absPage
                });
            }
        } catch (e) {}
        return { items: out, totalPages: totalPagesOut };
    }

    function appendSectionPool(added, targetPropName) {
        if (!added || added.length === 0) return;
        var cur = targetPropName === "estrenos" ? estrenosItems.slice(0) : tendenciasItems.slice(0);
        var seen = {};
        var i;
        for (i = 0; i < cur.length; i++) {
            if (cur[i] && cur[i].slug) seen[cur[i].slug] = true;
        }
        for (i = 0; i < added.length; i++) {
            if (added[i] && added[i].slug && !seen[added[i].slug]) {
                seen[added[i].slug] = true;
                cur.push(added[i]);
            }
        }
        if (targetPropName === "estrenos") estrenosItems = cur;
        else tendenciasItems = cur;
    }

    function mergeStreamItems(added) {
        if (!added || added.length === 0) return;
        var merged = [];
        var bySlug = {};
        var byTitleKey = {};
        var i;
        for (i = 0; i < allStreamItems.length; i++) {
            var existing = allStreamItems[i];
            if (!existing || existing.mediaType === "youtube") continue;
            merged.push(existing);
        }
        for (i = 0; i < merged.length; i++) {
            var cur = merged[i];
            bySlug[cur.slug] = i;
            var tk = cur.mediaType + "::" + normalizeMediaTitleKey(cur.title) + "::" + String(cur.year || "");
            byTitleKey[tk] = i;
            var tkNoYr = cur.mediaType + "::" + normalizeMediaTitleKey(cur.title);
            if (byTitleKey[tkNoYr] === undefined) byTitleKey[tkNoYr] = i;
        }
        for (var j = 0; j < added.length; j++) {
            var item = added[j];
            if (!item || !item.slug || item.mediaType === "youtube") continue;
            if (bySlug[item.slug] !== undefined) {
                var sIdx = bySlug[item.slug];
                if ((!merged[sIdx].thumb || merged[sIdx].thumb === "") && item.thumb) merged[sIdx].thumb = item.thumb;
                if ((!merged[sIdx].backdrop || merged[sIdx].backdrop === "") && item.backdrop) merged[sIdx].backdrop = item.backdrop;
                if (item.feedTag && String(merged[sIdx].feedTag || "").indexOf(item.feedTag) < 0) {
                    merged[sIdx].feedTag = String(merged[sIdx].feedTag || "") + " " + item.feedTag;
                }
                continue;
            }
            var exactKey = item.mediaType + "::" + normalizeMediaTitleKey(item.title) + "::" + String(item.year || "");
            var fallbackKey = item.mediaType + "::" + normalizeMediaTitleKey(item.title);
            var dedupIdx = byTitleKey[exactKey];
            if (dedupIdx === undefined && item.year === "") dedupIdx = byTitleKey[fallbackKey];
            if (dedupIdx !== undefined) {
                var target = merged[dedupIdx];
                if (target.sourceProvider !== item.sourceProvider) {
                    if (target.altId === "") {
                        target.altId = item.id;
                        target.altSlug = item.apiSlug || item.slug;
                        target.altProvider = item.sourceProvider;
                    }
                    if (String(target.source || "").indexOf(item.source || "") < 0) {
                        target.source = String(target.source || "LaMovie") + " · " + String(item.source || "");
                    }
                }
                if (item.feedTag && String(target.feedTag || "").indexOf(item.feedTag) < 0) {
                    target.feedTag = String(target.feedTag || "") + " " + item.feedTag;
                }
                if ((!target.thumb || target.thumb === "") && item.thumb) target.thumb = item.thumb;
                if ((!target.backdrop || target.backdrop === "") && item.backdrop) target.backdrop = item.backdrop;
                if ((!target.overview || target.overview.indexOf("disponible en streaming") >= 0) && item.overview) target.overview = item.overview;
                if (target.trailerId === "" && item.trailerId) target.trailerId = item.trailerId;
            } else {
                var newIdx = merged.length;
                bySlug[item.slug] = newIdx;
                var nk = item.mediaType + "::" + normalizeMediaTitleKey(item.title) + "::" + String(item.year || "");
                byTitleKey[nk] = newIdx;
                var nk2 = item.mediaType + "::" + normalizeMediaTitleKey(item.title);
                if (byTitleKey[nk2] === undefined) byTitleKey[nk2] = newIdx;
                merged.push(item);
            }
        }
        allStreamItems = merged;
        if (typeof api !== "undefined" && api.memory && merged.length > 4) {
            try {
                api.memory.set("STREAM_CACHE_V6", JSON.stringify({ ts: Date.now(), items: merged.slice(0, 320) }));
            } catch (eC) {}
        }
        rebuildFilteredStream();
    }

    function getActiveGenreIds(provider) {
        if (activeTab !== "genre") return "";
        for (var i = 0; i < genreNavItems.length; i++) {
            var it = genreNavItems[i];
            if (it && it.genre === selectedGenre) {
                return provider === "fanpelis" ? (it.fpIds || "") : (it.lmIds || "");
            }
        }
        return "";
    }

    function fetchLaMovieFeed(endpoint, mediaType, onDone) {
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            var addedCount = 0;
            if (xhr.status >= 200 && xhr.status < 400 && xhr.responseText) {
                var parsed = parseProviderList(xhr.responseText, mediaType, "lamovie");
                if (parsed.totalPages > 0) lamovieMaxPages = parsed.totalPages;
                addedCount = parsed.items.length;
                if (addedCount > 0) mergeStreamItems(parsed.items);
            }
            if (typeof onDone === "function") onDone(addedCount);
        };
        xhr.onerror = function() { if (typeof onDone === "function") onDone(0); };
        xhr.open("GET", "https://lamovie.org/wp-api/v1/" + endpoint);
        xhr.setRequestHeader("Accept", "application/json");
        xhr.send();
    }

    function fetchFanpelisFeed(endpoint, mediaType, onDone) {
        var xhrF = new XMLHttpRequest();
        xhrF.onreadystatechange = function() {
            if (xhrF.readyState !== XMLHttpRequest.DONE) return;
            var addedCount = 0;
            if (xhrF.status >= 200 && xhrF.status < 400 && xhrF.responseText) {
                var parsed = parseProviderList(xhrF.responseText, mediaType, "fanpelis");
                if (parsed.totalPages > 0) fanpelisMaxPages = parsed.totalPages;
                addedCount = parsed.items.length;
                if (addedCount > 0) mergeStreamItems(parsed.items);
            }
            if (typeof onDone === "function") onDone(addedCount);
        };
        xhrF.onerror = function() { if (typeof onDone === "function") onDone(0); };
        xhrF.open("GET", "https://fanpelis.to/api/rest/" + endpoint);
        xhrF.setRequestHeader("Accept", "application/json");
        xhrF.send();
    }

    function fetchTmdbFeed(endpoint, mediaType, feedTagName, onDone, sourceOverride) {
        var xhrC = new XMLHttpRequest();
        xhrC.onreadystatechange = function() {
            if (xhrC.readyState !== XMLHttpRequest.DONE) return;
            var addedCount = 0;
            if (xhrC.status >= 200 && xhrC.status < 400 && xhrC.responseText) {
                var parsedC = parseTmdbList(xhrC.responseText, mediaType, feedTagName, sourceOverride || "watched");
                if (parsedC.totalPages > 0) {
                    if (endpoint.indexOf("discover/movie") === 0) tmdbMaxMoviePages = Math.min(500, Math.max(tmdbMaxMoviePages, parsedC.totalPages));
                    else if (endpoint.indexOf("discover/tv") === 0) tmdbMaxSeriesPages = Math.min(500, Math.max(tmdbMaxSeriesPages, parsedC.totalPages));
                }
                addedCount = parsedC.items.length;
                if (addedCount > 0) {
                    if (feedTagName === "estrenos" || feedTagName === "tendencias") {
                        appendSectionPool(parsedC.items, feedTagName);
                    } else if (feedTagName === "anime") {
                        var curA = animeItems.slice(0);
                        var seenA = {};
                        for (var ai1 = 0; ai1 < curA.length; ai1++) {
                            if (curA[ai1] && curA[ai1].slug) seenA[curA[ai1].slug] = true;
                        }
                        for (var ai2 = 0; ai2 < parsedC.items.length; ai2++) {
                            if (parsedC.items[ai2] && !seenA[parsedC.items[ai2].slug]) {
                                seenA[parsedC.items[ai2].slug] = true;
                                curA.push(parsedC.items[ai2]);
                            }
                        }
                        animeItems = curA;
                    }
                    mergeStreamItems(parsedC.items);
                }
            }
            if (typeof onDone === "function") onDone(addedCount);
        };
        xhrC.onerror = function() { if (typeof onDone === "function") onDone(0); };
        var sep = endpoint.indexOf("?") >= 0 ? "&" : "?";
        xhrC.open("GET", "https://api.themoviedb.org/3/" + endpoint + sep + "api_key=4803cc94c4172a32fc2851dda48d254f&language=en-US");
        xhrC.setRequestHeader("Accept", "application/json");
        xhrC.send();
    }

    function fetchBingeBangFeed(kind, pageNum, onDone) {
        var mediaType = kind === "tv" ? "series" : "movie";
        var xhrB = new XMLHttpRequest();
        xhrB.onreadystatechange = function() {
            if (xhrB.readyState !== XMLHttpRequest.DONE) return;
            var addedCount = 0;
            if (xhrB.status >= 200 && xhrB.status < 400 && xhrB.responseText) {
                var parsedB = parseTmdbList(xhrB.responseText, mediaType, "", "bingebang");
                addedCount = parsedB.items.length;
                if (addedCount > 0) mergeStreamItems(parsedB.items);
            }
            if (typeof onDone === "function") onDone(addedCount);
        };
        xhrB.onerror = function() { if (typeof onDone === "function") onDone(0); };
        xhrB.open("GET", "https://bingebang.sx/api/discover/" + (kind === "tv" ? "tv" : "movie") + "?page=" + Math.max(1, pageNum || 1));
        xhrB.setRequestHeader("Accept", "application/json");
        xhrB.send();
    }

    function parseFliCxSearchList(jsonText) {
        var out = [];
        try {
            var pj = JSON.parse(jsonText);
            var list = Array.isArray(pj && pj.items) ? pj.items : (Array.isArray(pj && pj.results) ? pj.results : (Array.isArray(pj) ? pj : []));
            for (var i = 0; i < list.length; i++) {
                var m = list[i];
                if (!m || !m.slug || !m.title) continue;
                var slugVal = String(m.slug);
                var imdbKey = String(m.id || "");
                var kindStr = String(m.kind || m.type || "").toLowerCase();
                var mType = (kindStr === "show" || kindStr === "tv" || kindStr === "series") ? "series" : "movie";
                var poster = String(m.poster || m.image || "");
                if (poster === "" && imdbKey !== "") poster = "https://s.fli.cx/a/poster/medium/" + encodeURIComponent(imdbKey) + "/img";
                else if (poster.indexOf("/") === 0) poster = "https://fli.cx" + poster;
                var stillImg = String(m.still || "");
                if (stillImg.indexOf("/") === 0) stillImg = "https://fli.cx" + stillImg;
                var backdrop = stillImg !== "" ? stillImg : (imdbKey !== "" ? ("https://s.fli.cx/a/background/medium/" + encodeURIComponent(imdbKey) + "/img") : poster);
                var titleClean = decodeEntities(String(m.title || ""));
                var ym = String(m.year || slugVal || "").match(/(19|20)\d{2}/);
                out.push({
                    id: String(m.id || slugVal),
                    slug: "fx-" + slugVal,
                    apiSlug: slugVal,
                    mediaType: mType,
                    source: "Fli.cx",
                    sourceProvider: "flicx",
                    altId: "",
                    altSlug: "",
                    altProvider: "",
                    feedTag: "",
                    title: titleClean,
                    year: ym ? ym[0] : "",
                    rating: m.rating ? String(m.rating) : "",
                    genre: (mType === "series" ? "Series" : "Películas") + " · Fli.cx",
                    thumb: poster || backdrop,
                    backdrop: backdrop || poster,
                    overview: decodeEntities(String(m.overview || m.description || (titleClean + " available on Fli.cx HD."))),
                    trailerId: "",
                    dmId: "",
                    pageUrl: "https://fli.cx/watch/" + slugVal
                });
            }
        } catch (eFx) {}
        return out;
    }

    function fetchFliCxCatalog(queryStr, onDone) {
        var q = String(queryStr || "a").trim() || "a";
        var xhrFx = new XMLHttpRequest();
        xhrFx.onreadystatechange = function() {
            if (xhrFx.readyState !== XMLHttpRequest.DONE) return;
            var added = [];
            if (xhrFx.status >= 200 && xhrFx.status < 400 && xhrFx.responseText) {
                added = parseFliCxSearchList(xhrFx.responseText);
                if (added.length > 0) mergeStreamItems(added);
            }
            if (typeof onDone === "function") onDone(added.length);
        };
        xhrFx.onerror = function() { if (typeof onDone === "function") onDone(0); };
        xhrFx.open("GET", "https://fli.cx/api/search?q=" + encodeURIComponent(q));
        xhrFx.setRequestHeader("Accept", "application/json");
        xhrFx.send();
    }

    function fetchLevidiaCatalog(onDone) {
        var xhrLv = new XMLHttpRequest();
        xhrLv.onreadystatechange = function() {
            if (xhrLv.readyState !== XMLHttpRequest.DONE) return;
            var added = [];
            if (xhrLv.status >= 200 && xhrLv.status < 400 && xhrLv.responseText) {
                var html = xhrLv.responseText;
                var aRe = /<a[^>]+href=["'](https?:\/\/www\.levidia\.ch\/(?:movie|tv-show)\.php\?watch=([^"']+))["'][^>]*>([\s\S]*?)<\/a>/gi;
                var seenLv = {};
                var m;
                while ((m = aRe.exec(html)) !== null && added.length < 30) {
                    var absUrl = m[1].trim();
                    var slugKey = m[2].trim();
                    var rawText = decodeEntities(String(m[3] || "").replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim());
                    if (rawText === "" || seenLv[slugKey]) continue;
                    seenLv[slugKey] = true;
                    var ymLv = rawText.match(/\(\s*((?:19|20)\d{2})\s*\)/);
                    var cleanTitle = rawText.replace(/\(\s*(?:19|20)\d{2}\s*\)/g, "").trim();
                    if (cleanTitle === "") continue;
                    var isTvLv = absUrl.indexOf("tv-show.php") >= 0;
                    added.push({
                        id: slugKey,
                        slug: "lv-" + slugKey,
                        apiSlug: slugKey,
                        mediaType: isTvLv ? "series" : "movie",
                        source: "Levidia",
                        sourceProvider: "levidia",
                        altId: "",
                        altSlug: "",
                        altProvider: "",
                        feedTag: "",
                        title: cleanTitle,
                        year: ymLv ? ymLv[1] : "",
                        rating: "",
                        genre: (isTvLv ? "Series" : "Películas") + " · Levidia",
                        thumb: "",
                        backdrop: "",
                        overview: cleanTitle + " streaming via Levidia.",
                        trailerId: "",
                        dmId: "",
                        pageUrl: absUrl
                    });
                }
                if (added.length > 0) mergeStreamItems(added);
            }
            if (typeof onDone === "function") onDone(added.length);
        };
        xhrLv.onerror = function() { if (typeof onDone === "function") onDone(0); };
        xhrLv.open("GET", "https://www.levidia.ch/levidia?v=movies");
        xhrLv.send();
    }

    function fetchWatchedRscDiscover(routeSegment, mediaType, onDone) {
        var xhrWt = new XMLHttpRequest();
        xhrWt.onreadystatechange = function() {
            if (xhrWt.readyState !== XMLHttpRequest.DONE) return;
            var addedCount = 0;
            if (xhrWt.status >= 200 && xhrWt.status < 400 && xhrWt.responseText) {
                var body = xhrWt.responseText;
                var resultsArr = extractJsonAfterMarker(body, "\"results\":", "[", "]");
                if (Array.isArray(resultsArr) && resultsArr.length > 0) {
                    var parsedW = parseTmdbList(JSON.stringify(resultsArr), mediaType, "", "watched");
                    addedCount = parsedW.items.length;
                    if (addedCount > 0) mergeStreamItems(parsedW.items);
                }
            }
            if (typeof onDone === "function") onDone(addedCount);
        };
        xhrWt.onerror = function() { if (typeof onDone === "function") onDone(0); };
        xhrWt.open("GET", "https://watched.cx/" + routeSegment);
        xhrWt.setRequestHeader("RSC", "1");
        xhrWt.send();
    }

    function loadMoreStreamingFeeds() {
        if (feedBusy) return;
        var wantLmMovies = (activeTab === "movies" || activeTab === "forme" || activeTab === "genre") && hasMoreMovies;
        var wantLmSeries = (activeTab === "series" || activeTab === "forme" || activeTab === "genre") && hasMoreSeries;
        var wantFpMovies = (activeTab === "movies" || activeTab === "forme" || activeTab === "genre") && hasMoreFanMovies;
        var wantFpSeries = (activeTab === "series" || activeTab === "forme" || activeTab === "genre") && hasMoreFanSeries;
        var wantTdMovies = (activeTab === "movies" || activeTab === "forme" || activeTab === "genre") && hasMoreTmdbMovies;
        var wantTdSeries = (activeTab === "series" || activeTab === "forme" || activeTab === "genre") && hasMoreTmdbSeries;
        var wantAni = (activeTab === "anime") && hasMoreAnime;
        var wantTdEstrenos = (activeTab === "estrenos") && hasMoreTmdbEstrenos;
        var wantTdTendencias = (activeTab === "tendencias") && hasMoreTmdbTendencias;
        if (!wantLmMovies && !wantLmSeries && !wantFpMovies && !wantFpSeries && !wantTdMovies && !wantTdSeries && !wantAni && !wantTdEstrenos && !wantTdTendencias) return;

        feedBusy = true;
        var lmG = getActiveGenreIds("lamovie");
        var fpG = getActiveGenreIds("fanpelis");
        var lmGSuf = lmG !== "" ? ("&genres=" + encodeURIComponent(lmG)) : "";
        var fpGSuf = fpG !== "" ? ("&genres=" + encodeURIComponent(fpG)) : "";

        var pending = (wantLmMovies ? 1 : 0) + (wantLmSeries ? 1 : 0) + (wantFpMovies ? 1 : 0) + (wantFpSeries ? 1 : 0)
                    + (wantTdMovies ? 2 : 0) + (wantTdSeries ? 2 : 0) + (wantAni ? 2 : 0) + (wantTdEstrenos ? 1 : 0) + (wantTdTendencias ? 1 : 0);
        if (wantAni) {
            animeApiPage += 1;
            fetchAniListAnimeFeed(animeApiPage, selectedAnimeGenre, "", function() {
                pending--;
                if (pending <= 0) { feedBusy = false; isLoading = false; }
            });
            fetchTmdbFeed("discover/tv?with_genres=16&with_original_language=ja&sort_by=popularity.desc&vote_count.gte=30&page=" + animeApiPage, "series", "anime", function() {
                pending--;
                if (pending <= 0) { feedBusy = false; isLoading = false; }
            }, "watched");
        }
        var finishOne = function() {
            pending--;
            if (pending <= 0) { feedBusy = false; isLoading = false; }
        };
        if (wantLmMovies) {
            moviesApiPage += 1;
            fetchLaMovieFeed("listing/movies?page=" + moviesApiPage + "&postsPerPage=24&postType=movies&orderBy=latest&order=desc" + lmGSuf, "movie", function(cnt) {
                if (cnt === 0 || moviesApiPage >= lamovieMaxPages) hasMoreMovies = false;
                finishOne();
            });
        }
        if (wantLmSeries) {
            seriesApiPage += 1;
            fetchLaMovieFeed("listing/tvshows?page=" + seriesApiPage + "&postsPerPage=24&postType=tvshows&orderBy=latest&order=desc" + lmGSuf, "series", function(cnt) {
                if (cnt === 0 || seriesApiPage >= lamovieMaxPages) hasMoreSeries = false;
                finishOne();
            });
        }
        if (wantFpMovies) {
            fanMoviesApiPage += 1;
            fetchFanpelisFeed("listing?page=" + fanMoviesApiPage + "&posts_per_page=24&post_type=movies&order_by=latest&order=desc" + fpGSuf, "movie", function(cnt) {
                if (cnt === 0 || fanMoviesApiPage >= fanpelisMaxPages) hasMoreFanMovies = false;
                finishOne();
            });
        }
        if (wantFpSeries) {
            fanSeriesApiPage += 1;
            fetchFanpelisFeed("listing?page=" + fanSeriesApiPage + "&posts_per_page=24&post_type=tvshows&order_by=latest&order=desc" + fpGSuf, "series", function(cnt) {
                if (cnt === 0 || fanSeriesApiPage >= fanpelisMaxPages) hasMoreFanSeries = false;
                finishOne();
            });
        }
        if (wantTdMovies) {
            tmdbMoviesPage += 1;
            fetchTmdbFeed("discover/movie?sort_by=popularity.desc&vote_count.gte=100&page=" + tmdbMoviesPage, "movie", "", function(cnt) {
                if (cnt === 0 || tmdbMoviesPage >= tmdbMaxMoviePages) hasMoreTmdbMovies = false;
                finishOne();
            }, "watched");
            fetchBingeBangFeed("movie", tmdbMoviesPage, function() {
                finishOne();
            });
        }
        if (wantTdSeries) {
            tmdbSeriesPage += 1;
            fetchTmdbFeed("discover/tv?sort_by=popularity.desc&vote_count.gte=50&page=" + tmdbSeriesPage, "series", "", function(cnt) {
                if (cnt === 0 || tmdbSeriesPage >= tmdbMaxSeriesPages) hasMoreTmdbSeries = false;
                finishOne();
            }, "watched");
            fetchBingeBangFeed("tv", tmdbSeriesPage, function() {
                finishOne();
            });
        }
        if (wantTdEstrenos) {
            tmdbEstrenosPage += 1;
            fetchTmdbFeed("movie/now_playing?page=" + tmdbEstrenosPage, "movie", "estrenos", function(cnt) {
                if (cnt === 0) hasMoreTmdbEstrenos = false;
                finishOne();
            }, "watched");
        }
        if (wantTdTendencias) {
            tmdbTendenciasPage += 1;
            fetchTmdbFeed("trending/all/week?page=" + tmdbTendenciasPage, "movie", "tendencias", function(cnt) {
                if (cnt === 0) hasMoreTmdbTendencias = false;
                finishOne();
            }, "watched");
        }
    }

    function fetchMultiSourceSearch(q) {
        if (!q || q === "") return;
        isLoading = true;
        var spaced = normalizeSearchSpaced(q);
        var compact = normalizeSearchCompact(q);
        var variants = [q];
        if (spaced !== "" && spaced !== q.toLowerCase()) variants.push(spaced);
        if (compact !== "" && compact !== q.toLowerCase() && compact !== spaced) variants.push(compact);

        var searchPages = 3;
        var pending = (searchPages * 2) + (variants.length * 4);
        var markDone = function() {
            pending--;
            if (pending <= 0) isLoading = false;
        };
        var sendSearchRequest = function(url, providerName) {
            var xhrQ = new XMLHttpRequest();
            xhrQ.onreadystatechange = function() {
                if (xhrQ.readyState !== XMLHttpRequest.DONE) return;
                if (xhrQ.status >= 200 && xhrQ.status < 400 && xhrQ.responseText) {
                    if (providerName === "watched") {
                        var parsedWt = parseTmdbList(xhrQ.responseText, "movie", "", "watched");
                        if (parsedWt.items.length > 0) mergeStreamItems(parsedWt.items);
                    } else if (providerName === "flicx") {
                        var parsedFx = parseFliCxSearchList(xhrQ.responseText);
                        if (parsedFx.length > 0) mergeStreamItems(parsedFx);
                    } else {
                        var parsedQ = parseProviderList(xhrQ.responseText, "movie", providerName);
                        if (parsedQ.items.length > 0) mergeStreamItems(parsedQ.items);
                    }
                }
                markDone();
            };
            xhrQ.onerror = function() { markDone(); };
            xhrQ.open("GET", url);
            xhrQ.setRequestHeader("Accept", "application/json");
            xhrQ.send();
        };
        for (var p = 1; p <= searchPages; p++) {
            sendSearchRequest("https://lamovie.org/wp-api/v1/search?q=" + encodeURIComponent(q) + "&postType=any&postsPerPage=48&page=" + p, "lamovie");
            sendSearchRequest("https://fanpelis.to/api/rest/search?q=" + encodeURIComponent(q) + "&post_type=any&posts_per_page=48&page=" + p, "fanpelis");
        }
        for (var vi = 0; vi < variants.length; vi++) {
            var vq = variants[vi];
            sendSearchRequest("https://api.themoviedb.org/3/search/multi?api_key=4803cc94c4172a32fc2851dda48d254f&language=en-US&query=" + encodeURIComponent(vq), "watched");
            sendSearchRequest("https://fli.cx/api/search?q=" + encodeURIComponent(vq), "flicx");
            sendSearchRequest("https://lamovie.org/wp-api/v1/search?q=" + encodeURIComponent(vq) + "&postType=any&postsPerPage=32&page=1", "lamovie");
            sendSearchRequest("https://fanpelis.to/api/rest/search?q=" + encodeURIComponent(vq) + "&post_type=any&posts_per_page=32&page=1", "fanpelis");
        }
    }

    function matchesLetter(title, letter) {
        if (!letter || letter === "All") return true;
        var clean = String(title || "").trim();
        if (clean === "") return letter === "#";
        var first = clean.charAt(0).toUpperCase();
        if (letter === "#") return !/^[A-Z]$/.test(first);
        return first === String(letter).toUpperCase();
    }

    function stepAlphabetLetter(dir) {
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        var idx = alphabetLetters.indexOf(activeLetter);
        if (idx < 0) idx = 0;
        var nextIdx = (idx + dir + alphabetLetters.length) % alphabetLetters.length;
        activeLetter = alphabetLetters[nextIdx];
        currentPage = 0;
        pendingGridIdx = 0;
        rebuildFilteredStream();
        if (filteredStreamModel.count < 8 && hasAnyMoreFeeds()) loadMoreStreamingFeeds();
    }

    function selectAlphabetLetter(letter) {
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        activeLetter = letter;
        currentPage = 0;
        pendingGridIdx = 0;
        rebuildFilteredStream();
        if (filteredStreamModel.count < 8 && hasAnyMoreFeeds()) loadMoreStreamingFeeds();
    }

    function hasAnyMoreFeeds() {
        if (activeTab === "favorites" || activeTab === "history" || activeTab === "downloads" || activeTab === "search" || activeTab === "livetv") return false;
        if (activeTab === "anime") return hasMoreAnime;
        if (activeTab === "estrenos") return hasMoreTmdbEstrenos;
        if (activeTab === "tendencias") return hasMoreTmdbTendencias;
        return hasMoreMovies || hasMoreSeries || hasMoreFanMovies || hasMoreFanSeries || hasMoreTmdbMovies || hasMoreTmdbSeries;
    }

    function totalPages() {
        return Math.max(1, Math.ceil(filteredStreamModel.count / itemsPerPage));
    }

    function rebuildPageSlice() {
        pageStreamModel.clear();
        var tp = totalPages();
        if (currentPage >= tp) currentPage = tp - 1;
        if (currentPage < 0) currentPage = 0;
        var start = currentPage * itemsPerPage;
        var end = Math.min(filteredStreamModel.count, start + itemsPerPage);
        for (var i = start; i < end; i++) {
            pageStreamModel.append(filteredStreamModel.get(i));
        }
        if (pendingGridIdx >= 0) {
            if (pageStreamModel.count > 0) {
                gridIndex = Math.min(pageStreamModel.count - 1, Math.max(0, pendingGridIdx));
            } else {
                gridIndex = 0;
            }
            pendingGridIdx = -1;
        } else if (gridIndex >= pageStreamModel.count) {
            gridIndex = Math.max(0, pageStreamModel.count - 1);
        }
    }

    function nextPage() {
        var tp = totalPages();
        if (currentPage + 1 < tp) {
            if (typeof triggerHaptic === "function") triggerHaptic("toggle");
            triggerGridSoftSlide(1);
            currentPage += 1;
            if (pendingGridIdx < 0) pendingGridIdx = 0;
            rebuildPageSlice();
            if (currentPage + 2 >= tp && hasAnyMoreFeeds()) {
                loadMoreStreamingFeeds();
            }
        } else if (hasAnyMoreFeeds()) {
            loadMoreStreamingFeeds();
        }
    }

    function prevPage() {
        if (currentPage > 0) {
            if (typeof triggerHaptic === "function") triggerHaptic("toggle");
            triggerGridSoftSlide(-1);
            currentPage -= 1;
            if (pendingGridIdx < 0) pendingGridIdx = 0;
            rebuildPageSlice();
        }
    }

    function rebuildFilteredStream() {
        filteredStreamModel.clear();
        var src = [];
        var i;
        if (activeTab === "favorites") {
            for (i = 0; i < savedFavorites.length; i++) {
                var fav = savedFavorites[i];
                if (!fav) continue;
                if (!matchesLetter(fav.title || fav.label || "", activeLetter)) continue;
                src.push({
                    id: fav.id || fav.slug || String(i),
                    slug: fav.slug || fav.url || String(i),
                    apiSlug: fav.apiSlug || fav.slug || "",
                    mediaType: fav.mediaType || "movie",
                    source: fav.source || "Favorite",
                    sourceProvider: fav.sourceProvider || "lamovie",
                    altId: fav.altId || "",
                    altSlug: fav.altSlug || "",
                    altProvider: fav.altProvider || "",
                    feedTag: String(fav.feedTag || ""),
                    title: fav.title || fav.label || "Favorite",
                    year: fav.year || "",
                    rating: fav.rating || "",
                    genre: fav.genre || "Favorite",
                    thumb: fav.thumb || fav.backdrop || "",
                    backdrop: fav.backdrop || fav.thumb || "",
                    overview: fav.overview || "",
                    trailerId: fav.trailerId || "",
                    dmId: fav.dmId || "",
                    pageUrl: fav.pageUrl || fav.url || "https://lamovie.org"
                });
            }
        } else if (activeTab === "history") {
            for (i = 0; i < continueWatching.length; i++) {
                var hw = continueWatching[i];
                if (!hw) continue;
                if (!matchesLetter(hw.title || hw.label || "", activeLetter)) continue;
                src.push({
                    id: hw.id || hw.slug || String(i),
                    slug: hw.slug || hw.pageUrl || String(i),
                    apiSlug: hw.apiSlug || hw.slug || "",
                    mediaType: hw.mediaType || "movie",
                    source: hw.source || "History",
                    sourceProvider: hw.sourceProvider || "lamovie",
                    customSourceId: String(hw.customSourceId || ""),
                    altId: hw.altId || "",
                    altSlug: hw.altSlug || "",
                    altProvider: hw.altProvider || "",
                    feedTag: String(hw.feedTag || ""),
                    title: hw.title || hw.label || "Watched",
                    year: hw.year || "",
                    rating: hw.rating || "",
                    genre: hw.genre || "History",
                    thumb: hw.thumb || hw.backdrop || "",
                    backdrop: hw.backdrop || hw.thumb || "",
                    overview: hw.overview || "",
                    trailerId: hw.trailerId || "",
                    dmId: hw.dmId || "",
                    pageUrl: hw.pageUrl || "https://watched.cx"
                });
            }
        } else if (activeTab === "downloads") {
            for (i = 0; i < savedDownloads.length; i++) {
                var dl = savedDownloads[i];
                if (!dl) continue;
                if (!matchesLetter(dl.title || dl.label || "", activeLetter)) continue;
                src.push(dl);
            }
        } else if (activeTab === "livetv") {
            var filteredLive = getFilteredLiveChannels();
            for (i = 0; i < filteredLive.length; i++) {
                var lc = filteredLive[i];
                if (!lc) continue;
                src.push({
                    id: lc.id || String(i),
                    slug: lc.id || String(i),
                    apiSlug: lc.id || "",
                    mediaType: "livetv",
                    source: lc.isLiveSport ? "LIVE SPORTS" : "Watched.cx Live",
                    sourceProvider: "watched",
                    altId: "",
                    altSlug: "",
                    altProvider: "",
                    feedTag: "livetv",
                    title: lc.title || "Live Channel",
                    year: lc.isLiveSport ? "LIVE" : "",
                    rating: "",
                    genre: lc.genre || "Live TV",
                    thumb: lc.logoUrl || lc.backdropUrl || "",
                    backdrop: lc.epgPosterUrl || lc.backdropUrl || lc.logoUrl || "",
                    overview: lc.epgTitle || lc.subtitle || lc.genre || "",
                    trailerId: "",
                    dmId: "",
                    pageUrl: lc.streamUrl || lc.proxyHlsUrl || "",
                    streamUrl: lc.streamUrl || lc.proxyHlsUrl || "",
                    isLiveSport: Boolean(lc.isLiveSport)
                });
            }
        } else if (activeTab === "anime") {
            var aniList = animeItems.slice(0);
            var agLow = String(selectedAnimeGenre || "").toLowerCase();
            for (i = 0; i < aniList.length; i++) {
                var ai = aniList[i];
                if (!ai) continue;
                if (!matchesLetter(ai.title, activeLetter)) continue;
                if (agLow !== "" && String(ai.genre || "").toLowerCase().indexOf(agLow) < 0) continue;
                src.push(ai);
            }
        } else if (activeTab === "estrenos" || activeTab === "tendencias") {
            var pool = activeTab === "estrenos" ? estrenosItems : tendenciasItems;
            if (pool.length === 0) {
                var baseAll = allStreamItems.length > 0 ? allStreamItems : fallbackCatalog;
                for (i = 0; i < baseAll.length; i++) {
                    if (baseAll[i] && String(baseAll[i].feedTag || "").indexOf(activeTab) >= 0) {
                        pool.push(baseAll[i]);
                    }
                }
            }
            for (i = 0; i < pool.length; i++) {
                var pe = pool[i];
                if (!pe || pe.mediaType === "youtube") continue;
                if (!matchesLetter(pe.title, activeLetter)) continue;
                src.push(pe);
            }
        } else {
            var base = allStreamItems.length > 0 ? allStreamItems : fallbackCatalog;
            var qClean = String(searchQuery || "").trim();
            var genreTerms = String(selectedGenre || "").trim().toLowerCase().split("|");
            var scoredList = [];
            for (i = 0; i < base.length; i++) {
                var it = base[i];
                if (!it || it.mediaType === "youtube") continue;
                if (activeTab === "movies" && it.mediaType !== "movie") continue;
                if (activeTab === "series" && it.mediaType !== "series") continue;
                if (!matchesLetter(it.title, activeLetter)) continue;
                if (activeTab === "genre" && genreTerms.length > 0 && genreTerms[0] !== "") {
                    var blob = (String(it.genre || "") + " " + String(it.title || "") + " " + String(it.overview || "")).toLowerCase();
                    var gMatched = false;
                    for (var gt = 0; gt < genreTerms.length; gt++) {
                        if (genreTerms[gt] !== "" && blob.indexOf(genreTerms[gt]) >= 0) { gMatched = true; break; }
                    }
                    if (!gMatched) continue;
                }
                if (qClean !== "") {
                    var sc = scoreMediaSearchRelevance(it, qClean);
                    if (sc <= 0) continue;
                    scoredList.push({ item: it, score: sc });
                } else {
                    src.push(it);
                }
            }
            if (qClean !== "") {
                scoredList.sort(function(a, b) {
                    if (b.score !== a.score) return b.score - a.score;
                    var ta = String(a.item.title || "").toLowerCase();
                    var tb = String(b.item.title || "").toLowerCase();
                    return ta < tb ? -1 : (ta > tb ? 1 : 0);
                });
                for (i = 0; i < scoredList.length; i++) src.push(scoredList[i].item);
            } else if (activeTab === "forme" && activeLetter === "All" && (savedFavorites.length > 0 || continueWatching.length > 0)) {
                var prefMap = {};
                var seedLists = [savedFavorites, continueWatching];
                for (var sl = 0; sl < seedLists.length; sl++) {
                    for (var si = 0; si < seedLists[sl].length; si++) {
                        var seedItem = seedLists[sl][si];
                        if (!seedItem || !seedItem.genre) continue;
                        var gParts = String(seedItem.genre).toLowerCase().split(/[\/,|]/);
                        for (var gp = 0; gp < gParts.length; gp++) {
                            var gk = gParts[gp].trim();
                            if (gk.length >= 3 && gk !== "películas" && gk !== "series") {
                                prefMap[gk] = (prefMap[gk] || 0) + 1;
                            }
                        }
                    }
                }
                var withPref = [];
                for (i = 0; i < src.length; i++) {
                    var curIt = src[i];
                    var aff = 0;
                    var cg = String(curIt.genre || "").toLowerCase();
                    for (var pk in prefMap) {
                        if (Object.prototype.hasOwnProperty.call(prefMap, pk) && cg.indexOf(pk) >= 0) {
                            aff += prefMap[pk];
                        }
                    }
                    withPref.push({ item: curIt, aff: aff, idx: i });
                }
                withPref.sort(function(a, b) {
                    if (b.aff !== a.aff) return b.aff - a.aff;
                    return a.idx - b.idx;
                });
                src = [];
                for (i = 0; i < withPref.length; i++) src.push(withPref[i].item);
            }
        }
        if (activeLetter !== "All" && String(searchQuery || "").trim() === "") {
            src.sort(function(a, b) {
                var ta = String(a.title || "").toLowerCase();
                var tb = String(b.title || "").toLowerCase();
                return ta < tb ? -1 : (ta > tb ? 1 : 0);
            });
        }
        for (i = 0; i < src.length; i++) {
            filteredStreamModel.append(src[i]);
        }
        rebuildPageSlice();
    }

    function destroyPreviewPlayer() {
        detailPreviewDirectUrl = "";
        try { previewVideoPlayer.stop(); } catch (e0) {}
        if (inlineWebView) {
            try { inlineWebView.destroy(); } catch (e) {}
            inlineWebView = null;
        }
    }

    function destroyFullscreenPlayer() {
        activeFullscreenStream = "";
        fsVideoReady = false;
        fsTitleTimer.stop();
        fsLogoTimer.stop();
        fsWebReadyFallbackTimer.stop();
        try { fullscreenVideoPlayer.stop(); } catch (e0) {}
        if (fullWebView) {
            try { fullWebView.destroy(); } catch (e2) {}
            fullWebView = null;
        }
    }

    function mountNativeVideo(streamUrl) {
        if (!streamUrl) return false;
        destroyFullscreenPlayer();
        activeFullscreenStream = String(streamUrl).trim();
        fullscreenStatusText = "";
        osdVisible = false;
        osdHideTimer.stop();
        showFullscreenIntroOverlays();
        try { fullscreenVideoPlayer.play(); } catch (e) {}
        return true;
    }

    function mountWebInto(hostItem, targetUrl, disableInput, assignProp, optionalHtml, optionalBaseUrl) {
        if ((!targetUrl && !optionalHtml) || !hostItem) return;
        var extra = disableInput ? "; enabled: false" : "";
        var candidates = [
            "import QtQuick 2.12; import QtWebView 1.1; WebView { x: 0; y: 0; width: parent.width; height: parent.height" + extra + " }",
            "import QtQuick 2.12; import QtWebView 1.0; WebView { x: 0; y: 0; width: parent.width; height: parent.height" + extra + " }",
            "import QtQuick 2.12; import QtWebView 1.15; WebView { x: 0; y: 0; width: parent.width; height: parent.height" + extra + " }",
            "import QtQuick 2.12; import QtWebEngine 1.8; WebEngineView { x: 0; y: 0; width: parent.width; height: parent.height" + extra + " }"
        ];
        for (var i = 0; i < candidates.length; i++) {
            try {
                var o = Qt.createQmlObject(candidates[i], hostItem, "netflixWeb_" + assignProp + "_" + i);
                if (o) {
                    if (optionalHtml && typeof o.loadHtml === "function") {
                        o.loadHtml(optionalHtml, optionalBaseUrl || targetUrl || "https://lamovie.org/");
                    } else {
                        o.url = String(targetUrl);
                    }
                    if (assignProp === "inline") inlineWebView = o;
                    else if (assignProp === "full") {
                        fullWebView = o;
                        fsWebReadyFallbackTimer.restart();
                    }
                    else if (assignProp === "external") nativeWebView = o;
                    fullscreenStatusText = "";
                    return;
                }
            } catch (e) {}
        }
    }

    function startPreviewPlayback(streamOrEmbedUrl) {
        destroyPreviewPlayer();
        if (!streamOrEmbedUrl || previewPaused || fullscreenVideo) return;
        var clean = String(streamOrEmbedUrl).trim();
        if (/\.(m3u8|mp4|webm)(\?|$)/i.test(clean)) {
            detailPreviewDirectUrl = clean;
            try { previewVideoPlayer.play(); } catch (e) {}
        } else {
            mountWebInto(previewVideoHost, clean, true, "inline", "", "");
        }
    }

    function togglePreviewPlayback() {
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        previewPaused = !previewPaused;
        if (previewPaused) {
            destroyPreviewPlayer();
        } else {
            if (detailPreviewUrl !== "") startPreviewPlayback(detailPreviewUrl);
        }
    }

    function pickSubPlaylistFromMaster(m3u8Text, masterUrl, rttMs) {
        var lines = String(m3u8Text || "").split(/\r?\n/);
        var baseDir = String(masterUrl || "").replace(/\/[^\/?#]*(?:\?[^#]*)?(?:#.*)?$/, "/");
        var variants = [];
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim();
            if (!line || line.indexOf("#") === 0) continue;
            var abs = line.indexOf("http") === 0 ? line : (baseDir + line.replace(/^\//, ""));
            abs = abs.split("#")[0];
            var prev = i > 0 ? lines[i - 1] : "";
            var bwMatch = prev.match(/BANDWIDTH=(\d+)/i);
            var bw = bwMatch ? parseInt(bwMatch[1], 10) : (variants.length + 1) * 500000;
            variants.push({ url: abs, bw: bw });
        }
        variants.sort(function(a, b) { return a.bw - b.bw; });
        var cleanMaster = String(masterUrl || "").split("#")[0];
        if (variants.length === 0) return cleanMaster;
        // Start at saved preferred HD quality if throttled earlier, or highest HD quality by default
        if (preferredStreamBw > 0) {
            var chosen = variants[0];
            for (var v = 0; v < variants.length; v++) {
                if (variants[v].bw <= preferredStreamBw) chosen = variants[v];
            }
            return chosen.url;
        }
        if (typeof rttMs === "number" && rttMs > 2200 && variants.length > 1) {
            var stepDown = variants[variants.length - 2];
            preferredStreamBw = stepDown.bw;
            if (typeof api !== "undefined" && api.memory) {
                try { api.memory.set("PREFERRED_STREAM_QUALITY_V1", String(stepDown.bw)); } catch (eBw) {}
            }
            return stepDown.url;
        }
        return variants[variants.length - 1].url || cleanMaster;
    }

    function applyResolvedDailymotionStream(streamUrl, expectedTitle, forFullscreen) {
        if (!detailOpen || detailItem.title !== expectedTitle || !streamUrl) return;
        var cleanUrl = String(streamUrl).split("#")[0];
        detailPreviewUrl = cleanUrl;
        if (detailPlayUrl === "" || forFullscreen) detailPlayUrl = cleanUrl;
        if (fullscreenVideo && (forFullscreen || fullscreenPending)) {
            fullscreenPending = false;
            mountNativeVideo(cleanUrl);
        } else if (!previewPaused && !fullscreenVideo) {
            startPreviewPlayback(cleanUrl);
        }
    }

    function resolveDailymotionHlsForId(dmId, expectedTitle, forFullscreen) {
        if (!dmId) return;
        var dmStart = Date.now();
        var xhrM = new XMLHttpRequest();
        xhrM.onreadystatechange = function() {
            if (xhrM.readyState !== XMLHttpRequest.DONE) return;
            if (!detailOpen || detailItem.title !== expectedTitle) return;
            if (xhrM.status >= 200 && xhrM.status < 400 && xhrM.responseText) {
                try {
                    var metaRtt = Date.now() - dmStart;
                    var mj = JSON.parse(xhrM.responseText);
                    var q = mj && mj.qualities ? mj.qualities : null;
                    var directFast = "";
                    var masterHls = "";
                    if (q && Array.isArray(q["380"]) && q["380"].length > 0 && q["380"][0].url) {
                        directFast = String(q["380"][0].url).split("#")[0];
                    } else if (q && Array.isArray(q["480"]) && q["480"].length > 0 && q["480"][0].url) {
                        directFast = String(q["480"][0].url).split("#")[0];
                    }
                    if (q && Array.isArray(q.auto) && q.auto.length > 0 && q.auto[0].url) {
                        masterHls = String(q.auto[0].url).split("#")[0];
                    }
                    if (masterHls !== "" && metaRtt <= 1200) {
                        var hlsStart = Date.now();
                        var xhrP = new XMLHttpRequest();
                        xhrP.onreadystatechange = function() {
                            if (xhrP.readyState !== XMLHttpRequest.DONE) return;
                            if (!detailOpen || detailItem.title !== expectedTitle) return;
                            var manRtt = Date.now() - hlsStart;
                            if (xhrP.status >= 200 && xhrP.status < 400 && xhrP.responseText && xhrP.responseText.indexOf("#EXT-X-STREAM-INF") >= 0) {
                                var subUrl = pickSubPlaylistFromMaster(xhrP.responseText, masterHls, Math.max(metaRtt, manRtt));
                                applyResolvedDailymotionStream(subUrl, expectedTitle, forFullscreen);
                            } else {
                                applyResolvedDailymotionStream(masterHls, expectedTitle, forFullscreen);
                            }
                        };
                        xhrP.onerror = function() {
                            applyResolvedDailymotionStream(directFast || masterHls, expectedTitle, forFullscreen);
                        };
                        xhrP.open("GET", masterHls);
                        xhrP.send();
                        return;
                    }
                    if (directFast !== "") {
                        applyResolvedDailymotionStream(directFast, expectedTitle, forFullscreen);
                        return;
                    }
                    if (masterHls !== "") {
                        applyResolvedDailymotionStream(masterHls, expectedTitle, forFullscreen);
                        return;
                    }
                } catch (e) {}
            }
            if (forFullscreen && fullscreenVideo) {
                mountWebInto(fullscreenHost, "https://www.dailymotion.com/embed/video/" + dmId + "?autoplay=1", false, "full", "", "");
            }
        };
        xhrM.open("GET", "https://www.dailymotion.com/player/metadata/video/" + encodeURIComponent(dmId));
        xhrM.send();
    }

    function resolvePreviewTrailerForTitle(itemTitle, dmIdHint, isYouTubeItem) {
        if (dmIdHint && dmIdHint !== "") {
            resolveDailymotionHlsForId(dmIdHint, itemTitle, isYouTubeItem);
            return;
        }
        var expected = itemTitle;
        var clean = String(itemTitle || "").replace(/\([^)]*\)/g, " ").replace(/\[[^\]]*\]/g, " ").trim();
        var fallbackSearch = function() {
            var xhrT = new XMLHttpRequest();
            xhrT.onreadystatechange = function() {
                if (xhrT.readyState !== XMLHttpRequest.DONE) return;
                if (!detailOpen || detailItem.title !== expected) return;
                if (xhrT.status >= 200 && xhrT.status < 400 && xhrT.responseText) {
                    try {
                        var pj = JSON.parse(xhrT.responseText);
                        /* SKL3_YT_TRAILER_FALLBACK */
                        var list = (pj && Array.isArray(pj.list)) ? pj.list : [];
                        if (list.length > 0 && list[0] && list[0].id) {
                            resolveDailymotionHlsForId(String(list[0].id), expected, isYouTubeItem);
                        } else {
                            var xhrYt = new XMLHttpRequest();
                            xhrYt.onreadystatechange = function() {
                                if (xhrYt.readyState !== XMLHttpRequest.DONE || !detailOpen || detailItem.title !== expected) return;
                                var mYt = String(xhrYt.responseText || "").match(/"videoId":"([A-Za-z0-9_-]{11})"/);
                                if (mYt && mYt[1]) {
                                    var ytEmb = "https://www.youtube.com/embed/" + mYt[1] + "?autoplay=1&mute=" + (browserRoot.previewMuted ? "1" : "0") + "&controls=0&modestbranding=1&rel=0&playsinline=1&loop=1&playlist=" + mYt[1];
                                    detailPreviewUrl = ytEmb;
                                    startPreviewPlayback(ytEmb);
                                }
                            };
                            xhrYt.open("GET", "https://www.youtube.com/results?search_query=" + encodeURIComponent(clean + " official trailer"));
                            xhrYt.send();
                        }
                    } catch (e) {}
                }
            };
            xhrT.open("GET", "https://api.dailymotion.com/videos?search=" + encodeURIComponent(clean + " official trailer") + "&fields=id,title&limit=4&sort=relevance");
            xhrT.send();
        };

        if (detailItem && (detailItem.sourceProvider === "watched" || detailItem.sourceProvider === "bingebang") && /^\d+$/.test(String(detailItem.id || ""))) {
            var mdKind = detailItem.mediaType === "series" ? "tv" : "movie";
            var xhrV = new XMLHttpRequest();
            xhrV.onreadystatechange = function() {
                if (xhrV.readyState !== XMLHttpRequest.DONE) return;
                if (!detailOpen || detailItem.title !== expected) return;
                if (xhrV.status >= 200 && xhrV.status < 400 && xhrV.responseText) {
                    try {
                        var vj = JSON.parse(xhrV.responseText);
                        var vids = (vj && Array.isArray(vj.results)) ? vj.results : [];
                        var bestKey = "";
                        for (var vi = 0; vi < vids.length; vi++) {
                            var vd = vids[vi];
                            if (vd && vd.site === "YouTube" && vd.key) {
                                if (vd.type === "Trailer") { bestKey = String(vd.key); break; }
                                if (bestKey === "") bestKey = String(vd.key);
                            }
                        }
                        if (bestKey !== "") {
                            var ytMd = "https://www.youtube.com/embed/" + bestKey + "?autoplay=1&mute=" + (browserRoot.previewMuted ? "1" : "0") + "&controls=0&modestbranding=1&rel=0&playsinline=1&loop=1&playlist=" + bestKey;
                            detailPreviewUrl = ytMd;
                            startPreviewPlayback(ytMd);
                            return;
                        }
                    } catch (eV) {}
                }
                fallbackSearch();
            };
            xhrV.onerror = function() { fallbackSearch(); };
            xhrV.open("GET", "https://api.themoviedb.org/3/" + mdKind + "/" + encodeURIComponent(String(detailItem.id)) + "/videos?api_key=4803cc94c4172a32fc2851dda48d254f");
            xhrV.send();
            return;
        }
        fallbackSearch();
    }

    function scoreEmbedByAudioPref(labelStr, urlStr, prefLang) {
        var txt = (String(labelStr || "") + " " + String(urlStr || "")).toLowerCase();
        var s = 0;
        if (urlStr.indexOf(".m3u8") >= 0) s += 50;
        if (urlStr.indexOf("vimeos.net") >= 0) s += 30;
        if (prefLang === "es") {
            if (txt.indexOf("latino") >= 0 || txt.indexOf("español") >= 0 || txt.indexOf("espanol") >= 0 || txt.indexOf("castellano") >= 0 || txt.indexOf("(es)") >= 0) s += 120;
            else if (txt.indexOf("subtitulado") >= 0 || txt.indexOf("sub") >= 0) s += 70;
            else if (txt.indexOf("english") >= 0 || txt.indexOf("inglés") >= 0 || txt.indexOf("ingles") >= 0) s -= 20;
        } else {
            if (txt.indexOf("english") >= 0 || txt.indexOf("inglés") >= 0 || txt.indexOf("ingles") >= 0 || txt.indexOf("flicx") >= 0 || txt.indexOf("watched") >= 0) s += 120;
            else if (txt.indexOf("subtitulado") >= 0) s += 60;
            else if (txt.indexOf("latino") >= 0 || txt.indexOf("español") >= 0) s -= 20;
        }
        return s;
    }

    function appendPlayerEmbedsFromJson(jsonText, providerLabel) {
        var collected = [];
        try {
            var res = JSON.parse(jsonText);
            var embeds = (res && res.data && Array.isArray(res.data.embeds)) ? res.data.embeds
                       : (res && Array.isArray(res.embeds) ? res.embeds
                       : (res && res.data && Array.isArray(res.data.sources) ? res.data.sources : []));
            var i;
            for (i = 0; i < embeds.length; i++) {
                var emb = embeds[i];
                var srcUrl = String(emb.url || emb.src || "").trim();
                if (srcUrl.indexOf("//") === 0) srcUrl = "https:" + srcUrl;
                if (srcUrl === "" || srcUrl.indexOf("vidsrc.icu") >= 0 || srcUrl.indexOf("moviedeck.xyz") >= 0) continue;
                var dup = false;
                for (var k = 0; k < playerSourcesModel.count; k++) {
                    if (playerSourcesModel.get(k).url === srcUrl) { dup = true; break; }
                }
                if (dup) continue;
                var srvName = String(emb.service_name || emb.server || emb.lang || emb.language || emb.audio || ("Server " + (collected.length + 1)));
                var lbl = providerLabel !== "" ? (srvName + " (" + providerLabel + ")") : srvName;
                collected.push({ label: lbl, url: srcUrl, score: scoreEmbedByAudioPref(lbl, srcUrl, audioPrefLang) });
            }
            collected.sort(function(a, b) { return b.score - a.score; });
            for (i = 0; i < collected.length; i++) {
                playerSourcesModel.append({ label: collected[i].label, url: collected[i].url });
            }
        } catch (e) {}
        return playerSourcesModel.count > 0 ? playerSourcesModel.get(0).url : "";
    }

    function appendUniqueSource(lbl, srcUrl) {
        if (!srcUrl || srcUrl === "") return;
        for (var k = 0; k < playerSourcesModel.count; k++) {
            if (playerSourcesModel.get(k).url === srcUrl) return;
        }
        playerSourcesModel.append({ label: lbl, url: srcUrl });
    }

    function resolveFliCxWatchBundle(slugVal, expectedTitle, andAutoLaunch, seasonN, epNum, onDone) {
        var isSerFx = (detailItem && detailItem.mediaType === "series");
        var cleanSlug = String(slugVal || "").trim();
        if (cleanSlug === "") {
            if (onDone) { onDone(); return; }
            streamsLoading = false;
            return;
        }
        var watchUrls = isSerFx
            ? [
                "https://fli.cx/watch/" + encodeURIComponent(cleanSlug) + "/s" + Math.max(1, seasonN || 1) + "e" + Math.max(1, epNum || 1),
                "https://fli.cx/watch/" + encodeURIComponent(cleanSlug)
              ]
            : ["https://fli.cx/watch/" + encodeURIComponent(cleanSlug)];

        var tryWatchIdx = function(wIdx) {
            if (wIdx >= watchUrls.length) {
                if (onDone) { onDone(); return; }
                streamsLoading = false;
                return;
            }
            var watchUrl = watchUrls[wIdx];
            var xhrFxW = new XMLHttpRequest();
            xhrFxW.onreadystatechange = function() {
                if (xhrFxW.readyState !== XMLHttpRequest.DONE) return;
                if (!detailOpen || detailItem.title !== expectedTitle) {
                    if (onDone) onDone();
                    return;
                }
                var pickedStream = "";
                if (xhrFxW.status >= 200 && xhrFxW.status < 400 && xhrFxW.responseText) {
                    var body = xhrFxW.responseText;
                    var hlsM = body.match(/"sources"\s*:\s*\[\s*\{\s*"src"\s*:\s*"([^"]+\.m3u8[^"]*)"/i)
                            || body.match(/(\/api\/s\/[^"'\s\\<>]+\.m3u8(?:\?[^"'\s\\<>]*)?)/i)
                            || body.match(/(https?:\/\/[^"'\s\\<>]+\.m3u8(?:\?[^"'\s\\<>]*)?)/i);
                    if (hlsM && hlsM[1]) {
                        var rawSrc = hlsM[1].replace(/\\u0026/g, "&").replace(/\\\//g, "/");
                        if (rawSrc.indexOf("//") === 0) rawSrc = "https:" + rawSrc;
                        else if (rawSrc.indexOf("/") === 0) rawSrc = "https://fli.cx" + rawSrc;
                        pickedStream = rawSrc;
                        appendUniqueSource("Fli.cx HD (EN)", pickedStream);
                        if (detailPlayUrl === "" || audioPrefLang === "en") detailPlayUrl = pickedStream;
                    }
                    var tmdbM = body.match(/"tmdbId"\s*:\s*(\d+)/i);
                    if (tmdbM && tmdbM[1]) fetchSubtitlesForCurrentDetail(tmdbM[1], isSerFx, seasonN || 1, epNum || 1);
                    var trkRe = /"src"\s*:\s*"([^"]+\.(?:vtt|srt)[^"]*)"[^}]*"label"\s*:\s*"([^"]+)"/gi;
                    var tm;
                    var nextTracks = subtitleTracks.slice(0);
                    while ((tm = trkRe.exec(body)) !== null) {
                        var tUrl = tm[1].replace(/\\\//g, "/");
                        if (tUrl.indexOf("/") === 0) tUrl = "https://fli.cx" + tUrl;
                        var tLbl = String(tm[2] || "").toLowerCase();
                        if (tLbl.indexOf("english") >= 0 || tLbl === "en") nextTracks.push({ lang: "en", label: "English", url: tUrl });
                        else if (tLbl.indexOf("spanish") >= 0 || tLbl.indexOf("español") >= 0 || tLbl === "es") nextTracks.push({ lang: "es", label: "Español", url: tUrl });
                    }
                    subtitleTracks = nextTracks;
                }
                if (pickedStream === "" && wIdx + 1 < watchUrls.length) {
                    tryWatchIdx(wIdx + 1);
                    return;
                }
                if (onDone) { onDone(); return; }
                streamsLoading = false;
                if (detailPlayUrl === "" && playerSourcesModel.count > 0) {
                    detailPlayUrl = playerSourcesModel.get(0).url;
                }
                if ((andAutoLaunch || fullscreenPending) && fullscreenVideo && detailPlayUrl !== "") {
                    fullscreenPending = false;
                    mountFullscreenTarget(detailPlayUrl);
                }
            };
            xhrFxW.onerror = function() {
                if (wIdx + 1 < watchUrls.length) {
                    tryWatchIdx(wIdx + 1);
                    return;
                }
                if (onDone) { onDone(); return; }
                streamsLoading = false;
                if ((andAutoLaunch || fullscreenPending) && fullscreenVideo && detailPlayUrl !== "") {
                    fullscreenPending = false;
                    mountFullscreenTarget(detailPlayUrl);
                }
            };
            xhrFxW.open("GET", watchUrl);
            xhrFxW.setRequestHeader("RSC", "1");
            xhrFxW.send();
        };
        tryWatchIdx(0);
    }

    function cleanAnimeSearchTitleQml(rawTitle) {
        return String(rawTitle || "")
            .replace(/\(\s*(?:19|20)\d{2}\s*\)/g, " ")
            .replace(/\s*[:\-–]\s*(?:The\s+)?(?:Final\s+)?(?:Season|Part|Cour|Arc|Chapter|The Movie)\b[\s\S]*$/i, "")
            .replace(/\b(?:The\s+)?Final\s+Season\b[\s\S]*$/i, "")
            .replace(/\b(?:Season|Part|Cour)\s*\d+\b[\s\S]*$/i, "")
            .replace(/\s+(?:II|III|IV|V)$/i, "")
            .replace(/\s+/g, " ")
            .trim();
    }

    function scoreFliCxCandidateQml(itemTitle, queryTitle, wantSeries, itemMediaType) {
        var normItem = String(itemTitle || "").toLowerCase().replace(/[^a-z0-9\s]/g, " ").replace(/\s+/g, " ").trim();
        var normQuery = String(queryTitle || "").toLowerCase().replace(/[^a-z0-9\s]/g, " ").replace(/\s+/g, " ").trim();
        var sc = 0;
        if (normItem === normQuery) sc += 300;
        else if (normItem.indexOf(normQuery) === 0) sc += 160;
        else if (normItem.indexOf(normQuery) >= 0) sc += 90;
        if ((wantSeries && itemMediaType === "series") || (!wantSeries && itemMediaType === "movie")) sc += 80;
        var junkTerms = ["audio edition", "creating the world", "creating ", "making of", "behind the", "inside the", "documentary", "featurette", "recap", "cast reunion"];
        for (var ji = 0; ji < junkTerms.length; ji++) {
            if (normItem.indexOf(junkTerms[ji]) >= 0 && normQuery.indexOf(junkTerms[ji]) < 0) sc -= 400;
        }
        return sc;
    }

    function resolveCrossProviderStreams(expectedTitle, isSer, seasonN, epNum, andAutoLaunch, fallbackUrl) {
        var isAni = Boolean(detailItem && (String(detailItem.feedTag || "").indexOf("anime") >= 0 || String(detailItem.slug || "").indexOf("anime-") === 0));
        var baseClean = String(expectedTitle || "").replace(/\(\s*(?:19|20)\d{2}\s*\)/g, "").replace(/\s+/g, " ").trim();
        var cleanQ = isAni ? cleanAnimeSearchTitleQml(baseClean) : baseClean;
        if (cleanQ === "") cleanQ = baseClean;
        if (cleanQ === "") {
            if (fallbackUrl) appendUniqueSource("Web Source", fallbackUrl);
            if (detailPlayUrl === "" && playerSourcesModel.count > 0) detailPlayUrl = playerSourcesModel.get(0).url;
            streamsLoading = false;
            return;
        }
        var pendingX = 3;
        var finishX = function() {
            pendingX--;
            if (pendingX <= 0) {
                if (playerSourcesModel.count === 0 && fallbackUrl) {
                    appendUniqueSource("Web Source", fallbackUrl);
                }
                streamsLoading = false;
                if (detailPlayUrl === "" && playerSourcesModel.count > 0) {
                    detailPlayUrl = playerSourcesModel.get(0).url;
                }
                if ((andAutoLaunch || fullscreenPending) && fullscreenVideo && detailPlayUrl !== "") {
                    fullscreenPending = false;
                    mountFullscreenTarget(detailPlayUrl);
                }
            }
        };

        // 1. Fli.cx search -> score and try top 3 matching candidates until direct .m3u8 resolves
        var xhrFxS = new XMLHttpRequest();
        xhrFxS.onreadystatechange = function() {
            if (xhrFxS.readyState !== XMLHttpRequest.DONE) return;
            if (!detailOpen || detailItem.title !== expectedTitle) { finishX(); return; }
            var candidates = [];
            if (xhrFxS.status >= 200 && xhrFxS.status < 400 && xhrFxS.responseText) {
                var fxList = parseFliCxSearchList(xhrFxS.responseText);
                for (var fi = 0; fi < fxList.length; fi++) {
                    var cand = fxList[fi];
                    var sc = scoreFliCxCandidateQml(cand.title, cleanQ, isSer, cand.mediaType);
                    if (sc > -100) candidates.push({ slug: cand.apiSlug, score: sc });
                }
                candidates.sort(function(a, b) { return b.score - a.score; });
            }
            var tryCandIdx = function(ci) {
                if (ci >= Math.min(3, candidates.length)) { finishX(); return; }
                var beforeCount = playerSourcesModel.count;
                resolveFliCxWatchBundle(candidates[ci].slug, expectedTitle, andAutoLaunch, seasonN, epNum, function() {
                    if (playerSourcesModel.count > beforeCount) finishX();
                    else tryCandIdx(ci + 1);
                });
            };
            if (candidates.length > 0) { tryCandIdx(0); return; }
            finishX();
        };
        xhrFxS.onerror = function() { finishX(); };
        xhrFxS.open("GET", "https://fli.cx/api/search?q=" + encodeURIComponent(cleanQ));
        xhrFxS.setRequestHeader("Accept", "application/json");
        xhrFxS.send();

        // Helper: search LaMovie & Fanpelis across English + Spanish localized titles
        var searchLaMovieAndFanpelis = function(queryTerms) {
            var qArr = (Array.isArray(queryTerms) && queryTerms.length > 0) ? queryTerms : [cleanQ];
            var searchLmIdx = function(qi) {
                if (qi >= qArr.length) { finishX(); return; }
                var xhrLmS = new XMLHttpRequest();
                xhrLmS.onreadystatechange = function() {
                    if (xhrLmS.readyState !== XMLHttpRequest.DONE) return;
                    if (!detailOpen || detailItem.title !== expectedTitle) { finishX(); return; }
                    if (xhrLmS.status >= 200 && xhrLmS.status < 400 && xhrLmS.responseText) {
                        try {
                            var lmJ = JSON.parse(xhrLmS.responseText);
                            var lmPosts = (lmJ && lmJ.data && Array.isArray(lmJ.data.posts)) ? lmJ.data.posts : [];
                            var bestLm = lmPosts.length > 0 ? lmPosts[0] : null;
                            if (bestLm && bestLm._id) {
                                var xhrLmP = new XMLHttpRequest();
                                xhrLmP.onreadystatechange = function() {
                                    if (xhrLmP.readyState !== XMLHttpRequest.DONE) return;
                                    if (!detailOpen || detailItem.title !== expectedTitle) { finishX(); return; }
                                    if (xhrLmP.status >= 200 && xhrLmP.status < 400 && xhrLmP.responseText) {
                                        var prefLm = appendPlayerEmbedsFromJson(xhrLmP.responseText, "LaMovie");
                                        if (prefLm !== "" && (detailPlayUrl === "" || audioPrefLang === "es")) detailPlayUrl = prefLm;
                                    }
                                    finishX();
                                };
                                xhrLmP.onerror = function() { finishX(); };
                                xhrLmP.open("GET", "https://lamovie.org/wp-api/v1/player?postId=" + encodeURIComponent(String(bestLm._id)) + "&demo=0");
                                xhrLmP.setRequestHeader("Accept", "application/json");
                                xhrLmP.send();
                                return;
                            }
                        } catch (eLm) {}
                    }
                    searchLmIdx(qi + 1);
                };
                xhrLmS.onerror = function() { searchLmIdx(qi + 1); };
                xhrLmS.open("GET", "https://lamovie.org/wp-api/v1/search?q=" + encodeURIComponent(qArr[qi]) + "&postType=" + (isSer ? "tvshows" : "movies") + "&postsPerPage=4&page=1");
                xhrLmS.setRequestHeader("Accept", "application/json");
                xhrLmS.send();
            };

            var searchFpIdx = function(qi) {
                if (qi >= qArr.length) { finishX(); return; }
                var xhrFpS = new XMLHttpRequest();
                xhrFpS.onreadystatechange = function() {
                    if (xhrFpS.readyState !== XMLHttpRequest.DONE) return;
                    if (!detailOpen || detailItem.title !== expectedTitle) { finishX(); return; }
                    if (xhrFpS.status >= 200 && xhrFpS.status < 400 && xhrFpS.responseText) {
                        try {
                            var fpJ = JSON.parse(xhrFpS.responseText);
                            var fpPosts = (fpJ && fpJ.data && Array.isArray(fpJ.data.posts)) ? fpJ.data.posts : [];
                            var bestFp = fpPosts.length > 0 ? fpPosts[0] : null;
                            if (bestFp && bestFp._id) {
                                var xhrFpP = new XMLHttpRequest();
                                xhrFpP.onreadystatechange = function() {
                                    if (xhrFpP.readyState !== XMLHttpRequest.DONE) return;
                                    if (!detailOpen || detailItem.title !== expectedTitle) { finishX(); return; }
                                    if (xhrFpP.status >= 200 && xhrFpP.status < 400 && xhrFpP.responseText) {
                                        var prefFp = appendPlayerEmbedsFromJson(xhrFpP.responseText, "Fanpelis");
                                        if (detailPlayUrl === "" && prefFp !== "") detailPlayUrl = prefFp;
                                    }
                                    finishX();
                                };
                                xhrFpP.onerror = function() { finishX(); };
                                xhrFpP.open("GET", "https://fanpelis.to/api/rest/player?post_id=" + encodeURIComponent(String(bestFp._id)) + "&_any=1");
                                xhrFpP.setRequestHeader("Accept", "application/json");
                                xhrFpP.send();
                                return;
                            }
                        } catch (eFp) {}
                    }
                    searchFpIdx(qi + 1);
                };
                xhrFpS.onerror = function() { searchFpIdx(qi + 1); };
                xhrFpS.open("GET", "https://fanpelis.to/api/rest/search?q=" + encodeURIComponent(qArr[qi]) + "&post_type=" + (isSer ? "tvshows" : "movies") + "&posts_per_page=4&page=1");
                xhrFpS.setRequestHeader("Accept", "application/json");
                xhrFpS.send();
            };

            searchLmIdx(0);
            searchFpIdx(0);
        };

        var curIdStr = String((detailItem && detailItem.id) || "");
        if (/^\d+$/.test(curIdStr)) {
            var xhrEs = new XMLHttpRequest();
            xhrEs.onreadystatechange = function() {
                if (xhrEs.readyState !== XMLHttpRequest.DONE) return;
                if (!detailOpen || detailItem.title !== expectedTitle) { finishX(); finishX(); return; }
                var terms = [cleanQ];
                if (xhrEs.status >= 200 && xhrEs.status < 400 && xhrEs.responseText) {
                    try {
                        var ej = JSON.parse(xhrEs.responseText);
                        var esTitle = String((ej && (ej.title || ej.name)) || "").trim();
                        if (esTitle !== "" && esTitle.toLowerCase() !== cleanQ.toLowerCase()) terms.push(esTitle);
                    } catch (eEs) {}
                }
                searchLaMovieAndFanpelis(terms);
            };
            xhrEs.onerror = function() { searchLaMovieAndFanpelis([cleanQ]); };
            xhrEs.open("GET", "https://api.themoviedb.org/3/" + (isSer ? "tv/" : "movie/") + encodeURIComponent(curIdStr) + "?api_key=4803cc94c4172a32fc2851dda48d254f&language=es-MX");
            xhrEs.send();
        } else {
            searchLaMovieAndFanpelis([cleanQ]);
        }
    }

    function tryNextFullscreenSource() {
        if (!fullscreenVideo || playerSourcesModel.count <= 1) return false;
        var nextIdx = selectedPlayerIdx + 1;
        if (nextIdx >= playerSourcesModel.count) return false;
        selectedPlayerIdx = nextIdx;
        var nextSrc = playerSourcesModel.get(nextIdx);
        if (nextSrc && nextSrc.url) {
            detailPlayUrl = nextSrc.url;
            fullscreenStatusText = tr("Switching server...");
            mountFullscreenTarget(nextSrc.url);
            return true;
        }
        return false;
    }

    function loadPlayerSourcesByPostId(targetId, expectedTitle, andAutoLaunch, providerOverride) {
        var prov = providerOverride || (detailItem && detailItem.sourceProvider ? detailItem.sourceProvider : "lamovie");
        var isFp = (prov === "fanpelis");
        var isMd = (prov === "watched" || prov === "bingebang");
        var isFx = (prov === "flicx");
        var isLv = (prov === "levidia");
        var isCustom = (prov === "custom");

        playerSourcesModel.clear();
        selectedPlayerIdx = 0;

        if (isCustom && detailItem && detailItem.pageUrl) {
            playerSourcesModel.append({ label: detailItem.source || "Custom URL", url: detailItem.pageUrl });
            detailPlayUrl = detailItem.pageUrl;
            streamsLoading = false;
            if ((andAutoLaunch || fullscreenPending) && fullscreenVideo) {
                fullscreenPending = false;
                mountFullscreenTarget(detailPlayUrl);
            }
            return;
        }

        if (isFx && detailItem) {
            var epNumFx = (episodesModel.count > 0 && selectedEpisodeIdx >= 0 && selectedEpisodeIdx < episodesModel.count && episodesModel.get(selectedEpisodeIdx).epNum)
                ? episodesModel.get(selectedEpisodeIdx).epNum : (selectedEpisodeIdx + 1);
            resolveFliCxWatchBundle(detailItem.apiSlug || targetId, expectedTitle, andAutoLaunch, activeSeason, epNumFx, null);
            return;
        }

        if (isLv && detailItem) {
            var epNumLv = (episodesModel.count > 0 && selectedEpisodeIdx >= 0 && selectedEpisodeIdx < episodesModel.count && episodesModel.get(selectedEpisodeIdx).epNum)
                ? episodesModel.get(selectedEpisodeIdx).epNum : (selectedEpisodeIdx + 1);
            resolveCrossProviderStreams(expectedTitle, detailItem.mediaType === "series", activeSeason, epNumLv, andAutoLaunch, detailItem.pageUrl || "");
            return;
        }

        if (isMd) {
            var isSerMd = (detailItem && detailItem.mediaType === "series");
            var epNumMd = (episodesModel.count > 0 && selectedEpisodeIdx >= 0 && selectedEpisodeIdx < episodesModel.count && episodesModel.get(selectedEpisodeIdx).epNum)
                ? episodesModel.get(selectedEpisodeIdx).epNum : (selectedEpisodeIdx + 1);
            fetchSubtitlesForCurrentDetail(detailItem && detailItem.id ? detailItem.id : targetId, isSerMd, activeSeason, epNumMd);
            resolveCrossProviderStreams(expectedTitle, isSerMd, activeSeason, epNumMd, andAutoLaunch, "");
            return;
        }

        if (/^\d+$/.test(String(targetId || ""))) {
            fetchSubtitlesForCurrentDetail(targetId, detailItem && detailItem.mediaType === "series", activeSeason, (selectedEpisodeIdx + 1));
        }

        var baseUrl = isFp
            ? ("https://fanpelis.to/api/rest/player?post_id=" + encodeURIComponent(targetId) + "&_any=1")
            : ("https://lamovie.org/wp-api/v1/player?postId=" + encodeURIComponent(targetId) + "&demo=0");

        var pending = 1;
        var hasAlt = (detailItem && detailItem.altId && detailItem.altId !== "" && detailItem.altProvider && detailItem.altProvider !== "" && detailItem.mediaType === "movie");
        if (hasAlt) pending = 2;

        var finishLoad = function() {
            pending--;
            if (pending > 0) return;
            streamsLoading = false;
            if (detailPlayUrl === "" && playerSourcesModel.count > 0) {
                detailPlayUrl = playerSourcesModel.get(0).url;
            } else if (detailPlayUrl === "" && detailItem && detailItem.pageUrl) {
                detailPlayUrl = detailItem.pageUrl;
            }
            if ((andAutoLaunch || fullscreenPending) && fullscreenVideo) {
                fullscreenPending = false;
                mountFullscreenTarget(detailPlayUrl !== "" ? detailPlayUrl : detailItem.pageUrl);
            }
        };

        var xhrP = new XMLHttpRequest();
        xhrP.onreadystatechange = function() {
            if (xhrP.readyState !== XMLHttpRequest.DONE) return;
            if (!detailOpen || detailItem.title !== expectedTitle) return;
            if (xhrP.status >= 200 && xhrP.status < 400 && xhrP.responseText) {
                var provLbl = isFp ? "Fanpelis" : "LaMovie";
                var pref = appendPlayerEmbedsFromJson(xhrP.responseText, provLbl);
                if (pref !== "") detailPlayUrl = pref;
            }
            finishLoad();
        };
        xhrP.onerror = function() { finishLoad(); };
        xhrP.open("GET", baseUrl);
        xhrP.setRequestHeader("Accept", "application/json");
        xhrP.send();

        if (hasAlt) {
            var altIsFp = (detailItem.altProvider === "fanpelis");
            var altIsMd = (detailItem.altProvider === "watched" || detailItem.altProvider === "bingebang");
            if (altIsMd) {
                fetchSubtitlesForCurrentDetail(detailItem.altId, false, 1, 1);
                finishLoad();
                return;
            }
            var altUrl = altIsFp
                ? ("https://fanpelis.to/api/rest/player?post_id=" + encodeURIComponent(detailItem.altId) + "&_any=1")
                : ("https://lamovie.org/wp-api/v1/player?postId=" + encodeURIComponent(detailItem.altId) + "&demo=0");
            var xhrA = new XMLHttpRequest();
            xhrA.onreadystatechange = function() {
                if (xhrA.readyState !== XMLHttpRequest.DONE) return;
                if (!detailOpen || detailItem.title !== expectedTitle) return;
                if (xhrA.status >= 200 && xhrA.status < 400 && xhrA.responseText) {
                    var altLbl = altIsFp ? "Fanpelis" : "LaMovie";
                    var prefA = appendPlayerEmbedsFromJson(xhrA.responseText, altLbl);
                    if (detailPlayUrl === "" && prefA !== "") detailPlayUrl = prefA;
                }
                finishLoad();
            };
            xhrA.onerror = function() { finishLoad(); };
            xhrA.open("GET", altUrl);
            xhrA.setRequestHeader("Accept", "application/json");
            xhrA.send();
        }
    }

    function loadSeasonEpisodes(postId, seasonNum, expectedTitle) {
        if (!postId) return;
        activeSeason = Math.max(1, parseInt(seasonNum, 10) || 1);
        streamsLoading = true;
        episodesModel.clear();
        selectedEpisodeIdx = 0;

        var isFp = (detailItem && detailItem.sourceProvider === "fanpelis");
        var isMd = (detailItem && (detailItem.sourceProvider === "watched" || detailItem.sourceProvider === "bingebang"));

        if (isMd) {
            var xhrShow = new XMLHttpRequest();
            xhrShow.onreadystatechange = function() {
                if (xhrShow.readyState !== XMLHttpRequest.DONE) return;
                if (!detailOpen || detailItem.title !== expectedTitle) return;
                if (xhrShow.status >= 200 && xhrShow.status < 400 && xhrShow.responseText) {
                    try {
                        var sj = JSON.parse(xhrShow.responseText);
                        var rawSeasons = (sj && Array.isArray(sj.seasons)) ? sj.seasons : [];
                        var parsedNums = [];
                        var seenS = {};
                        for (var rs = 0; rs < rawSeasons.length; rs++) {
                            var snVal = parseInt(rawSeasons[rs] && rawSeasons[rs].season_number, 10);
                            if (!isNaN(snVal) && snVal >= 1 && !seenS[snVal]) {
                                seenS[snVal] = true;
                                parsedNums.push(snVal);
                            }
                        }
                        if (parsedNums.length === 0) {
                            var numS = parseInt((sj && sj.number_of_seasons) ? sj.number_of_seasons : 1, 10) || 1;
                            for (var ss = 1; ss <= numS; ss++) parsedNums.push(ss);
                        }
                        parsedNums.sort(function(a, b) { return a - b; });
                        seasonsModel.clear();
                        for (var si0 = 0; si0 < parsedNums.length; si0++) {
                            seasonsModel.append({ seasonNum: parsedNums[si0] });
                        }
                    } catch (eS) {}
                }
                if (seasonsModel.count === 0) seasonsModel.append({ seasonNum: 1 });
            };
            xhrShow.open("GET", "https://api.themoviedb.org/3/tv/" + encodeURIComponent(postId) + "?api_key=4803cc94c4172a32fc2851dda48d254f&language=en-US");
            xhrShow.send();

            var xhrSeason = new XMLHttpRequest();
            xhrSeason.onreadystatechange = function() {
                if (xhrSeason.readyState !== XMLHttpRequest.DONE) return;
                if (!detailOpen || detailItem.title !== expectedTitle) return;
                if (xhrSeason.status >= 200 && xhrSeason.status < 400 && xhrSeason.responseText) {
                    try {
                        var seJson = JSON.parse(xhrSeason.responseText);
                        var eps = (seJson && Array.isArray(seJson.episodes)) ? seJson.episodes : [];
                        for (var ei = 0; ei < eps.length; ei++) {
                            var epObj = eps[ei];
                            if (!epObj) continue;
                            var epN = parseInt(epObj.episode_number || (ei + 1), 10) || (ei + 1);
                            episodesModel.append({ eid: String(postId), epNum: epN, title: decodeEntities(epObj.name || ("Episode " + epN)) });
                        }
                    } catch (eSe) {}
                }
                if (episodesModel.count === 0) episodesModel.append({ eid: String(postId), epNum: 1, title: "Episode 1" });
                selectedEpisodeIdx = 0;
                loadPlayerSourcesByPostId(postId, expectedTitle, false, (detailItem && detailItem.sourceProvider ? detailItem.sourceProvider : "watched"));
            };
            xhrSeason.onerror = function() {
                if (seasonsModel.count === 0) seasonsModel.append({ seasonNum: 1 });
                episodesModel.append({ eid: String(postId), epNum: 1, title: "Episode 1" });
                loadPlayerSourcesByPostId(postId, expectedTitle, false, (detailItem && detailItem.sourceProvider ? detailItem.sourceProvider : "watched"));
            };
            xhrSeason.open("GET", "https://api.themoviedb.org/3/tv/" + encodeURIComponent(postId) + "/season/" + activeSeason + "?api_key=4803cc94c4172a32fc2851dda48d254f&language=en-US");
            xhrSeason.send();
            return;
        }

        var epUrl = isFp
            ? ("https://fanpelis.to/api/rest/episodes?post_id=" + encodeURIComponent(postId))
            : ("https://lamovie.org/wp-api/v1/single/episodes/list?_id=" + encodeURIComponent(postId) + "&season=" + activeSeason + "&page=1&postsPerPage=80");

        var xhrEp = new XMLHttpRequest();
        xhrEp.onreadystatechange = function() {
            if (xhrEp.readyState !== XMLHttpRequest.DONE) return;
            if (!detailOpen || detailItem.title !== expectedTitle) return;
            var firstEpId = "";
            if (xhrEp.status >= 200 && xhrEp.status < 400 && xhrEp.responseText) {
                try {
                    var epJson = JSON.parse(xhrEp.responseText);
                    if (isFp) {
                        var rawPosts = (epJson && epJson.data && Array.isArray(epJson.data.posts)) ? epJson.data.posts
                                     : (epJson && epJson.data && Array.isArray(epJson.data.episodes) ? epJson.data.episodes
                                     : (Array.isArray(epJson && epJson.data) ? epJson.data : []));
                        var seasonMap = {};
                        var sList = [];
                        for (var k = 0; k < rawPosts.length; k++) {
                            var rp = rawPosts[k];
                            if (!rp) continue;
                            var sn = parseInt(rp.season || rp.season_number || 1, 10) || 1;
                            if (!seasonMap[sn]) { seasonMap[sn] = true; sList.push(sn); }
                            if (sn === activeSeason) {
                                var rpid = String(rp._id || rp.id || "");
                                if (rpid !== "") {
                                    episodesModel.append({ eid: rpid, epNum: episodesModel.count + 1, title: decodeEntities(rp.title || rp.name || ("Episode " + (episodesModel.count + 1))) });
                                    if (firstEpId === "") firstEpId = rpid;
                                }
                            }
                        }
                        if (sList.length > 0) {
                            sList.sort(function(a, b) { return a - b; });
                            seasonsModel.clear();
                            for (var si2 = 0; si2 < sList.length; si2++) seasonsModel.append({ seasonNum: sList[si2] });
                        }
                    } else {
                        if (epJson && epJson.data && Array.isArray(epJson.data.seasons) && epJson.data.seasons.length > 0) {
                            var sArr = epJson.data.seasons;
                            var lmSeasons = [];
                            var lmSeen = {};
                            for (var si = 0; si < sArr.length; si++) {
                                var rawSEntry = sArr[si];
                                var sNum = (rawSEntry && typeof rawSEntry === "object")
                                    ? parseInt(rawSEntry.season || rawSEntry.season_number || rawSEntry.number || rawSEntry.id, 10)
                                    : parseInt(rawSEntry, 10);
                                if (!isNaN(sNum) && sNum >= 1 && !lmSeen[sNum]) {
                                    lmSeen[sNum] = true;
                                    lmSeasons.push(sNum);
                                }
                            }
                            if (lmSeasons.length > 0) {
                                lmSeasons.sort(function(a, b) { return a - b; });
                                seasonsModel.clear();
                                for (var lsi = 0; lsi < lmSeasons.length; lsi++) seasonsModel.append({ seasonNum: lmSeasons[lsi] });
                            }
                        }
                        var epPosts = (epJson && epJson.data && Array.isArray(epJson.data.posts)) ? epJson.data.posts : [];
                        for (var i = 0; i < epPosts.length; i++) {
                            var ep = epPosts[i];
                            if (!ep || (!ep._id && !ep.id)) continue;
                            var epIdStr = String(ep._id || ep.id);
                            episodesModel.append({ eid: epIdStr, epNum: i + 1, title: decodeEntities(ep.title || ("Episode " + (i + 1))) });
                            if (firstEpId === "") firstEpId = epIdStr;
                        }
                    }
                } catch (e) {}
            }
            if (seasonsModel.count === 0) seasonsModel.append({ seasonNum: 1 });
            selectedEpisodeIdx = 0;
            loadPlayerSourcesByPostId(firstEpId !== "" ? firstEpId : postId, expectedTitle, false, isFp ? "fanpelis" : "lamovie");
        };
        xhrEp.onerror = function() {
            if (seasonsModel.count === 0) seasonsModel.append({ seasonNum: 1 });
            streamsLoading = false;
        };
        xhrEp.open("GET", epUrl);
        xhrEp.setRequestHeader("Accept", "application/json");
        xhrEp.send();
    }

    function fetchProviderPlayers(postId, mediaType, expectedTitle, providerName) {
        playerSourcesModel.clear();
        seasonsModel.clear();
        episodesModel.clear();
        activeSeason = 1;
        if (!postId) { streamsLoading = false; return; }
        streamsLoading = true;
        var isAniSlug = Boolean(detailItem && (String(detailItem.feedTag || "").indexOf("anime") >= 0 || String(detailItem.slug || "").indexOf("anime-") === 0));
        if (providerName === "bingebang" || isAniSlug) {
            var cleanLookup = isAniSlug ? cleanAnimeSearchTitleQml(expectedTitle) : String(expectedTitle || "").replace(/\(\s*(?:19|20)\d{2}\s*\)/g, "").trim();
            var tmdbSearchKind = (mediaType === "series") ? "tv" : "movie";
            var xhrRealId = new XMLHttpRequest();
            xhrRealId.onreadystatechange = function() {
                if (xhrRealId.readyState !== XMLHttpRequest.DONE) return;
                if (!detailOpen || detailItem.title !== expectedTitle) return;
                var resolvedId = String(postId);
                if (xhrRealId.status >= 200 && xhrRealId.status < 400 && xhrRealId.responseText) {
                    try {
                        var rj = JSON.parse(xhrRealId.responseText);
                        var rList = (rj && Array.isArray(rj.results)) ? rj.results : [];
                        if (rList.length > 0 && rList[0] && rList[0].id) {
                            resolvedId = String(rList[0].id);
                            detailItem.id = resolvedId;
                            if (rList[0].backdrop_path && (!detailBackdrop || detailBackdrop === "")) {
                                detailBackdrop = "https://image.tmdb.org/t/p/w780" + rList[0].backdrop_path;
                            }
                            fetchDetailTitleLogo(detailItem);
                        }
                    } catch (eR) {}
                }
                if (mediaType === "series") loadSeasonEpisodes(resolvedId, 1, expectedTitle);
                else loadPlayerSourcesByPostId(resolvedId, expectedTitle, false, providerName);
            };
            xhrRealId.onerror = function() {
                if (mediaType === "series") loadSeasonEpisodes(postId, 1, expectedTitle);
                else loadPlayerSourcesByPostId(postId, expectedTitle, false, providerName);
            };
            xhrRealId.open("GET", "https://api.themoviedb.org/3/search/" + tmdbSearchKind + "?api_key=4803cc94c4172a32fc2851dda48d254f&language=en-US&query=" + encodeURIComponent(cleanLookup || expectedTitle));
            xhrRealId.send();
            return;
        }
        if (mediaType === "series") {
            loadSeasonEpisodes(postId, 1, expectedTitle);
        } else {
            loadPlayerSourcesByPostId(postId, expectedTitle, false, providerName);
        }
    }

    function fetchDetailTitleLogo(item) {
        detailLogoUrl = "";
        if (!item || !/^\d+$/.test(String(item.id || ""))) return;
        var kind = item.mediaType === "series" ? "tv" : "movie";
        var expectedT = item.title;
        var xhrL = new XMLHttpRequest();
        xhrL.onreadystatechange = function() {
            if (xhrL.readyState !== XMLHttpRequest.DONE || !detailOpen || detailItem.title !== expectedT) return;
            if (xhrL.status >= 200 && xhrL.status < 400 && xhrL.responseText) {
                try {
                    var lj = JSON.parse(xhrL.responseText);
                    var logos = (lj && Array.isArray(lj.logos)) ? lj.logos : [];
                    var chosen = "";
                    for (var i = 0; i < logos.length; i++) {
                        if (logos[i] && logos[i].file_path && logos[i].iso_639_1 === "en") {
                            chosen = String(logos[i].file_path);
                            break;
                        }
                    }
                    if (chosen === "" && logos.length > 0 && logos[0] && logos[0].file_path) {
                        chosen = String(logos[0].file_path);
                    }
                    if (chosen !== "") {
                        detailLogoUrl = "https://image.tmdb.org/t/p/w500" + chosen.replace(/\.svg$/i, ".png");
                    }
                } catch (eL) {}
            }
        };
        xhrL.open("GET", "https://api.themoviedb.org/3/" + kind + "/" + encodeURIComponent(String(item.id)) + "/images?api_key=4803cc94c4172a32fc2851dda48d254f");
        xhrL.send();
    }

    function openItemDetail(idx) {
        if (idx < 0 || idx >= pageStreamModel.count) return;
        var item = pageStreamModel.get(idx);
        if (item.mediaType === "livetv") {
            openLiveChannelFullscreen(item, false);
            return;
        }
        if (typeof triggerHaptic === "function") triggerHaptic("launch");
        detailItem = {
            id: item.id, slug: item.slug, apiSlug: item.apiSlug || "", mediaType: item.mediaType,
            source: item.source, sourceProvider: item.sourceProvider || "lamovie",
            altId: item.altId || "", altSlug: item.altSlug || "", altProvider: item.altProvider || "",
            feedTag: item.feedTag || "",
            title: item.title, year: item.year, rating: item.rating, genre: item.genre,
            thumb: item.thumb, backdrop: item.backdrop, overview: item.overview,
            trailerId: item.trailerId, dmId: item.dmId || "", pageUrl: item.pageUrl
        };
        detailSynopsis = item.overview || "";
        detailBackdrop = item.backdrop || item.thumb || "";
        detailPreviewUrl = "";
        detailPreviewDirectUrl = "";
        detailPlayUrl = "";
        previewPaused = false;
        previewMuted = false;
        streamsLoading = true;
        fullscreenPending = false;
        subtitleTracks = [];
        activeSubtitleCues = [];
        activeSubtitleText = "";
        ccMode = "off";
        resumePromptOpen = false;
        pendingResumeMs = 0;
        seekOnReadyMs = 0;
        detailBtnIdx = 1;
        activeSeason = 1;
        selectedEpisodeIdx = 0;
        selectedPlayerIdx = 0;
        seasonDropdownOpen = false;
        episodeDropdownOpen = false;
        seasonPickerIdx = 0;
        episodePickerIdx = 0;
        seasonsModel.clear();
        episodesModel.clear();
        playerSourcesModel.clear();
        detailOpen = true;
        fullscreenVideo = false;
        focusZone = "detail";
        fetchDetailTitleLogo(item);
        resolvePreviewTrailerForTitle(item.title, item.dmId || "", false);
        fetchProviderPlayers(item.id, item.mediaType, item.title, item.sourceProvider || "lamovie");
        Qt.callLater(syncDetailSelector);
    }

    // ES5 Dean Edwards p,a,c,k,e,d unpacker to extract .m3u8 / .mp4 streams natively on Android Pegasus
    function unpackPacker(packedCode) {
        var match = packedCode.match(/eval\(\s*function\(\s*p\s*,\s*a\s*,\s*c\s*,\s*k\s*,\s*e\s*,\s*[dr]\s*\)\s*\{[\s\S]*?\}\(\s*(['"])([\s\S]*?)\1\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*(['"])([\s\S]*?)\5\.split\(\s*(['"])\|\7\s*\)/i);
        if (!match) return "";
        var p = match[2].replace(/\\'/g, "'").replace(/\\"/g, "\"").replace(/\\\\/g, "\\");
        var a = parseInt(match[3], 10) || 36;
        var c = parseInt(match[4], 10) || 0;
        var k = match[6].split("|");
        var encodeBase = function(num) {
            var prefix = num < a ? "" : encodeBase(Math.floor(num / a));
            var rem = num % a;
            var ch = rem > 35 ? String.fromCharCode(rem + 29) : rem.toString(36);
            return prefix + ch;
        };
        var dict = {};
        while (c--) {
            var key = encodeBase(c);
            dict[key] = k[c] || key;
        }
        return p.replace(/\b\w+\b/g, function(word) {
            return dict[word] !== undefined ? dict[word] : word;
        });
    }

    function extractDirectStream(html) {
        var cands = [String(html || "")];
        var packedRe = /eval\(\s*function\(\s*p\s*,\s*a\s*,\s*c\s*,\s*k\s*,\s*e\s*,\s*[dr]\s*\)[\s\S]*?\.split\([^)]+\)[^)]*\)\s*\)/gi;
        var pm;
        while ((pm = packedRe.exec(cands[0])) !== null) {
            var unp = unpackPacker(pm[0]);
            if (unp !== "") cands.push(unp);
        }
        var i;
        for (i = 0; i < cands.length; i++) {
            var t = cands[i];
            var hm = t.match(/(?:file|src|url|hls)\s*[:=]\s*["'](https?:\/\/[^"'\s]+\.m3u8(?:\?[^"'\s]*)?)["']/i)
                  || t.match(/["'](https?:\/\/[^"'\s<>]+\/master\.m3u8(?:\?[^"'\s<>]*)?)["']/i)
                  || t.match(/["'](https?:\/\/[^"'\s<>]+\.m3u8(?:\?[^"'\s<>]*)?)["']/i);
            if (hm && hm[1]) return { url: hm[1].replace(/\\\//g, "/"), kind: "hls" };
        }
        for (i = 0; i < cands.length; i++) {
            var t2 = cands[i];
            var mm = t2.match(/(?:file|src|url)\s*[:=]\s*["'](https?:\/\/[^"'\s]+\.mp4(?:\?[^"'\s]*)?)["']/i)
                  || t2.match(/["'](https?:\/\/[^"'\s<>]+\.mp4(?:\?[^"'\s<>]*)?)["']/i);
            if (mm && mm[1]) return { url: mm[1].replace(/\\\//g, "/"), kind: "mp4" };
        }
        return null;
    }

    function cleanSandboxHtml(html, baseUrl) {
        var cleaned = String(html || "")
            .replace(/<script\b[^>]*>[\s\S]*?(?:voeSandboxBlocked|SANDBOX DETECTADO)[\s\S]*?<\/script>/gi, "")
            .replace(/<script\b[^>]*disable-devtool[^>]*>[\s\S]*?<\/script>/gi, "")
            .replace(/<script\b[^>]*src=["'][^"']*\/js\/pop\.js[^"']*["'][^>]*>[\s\S]*?<\/script>/gi, "")
            .replace(/<meta[^>]+http-equiv=["']?Content-Security-Policy["']?[^>]*>/gi, "");
        var headInject = '<base href="' + String(baseUrl || "https://vimeos.net/") + '"><style>html,body{margin:0!important;padding:0!important;width:100%!important;height:100%!important;background:#000!important;overflow:hidden!important;}#vplayer,video{width:100%!important;height:100%!important;}</style>';
        if (/<head[^>]*>/i.test(cleaned)) cleaned = cleaned.replace(/<head([^>]*)>/i, "<head$1>" + headInject);
        else cleaned = "<!doctype html><html><head>" + headInject + "</head><body>" + cleaned + "</body></html>";
        return cleaned;
    }

    function fetchAndMountStreamHtml(targetUrl, refererUrl, redirectDepth) {
        var depth = parseInt(redirectDepth || 0, 10) || 0;
        fullscreenStatusText = tr("Connecting to stream server...");
        var xhrE = new XMLHttpRequest();
        xhrE.onreadystatechange = function() {
            if (xhrE.readyState !== XMLHttpRequest.DONE) return;
            if (!fullscreenVideo) return;
            if (xhrE.status >= 200 && xhrE.status < 400 && xhrE.responseText) {
                var html = xhrE.responseText;
                var direct = extractDirectStream(html);
                if (direct && direct.url && mountNativeVideo(direct.url)) {
                    return;
                }
                if (depth < 4) {
                    var redirM = html.match(/<meta[^>]+http-equiv=["']?refresh["']?[^>]+content=["'][^"']*url=([^"'\s>]+)["']/i)
                              || html.match(/window\.location(?:\.href)?\s*=\s*["']((?:https?:)?\/\/[^"']+)["']/i)
                              || html.match(/location\.replace\(\s*["']((?:https?:)?\/\/[^"']+)["']\s*\)/i)
                              || html.match(/<iframe[^>]+id=["']frame["'][^>]+src=["']([^"']+)["']/i)
                              || html.match(/<iframe[^>]+src=["']((?:https?:)?\/\/vimeos\.net\/embed-[^"']+)["']/i)
                              || html.match(/<iframe[^>]+src=["']((?:https?:)?\/\/[^"']+)["']/i);
                    if (redirM && redirM[1]) {
                        var unwrapped = redirM[1].trim();
                        if (unwrapped.indexOf("//") === 0) unwrapped = "https:" + unwrapped;
                        if (unwrapped.indexOf("vimeos.net/embed-") >= 0) unwrapped = unwrapped.split("?")[0];
                        if (unwrapped !== targetUrl && unwrapped.indexOf("http") === 0) {
                            fetchAndMountStreamHtml(unwrapped, targetUrl, depth + 1);
                            return;
                        }
                    }
                }
                var baseOrigin = "https://vimeos.net/";
                var om = targetUrl.match(/^(https?:\/\/[^\/]+)/i);
                if (om && om[1]) baseOrigin = om[1] + "/";
                mountWebInto(fullscreenHost, targetUrl, false, "full", cleanSandboxHtml(html, baseOrigin), baseOrigin);
                return;
            }
            mountWebInto(fullscreenHost, targetUrl, false, "full", "", "");
        };
        xhrE.onerror = function() {
            if (!tryNextFullscreenSource()) mountWebInto(fullscreenHost, targetUrl, false, "full", "", "");
        };
        xhrE.open("GET", targetUrl);
        if (refererUrl) {
            try { xhrE.setRequestHeader("Referer", refererUrl); } catch (eR) {}
        }
        xhrE.setRequestHeader("Accept", "text/html,application/xhtml+xml,*/*");
        xhrE.send();
    }

    function mountFullscreenTarget(playTarget) {
        if (!playTarget || playTarget === "") return;
        destroyFullscreenPlayer();
        var clean = String(playTarget).trim();
        if (/\.(mp4|m3u8|webm)(\?|$)/i.test(clean)) {
            if (mountNativeVideo(clean)) return;
        }
        if (clean.indexOf("dailymotion.com/video/") >= 0) {
            var dmM = clean.match(/dailymotion\.com\/video\/([A-Za-z0-9]+)/i);
            if (dmM && dmM[1]) {
                resolveDailymotionHlsForId(dmM[1], detailItem ? detailItem.title : "", true);
                return;
            }
        }
        if (clean.indexOf("videoapp.zip") >= 0 || clean.indexOf("vimeos.net") >= 0 || clean.indexOf("bysedikamoum.com") >= 0 || clean.indexOf("voe.sx") >= 0 || clean.indexOf("filemoon") >= 0 || clean.indexOf("doo.lat") >= 0 || clean.indexOf("levidia.ch") >= 0 || clean.indexOf("wootly.ch") >= 0 || clean.indexOf("fli.cx") >= 0) {
            var ref = (detailItem && (detailItem.sourceProvider === "watched" || detailItem.sourceProvider === "bingebang")) ? "https://watched.cx/" : ((detailItem && detailItem.sourceProvider === "fanpelis") ? "https://fanpelis.to/" : ((detailItem && detailItem.sourceProvider === "levidia") ? "https://www.levidia.ch/" : "https://lamovie.org/"));
            fetchAndMountStreamHtml(clean, ref, 0);
            return;
        }
        fullscreenStatusText = "";
        mountWebInto(fullscreenHost, clean, false, "full", "", "");
    }

    function openFullscreenPlayback(skipResumePrompt) {
        if (!skipResumePrompt) {
            var savedMs = getSavedResumePositionMs(detailItem);
            if (savedMs >= 15000) {
                pendingResumeMs = savedMs;
                resumePromptIdx = 1;
                resumePromptOpen = true;
                if (typeof triggerHaptic === "function") triggerHaptic("bump");
                return;
            }
            seekOnReadyMs = 0;
        }
        resumePromptOpen = false;
        previewPaused = true;
        if (typeof triggerHaptic === "function") triggerHaptic("launch");
        destroyPreviewPlayer();
        destroyFullscreenPlayer();
        fullscreenVideo = true;
        fsVideoReady = false;
        fsTitleOverlayVisible = true;
        fsLogoOverlayVisible = true;
        osdVisible = false;
        osdHideTimer.stop();
        fsControlIdx = 2;
        fullscreenStatusText = tr("Loading stream...");
        focusZone = "fullscreenVideo";
        if (detailItem && detailItem.title) recordContinueWatching(detailItem);

        if (detailPlayUrl !== "") {
            fullscreenPending = false;
            mountFullscreenTarget(detailPlayUrl);
        } else if (streamsLoading) {
            fullscreenPending = true;
        } else {
            var fallbackTarget = (detailItem && detailItem.pageUrl) ? detailItem.pageUrl : detailPreviewUrl;
            fullscreenPending = false;
            if (fallbackTarget !== "") mountFullscreenTarget(fallbackTarget);
            else if (detailItem && detailItem.dmId) resolveDailymotionHlsForId(detailItem.dmId, detailItem.title, true);
        }
    }

    function closeFullscreenPlayback() {
        try {
            if (fullscreenVideoPlayer && detailItem && detailItem.title) {
                saveItemPlaybackProgress(detailItem, fullscreenVideoPlayer.position || 0, fullscreenVideoPlayer.duration || 0);
            }
        } catch (eSv) {}
        fullscreenVideo = false;
        fullscreenPending = false;
        fsVideoReady = false;
        osdVisible = false;
        seekOnReadyMs = 0;
        activeSubtitleText = "";
        fullscreenStatusText = "";
        fsTitleTimer.stop();
        fsLogoTimer.stop();
        fsWebReadyFallbackTimer.stop();
        stopCassetteScrub();
        osdHideTimer.stop();
        focusZone = "detail";
        detailBtnIdx = 1;
        destroyFullscreenPlayer();
        if (detailPreviewUrl !== "" && !previewPaused) startPreviewPlayback(detailPreviewUrl);
        Qt.callLater(syncDetailSelector);
    }

    function loadCustomSources() {
        var raw = (typeof api !== "undefined" && api.memory && api.memory.has("NETFLIX_CUSTOM_SOURCES_V1")) ? String(api.memory.get("NETFLIX_CUSTOM_SOURCES_V1")) : "[]";
        var arr = [];
        try {
            var p = JSON.parse(raw);
            if (Array.isArray(p)) arr = p;
        } catch (e) { arr = []; }
        customSources = arr;
        customSourcesModel.clear();
        for (var i = 0; i < arr.length; i++) {
            if (arr[i] && arr[i].id) {
                customSourcesModel.append({
                    srcId: String(arr[i].id),
                    label: String(arr[i].label || "Source"),
                    url: String(arr[i].url || ""),
                    itemCount: (arr[i].items && arr[i].items.length) ? arr[i].items.length : 0
                });
            }
        }
    }

    function saveCustomSources(arr) {
        customSources = arr;
        customSourcesModel.clear();
        for (var i = 0; i < arr.length; i++) {
            if (arr[i] && arr[i].id) {
                customSourcesModel.append({
                    srcId: String(arr[i].id),
                    label: String(arr[i].label || "Source"),
                    url: String(arr[i].url || ""),
                    itemCount: (arr[i].items && arr[i].items.length) ? arr[i].items.length : 0
                });
            }
        }
        if (typeof api !== "undefined" && api.memory) {
            try { api.memory.set("NETFLIX_CUSTOM_SOURCES_V1", JSON.stringify(arr)); } catch (eS) {}
        }
    }

    function syncCustomSourceItemsIntoCatalog() {
        var nonCustom = [];
        var i;
        for (i = 0; i < allStreamItems.length; i++) {
            var it = allStreamItems[i];
            if (it && it.sourceProvider !== "custom") nonCustom.push(it);
        }
        var extra = [];
        for (var s = 0; s < customSources.length; s++) {
            var cs = customSources[s];
            if (!cs || !Array.isArray(cs.items)) continue;
            for (var k = 0; k < cs.items.length; k++) {
                if (cs.items[k]) extra.push(cs.items[k]);
            }
        }
        allStreamItems = extra.concat(nonCustom);
        rebuildFilteredStream();
    }

    function parseAndAddCustomUrl(rawUrl) {
        var cleanUrl = String(rawUrl || "").trim();
        if (cleanUrl === "") return;
        if (cleanUrl.indexOf("http://") !== 0 && cleanUrl.indexOf("https://") !== 0) {
            cleanUrl = "https://" + cleanUrl;
        }
        var srcId = "csrc_" + String(Date.now());
        var hostLabel = cleanUrl.replace(/^https?:\/\//i, "").split("/")[0] || "Custom Source";
        var finishWithItems = function(parsedItems, niceLabel) {
            var entry = {
                id: srcId,
                label: niceLabel || hostLabel,
                url: cleanUrl,
                addedAt: Date.now(),
                items: parsedItems
            };
            var next = [entry].concat(customSources || []);
            saveCustomSources(next);
            syncCustomSourceItemsIntoCatalog();
            if (typeof triggerHaptic === "function") triggerHaptic("bump");
        };

        if (/\.(mp4|m3u8|webm)(\?|$)/i.test(cleanUrl)) {
            var baseName = cleanUrl.split("?")[0].split("/").pop() || hostLabel;
            finishWithItems([{
                id: srcId + "_0", slug: srcId + "_0", apiSlug: srcId + "_0",
                mediaType: "movie", source: hostLabel, sourceProvider: "custom",
                customSourceId: srcId, altId: "", altSlug: "", altProvider: "", feedTag: "",
                title: decodeEntities(baseName.replace(/\.[a-z0-9]+$/i, "") || hostLabel),
                year: "", rating: "", genre: "Custom Stream", thumb: "", backdrop: "",
                overview: "Added from " + cleanUrl, trailerId: "", dmId: "", pageUrl: cleanUrl
            }], hostLabel);
            return;
        }

        var xhrSrc = new XMLHttpRequest();
        xhrSrc.onreadystatechange = function() {
            if (xhrSrc.readyState !== XMLHttpRequest.DONE) return;
            var body = String(xhrSrc.responseText || "");
            var items = [];
            if (body.indexOf("#EXTM3U") >= 0 || body.indexOf("#EXTINF") >= 0) {
                var lines = body.split(/\r?\n/);
                var lastTitle = "";
                var lastLogo = "";
                var lastGroup = "Custom Stream";
                for (var li = 0; li < lines.length && items.length < 40; li++) {
                    var ln = String(lines[li] || "").trim();
                    if (ln.indexOf("#EXTINF:") === 0) {
                        var commaPos = ln.lastIndexOf(",");
                        lastTitle = commaPos >= 0 ? ln.slice(commaPos + 1).trim() : "";
                        var lm = ln.match(/tvg-logo=["']([^"']+)["']/i);
                        lastLogo = lm && lm[1] ? lm[1] : "";
                        var gm = ln.match(/group-title=["']([^"']+)["']/i);
                        lastGroup = gm && gm[1] ? gm[1] : "Custom Stream";
                    } else if (ln !== "" && ln.indexOf("#") !== 0 && (ln.indexOf("http://") === 0 || ln.indexOf("https://") === 0)) {
                        var uid = srcId + "_" + items.length;
                        items.push({
                            id: uid, slug: uid, apiSlug: uid,
                            mediaType: "movie", source: hostLabel, sourceProvider: "custom",
                            customSourceId: srcId, altId: "", altSlug: "", altProvider: "", feedTag: "",
                            title: decodeEntities(lastTitle || (hostLabel + " #" + (items.length + 1))),
                            year: "", rating: "", genre: decodeEntities(lastGroup),
                            thumb: lastLogo, backdrop: lastLogo,
                            overview: "Custom M3U source from " + hostLabel, trailerId: "", dmId: "", pageUrl: ln
                        });
                        lastTitle = ""; lastLogo = "";
                    }
                }
            }
            if (items.length === 0) {
                var titleM = body.match(/<meta[^>]+property=["']og:title["'][^>]+content=["']([^"']+)["']/i) || body.match(/<title[^>]*>([\s\S]*?)<\/title>/i);
                var imgM = body.match(/<meta[^>]+property=["']og:image["'][^>]+content=["']([^"']+)["']/i);
                var streamM = body.match(/(https?:\/\/[^"'\s<>]+\.(?:m3u8|mp4)(?:\?[^"'\s<>]*)?)/i);
                var pageT = titleM && titleM[1] ? decodeEntities(titleM[1]).replace(/\s+/g, " ").trim() : hostLabel;
                var pageImg = imgM && imgM[1] ? imgM[1].trim() : "";
                var playTarget = streamM && streamM[1] ? streamM[1].trim() : cleanUrl;
                items.push({
                    id: srcId + "_0", slug: srcId + "_0", apiSlug: srcId + "_0",
                    mediaType: "movie", source: hostLabel, sourceProvider: "custom",
                    customSourceId: srcId, altId: "", altSlug: "", altProvider: "", feedTag: "",
                    title: pageT || hostLabel, year: "", rating: "", genre: "Custom Source",
                    thumb: pageImg, backdrop: pageImg,
                    overview: "Custom source added via Netflix URL import: " + cleanUrl,
                    trailerId: "", dmId: "", pageUrl: playTarget
                });
            }
            finishWithItems(items, hostLabel);
        };
        xhrSrc.onerror = function() {
            finishWithItems([{
                id: srcId + "_0", slug: srcId + "_0", apiSlug: srcId + "_0",
                mediaType: "movie", source: hostLabel, sourceProvider: "custom",
                customSourceId: srcId, altId: "", altSlug: "", altProvider: "", feedTag: "",
                title: hostLabel, year: "", rating: "", genre: "Custom Source",
                thumb: "", backdrop: "", overview: "Added from " + cleanUrl,
                trailerId: "", dmId: "", pageUrl: cleanUrl
            }], hostLabel);
        };
        xhrSrc.open("GET", cleanUrl);
        xhrSrc.send();
    }

    function openAddSourceKeyboard() {
        browserRoot.editingUrl = true;
        if (typeof triggerHaptic === "function") triggerHaptic("bump");
        openSwitchKeyboard(tr("Paste or Enter Source URL"), "", true, 300, function(val) {
            browserRoot.editingUrl = false;
            var u = String(val || "").trim();
            if (u !== "") parseAndAddCustomUrl(u);
            browserRoot.forceActiveFocus();
        }, function() {
            browserRoot.editingUrl = false;
            browserRoot.forceActiveFocus();
        });
    }

    function requestDeleteCustomSource(srcObj) {
        if (!srcObj || !srcObj.srcId) return;
        if (typeof triggerHaptic === "function") triggerHaptic("bump");
        pendingDeleteSource = { id: srcObj.srcId, label: srcObj.label || "Source", url: srcObj.url || "" };
        deleteConfirmIdx = 1;
    }

    function confirmDeleteCustomSource() {
        if (!pendingDeleteSource || !pendingDeleteSource.id) {
            pendingDeleteSource = null;
            return;
        }
        var delId = String(pendingDeleteSource.id);
        var nextSources = [];
        var i;
        for (i = 0; i < customSources.length; i++) {
            if (customSources[i] && String(customSources[i].id) !== delId) nextSources.push(customSources[i]);
        }
        saveCustomSources(nextSources);

        var nextFav = [];
        for (i = 0; i < savedFavorites.length; i++) {
            if (savedFavorites[i] && String(savedFavorites[i].customSourceId || "") !== delId) nextFav.push(savedFavorites[i]);
        }
        savedFavorites = nextFav;
        if (typeof api !== "undefined" && api.memory) {
            try { api.memory.set("BROWSER_FAVORITES", JSON.stringify(nextFav)); } catch (eF) {}
        }

        var nextHist = [];
        for (i = 0; i < continueWatching.length; i++) {
            if (continueWatching[i] && String(continueWatching[i].customSourceId || "") !== delId) nextHist.push(continueWatching[i]);
        }
        continueWatching = nextHist;
        if (typeof api !== "undefined" && api.memory) {
            try { api.memory.set("NETFLIX_HISTORY", JSON.stringify(nextHist)); } catch (eH) {}
        }

        pendingDeleteSource = null;
        if (typeof turnOffSfx !== "undefined") turnOffSfx.play();
        if (typeof triggerHaptic === "function") triggerHaptic("bump");
        syncCustomSourceItemsIntoCatalog();
    }

    function openSearchKeyboard() {
        browserRoot.editingUrl = true;
        if (typeof triggerHaptic === "function") triggerHaptic("bump");
        openSwitchKeyboard(tr("Search Movies & Series"), browserRoot.searchQuery, false, 120, function(val) {
            browserRoot.editingUrl = false;
            var q = String(val || "").trim();
            browserRoot.searchQuery = q;
            browserRoot.currentPage = 0;
            browserRoot.gridIndex = 0;
            browserRoot.pendingGridIdx = 0;
            if (q !== "") {
                browserRoot.activeLetter = "All";
                browserRoot.selectedGenre = "";
                browserRoot.categoriesExpanded = false;
                browserRoot.activeTab = "search";
                browserRoot.detailOpen = false;
                browserRoot.fullscreenVideo = false;
                browserRoot.focusZone = "grid";
                fetchMultiSourceSearch(q);
            }
            rebuildFilteredStream();
            browserRoot.forceActiveFocus();
        }, function() {
            browserRoot.editingUrl = false;
            browserRoot.forceActiveFocus();
        });
    }

    function activateTopTab(idx) {
        if (idx < 0 || idx >= topNavItems.length) return;
        var entry = topNavItems[idx];
        tabFocusIdx = idx;
        detailOpen = false;
        fullscreenVideo = false;
        destroyPreviewPlayer();
        destroyFullscreenPlayer();
        if (typeof triggerHaptic === "function") triggerHaptic("section");
        if (entry.kind === "categories") {
            categoriesExpanded = !categoriesExpanded;
            if (categoriesExpanded) {
                focusZone = "genres";
                if (genreFocusIdx < 0 || genreFocusIdx >= genreNavItems.length) genreFocusIdx = 0;
                if (typeof genreTabsList !== "undefined") genreTabsList.positionViewAtIndex(genreFocusIdx, ListView.Contain);
            }
            return;
        }
        saveTabMemory();
        categoriesExpanded = false;
        activeTab = entry.id;
        selectedGenre = "";
        searchQuery = "";
        if (entry.id === "favorites") {
            activeLetter = "All";
            currentPage = 0;
            gridIndex = 0;
            pendingGridIdx = 0;
        } else {
            restoreTabMemory(entry.id, "");
        }
        focusZone = "grid";
        rebuildFilteredStream();
        if (entry.id === "estrenos" && estrenosItems.length === 0) {
            fetchMovieDeckFeed("movie/now_playing?page=1", "movie", "estrenos", null);
        } else if (entry.id === "tendencias" && tendenciasItems.length === 0) {
            fetchMovieDeckFeed("trending/all/week?page=1", "movie", "tendencias", null);
        } else if (entry.id === "anime" && animeItems.length === 0) {
            fetchAniListAnimeFeed(1, selectedAnimeGenre, "", function() { rebuildFilteredStream(); });
        } else if (entry.id === "livetv" && liveChannelsAll.length === 0) {
            fetchWatchedLiveChannels(null);
        }
    }

    function activateAnimeGenreItem(idx) {
        if (idx < 0 || idx >= animeGenreNavItems.length) return;
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        genreFocusIdx = idx;
        selectedAnimeGenre = animeGenreNavItems[idx].genre || "";
        currentPage = 0;
        pendingGridIdx = 0;
        focusZone = "grid";
        rebuildFilteredStream();
        fetchAniListAnimeFeed(1, selectedAnimeGenre, "", function() { rebuildFilteredStream(); });
    }

    function activateLiveGenreItem(idx) {
        if (idx < 0 || idx >= liveTvGenreNavItems.length) return;
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        genreFocusIdx = idx;
        selectedLiveGenre = liveTvGenreNavItems[idx].genre || "all";
        currentPage = 0;
        pendingGridIdx = 0;
        focusZone = "grid";
        rebuildFilteredStream();
    }

    function activateGenreItem(idx) {
        if (activeTab === "anime") { activateAnimeGenreItem(idx); return; }
        if (activeTab === "livetv") { activateLiveGenreItem(idx); return; }
        if (idx < 0 || idx >= genreNavItems.length) return;
        if (typeof triggerHaptic === "function") triggerHaptic("section");
        var gEntry = genreNavItems[idx];
        genreFocusIdx = idx;
        detailOpen = false;
        fullscreenVideo = false;
        destroyPreviewPlayer();
        destroyFullscreenPlayer();
        saveTabMemory();
        categoriesExpanded = true;
        activeTab = "genre";
        selectedGenre = gEntry.genre;
        searchQuery = "";
        restoreTabMemory("genre", gEntry.genre);
        focusZone = "grid";
        rebuildFilteredStream();
        hasMoreMovies = true; hasMoreSeries = true; hasMoreFanMovies = true; hasMoreFanSeries = true;
        var lmG = gEntry.lmIds || "";
        var fpG = gEntry.fpIds || "";
        if (lmG !== "") {
            fetchLaMovieFeed("listing/movies?page=1&postsPerPage=24&postType=movies&orderBy=latest&order=desc&genres=" + encodeURIComponent(lmG), "movie", null);
            fetchLaMovieFeed("listing/tvshows?page=1&postsPerPage=24&postType=tvshows&orderBy=latest&order=desc&genres=" + encodeURIComponent(lmG), "series", null);
        }
        if (fpG !== "") {
            fetchFanpelisFeed("listing?page=1&posts_per_page=24&post_type=movies&order_by=latest&order=desc&genres=" + encodeURIComponent(fpG), "movie", null);
            fetchFanpelisFeed("listing?page=1&posts_per_page=24&post_type=tvshows&order_by=latest&order=desc&genres=" + encodeURIComponent(fpG), "series", null);
        }
    }

    function openSeasonPickerModal() {
        if (seasonsModel.count === 0) return;
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        episodeDropdownOpen = false;
        seasonDropdownOpen = true;
        var curIdx = 0;
        for (var i = 0; i < seasonsModel.count; i++) {
            if (seasonsModel.get(i).seasonNum === activeSeason) { curIdx = i; break; }
        }
        seasonPickerIdx = curIdx;
        focusZone = "seasonPicker";
    }

    function openEpisodePickerModal() {
        if (episodesModel.count === 0) return;
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        seasonDropdownOpen = false;
        episodeDropdownOpen = true;
        episodePickerIdx = Math.max(0, Math.min(episodesModel.count - 1, selectedEpisodeIdx));
        focusZone = "episodePicker";
        Qt.callLater(function() {
            if (typeof episodeModalList !== "undefined") {
                episodeModalList.positionViewAtIndex(episodePickerIdx, ListView.Contain);
            }
        });
    }

    function pickSeasonFromModal(idx) {
        if (idx < 0 || idx >= seasonsModel.count) return;
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        var sNum = seasonsModel.get(idx).seasonNum;
        seasonDropdownOpen = false;
        episodeDropdownOpen = false;
        detailPlayUrl = "";
        loadSeasonEpisodes(detailItem.id, sNum, detailItem.title);
        detailBtnIdx = 1; // Move selector smoothly to Watch button
        focusZone = "detail";
        Qt.callLater(syncDetailSelector);
    }

    function pickEpisodeFromModal(idx) {
        if (idx < 0 || idx >= episodesModel.count) return;
        if (typeof triggerHaptic === "function") triggerHaptic("launch");
        var ep = episodesModel.get(idx);
        episodeDropdownOpen = false;
        seasonDropdownOpen = false;
        selectedEpisodeIdx = idx;
        detailPlayUrl = "";
        streamsLoading = true;
        fullscreenPending = true;
        loadPlayerSourcesByPostId(ep.eid, detailItem.title, true, detailItem.sourceProvider || "lamovie");
        openFullscreenPlayback();
    }

    function syncDetailSelector() {
        if (!detailOpen || typeof detailPage === "undefined" || !detailFluidSelector) return;
        var target = null;
        if (detailBtnIdx === 0 && typeof detailPreviewBox !== "undefined") target = detailPreviewBox;
        else if (detailBtnIdx === 1 && typeof detailWatchBtn !== "undefined") target = detailWatchBtn;
        else if (detailBtnIdx === 2 && typeof detailFavBtn !== "undefined") target = detailFavBtn;
        else if (detailBtnIdx === 3 && typeof detailDlBtn !== "undefined") target = detailDlBtn;
        else if (detailBtnIdx === 4 && typeof detailBackBtn !== "undefined") target = detailBackBtn;
        else if (detailBtnIdx === 5 && typeof detailAudioEsBtn !== "undefined") target = detailAudioEsBtn;
        else if (detailBtnIdx === 6 && typeof detailAudioEnBtn !== "undefined") target = detailAudioEnBtn;
        else if (detailBtnIdx === 7 && typeof detailSeasonBtn !== "undefined" && seasonsModel.count > 0 && detailItem.mediaType === "series") target = detailSeasonBtn;
        else if (detailBtnIdx === 8 && typeof detailEpisodeBtn !== "undefined" && episodesModel.count > 0) target = detailEpisodeBtn;
        if (!target || !target.visible || target.width <= 0 || target.height <= 0) {
            detailFluidSelector.visible = false;
            return;
        }
        var pt = target.mapToItem(detailPage, 0, 0);
        detailFluidSelector.visible = true;
        detailFluidSelector.x = pt.x - vpx(3);
        detailFluidSelector.y = pt.y - vpx(3);
        detailFluidSelector.width = target.width + vpx(6);
        detailFluidSelector.height = target.height + vpx(6);
        detailFluidSelector.radius = (detailBtnIdx === 0 ? vpx(16) : vpx(12));
    }

    onDetailBtnIdxChanged: Qt.callLater(syncDetailSelector)
    onDetailOpenChanged: Qt.callLater(syncDetailSelector)
    onWidthChanged: Qt.callLater(syncDetailSelector)

    function stepDetailHorizontal(dir) {
        if (detailBtnIdx === 5 || detailBtnIdx === 6) {
            detailBtnIdx = (detailBtnIdx === 5) ? 6 : 5;
            return;
        }
        if (dir < 0) {
            if (detailBtnIdx >= 1 && detailBtnIdx <= 4) {
                if (detailBtnIdx === 1) detailBtnIdx = 0;
                else detailBtnIdx -= 1;
            } else if (detailBtnIdx >= 5) {
                detailBtnIdx = 0;
            } else {
                detailBtnIdx = 5;
            }
        } else {
            if (detailBtnIdx === 0) {
                detailBtnIdx = 5;
            } else if (detailBtnIdx >= 1 && detailBtnIdx < 4) {
                detailBtnIdx += 1;
            } else if (detailBtnIdx === 4) {
                detailBtnIdx = 5;
            }
        }
    }

    function stepDetailVertical(dir) {
        if (dir < 0) {
            if (detailBtnIdx >= 1 && detailBtnIdx <= 4) detailBtnIdx = 0;
            else if (detailBtnIdx === 8) detailBtnIdx = (seasonsModel.count > 0 && detailItem.mediaType === "series") ? 7 : 5;
            else if (detailBtnIdx === 7) detailBtnIdx = 5;
            else if (detailBtnIdx === 5 || detailBtnIdx === 6) detailBtnIdx = 0;
            else detailBtnIdx = 1;
        } else {
            if (detailBtnIdx === 0) detailBtnIdx = 1;
            else if (detailBtnIdx === 5 || detailBtnIdx === 6) {
                if (seasonsModel.count > 0 && detailItem.mediaType === "series") detailBtnIdx = 7;
                else if (episodesModel.count > 0) detailBtnIdx = 8;
                else detailBtnIdx = 1;
            } else if (detailBtnIdx === 7) {
                detailBtnIdx = episodesModel.count > 0 ? 8 : 1;
            } else if (detailBtnIdx === 8) {
                detailBtnIdx = 1;
            }
        }
    }

    function goHome() {
        detailOpen = false;
        fullscreenVideo = false;
        destroyPreviewPlayer();
        destroyFullscreenPlayer();
        searchQuery = "";
        activeTab = "forme";
        activeLetter = "All";
        selectedGenre = "";
        categoriesExpanded = false;
        tabFocusIdx = 0;
        currentPage = 0;
        focusZone = "grid";
        rebuildFilteredStream();
    }

    function navigate(rawTarget) {
        var t = String(rawTarget || "").trim();
        if (t === "" || t === "https://lamovie.org" || t === "netflix://") {
            goHome();
            return;
        }
        currentUrl = t;
        activeTab = "external";
        detailOpen = false;
        fullscreenVideo = false;
        destroyPreviewPlayer();
        if (nativeWebView) {
            try { nativeWebView.destroy(); } catch (e) {}
            nativeWebView = null;
        }
        mountWebInto(externalWebHost, t, false, "external", "", "");
    }

    function goBack() {
        if (typeof triggerHaptic === "function") triggerHaptic("bump");
        if (resumePromptOpen) {
            resumePromptOpen = false;
        } else if (liveTvFullscreen) {
            closeLiveTvFullscreen();
        } else if (fullscreenVideo) {
            if (osdVisible) {
                osdVisible = false;
                osdHideTimer.stop();
            } else {
                closeFullscreenPlayback();
            }
        } else if (seasonDropdownOpen || episodeDropdownOpen) {
            seasonDropdownOpen = false;
            episodeDropdownOpen = false;
            focusZone = "detail";
        } else if (detailOpen) {
            detailOpen = false;
            previewPaused = false;
            destroyPreviewPlayer();
            focusZone = "grid";
        } else if (activeTab === "external") {
            goHome();
        } else {
            closeInThemeBrowser();
        }
    }

    function loadAllStreamingFeeds(forceRefresh) {
        if (!forceRefresh && typeof api !== "undefined" && api.memory && api.memory.has("STREAM_CACHE_V6")) {
            try {
                var cObj = JSON.parse(String(api.memory.get("STREAM_CACHE_V6")));
                if (cObj && cObj.ts && (Date.now() - cObj.ts) < 900000 && Array.isArray(cObj.items) && cObj.items.length > 8) {
                    var cleanItems = [];
                    var estTmp = [];
                    var tenTmp = [];
                    for (var ci = 0; ci < cObj.items.length; ci++) {
                        var cit = cObj.items[ci];
                        if (!cit || cit.mediaType === "youtube") continue;
                        cleanItems.push(cit);
                        if (String(cit.feedTag || "").indexOf("estrenos") >= 0) estTmp.push(cit);
                        if (String(cit.feedTag || "").indexOf("tendencias") >= 0) tenTmp.push(cit);
                    }
                    allStreamItems = cleanItems;
                    if (estTmp.length > 0) estrenosItems = estTmp;
                    if (tenTmp.length > 0) tendenciasItems = tenTmp;
                    isLoading = false;
                    rebuildFilteredStream();
                    return;
                }
            } catch (eC) {}
        }
        isLoading = true;
        moviesApiPage = 2;
        seriesApiPage = 2;
        fanMoviesApiPage = 2;
        fanSeriesApiPage = 2;
        tmdbMoviesPage = 2;
        tmdbSeriesPage = 2;
        tmdbEstrenosPage = 1;
        tmdbTendenciasPage = 1;
        hasMoreMovies = true;
        hasMoreSeries = true;
        hasMoreFanMovies = true;
        hasMoreFanSeries = true;
        hasMoreTmdbMovies = true;
        hasMoreTmdbSeries = true;
        hasMoreTmdbEstrenos = true;
        hasMoreTmdbTendencias = true;

        var pending = 20;
        var markDone = function() {
            pending--;
            if (pending <= 0) isLoading = false;
        };

        for (var mp = 1; mp <= 2; mp++) {
            fetchLaMovieFeed("listing/movies?page=" + mp + "&postsPerPage=24&postType=movies&orderBy=latest&order=desc", "movie", function(cnt) {
                if (cnt === 0) hasMoreMovies = false;
                markDone();
            });
            fetchFanpelisFeed("listing?page=" + mp + "&posts_per_page=24&post_type=movies&order_by=latest&order=desc", "movie", function(cnt2) {
                if (cnt2 === 0) hasMoreFanMovies = false;
                markDone();
            });
            fetchTmdbFeed("discover/movie?sort_by=popularity.desc&vote_count.gte=100&page=" + mp, "movie", "", function(cntC1) {
                if (cntC1 === 0) hasMoreTmdbMovies = false;
                markDone();
            }, "watched");
            fetchBingeBangFeed("movie", mp, function() {
                markDone();
            });
        }
        for (var sp = 1; sp <= 2; sp++) {
            fetchLaMovieFeed("listing/tvshows?page=" + sp + "&postsPerPage=24&postType=tvshows&orderBy=latest&order=desc", "series", function(cnt3) {
                if (cnt3 === 0) hasMoreSeries = false;
                markDone();
            });
            fetchFanpelisFeed("listing?page=" + sp + "&posts_per_page=24&post_type=tvshows&order_by=latest&order=desc", "series", function(cnt4) {
                if (cnt4 === 0) hasMoreFanSeries = false;
                markDone();
            });
            fetchTmdbFeed("discover/tv?sort_by=popularity.desc&vote_count.gte=50&page=" + sp, "series", "", function(cntC2) {
                if (cntC2 === 0) hasMoreTmdbSeries = false;
                markDone();
            }, "watched");
            fetchBingeBangFeed("tv", sp, function() {
                markDone();
            });
        }
        fetchWatchedRscDiscover("movies", "movie", function() { markDone(); });
        fetchWatchedRscDiscover("shows", "series", function() { markDone(); });
        fetchTmdbFeed("movie/now_playing?page=1", "movie", "estrenos", function(cntE) {
            if (cntE === 0) hasMoreTmdbEstrenos = false;
            markDone();
        }, "watched");
        fetchTmdbFeed("trending/all/week?page=1", "movie", "tendencias", function(cntT) {
            if (cntT === 0) hasMoreTmdbTendencias = false;
            markDone();
        }, "watched");
        fetchFliCxCatalog("the", null);
        fetchLevidiaCatalog(null);
    }

    Component.onCompleted: {
        loadSavedAudioAndAspectPrefs();
        loadSavedFavorites();
        loadSavedDownloads();
        loadContinueWatching();
        loadCustomSources();
        allStreamItems = fallbackCatalog.slice(0);
        syncCustomSourceItemsIntoCatalog();
    }

    onVisibleChanged: {
        if (visible) {
            loadSavedAudioAndAspectPrefs();
            loadSavedFavorites();
            loadSavedDownloads();
            loadContinueWatching();
            loadCustomSources();
            syncCustomSourceItemsIntoCatalog();
            if (allStreamItems.length <= fallbackCatalog.length) loadAllStreamingFeeds(false);
            browserRoot.forceActiveFocus();
        } else {
            destroyPreviewPlayer();
            destroyFullscreenPlayer();
        }
    }

    Keys.onLeftPressed: {
        if (editingUrl) return;
        if (typeof markUserActivity === "function") markUserActivity();
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        if (resumePromptOpen) {
            resumePromptIdx = resumePromptIdx === 0 ? 1 : 0;
            return;
        }
        if (pendingDeleteSource !== null) {
            deleteConfirmIdx = deleteConfirmIdx === 0 ? 1 : 0;
            return;
        }
        if (liveTvFullscreen) {
            stepLiveChannel(-1);
            return;
        }
        if (fullscreenVideo) {
            moveFsControlFocus(-1);
            return;
        }
        if (seasonDropdownOpen) {
            if (seasonsModel.count > 0) seasonPickerIdx = (seasonPickerIdx - 1 + seasonsModel.count) % seasonsModel.count;
            return;
        }
        if (episodeDropdownOpen) {
            if (episodesModel.count > 0) episodePickerIdx = Math.max(0, episodePickerIdx - 1);
            return;
        }
        if (detailOpen) {
            stepDetailHorizontal(-1);
            return;
        }
        if (focusZone === "tabs") {
            tabFocusIdx = (tabFocusIdx - 1 + topNavItems.length) % topNavItems.length;
        } else if (focusZone === "genres") {
            var gLenL = (activeTab === "anime") ? animeGenreNavItems.length : ((activeTab === "livetv") ? liveTvGenreNavItems.length : genreNavItems.length);
            genreFocusIdx = (genreFocusIdx - 1 + gLenL) % gLenL;
        } else if (focusZone === "grid") {
            if (gridIndex % gridCols === 0) {
                if (currentPage > 0) {
                    var rowL = Math.floor(gridIndex / gridCols);
                    pendingGridIdx = rowL * gridCols + (gridCols - 1);
                    prevPage();
                }
            } else {
                gridIndex = Math.max(0, gridIndex - 1);
            }
        }
    }
    Keys.onRightPressed: {
        if (editingUrl) return;
        if (typeof markUserActivity === "function") markUserActivity();
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        if (resumePromptOpen) {
            resumePromptIdx = resumePromptIdx === 0 ? 1 : 0;
            return;
        }
        if (pendingDeleteSource !== null) {
            deleteConfirmIdx = deleteConfirmIdx === 0 ? 1 : 0;
            return;
        }
        if (liveTvFullscreen) {
            stepLiveChannel(1);
            return;
        }
        if (fullscreenVideo) {
            moveFsControlFocus(1);
            return;
        }
        if (seasonDropdownOpen) {
            if (seasonsModel.count > 0) seasonPickerIdx = (seasonPickerIdx + 1) % seasonsModel.count;
            return;
        }
        if (episodeDropdownOpen) {
            if (episodesModel.count > 0) episodePickerIdx = Math.min(episodesModel.count - 1, episodePickerIdx + 1);
            return;
        }
        if (detailOpen) {
            stepDetailHorizontal(1);
            return;
        }
        if (focusZone === "tabs") {
            tabFocusIdx = (tabFocusIdx + 1) % topNavItems.length;
        } else if (focusZone === "genres") {
            var gLenR = (activeTab === "anime") ? animeGenreNavItems.length : ((activeTab === "livetv") ? liveTvGenreNavItems.length : genreNavItems.length);
            genreFocusIdx = (genreFocusIdx + 1) % gLenR;
        } else if (focusZone === "grid" && pageStreamModel.count > 0) {
            var isRowEnd = (gridIndex % gridCols === gridCols - 1) || (gridIndex === pageStreamModel.count - 1);
            if (isRowEnd && (currentPage + 1 < totalPages() || hasAnyMoreFeeds())) {
                var rowR = Math.floor(gridIndex / gridCols);
                pendingGridIdx = rowR * gridCols;
                nextPage();
            } else {
                gridIndex = Math.min(pageStreamModel.count - 1, gridIndex + 1);
            }
        }
    }
    Keys.onUpPressed: {
        if (editingUrl || resumePromptOpen) return;
        if (typeof markUserActivity === "function") markUserActivity();
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        if (liveTvFullscreen) { showLiveChannelBanner(); return; }
        if (fullscreenVideo) { wakePlayerOsd(); return; }
        if (seasonDropdownOpen) {
            if (seasonsModel.count > 0) seasonPickerIdx = Math.max(0, seasonPickerIdx - 3);
            return;
        }
        if (episodeDropdownOpen) {
            if (episodesModel.count > 0) episodePickerIdx = Math.max(0, episodePickerIdx - 1);
            return;
        }
        if (detailOpen) {
            stepDetailVertical(-1);
            return;
        }
        if (focusZone === "tabs") {
            focusZone = "search";
        } else if (focusZone === "genres") {
            focusZone = "tabs";
        } else if (focusZone === "grid") {
            if (gridIndex < gridCols) {
                focusZone = (categoriesExpanded || activeTab === "genre" || activeTab === "anime" || activeTab === "livetv") ? "genres" : "tabs";
            } else {
                gridIndex = Math.max(0, gridIndex - gridCols);
            }
        }
    }
    Keys.onDownPressed: {
        if (editingUrl || resumePromptOpen) return;
        if (typeof markUserActivity === "function") markUserActivity();
        if (typeof triggerHaptic === "function") triggerHaptic("toggle");
        if (liveTvFullscreen) { showLiveChannelBanner(); return; }
        if (fullscreenVideo) { wakePlayerOsd(); return; }
        if (seasonDropdownOpen) {
            if (seasonsModel.count > 0) seasonPickerIdx = Math.min(seasonsModel.count - 1, seasonPickerIdx + 3);
            return;
        }
        if (episodeDropdownOpen) {
            if (episodesModel.count > 0) episodePickerIdx = Math.min(episodesModel.count - 1, episodePickerIdx + 1);
            return;
        }
        if (detailOpen) {
            stepDetailVertical(1);
            return;
        }
        if (focusZone === "search") {
            focusZone = "tabs";
        } else if (focusZone === "tabs") {
            if (categoriesExpanded || activeTab === "genre" || activeTab === "anime" || activeTab === "livetv") {
                focusZone = "genres";
                if (typeof genreTabsList !== "undefined") genreTabsList.positionViewAtIndex(genreFocusIdx, ListView.Contain);
            } else focusZone = "grid";
        } else if (focusZone === "genres") {
            focusZone = "grid";
        } else if (pageStreamModel.count > 0) {
            gridIndex = Math.min(pageStreamModel.count - 1, gridIndex + gridCols);
        }
    }
    Keys.onBackPressed: {
        event.accepted = true;
        goBack();
    }
    Keys.onEscapePressed: {
        event.accepted = true;
        goBack();
    }
    Keys.onReleased: {
        if (typeof root !== "undefined" && typeof root.handleGlobalSleepCombo === "function")
            root.handleGlobalSleepCombo(event.key, false, event.isAutoRepeat);
        if (fullscreenVideo && !event.isAutoRepeat) {
            if (event.key === Qt.Key_MediaRewind || event.key === Qt.Key_Comma || event.key === Qt.Key_PageUp
             || event.key === Qt.Key_MediaFastForward || event.key === Qt.Key_Period || event.key === Qt.Key_PageDown) {
                stopCassetteScrub();
            }
        }
    }
    Keys.onPressed: {
        if (typeof markUserActivity === "function") markUserActivity();
        if (typeof root !== "undefined" && typeof root.handleGlobalSleepCombo === "function" && root.handleGlobalSleepCombo(event.key, true, event.isAutoRepeat)) { event.accepted = true; return; }
        var isB = api.keys.isCancel(event) || event.key === Qt.Key_Escape || event.key === Qt.Key_B || event.key === Qt.Key_Backspace;
        if (resumePromptOpen) {
            event.accepted = true;
            if (isB && !event.isAutoRepeat) {
                resumePromptOpen = false;
            } else if (api.keys.isAccept(event) && !event.isAutoRepeat) {
                seekOnReadyMs = (resumePromptIdx === 1) ? pendingResumeMs : 0;
                resumePromptOpen = false;
                openFullscreenPlayback(true);
            }
            return;
        }
        if (pendingDeleteSource !== null) {
            event.accepted = true;
            if (isB && !event.isAutoRepeat) {
                pendingDeleteSource = null;
            } else if (api.keys.isAccept(event) && !event.isAutoRepeat) {
                if (deleteConfirmIdx === 1) confirmDeleteCustomSource();
                else pendingDeleteSource = null;
            }
            return;
        }
        if (liveTvFullscreen) {
            if (isB && !event.isAutoRepeat) {
                event.accepted = true;
                closeLiveTvFullscreen();
                return;
            }
            if ((event.key === Qt.Key_Y || event.key === Qt.Key_F) && !event.isAutoRepeat) {
                event.accepted = true;
                toggleLiveChannelFavorite(activeLiveChannel);
                return;
            }
            if ((api.keys.isDetails(event) || event.key === Qt.Key_Z || event.key === Qt.Key_C) && !event.isAutoRepeat) {
                event.accepted = true;
                cycleAspectMode();
                return;
            }
            return;
        }
        if (fullscreenVideo) {
            if (isB && !event.isAutoRepeat) {
                event.accepted = true;
                if (osdVisible) {
                    osdVisible = false;
                    osdHideTimer.stop();
                } else {
                    closeFullscreenPlayback();
                }
                return;
            }
            if ((event.key === Qt.Key_Space || event.key === Qt.Key_P) && !event.isAutoRepeat) {
                event.accepted = true;
                fsControlIdx = 2;
                toggleFullscreenPlayPause();
                return;
            }
            if (event.key === Qt.Key_C && !event.isAutoRepeat) {
                event.accepted = true;
                fsControlIdx = 5;
                cycleCcMode();
                return;
            }
            if (api.keys.isAccept(event) && !event.isAutoRepeat) {
                event.accepted = true;
                if (!osdVisible) {
                    fsControlIdx = 2;
                    wakePlayerOsd();
                } else {
                    activateFsFocusedControl();
                }
                return;
            }
            if (api.keys.isPrevPage(event) && !event.isAutoRepeat) {
                event.accepted = true;
                if (episodesModel.count > 1) playEpisodeOffset(-1);
                else seekFullscreenRelative(-30000);
                return;
            }
            if (api.keys.isNextPage(event) && !event.isAutoRepeat) {
                event.accepted = true;
                if (episodesModel.count > 1) playEpisodeOffset(1);
                else seekFullscreenRelative(30000);
                return;
            }
            if (event.key === Qt.Key_MediaRewind || event.key === Qt.Key_Comma || event.key === Qt.Key_PageUp) {
                event.accepted = true;
                startCassetteScrub(-1);
                return;
            }
            if (event.key === Qt.Key_MediaFastForward || event.key === Qt.Key_Period || event.key === Qt.Key_PageDown) {
                event.accepted = true;
                startCassetteScrub(1);
                return;
            }
            if ((api.keys.isDetails(event) || event.key === Qt.Key_Y || event.key === Qt.Key_A) && !event.isAutoRepeat) {
                event.accepted = true;
                fsControlIdx = 6;
                cycleAspectMode();
                return;
            }
            wakePlayerOsd();
            return;
        }
        if (seasonDropdownOpen) {
            if (isB && !event.isAutoRepeat) {
                event.accepted = true;
                seasonDropdownOpen = false;
                focusZone = "detail";
            } else if (api.keys.isAccept(event) && !event.isAutoRepeat) {
                event.accepted = true;
                pickSeasonFromModal(seasonPickerIdx);
            }
            return;
        }
        if (episodeDropdownOpen) {
            if (isB && !event.isAutoRepeat) {
                event.accepted = true;
                episodeDropdownOpen = false;
                focusZone = "detail";
            } else if (api.keys.isAccept(event) && !event.isAutoRepeat) {
                event.accepted = true;
                pickEpisodeFromModal(episodePickerIdx);
            }
            return;
        }
        if (detailOpen) {
            if (isB && !event.isAutoRepeat) {
                event.accepted = true;
                goBack();
            } else if (api.keys.isAccept(event) && !event.isAutoRepeat) {
                event.accepted = true;
                if (detailBtnIdx === 0) togglePreviewPlayback();
                else if (detailBtnIdx === 2) toggleFavorite();
                else if (detailBtnIdx === 3) toggleDownloadItem();
                else if (detailBtnIdx === 4) goBack();
                else if (detailBtnIdx === 5) setAudioPrefLang("es");
                else if (detailBtnIdx === 6) setAudioPrefLang("en");
                else if (detailBtnIdx === 7) openSeasonPickerModal();
                else if (detailBtnIdx === 8) openEpisodePickerModal();
                else openFullscreenPlayback(false);
            } else if (event.key === Qt.Key_F && !event.isAutoRepeat) {
                event.accepted = true;
                toggleFavorite();
            } else if (event.key === Qt.Key_M && !event.isAutoRepeat) {
                event.accepted = true;
                previewMuted = !previewMuted;
            }
            return;
        }
        if (isB && !event.isAutoRepeat) {
            event.accepted = true;
            goBack();
        } else if (api.keys.isAccept(event) && !event.isAutoRepeat) {
            event.accepted = true;
            if (focusZone === "search") {
                openSearchKeyboard();
            } else if (focusZone === "tabs") {
                activateTopTab(tabFocusIdx);
            } else if (focusZone === "genres") {
                activateGenreItem(genreFocusIdx);
            } else {
                openItemDetail(gridIndex);
            }
        } else if (activeTab === "livetv" && focusZone === "grid" && (event.key === Qt.Key_Y || event.key === Qt.Key_F) && !event.isAutoRepeat) {
            event.accepted = true;
            if (pageStreamModel.count > 0 && gridIndex >= 0 && gridIndex < pageStreamModel.count) {
                toggleLiveChannelFavorite(pageStreamModel.get(gridIndex));
            }
        } else if ((api.keys.isDetails(event) || event.key === Qt.Key_X || event.key === Qt.Key_Z) && !event.isAutoRepeat) {
            event.accepted = true;
            cycleGridZoom();
        } else if ((api.keys.isFilters(event) || event.key === Qt.Key_Y || event.key === Qt.Key_Select || event.key === Qt.Key_F3 || event.key === Qt.Key_S) && !event.isAutoRepeat) {
            event.accepted = true;
            openSearchKeyboard();
        } else if (event.key === Qt.Key_F && !event.isAutoRepeat) {
            event.accepted = true;
            toggleFavorite();
        } else if (api.keys.isNextPage(event)) {
            event.accepted = true;
            nextPage();
        } else if (api.keys.isPrevPage(event)) {
            event.accepted = true;
            prevPage();
        }
    }

    Rectangle { anchors.fill: parent; color: "#0B0B0F" }

    // Top Netflix Header Bar (Zero TextInput -> Zero Blue Box!)
    Rectangle {
        id: browserTopBar
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: vpx(58)
        color: "#111116"
        z: 30

        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#27272A" }

        RowLayout {
            anchors { fill: parent; leftMargin: vpx(16); rightMargin: vpx(16) }
            spacing: vpx(10)

            Rectangle {
                Layout.preferredWidth: vpx(38); Layout.preferredHeight: vpx(38)
                width: vpx(38); height: vpx(38); radius: vpx(10); color: "#1C1C22"
                Text { anchors.centerIn: parent; text: "<"; color: "#FFFFFF"; font.family: titleFont.name; font.bold: true; font.pixelSize: vpx(18) }
                MouseArea { anchors.fill: parent; onClicked: browserRoot.goBack() }
            }

            Text {
                text: "NETFLIX"
                color: "#E50914"
                font.family: titleFont.name
                font.pixelSize: vpx(25)
                font.bold: true
                font.letterSpacing: 1.5
            }

            Rectangle {
                id: topSearchBox
                Layout.fillWidth: true; Layout.preferredHeight: vpx(38); radius: vpx(10)
                color: browserRoot.focusZone === "search" ? "#24242D" : "#18181D"
                border.color: (browserRoot.editingUrl || browserRoot.focusZone === "search") ? "#FFFFFF" : "#3F3F46"
                border.width: (browserRoot.editingUrl || browserRoot.focusZone === "search") ? vpx(2) : vpx(1)

                Text {
                    anchors { fill: parent; leftMargin: vpx(14); rightMargin: vpx(14) }
                    verticalAlignment: Text.AlignVCenter
                    text: browserRoot.searchQuery !== "" ? ("Search: " + browserRoot.searchQuery) : tr("Search LaMovie + Fanpelis + Watched + Fli.cx...")
                    color: browserRoot.searchQuery !== "" ? "#FFFFFF" : "#A1A1AA"
                    font.family: titleFont.name; font.pixelSize: vpx(14); elide: Text.ElideRight
                }
                MouseArea { anchors.fill: parent; onClicked: { browserRoot.focusZone = "search"; browserRoot.openSearchKeyboard(); } }
            }

            Rectangle {
                Layout.preferredWidth: vpx(96); Layout.preferredHeight: vpx(38); radius: vpx(10); color: "#059669"
                Text { anchors.centerIn: parent; text: tr("TV Mode"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true }
                MouseArea { anchors.fill: parent; onClicked: browserRoot.enterLiveTvMode() }
            }

            Rectangle {
                Layout.preferredWidth: vpx(96); Layout.preferredHeight: vpx(38); radius: vpx(10); color: "#1C1C22"
                border.width: 1; border.color: "#3F3F46"
                Text { anchors.centerIn: parent; text: tr("+ Source"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true }
                MouseArea { anchors.fill: parent; onClicked: browserRoot.openAddSourceKeyboard() }
            }

            Rectangle {
                visible: browserRoot.searchQuery !== ""
                Layout.preferredWidth: vpx(66); Layout.preferredHeight: vpx(38); radius: vpx(10); color: "#27272A"
                Text { anchors.centerIn: parent; text: tr("Clear"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true }
                MouseArea { anchors.fill: parent; onClicked: { browserRoot.searchQuery = ""; browserRoot.currentPage = 0; browserRoot.goHome(); } }
            }
        }
    }

    // Horizontal Top Navigation Bar (Replaces Sidebar -> Full-Width Content)
    Rectangle {
        id: netflixTopTabsBar
        visible: browserRoot.activeTab !== "external" && !browserRoot.detailOpen
        anchors { top: browserTopBar.bottom; left: parent.left; right: parent.right }
        height: visible ? vpx(48) : 0
        color: "#121217"
        z: 28

        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#27272A" }

        ListView {
            id: topTabsList
            anchors { fill: parent; leftMargin: vpx(16); rightMargin: vpx(16); topMargin: vpx(6); bottomMargin: vpx(6) }
            orientation: ListView.Horizontal
            spacing: vpx(8)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: browserRoot.tabFocusIdx
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
            model: browserRoot.topNavItems
            delegate: Rectangle {
                height: topTabsList.height
                width: topTabRow.implicitWidth + vpx(26)
                radius: vpx(8)
                property bool isActive: (modelData.kind === "categories" && (browserRoot.categoriesExpanded || browserRoot.activeTab === "genre"))
                                     || (modelData.kind === "tab" && browserRoot.activeTab === modelData.id)
                property bool isKb: browserRoot.focusZone === "tabs" && index === browserRoot.tabFocusIdx
                color: isActive ? "#E50914" : (isKb ? "#27272E" : "#1B1B22")
                border.width: isKb ? vpx(2) : (isActive ? 0 : 1)
                border.color: isKb ? "#FFFFFF" : "#2E2E38"

                Row {
                    id: topTabRow
                    anchors.centerIn: parent
                    spacing: vpx(5)
                    Image {
                        visible: Boolean(modelData.icon && modelData.icon !== "")
                        anchors.verticalCenter: parent.verticalCenter
                        width: visible ? vpx(14) : 0
                        height: visible ? vpx(14) : 0
                        source: modelData.icon || ""
                        sourceSize.width: 28; sourceSize.height: 28
                        fillMode: Image.PreserveAspectFit
                    }
                    Text {
                        id: topTabTxt
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.label
                        color: "#FFFFFF"
                        font.family: titleFont.name
                        font.pixelSize: vpx(14)
                        font.bold: isActive || isKb
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: { browserRoot.focusZone = "tabs"; browserRoot.activateTopTab(index); }
                }
            }
        }
    }

    // Collapsible Horizontal Genres Strip (Categorías, Anime Genres, Live TV Genres)
    Rectangle {
        id: netflixGenreStrip
        visible: browserRoot.activeTab !== "external" && !browserRoot.detailOpen && (browserRoot.categoriesExpanded || browserRoot.activeTab === "genre" || browserRoot.activeTab === "anime" || browserRoot.activeTab === "livetv")
        anchors { top: netflixTopTabsBar.bottom; left: parent.left; right: parent.right }
        height: visible ? vpx(42) : 0
        color: "#18181F"
        z: 27

        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#27272A" }

        ListView {
            id: genreTabsList
            anchors { fill: parent; leftMargin: vpx(16); rightMargin: vpx(16); topMargin: vpx(5); bottomMargin: vpx(5) }
            orientation: ListView.Horizontal
            spacing: vpx(7)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: browserRoot.genreFocusIdx
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
            model: browserRoot.activeTab === "anime"
                   ? browserRoot.animeGenreNavItems
                   : (browserRoot.activeTab === "livetv" ? browserRoot.liveTvGenreNavItems : browserRoot.genreNavItems)
            delegate: Rectangle {
                height: genreTabsList.height
                width: gTabTxt.implicitWidth + vpx(22)
                radius: vpx(6)
                property bool isActive: browserRoot.activeTab === "anime"
                                     ? (browserRoot.selectedAnimeGenre === modelData.genre)
                                     : (browserRoot.activeTab === "livetv"
                                        ? (browserRoot.selectedLiveGenre === modelData.genre)
                                        : (browserRoot.activeTab === "genre" && browserRoot.selectedGenre === modelData.genre))
                property bool isKb: browserRoot.focusZone === "genres" && index === browserRoot.genreFocusIdx
                color: isActive ? (browserRoot.activeTab === "livetv" ? "#059669" : "#E50914") : (isKb ? "#2C2C36" : "#22222A")
                border.width: isKb ? vpx(2) : (isActive ? 0 : 1)
                border.color: isKb ? "#FFFFFF" : "#34343F"

                Text {
                    id: gTabTxt
                    anchors.centerIn: parent
                    text: modelData.label
                    color: "#FFFFFF"
                    font.family: titleFont.name
                    font.pixelSize: vpx(13)
                    font.bold: isActive || isKb
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: { browserRoot.focusZone = "genres"; browserRoot.activateGenreItem(index); }
                }
            }
        }
    }

    // Full-Width Content Body (Grid / External / Detail)
    Item {
        id: browserContentBody
        anchors {
            top: browserRoot.detailOpen ? browserTopBar.bottom : (netflixGenreStrip.visible ? netflixGenreStrip.bottom : (netflixTopTabsBar.visible ? netflixTopTabsBar.bottom : browserTopBar.bottom))
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }

        Item {
            visible: browserRoot.activeTab === "external"
            anchors.fill: parent
            Item { id: externalWebHost; anchors { top: parent.top; bottom: extBar.top; left: parent.left; right: parent.right } }
            Rectangle {
                id: extBar
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                height: vpx(46)
                color: "#14141A"
                Row {
                    anchors.centerIn: parent; spacing: vpx(16)
                    Text { text: browserRoot.currentUrl; color: "#D4D4D8"; font.pixelSize: vpx(13); elide: Text.ElideRight; width: vpx(420) }
                    Rectangle {
                        width: vpx(130); height: vpx(32); radius: vpx(6); color: "#2563EB"
                        Text { anchors.centerIn: parent; text: tr("Open Chrome"); color: "#FFFFFF"; font.pixelSize: vpx(13); font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: Qt.openUrlExternally(browserRoot.currentUrl) }
                    }
                    Rectangle {
                        width: vpx(130); height: vpx(32); radius: vpx(6); color: "#E50914"
                        Text { anchors.centerIn: parent; text: tr("Back to Netflix"); color: "#FFFFFF"; font.pixelSize: vpx(13); font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: browserRoot.goHome() }
                    }
                }
            }
        }

        // Streaming Cards Grid (4x4 / 3x3 / 2x1 Carousel) + Bottom A-Z Bar & Prev/Next Pagination
        Item {
            visible: browserRoot.activeTab !== "external" && !browserRoot.detailOpen
            anchors { fill: parent; margins: vpx(14) }

            Rectangle {
                id: customSourcesBar
                visible: customSourcesModel.count > 0
                anchors { top: parent.top; left: parent.left; right: parent.right }
                height: visible ? vpx(38) : 0
                color: "transparent"

                ListView {
                    anchors.fill: parent
                    orientation: ListView.Horizontal
                    spacing: vpx(8)
                    clip: true
                    model: customSourcesModel
                    delegate: Rectangle {
                        height: vpx(32)
                        width: delLeftBtn.width + srcNameTxt.implicitWidth + vpx(26)
                        radius: vpx(8)
                        color: "#1B1B24"
                        border.width: 1
                        border.color: "#333344"

                        Rectangle {
                            id: delLeftBtn
                            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: vpx(3) }
                            width: vpx(26)
                            radius: vpx(6)
                            color: "#E50914"
                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: "#FFFFFF"
                                font.pixelSize: vpx(15)
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: browserRoot.requestDeleteCustomSource({ srcId: model.srcId, label: model.label, url: model.url })
                            }
                        }

                        Text {
                            id: srcNameTxt
                            anchors { left: delLeftBtn.right; leftMargin: vpx(8); verticalCenter: parent.verticalCenter }
                            text: model.label + " (" + model.itemCount + ")"
                            color: "#E4E4E7"
                            font.family: titleFont.name
                            font.pixelSize: vpx(12)
                            font.bold: true
                        }
                    }
                }
            }

            Text {
                visible: pageStreamModel.count === 0
                anchors.centerIn: streamGridWrap
                text: browserRoot.activeTab === "favorites"
                      ? tr("No Favorites matched. Press F inside any movie or series.")
                      : (browserRoot.isLoading ? tr("Loading streaming catalog...") : tr("No titles matched. Press Next Page or pick another letter."))
                color: "#9CA3AF"; font.family: titleFont.name; font.pixelSize: vpx(17)
            }

            Item {
                id: streamGridWrap
                anchors {
                    top: customSourcesBar.visible ? customSourcesBar.bottom : parent.top
                    topMargin: customSourcesBar.visible ? vpx(6) : 0
                    left: parent.left; right: parent.right; bottom: netflixAzBar.top; bottomMargin: vpx(8)
                }
                clip: true

                GridView {
                    id: streamGrid
                    x: browserRoot.gridAnimOffset
                    y: 0
                    width: parent.width
                    height: parent.height
                    clip: true
                    cellWidth: Math.floor(width / browserRoot.gridCols)
                    cellHeight: browserRoot.gridCols === 2 ? Math.floor(height - vpx(8)) : (browserRoot.gridCols === 3 ? Math.floor(height / 3) : Math.floor(height / 4))
                    model: pageStreamModel
                    currentIndex: browserRoot.gridIndex

                    delegate: Item {
                        width: streamGrid.cellWidth; height: streamGrid.cellHeight
                        property bool selected: browserRoot.focusZone === "grid" && index === browserRoot.gridIndex
                        property bool isFav: model.mediaType === "livetv" ? browserRoot.isLiveChannelFavorite(model.id) : browserRoot.isFavoriteItem(model.slug)

                        Rectangle {
                            anchors { fill: parent; margins: browserRoot.gridCols === 2 ? vpx(10) : vpx(6) }
                            radius: vpx(12); color: "#18181F"; clip: true
                            scale: selected && browserRoot.gridCols === 2 ? 1.015 : 1.0
                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                            Item {
                                id: mediaThumbWrap
                                anchors { top: parent.top; left: parent.left; right: parent.right }
                                height: browserRoot.gridCols === 2 ? Math.round(parent.height * 0.72) : Math.round(parent.height * 0.62); clip: true
                                Image { id: cardBackdropImg; anchors.fill: parent; source: model.backdrop || model.thumb; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: true }
                                Rectangle {
                                    visible: model.mediaType === "livetv"
                                    anchors.fill: parent
                                    color: "#7A090B12"
                                }
                                Image {
                                    id: liveCardLogoImg
                                    visible: model.mediaType === "livetv" && String(model.thumb || "") !== ""
                                    anchors.centerIn: parent
                                    width: parent.width * 0.68
                                    height: parent.height * 0.54
                                    source: model.mediaType === "livetv" ? (model.thumb || "") : ""
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    asynchronous: true
                                    cache: true
                                }
                                Rectangle {
                                    anchors { top: parent.top; left: parent.left; margins: vpx(6) }
                                    height: vpx(20); width: srcTxt.implicitWidth + vpx(12); radius: vpx(5)
                                    color: model.mediaType === "livetv" ? (model.isLiveSport ? "#E50914" : "#059669") : (model.mediaType === "series" ? "#7C3AED" : "#E50914")
                                    Text { id: srcTxt; anchors.centerIn: parent; text: model.mediaType === "livetv" ? (model.isLiveSport ? "LIVE SPORTS" : "LIVE TV") : (model.mediaType === "series" ? "SERIES" : "MOVIE"); color: "#FFFFFF"; font.pixelSize: vpx(10); font.bold: true }
                                }
                                Rectangle {
                                    visible: isFav
                                    anchors { top: parent.top; right: parent.right; margins: vpx(6) }
                                    width: vpx(24); height: vpx(24); radius: vpx(12); color: "#E50914"
                                    Text { anchors.centerIn: parent; text: model.mediaType === "livetv" ? "♥" : "★"; color: model.mediaType === "livetv" ? "#FFFFFF" : "#FDE047"; font.pixelSize: vpx(13) }
                                }
                            }

                            Column {
                                anchors { top: mediaThumbWrap.bottom; bottom: parent.bottom; left: parent.left; right: parent.right; margins: vpx(8) }
                                spacing: vpx(3)
                                Text {
                                    visible: model.mediaType !== "livetv" || liveCardLogoImg.status !== Image.Ready
                                    width: parent.width; text: model.title; color: "#FFFFFF"
                                    font.family: titleFont.name
                                    font.pixelSize: browserRoot.gridCols === 2 ? vpx(18) : (browserRoot.gridCols === 3 ? vpx(15) : vpx(14))
                                    font.bold: true; elide: Text.ElideRight
                                }
                                Text {
                                    visible: model.mediaType === "livetv" && liveCardLogoImg.status === Image.Ready
                                    width: parent.width
                                    text: (model.overview && model.overview !== "" && model.overview !== model.genre) ? model.overview : model.title
                                    color: "#FFFFFF"
                                    font.family: titleFont.name
                                    font.pixelSize: browserRoot.gridCols === 2 ? vpx(16) : (browserRoot.gridCols === 3 ? vpx(14) : vpx(13))
                                    font.bold: true; elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: (model.source || "LaMovie") + " · " + (model.genre || "")
                                    color: model.sourceProvider === "watched" ? "#14B8A6" : (model.sourceProvider === "flicx" ? "#10B981" : (model.sourceProvider === "bingebang" ? "#8B5CF6" : (model.sourceProvider === "levidia" ? "#F59E0B" : (model.sourceProvider === "fanpelis" ? "#38BDF8" : "#E50914"))))
                                    font.family: titleFont.name; font.pixelSize: browserRoot.gridCols === 2 ? vpx(13) : vpx(11); font.bold: true; elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                anchors.fill: parent; radius: vpx(12); color: "transparent"
                                border.width: selected ? vpx(4) : 1
                                border.color: selected ? "#E50914" : "#27272A"
                                z: 20
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: { browserRoot.focusZone = "grid"; browserRoot.gridIndex = index; browserRoot.openItemDetail(index); }
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: netflixAzBar
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: vpx(40)
                radius: vpx(8)
                color: "#15151C"
                border.width: 1
                border.color: "#27272A"

                RowLayout {
                    anchors { fill: parent; leftMargin: vpx(8); rightMargin: vpx(8) }
                    spacing: vpx(8)

                    Rectangle {
                        Layout.preferredWidth: vpx(28); Layout.preferredHeight: vpx(28)
                        radius: vpx(6)
                        color: browserRoot.currentPage > 0 ? "#27272A" : "#18181D"
                        Text {
                            anchors.centerIn: parent; text: "<"
                            color: browserRoot.currentPage > 0 ? "#FFFFFF" : "#71717A"
                            font.family: titleFont.name; font.pixelSize: vpx(14); font.bold: true
                        }
                        MouseArea { anchors.fill: parent; enabled: browserRoot.currentPage > 0; onClicked: browserRoot.prevPage() }
                    }

                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: netflixAzRow.implicitWidth
                        clip: true

                        Row {
                            id: netflixAzRow
                            height: parent.height
                            spacing: vpx(4)
                            Repeater {
                                model: browserRoot.alphabetLetters
                                delegate: Rectangle {
                                    property bool cur: browserRoot.activeLetter === modelData
                                    width: modelData === "All" ? vpx(36) : vpx(26)
                                    height: vpx(26)
                                    radius: vpx(6)
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: cur ? "#E50914" : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData
                                        color: cur ? "#FFFFFF" : "#D4D4D8"
                                        font.family: titleFont.name; font.pixelSize: vpx(12); font.bold: true
                                    }
                                    MouseArea { anchors.fill: parent; onClicked: browserRoot.selectAlphabetLetter(modelData) }
                                }
                            }
                        }
                    }

                    Text {
                        text: "Page " + (browserRoot.currentPage + 1) + "/" + browserRoot.totalPages() + (browserRoot.hasAnyMoreFeeds() ? "+" : "")
                        color: "#D4D4D8"
                        font.family: titleFont.name; font.pixelSize: vpx(12); font.bold: true
                    }

                    Rectangle {
                        property bool canNext: (browserRoot.currentPage + 1 < browserRoot.totalPages()) || browserRoot.hasAnyMoreFeeds()
                        Layout.preferredWidth: vpx(28); Layout.preferredHeight: vpx(28)
                        radius: vpx(6)
                        color: canNext ? "#E50914" : "#18181D"
                        Text {
                            anchors.centerIn: parent; text: ">"
                            color: canNext ? "#FFFFFF" : "#71717A"
                            font.family: titleFont.name; font.pixelSize: vpx(14); font.bold: true
                        }
                        MouseArea { anchors.fill: parent; enabled: parent.canNext; onClicked: browserRoot.nextPage() }
                    }
                }
            }
        }

        // Full-Width Nintendo-Style Detail Page (Matches Preview 1:1 + Fluid Selector + Dark Pickers)
        Rectangle {
            id: detailPage
            visible: browserRoot.activeTab !== "external" && browserRoot.detailOpen
            anchors.fill: parent; color: "#0B0B0F"; z: 35

            RowLayout {
                anchors { fill: parent; margins: vpx(24) }
                spacing: vpx(24)

                // Left: 16:9 Bounded Preview + Single Clean Row of Action Buttons
                ColumnLayout {
                    Layout.preferredWidth: Math.round(parent.width * 0.48)
                    Layout.fillHeight: true
                    spacing: vpx(14)

                    Rectangle {
                        id: detailPreviewBox
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(parent.height - vpx(62), Math.round(Math.round(detailPage.width * 0.48) * 9 / 16))
                        radius: vpx(14); color: "#050507"; clip: true
                        border.width: 2; border.color: "#E50914"

                        Image { anchors.fill: parent; source: browserRoot.detailBackdrop; fillMode: Image.PreserveAspectCrop }
                        Video {
                            id: previewVideoPlayer
                            anchors.fill: parent
                            source: (!browserRoot.previewPaused && !browserRoot.fullscreenVideo) ? browserRoot.detailPreviewDirectUrl : ""
                            fillMode: VideoOutput.PreserveAspectCrop
                            autoPlay: true
                            muted: browserRoot.previewMuted
                            volume: browserRoot.previewMuted ? 0.0 : 0.5
                            visible: browserRoot.detailPreviewDirectUrl !== "" && !browserRoot.previewPaused && !browserRoot.fullscreenVideo && previewVideoPlayer.hasVideo
                        }
                        Item { id: previewVideoHost; anchors.fill: parent; visible: browserRoot.detailPreviewDirectUrl === "" && !browserRoot.previewPaused && !browserRoot.fullscreenVideo; enabled: false }
                        Rectangle {
                            anchors { top: parent.top; right: parent.right; margins: vpx(10) }
                            width: muteBadgeTxt.implicitWidth + vpx(20); height: vpx(26); radius: vpx(13)
                            color: "#CC0B0B0F"; border.width: 1; border.color: "#44FFFFFF"
                            z: 5
                            Text {
                                id: muteBadgeTxt
                                anchors.centerIn: parent
                                text: browserRoot.previewMuted ? tr("Muted") : tr("Audio On")
                                color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(11); font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    browserRoot.previewMuted = !browserRoot.previewMuted;
                                }
                            }
                        }
                        MouseArea { anchors.fill: parent; onClicked: { browserRoot.detailBtnIdx = 0; browserRoot.togglePreviewPlayback(); } }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: vpx(8)

                        Rectangle {
                            id: detailWatchBtn
                            Layout.fillWidth: true; Layout.preferredHeight: vpx(44); radius: vpx(10); color: "#E50914"
                            Row {
                                anchors.centerIn: parent; spacing: vpx(6)
                                Image {
                                    width: vpx(14); height: vpx(14); anchors.verticalCenter: parent.verticalCenter
                                    source: "../assets/images/icons/media_play.svg"
                                    sourceSize.width: 32; sourceSize.height: 32
                                    layer.enabled: true
                                    layer.effect: ColorOverlay { color: "#FFFFFF" }
                                }
                                Text { anchors.verticalCenter: parent.verticalCenter; text: tr("Watch"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(14); font.bold: true }
                            }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.detailBtnIdx = 1; browserRoot.openFullscreenPlayback(); } }
                        }

                        Rectangle {
                            id: detailFavBtn
                            Layout.fillWidth: true; Layout.preferredHeight: vpx(44); radius: vpx(10)
                            color: browserRoot.isFavoriteItem(browserRoot.detailItem.slug) ? "#D97706" : "#1C1C24"
                            border.width: 1; border.color: "#3F3F46"
                            Text { anchors.centerIn: parent; text: browserRoot.isFavoriteItem(browserRoot.detailItem.slug) ? tr("★ Favorited") : tr("☆ Favorite"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.detailBtnIdx = 2; browserRoot.toggleFavorite(); } }
                        }

                        Rectangle {
                            id: detailDlBtn
                            Layout.fillWidth: true; Layout.preferredHeight: vpx(44); radius: vpx(10)
                            color: browserRoot.isDownloadedItem(browserRoot.detailItem.slug) ? "#0284C7" : "#1C1C24"
                            border.width: 1; border.color: "#3F3F46"
                            Text { anchors.centerIn: parent; text: browserRoot.isDownloadedItem(browserRoot.detailItem.slug) ? tr("✓ Saved") : tr("↓ Download"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.detailBtnIdx = 3; browserRoot.toggleDownloadItem(); } }
                        }

                        Rectangle {
                            id: detailBackBtn
                            Layout.preferredWidth: vpx(84); Layout.preferredHeight: vpx(44); radius: vpx(10)
                            color: "#1C1C24"; border.width: 1; border.color: "#3F3F46"
                            Text { anchors.centerIn: parent; text: tr("Back"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.detailBtnIdx = 4; browserRoot.goBack(); } }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // Right: Metadata, Synopsis, Servers, & Strict 2-Line Season / Episode Triggers
                ColumnLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: vpx(10)

                    Row {
                        spacing: vpx(8)
                        Rectangle {
                            height: vpx(22); width: badgeTypeTxt.implicitWidth + vpx(14); radius: vpx(4); color: "#E50914"
                            Text {
                                id: badgeTypeTxt
                                anchors.centerIn: parent
                                text: (browserRoot.detailItem.mediaType === "series" ? "SERIES" : "MOVIE") + " · " + (browserRoot.detailItem.source || "LaMovie")
                                color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(11); font.bold: true
                            }
                        }
                        Text {
                            visible: Boolean(browserRoot.detailItem.year)
                            anchors.verticalCenter: parent.verticalCenter
                            text: browserRoot.detailItem.year || ""
                            color: "#D4D4D8"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true
                        }
                        Text {
                            visible: Boolean(browserRoot.detailItem.rating)
                            anchors.verticalCenter: parent.verticalCenter
                            text: "★ " + (browserRoot.detailItem.rating || "")
                            color: "#FBBF24"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true
                        }
                    }

                    Text {
                        Layout.fillWidth: true; text: browserRoot.detailItem.title || ""; color: "#FFFFFF"
                        font.family: titleFont.name; font.pixelSize: Math.round(screenheight * 0.038); font.bold: true; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: browserRoot.detailItem.genre || ""
                        color: browserRoot.detailItem.sourceProvider === "fanpelis" ? "#38BDF8" : "#F87171"
                        font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true; elide: Text.ElideRight
                    }

                    Flickable {
                        Layout.fillWidth: true; Layout.fillHeight: true; contentWidth: width; contentHeight: detailSynopsisCol.implicitHeight + vpx(8); clip: true
                        Column {
                            id: detailSynopsisCol
                            width: parent.width
                            spacing: vpx(8)
                            Text {
                                width: parent.width; text: browserRoot.detailSynopsis; color: "#D4D4D8"
                                font.family: titleFont.name; font.pixelSize: Math.round(screenheight * 0.022); wrapMode: Text.WordWrap; lineHeight: 1.38
                            }
                        }
                    }

                    // Simple 2-Button Audio Language Selector (Español default / English) — Auto-picks best stream
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: vpx(8)
                        Text {
                            text: tr("AUDIO")
                            color: "#9CA3AF"; font.family: titleFont.name; font.pixelSize: vpx(12); font.bold: true; font.letterSpacing: 1.0
                        }
                        Rectangle {
                            id: detailAudioEsBtn
                            Layout.fillWidth: true; Layout.preferredHeight: vpx(38); radius: vpx(8)
                            color: browserRoot.audioPrefLang === "es" ? "#E50914" : "#1C1C24"
                            border.width: 1; border.color: browserRoot.audioPrefLang === "es" ? "#E50914" : "#34343E"
                            Text {
                                anchors.centerIn: parent; text: tr("Español")
                                color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: { browserRoot.detailBtnIdx = 5; browserRoot.setAudioPrefLang("es"); }
                            }
                        }
                        Rectangle {
                            id: detailAudioEnBtn
                            Layout.fillWidth: true; Layout.preferredHeight: vpx(38); radius: vpx(8)
                            color: browserRoot.audioPrefLang === "en" ? "#E50914" : "#1C1C24"
                            border.width: 1; border.color: browserRoot.audioPrefLang === "en" ? "#E50914" : "#34343E"
                            Text {
                                anchors.centerIn: parent; text: tr("English")
                                color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: { browserRoot.detailBtnIdx = 6; browserRoot.setAudioPrefLang("en"); }
                            }
                        }
                    }

                    // Strict 2-Line Nintendo-Style Selectors (Line 1: Season, Line 2: Episode -> opens Spacious Dark Modal)
                    Rectangle {
                        id: detailSeasonBtn
                        visible: seasonsModel.count > 0 && browserRoot.detailItem.mediaType === "series"
                        onVisibleChanged: Qt.callLater(browserRoot.syncDetailSelector)
                        Layout.fillWidth: true; Layout.preferredHeight: vpx(44); radius: vpx(8)
                        color: "#14151B"; border.width: 1; border.color: "#3A3D46"
                        RowLayout {
                            anchors { fill: parent; leftMargin: vpx(14); rightMargin: vpx(14) }
                            Text {
                                text: tr("SEASON")
                                color: "#9CA3AF"; font.family: titleFont.name; font.pixelSize: vpx(12); font.bold: true; font.letterSpacing: 1.0
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: tr("Season ") + browserRoot.activeSeason
                                color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(14); font.bold: true
                            }
                            Image {
                                width: vpx(14); height: vpx(14)
                                source: "../assets/images/icons/chevron_down.svg"
                                sourceSize.width: 32; sourceSize.height: 32
                                layer.enabled: true
                                layer.effect: ColorOverlay { color: "#9CA3AF" }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: { browserRoot.detailBtnIdx = 7; browserRoot.openSeasonPickerModal(); }
                        }
                    }

                    Rectangle {
                        id: detailEpisodeBtn
                        visible: episodesModel.count > 0
                        onVisibleChanged: Qt.callLater(browserRoot.syncDetailSelector)
                        Layout.fillWidth: true; Layout.preferredHeight: vpx(44); radius: vpx(8)
                        color: "#14151B"; border.width: 1; border.color: "#3A3D46"
                        RowLayout {
                            anchors { fill: parent; leftMargin: vpx(14); rightMargin: vpx(14) }
                            spacing: vpx(10)
                            Text {
                                text: tr("EPISODE")
                                color: "#9CA3AF"; font.family: titleFont.name; font.pixelSize: vpx(12); font.bold: true; font.letterSpacing: 1.0
                            }
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: (episodesModel.count > 0 && browserRoot.selectedEpisodeIdx < episodesModel.count)
                                      ? ((browserRoot.selectedEpisodeIdx + 1) + ". " + episodesModel.get(browserRoot.selectedEpisodeIdx).title)
                                      : tr("Select Episode")
                                color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(14); font.bold: true; elide: Text.ElideRight
                            }
                            Image {
                                width: vpx(14); height: vpx(14)
                                source: "../assets/images/icons/chevron_down.svg"
                                sourceSize.width: 32; sourceSize.height: 32
                                layer.enabled: true
                                layer.effect: ColorOverlay { color: "#9CA3AF" }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: { browserRoot.detailBtnIdx = 8; browserRoot.openEpisodePickerModal(); }
                        }
                    }
                }
            }

            // Fluid Animated Selector Frame Gliding Across Controls on Detail Screen
            Rectangle {
                id: detailFluidSelector
                visible: false
                color: "transparent"
                border.width: vpx(3)
                border.color: "#FFFFFF"
                radius: vpx(12)
                z: 45
                Behavior on x { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                Behavior on radius { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
            }
        }
    }

    // Spacious Dark UserSelectOverlay-Style Season Picker Modal
    Rectangle {
        visible: browserRoot.detailOpen && browserRoot.seasonDropdownOpen && seasonsModel.count > 0
        anchors.fill: parent
        color: "#88000000"
        z: 90

        MouseArea {
            anchors.fill: parent
            onClicked: { browserRoot.seasonDropdownOpen = false; browserRoot.focusZone = "detail"; }
        }

        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Math.min(Math.round(parent.height * 0.56), Math.max(vpx(220), Math.ceil(seasonsModel.count / 3) * vpx(66) + vpx(90)))
            color: "#22242A"
            z: 91

            MouseArea { anchors.fill: parent }
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: "#3B3F4A" }

            RowLayout {
                id: seasonModalHeader
                anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: vpx(32); rightMargin: vpx(32) }
                height: vpx(58)
                Text {
                    text: tr("Select Season")
                    color: "#F3F4F6"; font.family: titleFont.name; font.pixelSize: vpx(22); font.bold: true
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: tr("A Select  ·  B Cancel")
                    color: "#9CA3AF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true
                }
            }
            Rectangle { anchors.top: seasonModalHeader.bottom; width: parent.width; height: 1; color: "#3B3F4A" }

            GridView {
                id: seasonModalGrid
                anchors { top: seasonModalHeader.bottom; topMargin: vpx(14); bottom: parent.bottom; bottomMargin: vpx(14); left: parent.left; leftMargin: vpx(32); right: parent.right; rightMargin: vpx(32) }
                clip: true
                cellWidth: Math.floor(width / 3)
                cellHeight: vpx(62)
                model: seasonsModel
                currentIndex: browserRoot.seasonPickerIdx
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)
                delegate: Item {
                    width: seasonModalGrid.cellWidth; height: seasonModalGrid.cellHeight
                    property bool isKb: index === browserRoot.seasonPickerIdx
                    property bool isAct: browserRoot.activeSeason === model.seasonNum
                    Rectangle {
                        anchors { fill: parent; margins: vpx(6) }
                        radius: vpx(8)
                        color: isAct ? "#E50914" : "#2C2F37"
                        border.width: isKb ? vpx(3) : 1
                        border.color: isKb ? "#FFFFFF" : "#3B3F4A"
                        RowLayout {
                            anchors { fill: parent; leftMargin: vpx(16); rightMargin: vpx(16) }
                            Text {
                                Layout.fillWidth: true
                                text: tr("Season ") + model.seasonNum
                                color: "#F3F4F6"; font.family: titleFont.name; font.pixelSize: vpx(16); font.bold: true
                            }
                            Text {
                                visible: isAct
                                text: tr("ACTIVE")
                                color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(11); font.bold: true
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: browserRoot.pickSeasonFromModal(index)
                        }
                    }
                }
            }
        }
    }

    // Spacious Dark UserSelectOverlay-Style Episode Picker Modal
    Rectangle {
        visible: browserRoot.detailOpen && browserRoot.episodeDropdownOpen && episodesModel.count > 0
        anchors.fill: parent
        color: "#88000000"
        z: 90

        MouseArea {
            anchors.fill: parent
            onClicked: { browserRoot.episodeDropdownOpen = false; browserRoot.focusZone = "detail"; }
        }

        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Math.min(Math.round(parent.height * 0.68), Math.max(vpx(240), episodesModel.count * vpx(56) + vpx(90)))
            color: "#22242A"
            z: 91

            MouseArea { anchors.fill: parent }
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: "#3B3F4A" }

            RowLayout {
                id: episodeModalHeader
                anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: vpx(32); rightMargin: vpx(32) }
                height: vpx(58)
                Text {
                    text: tr("Season ") + browserRoot.activeSeason + " · " + tr("Episodes")
                    color: "#F3F4F6"; font.family: titleFont.name; font.pixelSize: vpx(22); font.bold: true
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: tr("A Select  ·  B Cancel")
                    color: "#9CA3AF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true
                }
            }
            Rectangle { anchors.top: episodeModalHeader.bottom; width: parent.width; height: 1; color: "#3B3F4A" }

            ListView {
                id: episodeModalList
                anchors { top: episodeModalHeader.bottom; topMargin: vpx(12); bottom: parent.bottom; bottomMargin: vpx(14); left: parent.left; leftMargin: vpx(32); right: parent.right; rightMargin: vpx(32) }
                clip: true
                spacing: vpx(8)
                highlightMoveDuration: 150
                boundsBehavior: Flickable.StopAtBounds
                model: episodesModel
                currentIndex: browserRoot.episodePickerIdx
                Component.onCompleted: positionViewAtIndex(currentIndex, ListView.Contain)
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
                delegate: Rectangle {
                    width: episodeModalList.width; height: vpx(50); radius: vpx(8)
                    property bool isKb: index === browserRoot.episodePickerIdx
                    property bool isAct: browserRoot.selectedEpisodeIdx === index
                    color: isAct ? "#E50914" : "#2C2F37"
                    border.width: isKb ? vpx(3) : 1
                    border.color: isKb ? "#FFFFFF" : "#3B3F4A"

                    RowLayout {
                        anchors { fill: parent; leftMargin: vpx(16); rightMargin: vpx(16) }
                        Text {
                            Layout.fillWidth: true
                            text: (index + 1) + ". " + model.title
                            color: "#F3F4F6"; font.family: titleFont.name; font.pixelSize: vpx(15); font.bold: isKb || isAct; elide: Text.ElideRight
                        }
                        Image {
                            visible: isAct
                            width: vpx(14); height: vpx(14)
                            source: "../assets/images/icons/media_play.svg"
                            sourceSize.width: 32; sourceSize.height: 32
                            layer.enabled: true
                            layer.effect: ColorOverlay { color: "#FFFFFF" }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: browserRoot.pickEpisodeFromModal(index)
                    }
                }
            }
        }
    }

    // Fullscreen Streaming Overlay (Ambient Artwork Under ALL Videos + Frosted Transition + ParadiseTV Lower-Third + Flat Nintendo Black Switch Controls)
    Rectangle {
        visible: browserRoot.fullscreenVideo
        anchors.fill: parent
        color: "#090A0F"
        z: 120

        // Ambient movie artwork backdrop replacing all black bars across all 4 aspect styles
        Image {
            id: ambientBackArt
            anchors.fill: parent
            source: browserRoot.detailBackdrop || browserRoot.detailItem.thumb || ""
            fillMode: Image.PreserveAspectCrop
            smooth: true
            visible: false
        }
        FastBlur {
            anchors.fill: parent
            source: ambientBackArt
            radius: browserRoot.aspectMode === 2 ? 16 : 10
            transparentBorder: false
        }
        Rectangle {
            anchors.fill: parent
            color: browserRoot.aspectMode === 2 ? "#2B090A10" : "#1F090A10"
        }
        // Subtle Switch ambient surround trim decals
        Rectangle {
            anchors { fill: parent; margins: vpx(12) }
            radius: vpx(14)
            color: "transparent"
            border.width: 1
            border.color: "#22FFFFFF"
        }
        Rectangle {
            anchors { top: parent.top; left: parent.left; margins: vpx(20) }
            width: vpx(6); height: vpx(72); radius: vpx(3); color: "#660AB5E6"
        }
        Rectangle {
            anchors { bottom: parent.bottom; right: parent.right; margins: vpx(20) }
            width: vpx(6); height: vpx(72); radius: vpx(3); color: "#66FF3C28"
        }

        // Aspect Ratio Video Frame:
        // 0=Default Normal 16:9 (not stretched), 1=Stretch to Fit, 2=Top/Bottom Transparent Frosted Bars, 3=1:1 Square
        Item {
            id: fullscreenHost
            anchors.centerIn: parent
            readonly property int h16BarMode: Math.round(Math.min(parent.height * 0.72, parent.width * 9 / 16))
            width: browserRoot.aspectMode === 3
                   ? Math.min(parent.width, parent.height)
                   : (browserRoot.aspectMode === 2
                      ? Math.min(parent.width, Math.round(h16BarMode * 16 / 9))
                      : parent.width)
            height: browserRoot.aspectMode === 3
                    ? Math.min(parent.width, parent.height)
                    : (browserRoot.aspectMode === 2
                       ? h16BarMode
                       : parent.height)
            clip: true

            Rectangle {
                visible: browserRoot.aspectMode === 2
                anchors { top: parent.top; left: parent.left; right: parent.right }
                height: 1; color: "#33FFFFFF"; z: 5
            }
            Rectangle {
                visible: browserRoot.aspectMode === 2
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                height: 1; color: "#33FFFFFF"; z: 5
            }

            Video {
                id: fullscreenVideoPlayer
                anchors.fill: parent
                source: browserRoot.activeFullscreenStream
                fillMode: browserRoot.aspectMode === 1 ? VideoOutput.Stretch : VideoOutput.PreserveAspectFit
                autoPlay: true
                muted: false
                volume: 1.0
                visible: browserRoot.activeFullscreenStream !== ""
                onStatusChanged: {
                    if (status === MediaPlayer.Loaded || status === MediaPlayer.Buffered) {
                        browserRoot.markFsVideoReady();
                        if (browserRoot.seekOnReadyMs > 0 && seekable) {
                            var targetSeek = browserRoot.seekOnReadyMs;
                            browserRoot.seekOnReadyMs = 0;
                            try { seek(targetSeek); } catch (eSk1) {}
                        }
                    } else if (status === MediaPlayer.EndOfMedia) {
                        if (episodesModel.count > 1 && browserRoot.selectedEpisodeIdx + 1 < episodesModel.count) {
                            browserRoot.playEpisodeOffset(1);
                        } else {
                            browserRoot.wakePlayerOsd();
                        }
                    } else if (status === MediaPlayer.InvalidMedia) {
                        if (!browserRoot.tryNextFullscreenSource() && browserRoot.fullscreenVideo && browserRoot.detailItem && browserRoot.detailItem.dmId) {
                            var dmFallback = "https://www.dailymotion.com/embed/video/" + browserRoot.detailItem.dmId + "?autoplay=1";
                            browserRoot.activeFullscreenStream = "";
                            browserRoot.mountWebInto(fullscreenHost, dmFallback, false, "full", "", "");
                        }
                    }
                }
                onPlaybackStateChanged: {
                    if (playbackState === MediaPlayer.PlayingState) {
                        browserRoot.markFsVideoReady();
                        if (browserRoot.seekOnReadyMs > 0 && seekable) {
                            var targetSeek2 = browserRoot.seekOnReadyMs;
                            browserRoot.seekOnReadyMs = 0;
                            try { seek(targetSeek2); } catch (eSk2) {}
                        }
                    }
                }
                onPositionChanged: {
                    browserRoot.updateSubtitleCueForPosition(position || 0);
                    var nowMs = Date.now();
                    if (Math.abs(nowMs - browserRoot.lastProgressSavedAt) >= 8000 && (position || 0) > 5000 && browserRoot.detailItem && browserRoot.detailItem.title) {
                        browserRoot.lastProgressSavedAt = nowMs;
                        browserRoot.saveItemPlaybackProgress(browserRoot.detailItem, position || 0, duration || 0);
                    }
                }
            }
        }

        // Smooth Frosted Scrim While Loading / Switching Streams or Episodes
        Rectangle {
            anchors.fill: parent
            z: 15
            color: "#4D000000"
            opacity: !browserRoot.fsVideoReady ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }
        }

        Text {
            visible: !browserRoot.fsVideoReady && (browserRoot.fullscreenPending || browserRoot.fullscreenStatusText !== "")
            anchors.centerIn: parent
            z: 16
            text: browserRoot.fullscreenStatusText !== "" ? browserRoot.fullscreenStatusText : tr("Loading stream...")
            color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(20); font.bold: true
        }

        MouseArea {
            anchors.fill: parent
            z: 5
            onClicked: browserRoot.wakePlayerOsd()
        }

        /* SKL3_PARADISE_TV_OVERLAY */
        // Corner Black-to-Transparent Radial Vignettes (fade with title) + "YOU'RE WATCHING" Lower-Third + Persistent Pinned ParadiseTV Corner Logo
        Item {
            id: paradiseTvIntroOverlay
            anchors.fill: parent
            z: 18
            opacity: browserRoot.fullscreenVideo ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            Canvas {
                id: paradiseRadialVignette
                anchors.fill: parent
                opacity: (browserRoot.fsTitleOverlayVisible || !browserRoot.fsVideoReady) ? 1.0 : 0.0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    var rLeft = Math.max(width, height) * 0.72;
                    var gradL = ctx.createRadialGradient(0, height, 0, 0, height, rLeft);
                    gradL.addColorStop(0.0, "rgba(0, 0, 0, 0.88)");
                    gradL.addColorStop(0.42, "rgba(0, 0, 0, 0.48)");
                    gradL.addColorStop(0.68, "rgba(0, 0, 0, 0.14)");
                    gradL.addColorStop(0.90, "rgba(0, 0, 0, 0.0)");
                    ctx.fillStyle = gradL;
                    ctx.fillRect(0, 0, width, height);

                    var rRight = Math.max(width, height) * 0.48;
                    var gradR = ctx.createRadialGradient(width, height, 0, width, height, rRight);
                    gradR.addColorStop(0.0, "rgba(0, 0, 0, 0.86)");
                    gradR.addColorStop(0.45, "rgba(0, 0, 0, 0.42)");
                    gradR.addColorStop(0.75, "rgba(0, 0, 0, 0.12)");
                    gradR.addColorStop(1.0, "rgba(0, 0, 0, 0.0)");
                    ctx.fillStyle = gradR;
                    ctx.fillRect(0, 0, width, height);
                }
            }

            Column {
                id: paradiseTitleMetaCol
                anchors {
                    left: parent.left
                    bottom: parent.bottom
                    leftMargin: vpx(40)
                    bottomMargin: (browserRoot.osdVisible || browserRoot.scrubDirection !== 0) ? vpx(164) : vpx(32)
                }
                Behavior on anchors.bottomMargin { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                width: parent.width * 0.64
                spacing: vpx(6)
                opacity: (browserRoot.fsTitleOverlayVisible || !browserRoot.fsVideoReady) ? 1.0 : 0.0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }

                Text {
                    text: "YOU'RE WATCHING"
                    color: "#D9FFFFFF"
                    font.family: titleFont.name; font.pixelSize: vpx(20); font.bold: true; font.letterSpacing: 3.0
                }
                Image {
                    visible: browserRoot.detailLogoUrl !== ""
                    source: browserRoot.detailLogoUrl
                    height: vpx(84)
                    width: vpx(340)
                    fillMode: Image.PreserveAspectFit
                    horizontalAlignment: Image.AlignLeft
                    smooth: true
                }
                Text {
                    visible: browserRoot.detailLogoUrl === ""
                    width: parent.width
                    text: String((browserRoot.detailItem && browserRoot.detailItem.title) || "").replace(/\s*\([^)]*\)/g, "").replace(/\s*\[[^\]]*\]/g, "").trim()
                    color: "#FFFFFF"
                    font.family: titleFont.name; font.pixelSize: vpx(56); font.bold: true; font.letterSpacing: -2.2
                    lineHeight: 0.98; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap
                }
                Text {
                    property string cleanYear: (browserRoot.detailItem && browserRoot.detailItem.year) ? String(browserRoot.detailItem.year) : ""
                    property string epStr: (browserRoot.detailItem && browserRoot.detailItem.mediaType === "series" && episodesModel.count > 0 && browserRoot.selectedEpisodeIdx >= 0 && browserRoot.selectedEpisodeIdx < episodesModel.count)
                        ? ("S" + browserRoot.activeSeason + " · E" + (browserRoot.selectedEpisodeIdx + 1) + (episodesModel.get(browserRoot.selectedEpisodeIdx).title ? (" — " + episodesModel.get(browserRoot.selectedEpisodeIdx).title) : ""))
                        : ""
                    text: cleanYear !== "" && epStr !== "" ? (cleanYear + "  •  " + epStr) : (cleanYear || epStr)
                    visible: text !== ""
                    color: "#F0FFFFFF"
                    font.family: titleFont.name; font.pixelSize: vpx(21); font.bold: true
                    elide: Text.ElideRight
                    width: parent.width
                }
            }

            Image {
                source: "../assets/images/paradise-tv-logo.png"
                height: vpx(108)
                fillMode: Image.PreserveAspectFit
                smooth: true
                anchors {
                    right: parent.right
                    bottom: parent.bottom
                    rightMargin: vpx(40)
                    bottomMargin: (browserRoot.osdVisible || browserRoot.scrubDirection !== 0) ? vpx(164) : vpx(32)
                }
                Behavior on anchors.bottomMargin { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            }
        }

        // Flat Dark UserSelectOverlay-Style Bottom Media Controls (Slow Soft Reveal & 3s Auto-Hide)
        Rectangle {
            id: switchPlayerOsd
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: vpx(132)
            color: "#EB22242A"
            z: 20
            opacity: (browserRoot.osdVisible || browserRoot.scrubDirection !== 0) ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: "#3B3F4A" }

            Column {
                anchors { fill: parent; leftMargin: vpx(32); rightMargin: vpx(32); topMargin: vpx(14); bottomMargin: vpx(14) }
                spacing: vpx(14)

                // Time Scrubber Above with Start - End Timestamps
                RowLayout {
                    width: parent.width
                    spacing: vpx(14)
                    Text {
                        text: browserRoot.formatMsTime(fullscreenVideoPlayer.position)
                        color: "#F3F4F6"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: vpx(10)
                        radius: vpx(5)
                        color: "#3B3F4A"
                        property real prog: fullscreenVideoPlayer.duration > 0 ? Math.min(1, Math.max(0, fullscreenVideoPlayer.position / fullscreenVideoPlayer.duration)) : 0
                        Rectangle {
                            width: Math.max(vpx(10), parent.width * parent.prog)
                            height: parent.height
                            radius: vpx(5)
                            color: "#FFFFFF"
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (fullscreenVideoPlayer.duration > 0 && fullscreenVideoPlayer.seekable) {
                                    var ratio = Math.min(1, Math.max(0, mouse.x / width));
                                    fullscreenVideoPlayer.seek(ratio * fullscreenVideoPlayer.duration);
                                    browserRoot.wakePlayerOsd();
                                }
                            }
                        }
                    }
                    Text {
                        text: browserRoot.formatMsTime(fullscreenVideoPlayer.duration)
                        color: "#9CA3AF"; font.family: titleFont.name; font.pixelSize: vpx(13); font.bold: true
                    }
                }

                // Big Flat Dark Media Control Buttons (D-Pad Focusable via fsControlIdx, Zero Canvas)
                Item {
                    width: parent.width
                    height: vpx(54)

                    Row {
                        anchors.centerIn: parent
                        spacing: vpx(14)

                        // 0: Prev Episode
                        Rectangle {
                            visible: episodesModel.count > 1
                            width: vpx(58); height: vpx(50); radius: vpx(10)
                            color: browserRoot.fsControlIdx === 0 ? "#1C1E24" : "#2C2F37"
                            border.width: browserRoot.fsControlIdx === 0 ? vpx(3) : 1
                            border.color: browserRoot.fsControlIdx === 0 ? "#FFFFFF" : "#3B3F4A"
                            Image {
                                anchors.centerIn: parent; width: vpx(22); height: vpx(22)
                                source: "../assets/images/icons/media_prev.svg"
                                sourceSize.width: 48; sourceSize.height: 48
                                layer.enabled: true
                                layer.effect: ColorOverlay { color: browserRoot.selectedEpisodeIdx > 0 ? "#FFFFFF" : "#6B7280" }
                            }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.fsControlIdx = 0; browserRoot.playEpisodeOffset(-1); } }
                        }

                        // 1: Rewind
                        Rectangle {
                            width: vpx(64); height: vpx(50); radius: vpx(10)
                            color: browserRoot.scrubDirection < 0 ? "#E50914" : (browserRoot.fsControlIdx === 1 ? "#1C1E24" : "#2C2F37")
                            border.width: (browserRoot.scrubDirection < 0 || browserRoot.fsControlIdx === 1) ? vpx(3) : 1
                            border.color: (browserRoot.scrubDirection < 0 || browserRoot.fsControlIdx === 1) ? "#FFFFFF" : "#3B3F4A"
                            Image {
                                anchors.centerIn: parent; width: vpx(24); height: vpx(24)
                                source: "../assets/images/icons/media_rw.svg"
                                sourceSize.width: 48; sourceSize.height: 48
                                layer.enabled: true
                                layer.effect: ColorOverlay { color: "#FFFFFF" }
                            }
                            MouseArea {
                                anchors.fill: parent
                                onPressed: { browserRoot.fsControlIdx = 1; browserRoot.startCassetteScrub(-1); }
                                onReleased: browserRoot.stopCassetteScrub()
                                onCanceled: browserRoot.stopCassetteScrub()
                            }
                        }

                        // 2: Play / Pause
                        Rectangle {
                            width: vpx(82); height: vpx(54); radius: vpx(12)
                            color: browserRoot.fsControlIdx === 2 ? "#1C1E24" : "#2C2F37"
                            border.width: browserRoot.fsControlIdx === 2 ? vpx(3) : 1
                            border.color: browserRoot.fsControlIdx === 2 ? "#FFFFFF" : "#4B5563"
                            property bool isPlaying: fullscreenVideoPlayer.playbackState === MediaPlayer.PlayingState
                            Image {
                                anchors.centerIn: parent; width: vpx(24); height: vpx(24)
                                source: parent.isPlaying ? "../assets/images/icons/media_pause.svg" : "../assets/images/icons/media_play.svg"
                                sourceSize.width: 48; sourceSize.height: 48
                                layer.enabled: true
                                layer.effect: ColorOverlay { color: "#FFFFFF" }
                            }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.fsControlIdx = 2; browserRoot.toggleFullscreenPlayPause(); } }
                        }

                        // 3: Fast-Forward
                        Rectangle {
                            width: vpx(64); height: vpx(50); radius: vpx(10)
                            color: browserRoot.scrubDirection > 0 ? "#E50914" : (browserRoot.fsControlIdx === 3 ? "#1C1E24" : "#2C2F37")
                            border.width: (browserRoot.scrubDirection > 0 || browserRoot.fsControlIdx === 3) ? vpx(3) : 1
                            border.color: (browserRoot.scrubDirection > 0 || browserRoot.fsControlIdx === 3) ? "#FFFFFF" : "#3B3F4A"
                            Image {
                                anchors.centerIn: parent; width: vpx(24); height: vpx(24)
                                source: "../assets/images/icons/media_ff.svg"
                                sourceSize.width: 48; sourceSize.height: 48
                                layer.enabled: true
                                layer.effect: ColorOverlay { color: "#FFFFFF" }
                            }
                            MouseArea {
                                anchors.fill: parent
                                onPressed: { browserRoot.fsControlIdx = 3; browserRoot.startCassetteScrub(1); }
                                onReleased: browserRoot.stopCassetteScrub()
                                onCanceled: browserRoot.stopCassetteScrub()
                            }
                        }

                        // 4: Next Episode
                        Rectangle {
                            visible: episodesModel.count > 1
                            width: vpx(58); height: vpx(50); radius: vpx(10)
                            color: browserRoot.fsControlIdx === 4 ? "#1C1E24" : "#2C2F37"
                            border.width: browserRoot.fsControlIdx === 4 ? vpx(3) : 1
                            border.color: browserRoot.fsControlIdx === 4 ? "#FFFFFF" : "#3B3F4A"
                            Image {
                                anchors.centerIn: parent; width: vpx(22); height: vpx(22)
                                source: "../assets/images/icons/media_next.svg"
                                sourceSize.width: 48; sourceSize.height: 48
                                layer.enabled: true
                                layer.effect: ColorOverlay { color: (browserRoot.selectedEpisodeIdx + 1 < episodesModel.count) ? "#FFFFFF" : "#6B7280" }
                            }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.fsControlIdx = 4; browserRoot.playEpisodeOffset(1); } }
                        }

                        // 5: CC Subtitles Cycle (Off -> English -> Español -> Off)
                        Rectangle {
                            width: vpx(74); height: vpx(50); radius: vpx(10)
                            color: browserRoot.ccMode !== "off" ? "#059669" : (browserRoot.fsControlIdx === 5 ? "#1C1E24" : "#2C2F37")
                            border.width: browserRoot.fsControlIdx === 5 ? vpx(3) : 1
                            border.color: browserRoot.fsControlIdx === 5 ? "#FFFFFF" : (browserRoot.ccMode !== "off" ? "#34D399" : "#3B3F4A")
                            Text {
                                anchors.centerIn: parent
                                text: browserRoot.ccMode === "en" ? "CC EN" : (browserRoot.ccMode === "es" ? "CC ES" : "CC OFF")
                                color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(12); font.bold: true
                            }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.fsControlIdx = 5; browserRoot.cycleCcMode(); } }
                        }

                        // 6: Aspect Ratio Toggle Icon (0=16:9 Normal, 1=Stretch, 2=Top/Bottom Frosted Bars, 3=1:1)
                        Rectangle {
                            width: vpx(58); height: vpx(50); radius: vpx(10)
                            color: browserRoot.fsControlIdx === 6 ? "#1C1E24" : "#2C2F37"
                            border.width: browserRoot.fsControlIdx === 6 ? vpx(3) : 1
                            border.color: browserRoot.fsControlIdx === 6 ? "#FFFFFF" : "#3B3F4A"
                            Rectangle {
                                anchors.centerIn: parent
                                width: browserRoot.aspectMode === 3 ? vpx(18) : (browserRoot.aspectMode === 1 ? vpx(28) : vpx(24))
                                height: browserRoot.aspectMode === 3 ? vpx(18) : (browserRoot.aspectMode === 2 ? vpx(13) : (browserRoot.aspectMode === 1 ? vpx(19) : vpx(15)))
                                radius: vpx(3)
                                color: browserRoot.aspectMode === 1 ? "#55FFFFFF" : "transparent"
                                border.width: vpx(2)
                                border.color: "#FFFFFF"
                                Rectangle {
                                    visible: browserRoot.aspectMode === 2
                                    anchors { top: parent.top; left: parent.left; right: parent.right }
                                    height: vpx(3); color: "#AAFFFFFF"
                                }
                                Rectangle {
                                    visible: browserRoot.aspectMode === 2
                                    anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                                    height: vpx(3); color: "#AAFFFFFF"
                                }
                                Rectangle {
                                    visible: browserRoot.aspectMode === 0
                                    anchors.centerIn: parent
                                    width: vpx(8); height: vpx(5); radius: vpx(1)
                                    color: "#FFFFFF"
                                }
                            }
                            MouseArea { anchors.fill: parent; onClicked: { browserRoot.fsControlIdx = 6; browserRoot.cycleAspectMode(); } }
                        }
                    }
                }
            }
        }

        // Bottom-Center Subtitle Caption Box
        Rectangle {
            visible: browserRoot.fullscreenVideo && browserRoot.ccMode !== "off" && browserRoot.activeSubtitleText !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: (browserRoot.osdVisible || browserRoot.scrubDirection !== 0) ? vpx(156) : vpx(34)
            Behavior on anchors.bottomMargin { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            z: 19
            width: Math.min(parent.width * 0.78, ccCaptionText.implicitWidth + vpx(32))
            height: ccCaptionText.implicitHeight + vpx(16)
            radius: vpx(8)
            color: "#CC090A10"
            Text {
                id: ccCaptionText
                anchors.centerIn: parent
                width: Math.min(browserRoot.width * 0.72, implicitWidth)
                text: browserRoot.activeSubtitleText
                color: "#FFFFFF"
                font.family: titleFont.name
                font.pixelSize: vpx(20)
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
        }
    }

    // Resume Playback Prompt Overlay Card ("Continue where you left?")
    Rectangle {
        visible: browserRoot.resumePromptOpen
        anchors.fill: parent
        color: "#AA000000"
        z: 145

        MouseArea {
            anchors.fill: parent
            onClicked: browserRoot.resumePromptOpen = false
        }

        Rectangle {
            width: Math.min(parent.width * 0.84, vpx(460))
            height: vpx(230)
            radius: vpx(18)
            color: "#1B1E26"
            border.width: 2
            border.color: "#E50914"
            anchors.centerIn: parent

            MouseArea { anchors.fill: parent }

            Column {
                anchors { fill: parent; margins: vpx(24) }
                spacing: vpx(14)

                Text {
                    width: parent.width
                    text: tr("Continue where you left?")
                    color: "#FFFFFF"
                    font.family: titleFont.name
                    font.pixelSize: vpx(22)
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                }

                Text {
                    width: parent.width
                    text: (browserRoot.detailItem && browserRoot.detailItem.title ? browserRoot.detailItem.title : "") + "\n" + tr("Saved position: ") + browserRoot.formatMsTime(browserRoot.pendingResumeMs)
                    color: "#D1D5DB"
                    font.family: titleFont.name
                    font.pixelSize: vpx(14)
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: vpx(18)

                    Rectangle {
                        width: vpx(150); height: vpx(44); radius: vpx(10)
                        color: browserRoot.resumePromptIdx === 0 ? "#374151" : "#262B36"
                        border.width: browserRoot.resumePromptIdx === 0 ? vpx(3) : 1
                        border.color: browserRoot.resumePromptIdx === 0 ? "#FFFFFF" : "#4B5563"
                        Text { anchors.centerIn: parent; text: tr("No (Start Over)"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(14); font.bold: true }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                browserRoot.seekOnReadyMs = 0;
                                browserRoot.resumePromptOpen = false;
                                browserRoot.openFullscreenPlayback(true);
                            }
                        }
                    }

                    Rectangle {
                        width: vpx(150); height: vpx(44); radius: vpx(10)
                        color: "#E50914"
                        border.width: browserRoot.resumePromptIdx === 1 ? vpx(3) : 0
                        border.color: "#FFFFFF"
                        Text { anchors.centerIn: parent; text: tr("Yes, Continue"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(14); font.bold: true }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                browserRoot.seekOnReadyMs = browserRoot.pendingResumeMs;
                                browserRoot.resumePromptOpen = false;
                                browserRoot.openFullscreenPlayback(true);
                            }
                        }
                    }
                }
            }
        }
    }

    // Delete Custom Source Confirmation Overlay Window Card (Yes / No)
    Rectangle {
        visible: browserRoot.pendingDeleteSource !== null
        anchors.fill: parent
        color: "#AA000000"
        z: 140

        MouseArea {
            anchors.fill: parent
            onClicked: browserRoot.pendingDeleteSource = null
        }

        Rectangle {
            width: Math.min(parent.width * 0.84, vpx(460))
            height: vpx(230)
            radius: vpx(18)
            color: "#1B1E26"
            border.width: 2
            border.color: "#E50914"
            anchors.centerIn: parent

            MouseArea { anchors.fill: parent }

            Column {
                anchors { fill: parent; margins: vpx(24) }
                spacing: vpx(14)

                Text {
                    width: parent.width
                    text: tr("Delete Source?")
                    color: "#FFFFFF"
                    font.family: titleFont.name
                    font.pixelSize: vpx(22)
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                }

                Text {
                    width: parent.width
                    text: (browserRoot.pendingDeleteSource ? browserRoot.pendingDeleteSource.label : "") + "\n" + tr("This source and its items will be removed from Netflix immediately.")
                    color: "#D1D5DB"
                    font.family: titleFont.name
                    font.pixelSize: vpx(14)
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: vpx(18)

                    Rectangle {
                        width: vpx(140); height: vpx(44); radius: vpx(10)
                        color: browserRoot.deleteConfirmIdx === 0 ? "#374151" : "#262B36"
                        border.width: browserRoot.deleteConfirmIdx === 0 ? vpx(3) : 1
                        border.color: browserRoot.deleteConfirmIdx === 0 ? "#FFFFFF" : "#4B5563"
                        Text { anchors.centerIn: parent; text: tr("No"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(15); font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: browserRoot.pendingDeleteSource = null }
                    }

                    Rectangle {
                        width: vpx(140); height: vpx(44); radius: vpx(10)
                        color: "#E50914"
                        border.width: browserRoot.deleteConfirmIdx === 1 ? vpx(3) : 0
                        border.color: "#FFFFFF"
                        Text { anchors.centerIn: parent; text: tr("Yes, Delete"); color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(15); font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: browserRoot.confirmDeleteCustomSource() }
                    }
                }
            }
        }
    }

    // Fullscreen Live TV / Live Sports TV Mode with Seamless Left/Right Channel Zapping & Fast Frosted Glass Transition
    Rectangle {
        visible: browserRoot.liveTvFullscreen
        anchors.fill: parent
        color: "#090A0F"
        z: 125

        Image {
            id: liveAmbientArt
            anchors.fill: parent
            source: (browserRoot.liveEpgData && browserRoot.liveEpgData.posterUrl)
                    || (browserRoot.activeLiveChannel && (browserRoot.activeLiveChannel.epgPosterUrl || browserRoot.activeLiveChannel.backdropUrl || browserRoot.activeLiveChannel.logoUrl))
                    || ""
            fillMode: Image.PreserveAspectCrop
            smooth: true
            visible: false
        }
        FastBlur {
            anchors.fill: parent
            source: liveAmbientArt
            radius: browserRoot.aspectMode === 2 ? 16 : 10
            transparentBorder: false
        }
        Rectangle { anchors.fill: parent; color: browserRoot.aspectMode === 2 ? "#2B090A10" : "#1F090A10" }

        Item {
            id: liveTvVideoHost
            anchors.centerIn: parent
            readonly property int h16Live: Math.round(Math.min(parent.height * 0.72, parent.width * 9 / 16))
            width: browserRoot.aspectMode === 3
                   ? Math.min(parent.width, parent.height)
                   : (browserRoot.aspectMode === 2
                      ? Math.min(parent.width, Math.round(h16Live * 16 / 9))
                      : parent.width)
            height: browserRoot.aspectMode === 3
                    ? Math.min(parent.width, parent.height)
                    : (browserRoot.aspectMode === 2
                       ? h16Live
                       : parent.height)
            clip: true

            Rectangle {
                visible: browserRoot.aspectMode === 2
                anchors { top: parent.top; left: parent.left; right: parent.right }
                height: 1; color: "#33FFFFFF"; z: 5
            }
            Rectangle {
                visible: browserRoot.aspectMode === 2
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                height: 1; color: "#33FFFFFF"; z: 5
            }

            Video {
                id: liveTvPlayer
                anchors.fill: parent
                source: browserRoot.activeLiveStream
                fillMode: browserRoot.aspectMode === 1 ? VideoOutput.Stretch : VideoOutput.PreserveAspectFit
                autoPlay: true
                muted: false
                volume: 1.0
                visible: browserRoot.activeLiveStream !== ""
                onStatusChanged: {
                    if (status === MediaPlayer.Loaded || status === MediaPlayer.Buffered) {
                        browserRoot.liveChannelReady = true;
                    } else if (status === MediaPlayer.Stalled) {
                        browserRoot.recordLiveBufferStallAndMaybeStepDown();
                    }
                }
                onPlaybackStateChanged: {
                    if (playbackState === MediaPlayer.PlayingState) {
                        browserRoot.liveChannelReady = true;
                    }
                }
            }
        }

        // Fast Frosted Glass Channel Zapping Scrim (never obscures an active video once loaded)
        Rectangle {
            anchors.fill: parent
            z: 10
            color: "#660A0D14"
            opacity: browserRoot.liveZapTransition ? 0.65 : (!browserRoot.liveChannelReady ? 0.35 : 0.0)
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }

        MouseArea {
            anchors.fill: parent
            z: 12
            onClicked: browserRoot.showLiveChannelBanner()
        }

        // Channel Lower-Third Banner (Auto-Hides After 3.8s; ParadiseTV Corner Logo Always Remains Pinned Visible)
        Column {
            anchors { left: parent.left; bottom: parent.bottom; leftMargin: vpx(40); bottomMargin: vpx(32) }
            width: parent.width * 0.64
            spacing: vpx(6)
            z: 20
            opacity: (browserRoot.liveBannerVisible || !browserRoot.liveChannelReady || browserRoot.liveZapTransition) ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

            Row {
                spacing: vpx(10)
                Rectangle {
                    height: vpx(22); width: liveTypeTxt.implicitWidth + vpx(16); radius: vpx(5)
                    color: (browserRoot.activeLiveChannel && browserRoot.activeLiveChannel.isLiveSport) ? "#E50914" : "#059669"
                    Text {
                        id: liveTypeTxt; anchors.centerIn: parent
                        text: (browserRoot.activeLiveChannel && browserRoot.activeLiveChannel.isLiveSport) ? "LIVE SPORTS" : "LIVE TV"
                        color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(11); font.bold: true
                    }
                }
                Rectangle {
                    property bool favActive: browserRoot.activeLiveChannel ? browserRoot.isLiveChannelFavorite(browserRoot.activeLiveChannel.id) : false
                    height: vpx(22); width: liveFavPillTxt.implicitWidth + vpx(14); radius: vpx(5)
                    color: favActive ? "#E50914" : "#33FFFFFF"
                    Text {
                        id: liveFavPillTxt; anchors.centerIn: parent
                        text: parent.favActive ? "♥ Favorited (Y)" : "♥ Favorite (Y)"
                        color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(11); font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: browserRoot.toggleLiveChannelFavorite(browserRoot.activeLiveChannel)
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: tr("Left / Right Switch Channel  ·  B Back")
                    color: "#D1D5DB"; font.family: titleFont.name; font.pixelSize: vpx(12); font.bold: true
                }
            }

            Image {
                id: liveBannerLogo
                source: (browserRoot.activeLiveChannel && browserRoot.activeLiveChannel.logoUrl) || ""
                height: vpx(54)
                width: vpx(240)
                fillMode: Image.PreserveAspectFit
                horizontalAlignment: Image.AlignLeft
                smooth: true
                visible: source !== "" && status === Image.Ready
            }

            Text {
                width: parent.width
                visible: liveBannerLogo.status !== Image.Ready
                text: (browserRoot.activeLiveChannel && browserRoot.activeLiveChannel.title) || ""
                color: "#FFFFFF"; font.family: titleFont.name; font.pixelSize: vpx(40); font.bold: true
                elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap
            }
            Text {
                width: parent.width
                visible: (browserRoot.liveEpgData && browserRoot.liveEpgData.title && browserRoot.liveEpgData.title !== "") || false
                text: "Now Playing: " + ((browserRoot.liveEpgData && browserRoot.liveEpgData.title) || "") + ((browserRoot.liveEpgData && browserRoot.liveEpgData.timeRange) ? (" (" + browserRoot.liveEpgData.timeRange + ")") : "")
                color: "#F9FAFB"; font.family: titleFont.name; font.pixelSize: vpx(18); font.bold: true
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: (browserRoot.liveEpgData && browserRoot.liveEpgData.description && browserRoot.liveEpgData.description !== "")
                      ? browserRoot.liveEpgData.description
                      : ((browserRoot.activeLiveChannel && browserRoot.activeLiveChannel.subtitle) || "")
                color: "#E5E7EB"; font.family: titleFont.name; font.pixelSize: vpx(14); font.bold: true
                elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap
            }
        }

        Image {
            source: "../assets/images/paradise-tv-logo.png"
            height: vpx(108)
            fillMode: Image.PreserveAspectFit
            smooth: true
            z: 20
            anchors { right: parent.right; bottom: parent.bottom; rightMargin: vpx(40); bottomMargin: vpx(32) }
        }
    }
}
