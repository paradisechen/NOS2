import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import Hls from 'hls.js';
import {
  Check,
  ChevronDown,
  ChevronLeft,
  ChevronRight,
  Clock,
  Download,
  FastForward,
  Film,
  Flame,
  Heart,
  Keyboard,
  Layers,
  Maximize,
  Minimize,
  Pause,
  Play,
  Plus,
  RectangleHorizontal,
  Rewind,
  Search,
  SkipBack,
  SkipForward,
  Sparkles,
  Square,
  Star,
  Trash2,
  Tv,
  Volume2,
  VolumeX,
} from 'lucide-react';
import type {
  AdaptivePalette,
  CustomNetflixSource,
  LaMovieMediaItem,
  LiveTvChannelItem,
  SubtitleTrackItem,
} from '../types/skyline';
import type { Switch2LayoutMetrics } from '../utils/rp5Layout';
import { ESHOP_ALPHABET_LETTERS, stepAlphabetLetter } from '../utils/eshopHelpers';
import { filterAndRankMediaByQuery, cleanMediaGenres, splitMediaTitleLines } from '../utils/moviedeckParser';
import { filterAndPaginateLaMovieCatalog, formatCleanMediaTitle, LAMOVIE_FALLBACK_ITEMS } from '../utils/lamovieParser';
import { formatProviderDisplayName } from '../utils/fanpelisParser';
import { ANIME_GENRE_FILTERS, LIVE_TV_GENRES, sortLiveTvChannels } from '../utils/watchedParser';
import { cache } from '../utils/cache';
import { vibrateAppLaunch, vibrateSoftBump, vibrateSoftToggle } from '../utils/haptics';
import { BottomControllerGlyph } from './BottomControllerGlyph';
import { SwitchPdfIcon } from './SwitchPdfIcons';
import { SwitchKeyboardModal } from './SwitchKeyboardModal';
import { HlsVideoPlayer } from './HlsVideoPlayer';

interface BrowserViewProps {
  initialUrl?: string;
  palette: AdaptivePalette;
  metrics: Switch2LayoutMetrics;
  downloadsLocation?: string;
  onFullscreenPlaybackChange?: (playing: boolean) => void;
  onClose: () => void;
}

type NetflixTab =
  | 'forMe'
  | 'all'
  | 'favorites'
  | 'history'
  | 'downloads'
  | 'movies'
  | 'series'
  | 'anime'
  | 'liveTv'
  | 'estrenos'
  | 'tendencias'
  | 'categories'
  | 'search';
type DetailFocusZone =
  | 'preview'
  | 'fullscreen'
  | 'favorite'
  | 'download'
  | 'back'
  | 'seemore'
  | 'season'
  | 'episode';
type AspectMode = '16:9' | 'fill' | 'framed' | '1:1';
type AudioLangPref = 'es' | 'en';
type CcMode = 'off' | 'en' | 'es';

interface SubtitleCue {
  start: number;
  end: number;
  text: string;
}

function parseVttTimestamp(raw: string): number {
  const clean = raw.trim().replace(',', '.');
  const parts = clean.split(':');
  if (parts.length === 3) {
    return (Number(parts[0]) || 0) * 3600 + (Number(parts[1]) || 0) * 60 + (Number(parts[2]) || 0);
  }
  if (parts.length === 2) {
    return (Number(parts[0]) || 0) * 60 + (Number(parts[1]) || 0);
  }
  return Number(parts[0]) || 0;
}

function parseVttCues(vttText: string): SubtitleCue[] {
  const normalized = String(vttText || '').replace(/\r\n/g, '\n').replace(/\r/g, '\n');
  const blocks = normalized.split(/\n{2,}/);
  const cues: SubtitleCue[] = [];
  for (const blk of blocks) {
    const lines = blk.split('\n').map((l) => l.trimEnd()).filter(Boolean);
    if (lines.length === 0) continue;
    const timingIdx = lines.findIndex((l) => l.includes('-->'));
    if (timingIdx < 0) continue;
    const timingLine = lines[timingIdx];
    const [startRaw, endRawPart] = timingLine.split('-->');
    if (!startRaw || !endRawPart) continue;
    const endRaw = endRawPart.trim().split(/\s+/)[0] || '';
    const start = parseVttTimestamp(startRaw);
    const end = parseVttTimestamp(endRaw);
    const text = lines
      .slice(timingIdx + 1)
      .join('\n')
      .replace(/<[^>]+>/g, '')
      .trim();
    if (text && Number.isFinite(start) && Number.isFinite(end) && end >= start) {
      cues.push({ start, end, text });
    }
  }
  return cues;
}

const FAVORITES_STORAGE_KEY = 'skyline2_netflix_favorites_v2';
const HISTORY_STORAGE_KEY = 'skyline2_netflix_continue_v1';
const PROGRESS_STORAGE_KEY = 'skyline2_netflix_progress_v1';
const DOWNLOADS_STORAGE_KEY = 'skyline2_netflix_downloads_v1';
const CUSTOM_SOURCES_STORAGE_KEY = 'skyline2_netflix_custom_sources_v1';
const ASPECT_STORAGE_KEY = 'skyline2_netflix_aspect_v2';
const AUDIO_LANG_STORAGE_KEY = 'skyline2_netflix_audio_lang_v1';
const NAV_STORAGE_KEY = 'skyline2_netflix_nav_state_v1';
const LAST_LIVE_CHANNEL_STORAGE_KEY = 'skyline2_netflix_last_live_channel_v1';
const LIVE_RECENT_STORAGE_KEY = 'skyline2_netflix_live_recent_v1';
const LIVE_FAVORITES_STORAGE_KEY = 'skyline2_netflix_live_favorites_v1';
const HLS_QUALITY_CAP_KEY = 'skyline2_hls_max_height_v1';

function readStringArrayStorage(key: string): string[] {
  try {
    const raw = localStorage.getItem(key);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed.filter((x): x is string => typeof x === 'string') : [];
  } catch {
    return [];
  }
}

function readSavedHlsMaxHeight(): number {
  try {
    const raw = Number(localStorage.getItem(HLS_QUALITY_CAP_KEY) || '0');
    return Number.isFinite(raw) && raw >= 240 ? raw : 0;
  } catch {
    return 0;
  }
}

function saveHlsMaxHeight(height: number): void {
  try {
    if (height >= 240) {
      localStorage.setItem(HLS_QUALITY_CAP_KEY, String(height));
    }
  } catch {
    // ignore storage errors
  }
}

interface MediaPlaybackProgress {
  timeSec: number;
  durationSec?: number;
  season?: number;
  episodeId?: number;
  episodeLabel?: string;
  updatedAt: number;
}

function loadPlaybackProgressMap(): Record<string, MediaPlaybackProgress> {
  try {
    const raw = localStorage.getItem(PROGRESS_STORAGE_KEY);
    if (!raw) return {};
    const parsed = JSON.parse(raw);
    if (!parsed || typeof parsed !== 'object') return {};
    return parsed as Record<string, MediaPlaybackProgress>;
  } catch {
    return {};
  }
}

interface SavedNetflixNavState {
  activeTab: NetflixTab;
  activeGenre: string;
  activeLetter: string;
  committedQuery: string;
  page: number;
  focusedIdx: number;
  carouselPairIdx: number;
  gridCols: 4 | 3 | 2;
  focusZone: 'search' | 'tabs' | 'genres' | 'grid' | 'alphabet';
}

function loadSavedNetflixNav(): SavedNetflixNavState | null {
  try {
    const raw = sessionStorage.getItem(NAV_STORAGE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Partial<SavedNetflixNavState> & { activeTab?: string };
    if (!parsed || typeof parsed !== 'object') return null;
    const rawTab: string | undefined = parsed.activeTab;
    const safeTab: NetflixTab =
      rawTab && rawTab !== 'continue'
        ? (rawTab as NetflixTab)
        : 'forMe';
    return {
      activeTab: safeTab,
      activeGenre: typeof parsed.activeGenre === 'string' ? parsed.activeGenre : 'all',
      activeLetter: safeTab === 'favorites' ? 'All' : typeof parsed.activeLetter === 'string' ? parsed.activeLetter : 'All',
      committedQuery: typeof parsed.committedQuery === 'string' ? parsed.committedQuery : '',
      page: safeTab === 'favorites' ? 1 : Math.max(1, Number(parsed.page || 1) || 1),
      focusedIdx: safeTab === 'favorites' ? 0 : Math.max(0, Number(parsed.focusedIdx || 0) || 0),
      carouselPairIdx: safeTab === 'favorites' ? 0 : Math.max(0, Number(parsed.carouselPairIdx || 0) || 0),
      gridCols: parsed.gridCols === 3 || parsed.gridCols === 2 ? parsed.gridCols : 4,
      focusZone:
        parsed.focusZone === 'search' || parsed.focusZone === 'tabs' || parsed.focusZone === 'genres' || parsed.focusZone === 'alphabet'
          ? parsed.focusZone
          : 'grid',
    };
  } catch {
    return null;
  }
}

function loadCustomSources(): CustomNetflixSource[] {
  try {
    const raw = localStorage.getItem(CUSTOM_SOURCES_STORAGE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    return parsed.filter(
      (s) => s && typeof s.id === 'string' && typeof s.url === 'string' && Array.isArray(s.items)
    ) as CustomNetflixSource[];
  } catch {
    return [];
  }
}

interface DownloadedMediaItem extends LaMovieMediaItem {
  downloadedAt: string;
  savedPath: string;
  sizeLabel: string;
  streamUrl?: string;
}

const GENRE_FILTERS = [
  { id: 'all', label: 'Todo' },
  { id: 'acción', label: 'Acción' },
  { id: 'aventura', label: 'Aventura' },
  { id: 'animación', label: 'Animación' },
  { id: 'comedia', label: 'Comedia' },
  { id: 'drama', label: 'Drama' },
  { id: 'terror', label: 'Terror' },
  { id: 'ciencia ficción', label: 'Sci-Fi' },
  { id: 'fantasía', label: 'Fantasía' },
  { id: 'romance', label: 'Romance' },
  { id: 'suspenso', label: 'Suspense' },
  { id: 'crimen', label: 'Crimen' },
  { id: 'documental', label: 'Documental' },
];

const NETFLIX_TABS: { id: NetflixTab; label: string; iconOnly?: boolean }[] = [
  { id: 'forMe', label: 'For Me', iconOnly: true },
  { id: 'all', label: 'All', iconOnly: true },
  { id: 'movies', label: 'Movies' },
  { id: 'series', label: 'Series' },
  { id: 'anime', label: 'Anime' },
  { id: 'liveTv', label: 'Live TV' },
  { id: 'estrenos', label: 'Estrenos' },
  { id: 'tendencias', label: 'Tendencias' },
  { id: 'categories', label: 'Categorías' },
  { id: 'favorites', label: 'Favorites' },
  { id: 'history', label: 'History' },
  { id: 'downloads', label: 'Downloads' },
];

interface EpisodeItem {
  _id: number;
  title: string;
  overview?: string;
}

interface EmbedSource {
  url: string;
  server?: string;
  quality?: string;
  language?: string;
}

function formatPlayerTime(secs: number): string {
  if (!Number.isFinite(secs) || secs < 0) return '0:00';
  const h = Math.floor(secs / 3600);
  const m = Math.floor((secs % 3600) / 60);
  const s = Math.floor(secs % 60);
  if (h > 0) return `${h}:${m.toString().padStart(2, '0')}:${s.toString().padStart(2, '0')}`;
  return `${m}:${s.toString().padStart(2, '0')}`;
}

function loadSavedMediaList(key: string): LaMovieMediaItem[] {
  try {
    const raw = localStorage.getItem(key);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    return parsed.filter((x) => x && typeof x.id === 'string' && typeof x.title === 'string');
  } catch {
    return [];
  }
}

function loadDownloadsList(): DownloadedMediaItem[] {
  try {
    const raw = localStorage.getItem(DOWNLOADS_STORAGE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    return parsed.filter((x) => x && typeof x.id === 'string' && typeof x.title === 'string');
  } catch {
    return [];
  }
}

export function BrowserView({
  palette,
  metrics,
  downloadsLocation = '/storage/emulated/0/Download/ParadiseTV',
  onFullscreenPlaybackChange,
  onClose,
}: BrowserViewProps) {
  const initialNav = useMemo(() => loadSavedNetflixNav(), []);
  const [activeTab, setActiveTab] = useState<NetflixTab>(() => initialNav?.activeTab ?? 'forMe');
  const [activeGenre, setActiveGenre] = useState<string>(() => initialNav?.activeGenre ?? 'all');
  const [activeLetter, setActiveLetter] = useState<string>(() => initialNav?.activeLetter ?? 'All');
  const [searchDraft, setSearchDraft] = useState<string>(() => initialNav?.committedQuery ?? '');
  const [committedQuery, setCommittedQuery] = useState<string>(() => initialNav?.committedQuery ?? '');
  const [searchKeyboardOpen, setSearchKeyboardOpen] = useState<boolean>(false);
  const [items, setItems] = useState<LaMovieMediaItem[]>(LAMOVIE_FALLBACK_ITEMS);
  const [loading, setLoading] = useState<boolean>(true);
  const [page, setPage] = useState<number>(() => initialNav?.page ?? 1);
  const [totalPages, setTotalPages] = useState<number>(1);
  const [totalCount, setTotalCount] = useState<number>(LAMOVIE_FALLBACK_ITEMS.length);
  const [hasMore, setHasMore] = useState<boolean>(true);
  const [focusZone, setFocusZone] = useState<'search' | 'tabs' | 'genres' | 'grid' | 'alphabet'>(() => initialNav?.focusZone ?? 'grid');
  const [focusedIdx, setFocusedIdx] = useState<number>(() => initialNav?.focusedIdx ?? 0);
  const [gridCols, setGridCols] = useState<4 | 3 | 2>(() => initialNav?.gridCols ?? 4);
  const pageSize = gridCols === 4 ? 16 : gridCols === 3 ? 9 : 2;
  const [carouselPairIdx, setCarouselPairIdx] = useState<number>(() => initialNav?.carouselPairIdx ?? 0);

  const [favorites, setFavorites] = useState<LaMovieMediaItem[]>(() =>
    loadSavedMediaList(FAVORITES_STORAGE_KEY)
  );
  const [recentHistory, setRecentHistory] = useState<LaMovieMediaItem[]>(() =>
    loadSavedMediaList(HISTORY_STORAGE_KEY)
  );
  const [progressMap, setProgressMap] = useState<Record<string, MediaPlaybackProgress>>(() =>
    loadPlaybackProgressMap()
  );
  const [downloads, setDownloads] = useState<DownloadedMediaItem[]>(() => loadDownloadsList());
  const [customSources, setCustomSources] = useState<CustomNetflixSource[]>(() => loadCustomSources());
  const [customSourceKeyboardOpen, setCustomSourceKeyboardOpen] = useState<boolean>(false);
  const [customSourceParsing, setCustomSourceParsing] = useState<boolean>(false);
  const [customSourceNotice, setCustomSourceNotice] = useState<string | null>(null);
  const [deleteSourceConfirm, setDeleteSourceConfirm] = useState<{
    source: CustomNetflixSource;
    choice: 'yes' | 'no';
  } | null>(null);
  const [selectedItem, setSelectedItem] = useState<LaMovieMediaItem | null>(null);
  const [detailLogoUrl, setDetailLogoUrl] = useState<string>('');
  const [activeAnimeGenre, setActiveAnimeGenre] = useState<string>('all');
  const [activeLiveGenre, setActiveLiveGenre] = useState<string>('all');
  const [liveChannelsAll, setLiveChannelsAll] = useState<LiveTvChannelItem[]>([]);
  const [liveChannelsLoading, setLiveChannelsLoading] = useState<boolean>(false);
  const liveFetchAttemptedRef = useRef<boolean>(false);
  const [recentLiveIds, setRecentLiveIds] = useState<string[]>(() =>
    readStringArrayStorage(LIVE_RECENT_STORAGE_KEY)
  );
  const [liveFavoriteIds, setLiveFavoriteIds] = useState<string[]>(() =>
    readStringArrayStorage(LIVE_FAVORITES_STORAGE_KEY)
  );
  const [liveEpgMap, setLiveEpgMap] = useState<
    Record<string, { programTitle: string; programDescription: string; timeRange: string; posterUrl: string }>
  >({});
  const [brokenLiveLogoIds, setBrokenLiveLogoIds] = useState<Record<string, boolean>>({});
  const [liveTvNeedsAuth, setLiveTvNeedsAuth] = useState<boolean>(false);
  const [watchedAuthEmail, setWatchedAuthEmail] = useState<string>('');
  const [watchedAuthPassword, setWatchedAuthPassword] = useState<string>('');
  const [watchedAuthBusy, setWatchedAuthBusy] = useState<boolean>(false);
  const [watchedAuthError, setWatchedAuthError] = useState<string | null>(null);
  const [liveTvFullscreenOpen, setLiveTvFullscreenOpen] = useState<boolean>(false);
  const [activeLiveChannel, setActiveLiveChannel] = useState<LiveTvChannelItem | null>(null);
  const [liveChannelReady, setLiveChannelReady] = useState<boolean>(false);
  const [liveZapTransition, setLiveZapTransition] = useState<boolean>(false);
  const [liveBannerVisible, setLiveBannerVisible] = useState<boolean>(true);
  const [previewStream, setPreviewStream] = useState<{
    url: string;
    kind: 'hls' | 'mp4' | 'youtube';
    youtubeId?: string;
  } | null>(null);
  const [previewVideoReady, setPreviewVideoReady] = useState<boolean>(false);
  const [previewMuted, setPreviewMuted] = useState<boolean>(false);
  const [previewPlaying, setPreviewPlaying] = useState<boolean>(true);
  const [descExpanded, setDescExpanded] = useState<boolean>(false);
  const [seriesSelectionConfirmed, setSeriesSelectionConfirmed] = useState<boolean>(true);
  const [resumePromptState, setResumePromptState] = useState<{
    item: LaMovieMediaItem;
    timeSec: number;
    season?: number;
    episodeId?: number;
    episodeLabel?: string;
    choice: 'yes' | 'no';
  } | null>(null);
  const [playEmbedUrl, setPlayEmbedUrl] = useState<string>('');
  const [seasons, setSeasons] = useState<number[]>([1]);
  const [currentSeason, setCurrentSeason] = useState<number>(1);
  const [episodes, setEpisodes] = useState<EpisodeItem[]>([]);
  const [activeEpisodeId, setActiveEpisodeId] = useState<number | null>(null);
  const [embeds, setEmbeds] = useState<EmbedSource[]>([]);
  const [selectedEmbedIdx, setSelectedEmbedIdx] = useState<number>(0);
  const [audioLang, setAudioLang] = useState<AudioLangPref>(() => {
    try {
      const saved = localStorage.getItem(AUDIO_LANG_STORAGE_KEY);
      if (saved === 'en' || saved === 'es') return saved;
    } catch {
      // ignore storage errors
    }
    return 'es';
  });
  const [ccMode, setCcMode] = useState<CcMode>('off');
  const [subtitles, setSubtitles] = useState<SubtitleTrackItem[]>([]);
  const [subtitleCues, setSubtitleCues] = useState<SubtitleCue[]>([]);
  const [detailLoading, setDetailLoading] = useState<boolean>(false);
  const [detailFocusZone, setDetailFocusZone] = useState<DetailFocusZone>('fullscreen');
  const [fullscreenPlayerOpen, setFullscreenPlayerOpen] = useState<boolean>(false);
  const [fsPlaying, setFsPlaying] = useState<boolean>(true);
  const [fsCurrentTime, setFsCurrentTime] = useState<number>(0);
  const [fsDuration, setFsDuration] = useState<number>(0);
  const [fsAspectMode, setFsAspectMode] = useState<AspectMode>(() => {
    try {
      const saved = localStorage.getItem(ASPECT_STORAGE_KEY);
      if (saved === '16:9' || saved === 'fill' || saved === 'framed' || saved === '1:1') return saved;
    } catch {
      // ignore storage errors
    }
    return '16:9';
  });
  const [fsControlsVisible, setFsControlsVisible] = useState<boolean>(false);
  const [fsFocusedControl, setFsFocusedControl] = useState<'prevEp' | 'rw' | 'playPause' | 'ff' | 'nextEp' | 'cc' | 'aspect'>('playPause');
  const [fsVideoReady, setFsVideoReady] = useState<boolean>(false);
  const [fsBackdropStage, setFsBackdropStage] = useState<'clear' | 'frosted' | 'playing'>('clear');
  const [fsTitleOverlayVisible, setFsTitleOverlayVisible] = useState<boolean>(false);
  const [fsLogoOverlayVisible, setFsLogoOverlayVisible] = useState<boolean>(false);
  const [fsOverlayFrostedIn, setFsOverlayFrostedIn] = useState<boolean>(false);
  const [frostedTransition, setFrostedTransition] = useState<boolean>(false);
  const [resolvedStream, setResolvedStream] = useState<{
    loading: boolean;
    kind: 'hls' | 'mp4' | 'iframe';
    url: string;
    fallbackEmbedUrl: string;
  } | null>(null);
  const [seasonMenuOpen, setSeasonMenuOpen] = useState<boolean>(false);
  const [seasonOptionIdx, setSeasonOptionIdx] = useState<number>(0);
  const [episodeMenuOpen, setEpisodeMenuOpen] = useState<boolean>(false);
  const [episodeOptionIdx, setEpisodeOptionIdx] = useState<number>(0);
  const [scrubDirection, setScrubDirection] = useState<-1 | 0 | 1>(0);

  const searchInputRef = useRef<HTMLInputElement>(null);
  const hlsVideoRef = useRef<HTMLVideoElement | null>(null);
  const hlsInstanceRef = useRef<Hls | null>(null);
  const liveVideoRef = useRef<HTMLVideoElement | null>(null);
  const liveBannerTimerRef = useRef<number | null>(null);
  const liveZapTimerRef = useRef<number | null>(null);
  const previewYtIframeRef = useRef<HTMLIFrameElement | null>(null);
  const fsIframeRef = useRef<HTMLIFrameElement | null>(null);
  const fsOsdTimerRef = useRef<number | null>(null);
  const fsTitleTimerRef = useRef<number | null>(null);
  const fsLogoTimerRef = useRef<number | null>(null);
  const frostedTimerRef = useRef<number | null>(null);
  const scrubTimerRef = useRef<number | null>(null);
  const previewVolumeTimerRef = useRef<number | null>(null);
  const lastProgressSaveMsRef = useRef<number>(0);
  const pendingSeekTimeRef = useRef<number | null>(null);
  const reqIdRef = useRef(0);
  const detailReqIdRef = useRef(0);
  const pendingFocusIdxRef = useRef<number | null>(null);
  const navMemoryRef = useRef<
    Record<string, { page: number; letter: string; focusedIdx: number; carouselPairIdx: number }>
  >({});

  const failedEmbedUrlsRef = useRef<Set<string>>(new Set());

  useEffect(() => {
    onFullscreenPlaybackChange?.(fullscreenPlayerOpen || liveTvFullscreenOpen);
    return () => {
      onFullscreenPlaybackChange?.(false);
    };
  }, [fullscreenPlayerOpen, liveTvFullscreenOpen, onFullscreenPlaybackChange]);

  const switchSectionWithMemory = useCallback(
    (nextTab: NetflixTab, nextGenre = activeGenre, nextFocus: 'tabs' | 'genres' | 'grid' = 'grid') => {
      vibrateSoftToggle();
      const curKey = `${activeTab}::${activeTab === 'categories' ? activeGenre : ''}`;
      navMemoryRef.current[curKey] = {
        page,
        letter: activeLetter,
        focusedIdx,
        carouselPairIdx,
      };
      const targetKey = `${nextTab}::${nextTab === 'categories' ? nextGenre : ''}`;
      const restored = nextTab === 'favorites' ? undefined : navMemoryRef.current[targetKey];
      setActiveTab(nextTab);
      if (nextTab === 'categories') setActiveGenre(nextGenre);
      if (nextTab === 'favorites') {
        // Favorites always begins on Page 1
        setPage(1);
        setActiveLetter('All');
        pendingFocusIdxRef.current = 0;
        setFocusedIdx(0);
        setCarouselPairIdx(0);
      } else if (restored) {
        setPage(restored.page);
        setActiveLetter(restored.letter);
        pendingFocusIdxRef.current = restored.focusedIdx;
        setFocusedIdx(restored.focusedIdx);
        setCarouselPairIdx(restored.carouselPairIdx);
      } else {
        setPage(1);
        setActiveLetter('All');
        pendingFocusIdxRef.current = 0;
        setFocusedIdx(0);
        setCarouselPairIdx(0);
      }
      setSelectedItem(null);
      setFullscreenPlayerOpen(false);
      setFocusZone(nextFocus);
    },
    [activeGenre, activeLetter, activeTab, carouselPairIdx, focusedIdx, page]
  );

  useEffect(() => {
    try {
      sessionStorage.setItem(
        NAV_STORAGE_KEY,
        JSON.stringify({
          activeTab,
          activeGenre,
          activeLetter,
          committedQuery,
          page,
          focusedIdx,
          carouselPairIdx,
          gridCols,
          focusZone,
        } satisfies SavedNetflixNavState)
      );
    } catch {
      // ignore storage errors
    }
  }, [activeGenre, activeLetter, activeTab, carouselPairIdx, committedQuery, focusZone, focusedIdx, gridCols, page]);

  useEffect(() => {
    try {
      localStorage.setItem(ASPECT_STORAGE_KEY, fsAspectMode);
    } catch {
      // ignore storage errors
    }
  }, [fsAspectMode]);

  useEffect(() => {
    return () => {
      if (fsOsdTimerRef.current) window.clearTimeout(fsOsdTimerRef.current);
      if (fsTitleTimerRef.current) window.clearTimeout(fsTitleTimerRef.current);
      if (fsLogoTimerRef.current) window.clearTimeout(fsLogoTimerRef.current);
      if (frostedTimerRef.current) window.clearTimeout(frostedTimerRef.current);
      if (liveBannerTimerRef.current) window.clearTimeout(liveBannerTimerRef.current);
      if (liveZapTimerRef.current) window.clearTimeout(liveZapTimerRef.current);
      if (previewVolumeTimerRef.current) window.clearInterval(previewVolumeTimerRef.current);
    };
  }, []);

  const showFsOverlayImmediate = useCallback(() => {
    setFsTitleOverlayVisible(true);
    setFsLogoOverlayVisible(true);
    setFsOverlayFrostedIn(false);
    requestAnimationFrame(() => {
      requestAnimationFrame(() => {
        setFsOverlayFrostedIn(true);
      });
    });
    if (fsTitleTimerRef.current) window.clearTimeout(fsTitleTimerRef.current);
    if (fsLogoTimerRef.current) window.clearTimeout(fsLogoTimerRef.current);
  }, []);

  const triggerFsTitleOverlay = useCallback(() => {
    setFsTitleOverlayVisible(true);
    setFsLogoOverlayVisible(true);
    setFsOverlayFrostedIn(true);
    if (fsTitleTimerRef.current) window.clearTimeout(fsTitleTimerRef.current);
    if (fsLogoTimerRef.current) window.clearTimeout(fsLogoTimerRef.current);
    fsTitleTimerRef.current = window.setTimeout(() => {
      setFsTitleOverlayVisible(false);
    }, 5500);
    // ParadiseTV watermark logo remains visible in corner throughout playback
  }, []);

  // Re-reveal title/series/year + ParadiseTV logo every 15 minutes during playback so it feels live
  useEffect(() => {
    if (!fullscreenPlayerOpen || !fsPlaying) return;
    const liveInterval = window.setInterval(() => {
      triggerFsTitleOverlay();
    }, 15 * 60 * 1000);
    return () => window.clearInterval(liveInterval);
  }, [fullscreenPlayerOpen, fsPlaying, triggerFsTitleOverlay]);

  const beginClearToFrostedBackdrop = useCallback(() => {
    setFsVideoReady(false);
    setFsBackdropStage('clear');
    requestAnimationFrame(() => {
      requestAnimationFrame(() => {
        setFsBackdropStage((cur) => (cur === 'playing' ? 'playing' : 'frosted'));
      });
    });
  }, []);

  const triggerFrostedTransition = useCallback((durationMs = 700) => {
    setFrostedTransition(true);
    if (frostedTimerRef.current) window.clearTimeout(frostedTimerRef.current);
    frostedTimerRef.current = window.setTimeout(() => {
      setFrostedTransition(false);
    }, durationMs);
  }, []);

  const cycleGridZoom = useCallback(() => {
    vibrateSoftToggle();
    setGridCols((prev) => (prev === 4 ? 3 : prev === 3 ? 2 : 4));
    setCarouselPairIdx(0);
    setPage(1);
    setFocusedIdx(0);
  }, []);

  const cycleAspectMode = useCallback(() => {
    vibrateSoftToggle();
    setFsAspectMode((prev) =>
      prev === '16:9' ? 'fill' : prev === 'fill' ? 'framed' : prev === 'framed' ? '1:1' : '16:9'
    );
  }, []);

  const cycleCcMode = useCallback(() => {
    vibrateSoftToggle();
    setCcMode((prev) => (prev === 'off' ? 'en' : prev === 'en' ? 'es' : 'off'));
  }, []);

  const selectAudioLanguage = useCallback(
    (lang: AudioLangPref) => {
      vibrateSoftToggle();
      setAudioLang(lang);
      try {
        localStorage.setItem(AUDIO_LANG_STORAGE_KEY, lang);
      } catch {
        // ignore storage errors
      }
      const hls = hlsInstanceRef.current;
      if (hls && Array.isArray(hls.audioTracks) && hls.audioTracks.length > 1) {
        const idx = hls.audioTracks.findIndex((tr) => {
          const l = `${tr.lang || ''} ${tr.name || ''}`.toLowerCase();
          return lang === 'es' ? /\b(es|spa|lat|cast)/i.test(l) : /\b(en|eng|orig)/i.test(l);
        });
        if (idx >= 0) hls.audioTrack = idx;
      }
      if (embeds.length > 1) {
        const matchIdx = embeds.findIndex((e) => {
          const meta = `${e.language || ''} ${e.server || ''}`.toLowerCase();
          return lang === 'es'
            ? /es|lat|spa|cast|lamovie|fanpelis/i.test(meta)
            : /en|eng|sub|flicx|levidia|watched/i.test(meta);
        });
        if (matchIdx >= 0 && embeds[matchIdx]?.url && embeds[matchIdx].url !== playEmbedUrl) {
          setSelectedEmbedIdx(matchIdx);
          setPlayEmbedUrl(embeds[matchIdx].url);
          if (fullscreenPlayerOpen) {
            setFsVideoReady(false);
          }
        }
      }
    },
    [embeds, fullscreenPlayerOpen, playEmbedUrl]
  );

  const bumpFsOsd = useCallback(() => {
    setFsControlsVisible(true);
    if (fsOsdTimerRef.current) window.clearTimeout(fsOsdTimerRef.current);
    fsOsdTimerRef.current = window.setTimeout(() => {
      setFsControlsVisible(false);
    }, 3000);
  }, []);

  const fetchCatalog = useCallback(
    async (tab: NetflixTab, genre: string, letter: string, q: string, pageNum: number, curPageSize: number) => {
      const reqId = ++reqIdRef.current;
      if (tab === 'favorites') {
        const pagedFavs = filterAndPaginateLaMovieCatalog(favorites, {
          letter,
          q,
          page: pageNum,
          pageSize: curPageSize,
        });
        setItems(pagedFavs.items);
        setTotalPages(pagedFavs.totalPages);
        setTotalCount(pagedFavs.totalCount);
        setHasMore(pagedFavs.page < pagedFavs.totalPages);
        setLoading(false);
        setFocusedIdx((cur) => Math.min(cur, Math.max(0, pagedFavs.items.length - 1)));
        return;
      }

      if (tab === 'history') {
        const pagedHist = filterAndPaginateLaMovieCatalog(recentHistory, {
          letter,
          q,
          page: pageNum,
          pageSize: curPageSize,
        });
        setItems(pagedHist.items);
        setTotalPages(pagedHist.totalPages);
        setTotalCount(pagedHist.totalCount);
        setHasMore(pagedHist.page < pagedHist.totalPages);
        setLoading(false);
        setFocusedIdx((cur) => Math.min(cur, Math.max(0, pagedHist.items.length - 1)));
        return;
      }

      if (tab === 'downloads') {
        const pagedDl = filterAndPaginateLaMovieCatalog(downloads, {
          letter,
          q,
          page: pageNum,
          pageSize: curPageSize,
        });
        setItems(pagedDl.items);
        setTotalPages(pagedDl.totalPages);
        setTotalCount(pagedDl.totalCount);
        setHasMore(pagedDl.page < pagedDl.totalPages);
        setLoading(false);
        setFocusedIdx((cur) => Math.min(cur, Math.max(0, pagedDl.items.length - 1)));
        return;
      }

      if (tab === 'liveTv') {
        setLoading(false);
        setFocusedIdx(0);
        return;
      }

      if (tab === 'anime') {
        const animeGenre = genre && genre !== 'all' ? genre : activeAnimeGenre;
        const aniCacheKey = `netflix_anime_v2_${animeGenre}_${letter}_${q.toLowerCase()}_p${pageNum}_ps${curPageSize}`;
        const cachedAnime = cache.get<{
          items: LaMovieMediaItem[];
          totalPages: number;
          totalCount: number;
          hasMore: boolean;
        }>(aniCacheKey);
        if (cachedAnime && cachedAnime.items.length > 0) {
          setItems(cachedAnime.items);
          setTotalPages(cachedAnime.totalPages);
          setTotalCount(cachedAnime.totalCount);
          setHasMore(cachedAnime.hasMore);
          setLoading(false);
          setFocusedIdx((cur) => Math.min(cur, Math.max(0, cachedAnime.items.length - 1)));
          return;
        }
        setLoading(true);
        try {
          const spA = new URLSearchParams();
          spA.set('page', String(pageNum));
          spA.set('limit', String(curPageSize));
          if (animeGenre && animeGenre !== 'all') spA.set('genre', animeGenre);
          if (q.trim()) spA.set('q', q.trim());
          const aJson = await fetch(`/api/watched/anime?${spA.toString()}`).then((r) => r.json());
          if (reqId !== reqIdRef.current) return;
          let aniItems = Array.isArray(aJson.items) ? (aJson.items as LaMovieMediaItem[]) : [];
          if (letter && letter !== 'All') {
            aniItems = filterAndPaginateLaMovieCatalog(aniItems, { letter, page: 1, pageSize: curPageSize }).items;
          }
          const tpA = Math.max(1, Number(aJson.totalPages || 1));
          const tcA = Number(aJson.totalCount ?? aniItems.length);
          const hmA = Boolean(aJson.hasMore);
          if (aniItems.length > 0) {
            cache.set(aniCacheKey, { items: aniItems, totalPages: tpA, totalCount: tcA, hasMore: hmA }, 10 * 60 * 1000);
          }
          setItems(aniItems);
          setTotalPages(tpA);
          setTotalCount(tcA);
          setHasMore(hmA);
        } catch {
          if (reqId === reqIdRef.current) setItems([]);
        } finally {
          if (reqId === reqIdRef.current) setLoading(false);
        }
        return;
      }

      const customItemsAll = customSources.flatMap((src) => src.items || []);
      const customSig = customSources.map((s) => s.id).join(',');
      const catCacheKey = `netflix_cat_v2_${tab}_${genre}_${letter}_${q.toLowerCase()}_p${pageNum}_ps${curPageSize}_cs${customSig}`;
      const cachedPage = cache.get<{
        items: LaMovieMediaItem[];
        totalPages: number;
        totalCount: number;
        hasMore: boolean;
      }>(catCacheKey);
      if (cachedPage && cachedPage.items.length > 0) {
        setItems(cachedPage.items);
        setTotalPages(cachedPage.totalPages);
        setTotalCount(cachedPage.totalCount);
        setHasMore(cachedPage.hasMore);
        setLoading(false);
        setFocusedIdx((cur) => Math.min(cur, Math.max(0, cachedPage.items.length - 1)));
        return;
      }

      setLoading(true);
      try {
        if (tab === 'search' && q.trim()) {
          const lmRes = await fetch(
            `/api/lamovie/catalog?section=search&q=${encodeURIComponent(q.trim())}&limit=${curPageSize}&page=${pageNum}`
          )
            .then((r) => r.json())
            .catch(() => ({ items: [] }));
          if (reqId !== reqIdRef.current) return;
          const lmItems = Array.isArray(lmRes.items) ? (lmRes.items as LaMovieMediaItem[]) : [];
          const customMatched = pageNum === 1 ? filterAndRankMediaByQuery(customItemsAll, q.trim()) : [];
          const merged = [...customMatched, ...lmItems];
          const ranked = filterAndRankMediaByQuery(merged, q.trim());
          setItems(ranked.length > 0 ? ranked : merged);
          setTotalPages(Math.max(1, Number(lmRes.totalPages || 1)));
          setTotalCount(Number(lmRes.totalCount ?? lmItems.length) + customMatched.length);
          setHasMore(Boolean(lmRes.hasMore));
        } else {
          // Combined LaMovie + Fanpelis + MovieDeck + Watched.cx + Custom catalog
          const lmSection = tab === 'categories' || tab === 'forMe' || tab === 'all' ? 'all' : tab;
          const spLm = new URLSearchParams();
          spLm.set('section', lmSection);
          spLm.set('page', String(pageNum));
          spLm.set('limit', String(curPageSize));
          spLm.set('letter', letter);
          if (genre && genre !== 'all') spLm.set('genre', genre);

          const lmJson = await fetch(`/api/lamovie/catalog?${spLm.toString()}`)
            .then((r) => r.json())
            .catch(() => ({ items: [], totalPages: 1, totalCount: 0, hasMore: false }));
          if (reqId !== reqIdRef.current) return;

          let nextItems = Array.isArray(lmJson.items) ? (lmJson.items as LaMovieMediaItem[]) : [];
          if (pageNum === 1 && customItemsAll.length > 0 && (tab === 'all' || tab === 'forMe' || tab === 'movies' || tab === 'series')) {
            const tabScopedCustom =
              tab === 'movies'
                ? customItemsAll.filter((it) => it.mediaType === 'movies')
                : tab === 'series'
                  ? customItemsAll.filter((it) => it.mediaType === 'tvshows')
                  : customItemsAll;
            const filteredCustom = filterAndPaginateLaMovieCatalog(tabScopedCustom, {
              letter,
              genre,
              page: 1,
              pageSize: curPageSize,
            }).items;
            if (filteredCustom.length > 0) {
              const seenIds = new Set(filteredCustom.map((x) => x.id));
              nextItems = [...filteredCustom, ...nextItems.filter((x) => !seenIds.has(x.id))].slice(0, curPageSize);
            }
          }
          if (tab === 'forMe' && (favorites.length > 0 || recentHistory.length > 0) && nextItems.length > 1) {
            const prefWeights = new Map<string, number>();
            for (const sItem of [...favorites, ...recentHistory]) {
              for (const g of sItem.genres || []) {
                const gk = String(g || '').trim().toLowerCase();
                if (gk.length >= 3 && gk !== 'películas' && gk !== 'series') {
                  prefWeights.set(gk, (prefWeights.get(gk) || 0) + 1);
                }
              }
            }
            if (prefWeights.size > 0) {
              nextItems = [...nextItems]
                .map((it, idx) => {
                  let score = 0;
                  for (const g of it.genres || []) {
                    const gk = String(g || '').trim().toLowerCase();
                    if (prefWeights.has(gk)) score += prefWeights.get(gk) || 0;
                  }
                  return { it, score, idx };
                })
                .sort((a, b) => (b.score !== a.score ? b.score - a.score : a.idx - b.idx))
                .map((x) => x.it);
            }
          }
          const tp = Math.max(1, Number(lmJson.totalPages || 1));
          const tc = Number(lmJson.totalCount ?? nextItems.length);
          const hm = Boolean(lmJson.hasMore);

          if (nextItems.length > 0 && tab !== 'forMe') {
            cache.set(catCacheKey, { items: nextItems, totalPages: tp, totalCount: tc || nextItems.length, hasMore: hm }, 10 * 60 * 1000);
          }
          setItems(nextItems);
          setTotalPages(tp);
          setTotalCount(tc || nextItems.length);
          setHasMore(hm);
        }
      } catch {
        if (reqId === reqIdRef.current) {
          const fb = filterAndPaginateLaMovieCatalog([...customItemsAll, ...LAMOVIE_FALLBACK_ITEMS], {
            letter,
            genre,
            page: pageNum,
            pageSize: curPageSize,
          });
          setItems(fb.items);
          setTotalPages(fb.totalPages);
          setTotalCount(fb.totalCount);
          setHasMore(false);
        }
      } finally {
        if (reqId === reqIdRef.current) {
          setLoading(false);
          setItems((curItems) => {
            const desired = pendingFocusIdxRef.current;
            pendingFocusIdxRef.current = null;
            if (desired !== null && curItems.length > 0) {
              setFocusedIdx(Math.min(curItems.length - 1, Math.max(0, desired)));
            } else {
              setFocusedIdx((curIdx) => Math.min(curIdx, Math.max(0, curItems.length - 1)));
            }
            setCarouselPairIdx((curPair) =>
              curItems.length > 0 ? Math.min(curPair, Math.max(0, curItems.length - 1)) : 0
            );
            return curItems;
          });
        }
      }
    },
    [activeAnimeGenre, customSources, downloads, favorites, recentHistory]
  );

  useEffect(() => {
    fetchCatalog(activeTab, activeGenre, activeLetter, committedQuery, page, pageSize);
  }, [activeTab, activeAnimeGenre, activeGenre, activeLetter, committedQuery, page, pageSize, fetchCatalog]);

  const fetchLiveChannels = useCallback(async (forceRefresh = false): Promise<LiveTvChannelItem[]> => {
    liveFetchAttemptedRef.current = true;
    setLiveChannelsLoading(true);
    try {
      const res = await fetch(`/api/watched/live${forceRefresh ? '?refresh=1' : ''}`);
      const json = (await res.json()) as {
        items?: LiveTvChannelItem[];
        needsAuth?: boolean;
      };
      const chs = Array.isArray(json.items) ? json.items : [];
      setLiveChannelsAll(chs);
      setLiveTvNeedsAuth(Boolean(json.needsAuth));
      return chs;
    } catch {
      return [];
    } finally {
      setLiveChannelsLoading(false);
    }
  }, []);

  useEffect(() => {
    if (activeTab !== 'liveTv') {
      liveFetchAttemptedRef.current = false;
      return;
    }
    if (liveChannelsAll.length === 0 && !liveFetchAttemptedRef.current) {
      void fetchLiveChannels(false);
    }
  }, [activeTab, fetchLiveChannels, liveChannelsAll.length]);

  const liveFavSet = useMemo(() => new Set(liveFavoriteIds), [liveFavoriteIds]);

  const toggleLiveFavorite = useCallback((ch: LiveTvChannelItem) => {
    vibrateSoftToggle();
    setLiveFavoriteIds((prev) => {
      const exists = prev.includes(ch.id);
      const next = exists ? prev.filter((id) => id !== ch.id) : [ch.id, ...prev];
      try {
        localStorage.setItem(LIVE_FAVORITES_STORAGE_KEY, JSON.stringify(next));
      } catch {
        // ignore storage errors
      }
      return next;
    });
  }, []);

  const filteredLiveChannels = useMemo(() => {
    let list = liveChannelsAll;
    if (activeLiveGenre && activeLiveGenre !== 'all') {
      const gl = activeLiveGenre.toLowerCase();
      if (gl === 'favorites') {
        list = list.filter((c) => liveFavSet.has(c.id));
      } else {
        list = list.filter((c) => c.genre.toLowerCase() === gl);
      }
    }
    if (activeLetter && activeLetter !== 'All') {
      list = list.filter((c) => {
        const ch = (c.title || '').trim().charAt(0).toUpperCase();
        if (activeLetter === '#') return !/^[A-Z]$/.test(ch);
        return ch === activeLetter;
      });
    }
    return sortLiveTvChannels(list, recentLiveIds);
  }, [activeLetter, activeLiveGenre, liveChannelsAll, liveFavSet, recentLiveIds]);

  const liveTotalPages = useMemo(
    () => Math.max(1, Math.ceil(filteredLiveChannels.length / pageSize)),
    [filteredLiveChannels.length, pageSize]
  );

  const pagedLiveChannels = useMemo(
    () => filteredLiveChannels.slice((page - 1) * pageSize, page * pageSize),
    [filteredLiveChannels, page, pageSize]
  );

  const showLiveChannelBanner = useCallback(() => {
    setLiveBannerVisible(true);
    if (liveBannerTimerRef.current) window.clearTimeout(liveBannerTimerRef.current);
    liveBannerTimerRef.current = window.setTimeout(() => {
      setLiveBannerVisible(false);
    }, 3800);
  }, []);

  const fetchChannelLiveEpg = useCallback((ch: LiveTvChannelItem) => {
    const qUrl = `/api/watched/epg?title=${encodeURIComponent(ch.title)}${
      ch.epgTitle ? `&epgTitle=${encodeURIComponent(ch.epgTitle)}` : ''
    }`;
    fetch(qUrl)
      .then((r) => (r.ok ? r.json() : null))
      .then(
        (
          d: {
            ok?: boolean;
            programTitle?: string;
            programDescription?: string;
            timeRange?: string;
            posterUrl?: string;
          } | null
        ) => {
          if (!d || (!d.programTitle && !d.posterUrl)) return;
          setLiveEpgMap((prev) => ({
            ...prev,
            [ch.id]: {
              programTitle: d.programTitle || ch.epgTitle || '',
              programDescription: d.programDescription || ch.epgDescription || '',
              timeRange: d.timeRange || ch.epgTimeRange || '',
              posterUrl: d.posterUrl || ch.epgPosterUrl || '',
            },
          }));
        }
      )
      .catch(() => {});
  }, []);

  const openLiveChannelFullscreen = useCallback(
    (ch: LiveTvChannelItem, fastZap = false) => {
      if (fastZap) vibrateSoftToggle();
      else vibrateAppLaunch();
      setPreviewPlaying(false);
      setFullscreenPlayerOpen(false);
      setLiveChannelReady(false);
      if (fastZap) {
        setLiveZapTransition(true);
        if (liveZapTimerRef.current) window.clearTimeout(liveZapTimerRef.current);
        liveZapTimerRef.current = window.setTimeout(() => {
          setLiveZapTransition(false);
        }, 280);
      } else {
        setLiveZapTransition(false);
      }
      setActiveLiveChannel(ch);
      setLiveTvFullscreenOpen(true);
      showLiveChannelBanner();
      fetchChannelLiveEpg(ch);
      setRecentLiveIds((prev) => {
        const next = [ch.id, ...prev.filter((id) => id !== ch.id)].slice(0, 40);
        try {
          localStorage.setItem(LIVE_RECENT_STORAGE_KEY, JSON.stringify(next));
        } catch {
          // ignore storage errors
        }
        return next;
      });
      try {
        localStorage.setItem(LAST_LIVE_CHANNEL_STORAGE_KEY, ch.id);
      } catch {
        // ignore storage errors
      }
    },
    [fetchChannelLiveEpg, showLiveChannelBanner]
  );

  const enterLiveTvMode = useCallback(async () => {
    vibrateAppLaunch();
    let list = liveChannelsAll;
    if (list.length === 0) {
      list = await fetchLiveChannels(false);
    }
    if (list.length === 0) {
      switchSectionWithMemory('liveTv', 'all', 'grid');
      return;
    }
    let lastId = '';
    try {
      lastId = localStorage.getItem(LAST_LIVE_CHANNEL_STORAGE_KEY) || '';
    } catch {
      lastId = '';
    }
    const found = lastId ? list.find((c) => c.id === lastId) : undefined;
    openLiveChannelFullscreen(found || list[0], false);
  }, [fetchLiveChannels, liveChannelsAll, openLiveChannelFullscreen, switchSectionWithMemory]);

  const stepLiveChannel = useCallback(
    (delta: -1 | 1) => {
      const pool = filteredLiveChannels.length > 0 ? filteredLiveChannels : liveChannelsAll;
      if (pool.length === 0 || !activeLiveChannel) return;
      const curIdx = pool.findIndex((c) => c.id === activeLiveChannel.id);
      const safeIdx = curIdx >= 0 ? curIdx : 0;
      const next = pool[(safeIdx + delta + pool.length) % pool.length];
      if (next) openLiveChannelFullscreen(next, true);
    },
    [activeLiveChannel, filteredLiveChannels, liveChannelsAll, openLiveChannelFullscreen]
  );

  const submitWatchedAuth = useCallback(
    async (e?: React.FormEvent) => {
      if (e) e.preventDefault();
      if (!watchedAuthEmail.trim() || !watchedAuthPassword) return;
      setWatchedAuthBusy(true);
      setWatchedAuthError(null);
      try {
        const res = await fetch('/api/watched/auth', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            email: watchedAuthEmail.trim(),
            password: watchedAuthPassword,
          }),
        });
        const j = (await res.json()) as { ok?: boolean; error?: string };
        if (!res.ok || !j.ok) {
          setWatchedAuthError(j.error || 'Sign-in failed');
          return;
        }
        vibrateSoftBump();
        setWatchedAuthPassword('');
        await fetchLiveChannels(true);
      } catch {
        setWatchedAuthError('Could not sign in right now');
      } finally {
        setWatchedAuthBusy(false);
      }
    },
    [fetchLiveChannels, watchedAuthEmail, watchedAuthPassword]
  );

  const persistFavorites = useCallback((next: LaMovieMediaItem[]) => {
    setFavorites(next);
    try {
      localStorage.setItem(FAVORITES_STORAGE_KEY, JSON.stringify(next));
    } catch {
      // Ignore quota issues
    }
  }, []);

  const persistDownloads = useCallback((next: DownloadedMediaItem[]) => {
    setDownloads(next);
    try {
      localStorage.setItem(DOWNLOADS_STORAGE_KEY, JSON.stringify(next));
    } catch {
      // Ignore quota issues
    }
  }, []);

  const isDownloadedItem = useCallback(
    (item: LaMovieMediaItem) => downloads.some((d) => d.id === item.id),
    [downloads]
  );

  const toggleDownloadItem = useCallback(
    (item: LaMovieMediaItem) => {
      vibrateSoftToggle();
      const exists = downloads.some((d) => d.id === item.id);
      if (exists) {
        persistDownloads(downloads.filter((d) => d.id !== item.id));
        return;
      }
      const cleanFolder = downloadsLocation.replace(/\/+$/, '');
      const cleanName = (item.slug || item.title.toLowerCase().replace(/[^a-z0-9]+/g, '-')).slice(0, 48);
      const entry: DownloadedMediaItem = {
        ...item,
        downloadedAt: new Date().toISOString(),
        savedPath: `${cleanFolder}/${cleanName}.mp4`,
        sizeLabel: item.mediaType === 'tvshows' ? '2.4 GB' : '1.6 GB',
        streamUrl: previewStream?.url || resolvedStream?.url || undefined,
      };
      persistDownloads([entry, ...downloads]);
    },
    [downloads, downloadsLocation, persistDownloads, previewStream?.url, resolvedStream?.url]
  );

  const recordRecentHistory = useCallback((item: LaMovieMediaItem) => {
    setRecentHistory((prev) => {
      const next = [item, ...prev.filter((x) => x.id !== item.id)].slice(0, 24);
      try {
        localStorage.setItem(HISTORY_STORAGE_KEY, JSON.stringify(next));
      } catch {
        // Ignore quota issues
      }
      return next;
    });
  }, []);

  const savePlaybackProgress = useCallback(
    (itemId: string, timeSec: number, durationSec?: number) => {
      if (!itemId || !Number.isFinite(timeSec) || timeSec < 3) return;
      const cleanSec = Math.floor(timeSec);
      setProgressMap((prev) => {
        const ep = episodes.find((e) => e._id === activeEpisodeId);
        const epIdx = episodes.findIndex((e) => e._id === activeEpisodeId);
        const next: Record<string, MediaPlaybackProgress> = {
          ...prev,
          [itemId]: {
            timeSec: cleanSec,
            durationSec: durationSec && Number.isFinite(durationSec) ? Math.floor(durationSec) : prev[itemId]?.durationSec,
            season: selectedItem?.mediaType === 'tvshows' ? currentSeason : undefined,
            episodeId: selectedItem?.mediaType === 'tvshows' && activeEpisodeId ? activeEpisodeId : undefined,
            episodeLabel: ep ? `S${currentSeason} · E${Math.max(1, epIdx + 1)}` : undefined,
            updatedAt: Date.now(),
          },
        };
        try {
          localStorage.setItem(PROGRESS_STORAGE_KEY, JSON.stringify(next));
        } catch {
          // ignore quota errors
        }
        return next;
      });
    },
    [activeEpisodeId, currentSeason, episodes, selectedItem?.mediaType]
  );

  const isFavoriteItem = useCallback(
    (item: LaMovieMediaItem) => favorites.some((f) => f.id === item.id),
    [favorites]
  );

  const toggleFavorite = useCallback(
    (item: LaMovieMediaItem) => {
      vibrateSoftToggle();
      const exists = favorites.some((f) => f.id === item.id);
      const next = exists ? favorites.filter((f) => f.id !== item.id) : [item, ...favorites];
      persistFavorites(next);
    },
    [favorites, persistFavorites]
  );

  const persistCustomSources = useCallback((next: CustomNetflixSource[]) => {
    setCustomSources(next);
    try {
      localStorage.setItem(CUSTOM_SOURCES_STORAGE_KEY, JSON.stringify(next));
    } catch {
      // ignore storage errors
    }
  }, []);

  const showCustomNotice = useCallback((msg: string) => {
    setCustomSourceNotice(msg);
    window.setTimeout(() => {
      setCustomSourceNotice((cur) => (cur === msg ? null : cur));
    }, 2800);
  }, []);

  const addCustomSourceUrl = useCallback(
    async (rawUrl: string) => {
      const cleaned = rawUrl.trim();
      if (!cleaned) return;
      setCustomSourceParsing(true);
      try {
        const res = await fetch('/api/netflix/parse-source', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ url: cleaned }),
        });
        const data = (await res.json()) as { ok?: boolean; error?: string; source?: CustomNetflixSource };
        if (!res.ok || !data.ok || !data.source) {
          showCustomNotice(data.error || 'Could not parse source URL');
          return;
        }
        vibrateSoftBump();
        const nextSources = [data.source, ...customSources.filter((s) => s.url !== data.source!.url)];
        persistCustomSources(nextSources);
        setPage(1);
        setActiveTab('all');
        setSelectedItem(null);
        showCustomNotice(`Added ${data.source.name} (${data.source.items.length})`);
      } catch {
        showCustomNotice('Failed to reach backend source parser');
      } finally {
        setCustomSourceParsing(false);
      }
    },
    [customSources, persistCustomSources, showCustomNotice]
  );

  const confirmDeleteCustomSource = useCallback(
    (source: CustomNetflixSource) => {
      vibrateSoftBump();
      const targetIdSet = new Set(source.items.map((x) => x.id));
      const nextSources = customSources.filter((s) => s.id !== source.id);
      persistCustomSources(nextSources);
      persistFavorites(favorites.filter((f) => f.customSourceId !== source.id && !targetIdSet.has(f.id)));
      setRecentHistory((prev) => {
        const next = prev.filter((r) => r.customSourceId !== source.id && !targetIdSet.has(r.id));
        try {
          localStorage.setItem(HISTORY_STORAGE_KEY, JSON.stringify(next));
        } catch {
          // ignore
        }
        return next;
      });
      if (selectedItem && (selectedItem.customSourceId === source.id || targetIdSet.has(selectedItem.id))) {
        setFullscreenPlayerOpen(false);
        setSelectedItem(null);
      }
      setDeleteSourceConfirm(null);
      setPage(1);
      showCustomNotice(`Deleted source "${source.name}"`);
    },
    [customSources, favorites, persistCustomSources, persistFavorites, selectedItem, showCustomNotice]
  );

  const enterFullscreen = useCallback(() => {
    vibrateAppLaunch();
    failedEmbedUrlsRef.current.clear();
    setPreviewPlaying(false);
    setFsPlaying(true);
    setFsControlsVisible(false);
    beginClearToFrostedBackdrop();
    showFsOverlayImmediate();
    if (selectedItem) recordRecentHistory(selectedItem);
    setFullscreenPlayerOpen(true);
  }, [beginClearToFrostedBackdrop, recordRecentHistory, selectedItem, showFsOverlayImmediate]);

  const togglePreviewPlayback = useCallback(() => {
    vibrateSoftToggle();
    setPreviewPlaying((p) => !p);
  }, []);

  const startYoutubeFadeIn = useCallback((win: Window | null | undefined, mutedFlag: boolean) => {
    if (!win) return;
    if (previewVolumeTimerRef.current) {
      window.clearInterval(previewVolumeTimerRef.current);
      previewVolumeTimerRef.current = null;
    }
    if (mutedFlag) {
      win.postMessage(JSON.stringify({ event: 'command', func: 'mute', args: [] }), '*');
      return;
    }
    win.postMessage(JSON.stringify({ event: 'command', func: 'setVolume', args: [0] }), '*');
    win.postMessage(JSON.stringify({ event: 'command', func: 'unMute', args: [] }), '*');
    let vol = 0;
    previewVolumeTimerRef.current = window.setInterval(() => {
      vol = Math.min(55, vol + 5);
      win.postMessage(JSON.stringify({ event: 'command', func: 'setVolume', args: [vol] }), '*');
      if (vol >= 55 && previewVolumeTimerRef.current) {
        window.clearInterval(previewVolumeTimerRef.current);
        previewVolumeTimerRef.current = null;
      }
    }, 85);
  }, []);

  useEffect(() => {
    if (previewStream?.kind !== 'youtube' || !previewYtIframeRef.current?.contentWindow) return;
    const win = previewYtIframeRef.current.contentWindow;
    win.postMessage(
      JSON.stringify({ event: 'command', func: previewPlaying ? 'playVideo' : 'pauseVideo', args: [] }),
      '*'
    );
    if (previewPlaying) {
      startYoutubeFadeIn(win, previewMuted);
    } else if (previewVolumeTimerRef.current) {
      window.clearInterval(previewVolumeTimerRef.current);
      previewVolumeTimerRef.current = null;
    }
  }, [previewMuted, previewPlaying, previewStream, startYoutubeFadeIn]);

  useEffect(() => {
    if (!previewStream || !previewPlaying || fullscreenPlayerOpen) {
      setPreviewVideoReady(false);
    }
  }, [previewStream, previewPlaying, fullscreenPlayerOpen]);

  useEffect(() => {
    if (previewStream?.kind !== 'youtube' || !previewPlaying || fullscreenPlayerOpen) return;
    const onMessage = (ev: MessageEvent) => {
      if (typeof ev.data !== 'string' || !ev.data.includes('infoDelivery')) return;
      try {
        const payload = JSON.parse(ev.data) as {
          event?: string;
          info?: { playerState?: number };
        };
        if (
          payload.event === 'infoDelivery' &&
          (payload.info?.playerState === 1 || payload.info?.playerState === 3)
        ) {
          setPreviewVideoReady(true);
        }
      } catch {
        // ignore non-json postMessage events
      }
    };
    window.addEventListener('message', onMessage);
    const fallbackTimer = window.setTimeout(() => {
      setPreviewVideoReady(true);
    }, 1100);
    return () => {
      window.removeEventListener('message', onMessage);
      window.clearTimeout(fallbackTimer);
    };
  }, [previewStream?.kind, previewStream?.youtubeId, previewPlaying, fullscreenPlayerOpen]);

  const openPreview = useCallback(async (item: LaMovieMediaItem, opts?: { keepFullscreen?: boolean }) => {
    const reqId = ++detailReqIdRef.current;
    vibrateSoftToggle();
    failedEmbedUrlsRef.current.clear();
    triggerFrostedTransition(520);
    setSelectedItem(item);
    setDetailLogoUrl(item.logoUrl || '');
    if (!opts?.keepFullscreen) {
      setFullscreenPlayerOpen(false);
    }
    setResolvedStream(null);
    setPreviewStream(null);
    setPreviewVideoReady(false);
    setPreviewMuted(false);
    setPreviewPlaying(!opts?.keepFullscreen);
    setDescExpanded(false);
    setResumePromptState(null);
    pendingSeekTimeRef.current = null;
    setSeriesSelectionConfirmed(item.mediaType !== 'tvshows');
    setDetailFocusZone('fullscreen');
    setSeasonMenuOpen(false);
    setEpisodeMenuOpen(false);
    setSeasons([1]);
    setCurrentSeason(1);
    setEpisodes([]);
    setActiveEpisodeId(null);
    setEmbeds([]);
    setSelectedEmbedIdx(0);

    setPlayEmbedUrl('');
    setDetailLoading(true);

    // Custom added direct/M3U/YouTube URL items play immediately without detail scraping
    if (item.sourceProvider === 'custom' && item.postId === 0) {
      const targetUrl = item.trailerUrl || item.pageUrl;
      const ytMatch = targetUrl.match(/(?:youtube\.com\/(?:watch\?v=|embed\/)|youtu\.be\/)([A-Za-z0-9_-]{6,})/i);
      if (ytMatch?.[1]) {
        setPreviewStream({ url: '', kind: 'youtube', youtubeId: ytMatch[1] });
        setPlayEmbedUrl(`https://www.youtube.com/embed/${ytMatch[1]}?autoplay=1&enablejsapi=1`);
      } else {
        setPlayEmbedUrl(targetUrl);
      }
      setEmbeds([{ url: targetUrl, server: 'Custom Source', quality: 'HD' }]);
      setDetailLoading(false);
      return;
    }

    type VidResolvePayload = {
      ok?: boolean;
      kind?: 'hls' | 'mp4' | 'youtube';
      proxyUrl?: string;
      streamUrl?: string;
      youtubeId?: string;
      videoId?: string;
    };
    const cleanTitleMeta = formatCleanMediaTitle(item.title, item.year);
    const cleanQueryBase = cleanTitleMeta.title || item.title;
    const trailerQuery = `${cleanQueryBase}${cleanTitleMeta.year ? ` ${cleanTitleMeta.year}` : ''} official trailer`;
    const trailerCacheKey = `netflix_prev_vid_v2_${cleanQueryBase.toLowerCase()}`;
    const cachedVid = cache.get<{ url: string; kind: 'hls' | 'mp4' | 'youtube'; youtubeId?: string }>(trailerCacheKey);

    let trailerAssigned = false;

    if (cachedVid) {
      trailerAssigned = true;
      setPreviewStream(cachedVid);
    } else {
      // Launch trailer resolution independently so preview starts cleanly
      fetch(`/api/video/resolve?q=${encodeURIComponent(trailerQuery)}`)
        .then((r) => (r.ok ? r.json() : null))
        .then(async (vidData: VidResolvePayload | null) => {
          if (reqId !== detailReqIdRef.current) return;
          if (vidData?.ok && (vidData.proxyUrl || vidData.streamUrl)) {
            const st = {
              url: vidData.proxyUrl || vidData.streamUrl!,
              kind: (vidData.kind === 'mp4' ? 'mp4' : 'hls') as 'hls' | 'mp4',
            };
            trailerAssigned = true;
            cache.set(trailerCacheKey, st, 20 * 60 * 1000);
            setPreviewStream(st);
            return;
          }
          if (vidData?.youtubeId || vidData?.videoId) {
            const st = {
              url: '',
              kind: 'youtube' as const,
              youtubeId: vidData.youtubeId || vidData.videoId,
            };
            trailerAssigned = true;
            cache.set(trailerCacheKey, st, 20 * 60 * 1000);
            setPreviewStream(st);
            return;
          }
          try {
            const ytRes = await fetch(`/api/youtube/search?q=${encodeURIComponent(trailerQuery)}`);
            const ytData = ytRes.ok ? ((await ytRes.json()) as { videoId?: string }) : null;
            if (reqId === detailReqIdRef.current && ytData?.videoId) {
              const st = { url: '', kind: 'youtube' as const, youtubeId: ytData.videoId };
              trailerAssigned = true;
              cache.set(trailerCacheKey, st, 20 * 60 * 1000);
              setPreviewStream(st);
            }
          } catch {
            // keep movie cover fallback
          }
        })
        .catch(() => {});
    }

    const resolveProviderKey = (src?: string, isAni?: boolean, itemId?: string) => {
      if (isAni || (itemId && itemId.startsWith('anime-'))) return 'anime';
      if (src === 'flicx' || src === 'bingebang' || src === 'levidia' || src === 'spacedom' || src === 'watched' || src === 'fanpelis' || src === 'lamovie') {
        return src;
      }
      if (itemId) {
        if (itemId.startsWith('watched-')) return 'watched';
        if (itemId.startsWith('flicx-')) return 'flicx';
        if (itemId.startsWith('bingebang-')) return 'bingebang';
        if (itemId.startsWith('levidia-')) return 'levidia';
        if (itemId.startsWith('fanpelis-')) return 'fanpelis';
      }
      return 'lamovie';
    };
    const providerParam = resolveProviderKey(item.sourceProvider, item.isAnime, item.id);
    const altParams = item.altSource
      ? `&altProvider=${encodeURIComponent(item.altSource.provider)}&altId=${item.altSource.postId}&altSlug=${encodeURIComponent(item.altSource.slug)}`
      : '';
    const imdbParam = item.imdbId ? `&imdbId=${encodeURIComponent(item.imdbId)}` : '';
    const detailCacheKey = `netflix_detail_v5_${item.id}_${audioLang}`;
    const cachedDetail = cache.get<{
      overview?: string;
      trailer?: string;
      logoUrl?: string;
      embeds?: EmbedSource[];
      subtitles?: SubtitleTrackItem[];
      episodes?: EpisodeItem[];
      seasons?: number[];
      currentSeason?: number;
      embedUrl?: string;
    }>(detailCacheKey);

    const detailEndpoint = `/api/lamovie/detail?id=${encodeURIComponent(String(item.postId))}&slug=${encodeURIComponent(item.slug)}&type=${item.mediaType}&provider=${providerParam}&season=1&audio=${audioLang}&title=${encodeURIComponent(item.title)}${imdbParam}${altParams}`;

    const detData = cachedDetail
      ? cachedDetail
      : await fetch(detailEndpoint)
          .then((r) => (r.ok ? r.json() : null))
          .catch(() => null);
    if (reqId !== detailReqIdRef.current) return;

    if (detData) {
      cache.set(detailCacheKey, detData, 10 * 60 * 1000);
    }
    if (detData?.logoUrl) {
      setDetailLogoUrl(String(detData.logoUrl));
    }
    setSubtitles(Array.isArray(detData?.subtitles) ? detData.subtitles : []);

    setSelectedItem((cur) => {
      if (!cur || cur.id !== item.id) return cur;
      return {
        ...cur,
        overview: detData?.overview || cur.overview,
        trailerUrl: detData?.trailer || cur.trailerUrl,
        logoUrl: detData?.logoUrl || cur.logoUrl,
      };
    });

    if (!trailerAssigned && detData?.trailer) {
      const tm = String(detData.trailer).match(/(?:youtube\.com\/(?:watch\?v=|embed\/)|youtu\.be\/)([A-Za-z0-9_-]{6,})/i);
      if (tm?.[1]) {
        const st = { url: '', kind: 'youtube' as const, youtubeId: tm[1] };
        trailerAssigned = true;
        cache.set(trailerCacheKey, st, 20 * 60 * 1000);
        setPreviewStream(st);
      }
    }

    if (Array.isArray(detData?.seasons) && detData.seasons.length > 0) {
      setSeasons(detData.seasons);
      setCurrentSeason(detData.currentSeason || detData.seasons[0] || 1);
    }

    if (detData?.episodes && detData.episodes.length > 0) {
      setEpisodes(detData.episodes);
      setActiveEpisodeId(detData.episodes[0]._id);
    }

    const firstEmbed = detData?.embeds?.[0]?.url || detData?.embedUrl || '';
    if (detData?.embeds && detData.embeds.length > 0) {
      setEmbeds(detData.embeds);
      setPlayEmbedUrl(detData.embeds[0].url);
    } else if (detData?.embedUrl) {
      setPlayEmbedUrl(detData.embedUrl);
    } else {
      setPlayEmbedUrl(item.pageUrl);
    }

    if (!trailerAssigned && firstEmbed && /^https?:\/\//i.test(firstEmbed)) {
      fetch(`/api/lamovie/stream?url=${encodeURIComponent(firstEmbed)}`)
        .then((r) => (r.ok ? r.json() : null))
        .then((st: { ok?: boolean; kind?: 'hls' | 'mp4'; proxyHlsUrl?: string; streamUrl?: string } | null) => {
          if (reqId !== detailReqIdRef.current) return;
          if (st?.ok && (st.proxyHlsUrl || st.streamUrl)) {
            setPreviewStream((cur) => cur || { url: st.proxyHlsUrl || st.streamUrl!, kind: st.kind || 'hls' });
          }
        })
        .catch(() => {});
    }

    setDetailLoading(false);
  }, [audioLang, triggerFrostedTransition]);

  const changeSeason = useCallback(
    async (seasonNum: number, openEpisodeAfter = false): Promise<EpisodeItem[]> => {
      if (!selectedItem || selectedItem.mediaType !== 'tvshows') return [];
      vibrateSoftToggle();
      setCurrentSeason(seasonNum);
      setDetailLoading(true);
      const sp = selectedItem.sourceProvider;
      const providerParam =
        selectedItem.isAnime || selectedItem.id.startsWith('anime-')
          ? 'anime'
          : sp === 'flicx' || sp === 'bingebang' || sp === 'levidia' || sp === 'spacedom' || sp === 'watched' || sp === 'fanpelis' || sp === 'lamovie'
            ? sp
            : selectedItem.id.startsWith('watched-')
              ? 'watched'
              : selectedItem.id.startsWith('flicx-')
                ? 'flicx'
                : selectedItem.id.startsWith('bingebang-')
                  ? 'bingebang'
                  : selectedItem.id.startsWith('levidia-')
                    ? 'levidia'
                    : selectedItem.id.startsWith('fanpelis-')
                      ? 'fanpelis'
                      : 'lamovie';
      const altParams = selectedItem.altSource
        ? `&altProvider=${encodeURIComponent(selectedItem.altSource.provider)}&altId=${selectedItem.altSource.postId}&altSlug=${encodeURIComponent(selectedItem.altSource.slug)}`
        : '';
      let loadedEpisodes: EpisodeItem[] = [];
      try {
        const res = await fetch(
          `/api/lamovie/detail?id=${encodeURIComponent(String(selectedItem.postId))}&slug=${encodeURIComponent(selectedItem.slug)}&type=tvshows&provider=${providerParam}&season=${seasonNum}&episodeId=0&audio=${audioLang}&title=${encodeURIComponent(selectedItem.title)}${altParams}`
        );
        if (res.ok) {
          const data = (await res.json()) as {
            logoUrl?: string;
            episodes?: EpisodeItem[];
            seasons?: number[];
            currentSeason?: number;
            embeds?: EmbedSource[];
            subtitles?: SubtitleTrackItem[];
            embedUrl?: string;
          };
          if (data.logoUrl) setDetailLogoUrl(data.logoUrl);
          if (Array.isArray(data.subtitles)) setSubtitles(data.subtitles);
          if (Array.isArray(data.seasons) && data.seasons.length > 0) {
            setSeasons(data.seasons);
          }
          if (Array.isArray(data.episodes)) {
            loadedEpisodes = data.episodes;
            setEpisodes(data.episodes);
            if (data.episodes[0]) setActiveEpisodeId(data.episodes[0]._id);
          }
          if (data.embeds && data.embeds.length > 0) {
            setEmbeds(data.embeds);
            setSelectedEmbedIdx(0);
            setPlayEmbedUrl(data.embeds[0].url);
          } else if (data.embedUrl) {
            setPlayEmbedUrl(data.embedUrl);
          }
        }
      } catch {
        // Keep current season list
      } finally {
        setDetailLoading(false);
      }
      if (openEpisodeAfter) {
        if (loadedEpisodes.length > 0) {
          setEpisodeOptionIdx(0);
          setDetailFocusZone('episode');
          setEpisodeMenuOpen(true);
        } else {
          setSeriesSelectionConfirmed(true);
          setDetailFocusZone('fullscreen');
        }
      }
      return loadedEpisodes;
    },
    [audioLang, selectedItem]
  );

  const loadEpisodePlayer = useCallback(
    async (epId: number, andLaunchFullscreen = false) => {
      vibrateSoftToggle();
      failedEmbedUrlsRef.current.clear();
      if (andLaunchFullscreen) {
        beginClearToFrostedBackdrop();
        showFsOverlayImmediate();
        triggerFrostedTransition(850);
        if (selectedItem) recordRecentHistory(selectedItem);
      } else {
        triggerFrostedTransition(750);
      }
      setActiveEpisodeId(epId);
      setSeriesSelectionConfirmed(true);
      setSeasonMenuOpen(false);
      setEpisodeMenuOpen(false);
      if (!andLaunchFullscreen) {
        setDetailFocusZone('fullscreen');
      }
      setDetailLoading(true);
      const sp = selectedItem?.sourceProvider;
      const sid = selectedItem?.id || '';
      const providerParam =
        selectedItem?.isAnime || sid.startsWith('anime-')
          ? 'anime'
          : sp === 'flicx' || sp === 'bingebang' || sp === 'levidia' || sp === 'spacedom' || sp === 'watched' || sp === 'fanpelis' || sp === 'lamovie'
            ? sp
            : sid.startsWith('watched-')
              ? 'watched'
              : sid.startsWith('flicx-')
                ? 'flicx'
                : sid.startsWith('bingebang-')
                  ? 'bingebang'
                  : sid.startsWith('levidia-')
                    ? 'levidia'
                    : sid.startsWith('fanpelis-')
                      ? 'fanpelis'
                      : 'lamovie';
      const hasTmdbAlt =
        selectedItem?.altSource?.provider === 'watched' ||
        selectedItem?.altSource?.provider === 'bingebang';
      const epIdx = episodes.findIndex((e) => e._id === epId);
      const epNum = epIdx >= 0 ? epIdx + 1 : epId >= 10000 ? epId % 10000 : 1;
      const altParams = selectedItem?.altSource
        ? `&altProvider=${encodeURIComponent(selectedItem.altSource.provider)}&altId=${selectedItem.altSource.postId}&altSlug=${encodeURIComponent(selectedItem.altSource.slug)}`
        : '';
      const detailQuery =
        providerParam === 'anime' ||
        providerParam === 'watched' ||
        providerParam === 'bingebang' ||
        providerParam === 'flicx' ||
        hasTmdbAlt
          ? `/api/lamovie/detail?id=${encodeURIComponent(String(selectedItem?.postId || epId))}&slug=${encodeURIComponent(selectedItem?.slug || '')}&type=tvshows&provider=${providerParam}&season=${currentSeason}&episodeId=${epId}&episodeNum=${epNum}&audio=${audioLang}&title=${encodeURIComponent(selectedItem?.title || '')}${altParams}`
          : `/api/lamovie/detail?id=${epId}&type=movies&provider=${providerParam}&season=${currentSeason}&episodeNum=${epNum}&audio=${audioLang}&title=${encodeURIComponent(selectedItem?.title || '')}${altParams}`;
      try {
        const res = await fetch(detailQuery);
        if (res.ok) {
          const data = (await res.json()) as {
            embeds?: EmbedSource[];
            subtitles?: SubtitleTrackItem[];
            embedUrl?: string;
            logoUrl?: string;
          };
          if (data.logoUrl) setDetailLogoUrl(data.logoUrl);
          if (Array.isArray(data.subtitles)) setSubtitles(data.subtitles);
          if (data.embeds && data.embeds.length > 0) {
            setEmbeds(data.embeds);
            setSelectedEmbedIdx(0);
            setPlayEmbedUrl(data.embeds[0].url);
          } else if (data.embedUrl) {
            setPlayEmbedUrl(data.embedUrl);
          }
        }
        if (andLaunchFullscreen) {
          setPreviewPlaying(false);
          setFsPlaying(true);
          setFsControlsVisible(false);
          setFullscreenPlayerOpen(true);
        }
      } catch {
        // keep existing
      } finally {
        setDetailLoading(false);
      }
    },
    [audioLang, beginClearToFrostedBackdrop, currentSeason, episodes, selectedItem, showFsOverlayImmediate, triggerFrostedTransition]
  );

  const handleWatchActivation = useCallback(() => {
    if (!selectedItem) return;
    const isSeriesWithPicker =
      selectedItem.mediaType === 'tvshows' && (seasons.length > 0 || episodes.length > 0);
    if (isSeriesWithPicker && !seriesSelectionConfirmed) {
      setDetailFocusZone('season');
      setSeasonOptionIdx(Math.max(0, seasons.indexOf(currentSeason)));
      setSeasonMenuOpen(true);
      setEpisodeMenuOpen(false);
      return;
    }
    const saved = progressMap[selectedItem.id];
    if (saved && saved.timeSec >= 3) {
      setResumePromptState({
        item: selectedItem,
        timeSec: saved.timeSec,
        season: saved.season,
        episodeId: saved.episodeId,
        episodeLabel: saved.episodeLabel,
        choice: 'yes',
      });
      return;
    }
    pendingSeekTimeRef.current = null;
    enterFullscreen();
  }, [currentSeason, enterFullscreen, episodes.length, progressMap, seasons, selectedItem, seriesSelectionConfirmed]);

  const confirmResumePrompt = useCallback(
    (choice: 'yes' | 'no') => {
      if (!resumePromptState) return;
      const target = resumePromptState;
      setResumePromptState(null);
      if (choice === 'yes') {
        pendingSeekTimeRef.current = target.timeSec;
        if (
          target.item.mediaType === 'tvshows' &&
          target.episodeId &&
          target.episodeId !== activeEpisodeId
        ) {
          void loadEpisodePlayer(target.episodeId, true);
          return;
        }
      } else {
        pendingSeekTimeRef.current = 0;
      }
      enterFullscreen();
    },
    [activeEpisodeId, enterFullscreen, loadEpisodePlayer, resumePromptState]
  );

  // Show title/logo immediately over frosted blur on start/episode switch, then start 5s/10s fadeout once video plays
  useEffect(() => {
    if (!fullscreenPlayerOpen) {
      setFsTitleOverlayVisible(false);
      setFsLogoOverlayVisible(false);
      if (fsTitleTimerRef.current) window.clearTimeout(fsTitleTimerRef.current);
      if (fsLogoTimerRef.current) window.clearTimeout(fsLogoTimerRef.current);
      return;
    }
    if (fsVideoReady) {
      triggerFsTitleOverlay();
    } else {
      showFsOverlayImmediate();
    }
  }, [fullscreenPlayerOpen, fsVideoReady, selectedItem?.id, activeEpisodeId, showFsOverlayImmediate, triggerFsTitleOverlay]);

  const stepEpisode = useCallback(
    (delta: -1 | 1) => {
      if (selectedItem && selectedItem.mediaType === 'tvshows' && episodes.length > 1) {
        const curIdx = episodes.findIndex((ep) => ep._id === activeEpisodeId);
        const safeIdx = curIdx >= 0 ? curIdx : 0;
        const nextIdx = safeIdx + delta;
        if (nextIdx >= 0 && nextIdx < episodes.length) {
          void loadEpisodePlayer(episodes[nextIdx]._id, fullscreenPlayerOpen);
          return true;
        }
      }
      if (fullscreenPlayerOpen && selectedItem && items.length > 1) {
        const curItemIdx = items.findIndex((x) => x.id === selectedItem.id);
        const safeIdx = curItemIdx >= 0 ? curItemIdx : 0;
        const nextItem = items[(safeIdx + delta + items.length) % items.length];
        if (nextItem) {
          beginClearToFrostedBackdrop();
          showFsOverlayImmediate();
          triggerFrostedTransition(850);
          setFsPlaying(true);
          void openPreview(nextItem, { keepFullscreen: true });
          return true;
        }
      }
      return false;
    },
    [
      activeEpisodeId,
      beginClearToFrostedBackdrop,
      episodes,
      fullscreenPlayerOpen,
      items,
      loadEpisodePlayer,
      openPreview,
      selectedItem,
      showFsOverlayImmediate,
      triggerFrostedTransition,
    ]
  );

  const toggleFsPlayPause = useCallback(() => {
    const v = hlsVideoRef.current;
    if (v && (resolvedStream?.kind === 'hls' || resolvedStream?.kind === 'mp4')) {
      if (v.paused) {
        v.play().catch(() => {});
        setFsPlaying(true);
      } else {
        v.pause();
        setFsPlaying(false);
      }
      return;
    }
    setFsPlaying((wasPlaying) => {
      const nextPlaying = !wasPlaying;
      if (fsIframeRef.current?.contentWindow) {
        fsIframeRef.current.contentWindow.postMessage(
          JSON.stringify({
            event: 'command',
            func: nextPlaying ? 'playVideo' : 'pauseVideo',
            args: [],
          }),
          '*'
        );
      }
      return nextPlaying;
    });
  }, [resolvedStream?.kind]);

  const stopCassetteScrub = useCallback(() => {
    setScrubDirection(0);
    if (scrubTimerRef.current) {
      window.clearInterval(scrubTimerRef.current);
      scrubTimerRef.current = null;
    }
  }, []);

  const startCassetteScrub = useCallback(
    (dir: -1 | 1) => {
      if (scrubTimerRef.current) window.clearInterval(scrubTimerRef.current);
      setScrubDirection(dir);
      bumpFsOsd();
      const stepSeek = () => {
        const v = hlsVideoRef.current;
        if (!v) return;
        const dur = Number.isFinite(v.duration) && v.duration > 0 ? v.duration : 99999;
        const nextT = Math.max(0, Math.min(dur, v.currentTime + dir * 2.5));
        v.currentTime = nextT;
        setFsCurrentTime(nextT);
      };
      stepSeek();
      scrubTimerRef.current = window.setInterval(stepSeek, 65);
    },
    [bumpFsOsd]
  );

  useEffect(() => {
    return () => {
      if (scrubTimerRef.current) window.clearInterval(scrubTimerRef.current);
    };
  }, []);

  const submitSearch = useCallback(
    (e?: React.FormEvent) => {
      if (e) e.preventDefault();
      const q = searchDraft.trim();
      if (!q) return;
      setCommittedQuery(q);
      setActiveLetter('All');
      setActiveGenre('all');
      setActiveTab('search');
      setSelectedItem(null);
      setFullscreenPlayerOpen(false);
      setPage(1);
      setFocusedIdx(0);
      setCarouselPairIdx(0);
      setFocusZone('grid');
      searchInputRef.current?.blur();
    },
    [searchDraft]
  );

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (searchKeyboardOpen || customSourceKeyboardOpen) return;

      const target = e.target as HTMLElement | null;
      if (target && target.tagName === 'INPUT') {
        if (e.key === 'Escape') {
          e.preventDefault();
          target.blur();
        }
        return;
      }

      const lower = e.key.toLowerCase();
      if (liveTvFullscreenOpen) {
        if (e.key === 'ArrowLeft') {
          e.preventDefault();
          e.stopPropagation();
          e.stopImmediatePropagation();
          stepLiveChannel(-1);
          return;
        }
        if (e.key === 'ArrowRight') {
          e.preventDefault();
          e.stopPropagation();
          e.stopImmediatePropagation();
          stepLiveChannel(1);
          return;
        }
        if (e.key === 'ArrowUp' || e.key === 'ArrowDown') {
          e.preventDefault();
          e.stopPropagation();
          e.stopImmediatePropagation();
          vibrateSoftToggle();
          showLiveChannelBanner();
          return;
        }
        if (lower === 'y') {
          e.preventDefault();
          e.stopPropagation();
          e.stopImmediatePropagation();
          if (activeLiveChannel) toggleLiveFavorite(activeLiveChannel);
          showLiveChannelBanner();
          return;
        }
        if (lower === 'z' || lower === 'c') {
          e.preventDefault();
          e.stopPropagation();
          e.stopImmediatePropagation();
          cycleAspectMode();
          showLiveChannelBanner();
          return;
        }
        if (e.key === 'Escape' || e.key === 'Backspace' || lower === 'b') {
          e.preventDefault();
          e.stopPropagation();
          e.stopImmediatePropagation();
          vibrateSoftBump();
          setLiveTvFullscreenOpen(false);
          return;
        }
        return;
      }

      if (deleteSourceConfirm) {
        e.preventDefault();
        e.stopPropagation();
        e.stopImmediatePropagation();
        if (e.key === 'ArrowLeft' || e.key === 'ArrowRight') {
          vibrateSoftToggle();
          setDeleteSourceConfirm((cur) =>
            cur ? { ...cur, choice: cur.choice === 'yes' ? 'no' : 'yes' } : null
          );
        } else if (e.key === 'Enter' || lower === 'a') {
          if (deleteSourceConfirm.choice === 'yes') {
            confirmDeleteCustomSource(deleteSourceConfirm.source);
          } else {
            vibrateSoftToggle();
            setDeleteSourceConfirm(null);
          }
        } else if (e.key === 'Escape' || e.key === 'Backspace' || lower === 'b') {
          vibrateSoftToggle();
          setDeleteSourceConfirm(null);
        }
        return;
      }

      if (resumePromptState) {
        e.preventDefault();
        e.stopPropagation();
        e.stopImmediatePropagation();
        if (e.key === 'ArrowLeft' || e.key === 'ArrowRight') {
          vibrateSoftToggle();
          setResumePromptState((cur) =>
            cur ? { ...cur, choice: cur.choice === 'yes' ? 'no' : 'yes' } : null
          );
        } else if (e.key === 'Enter' || lower === 'a') {
          confirmResumePrompt(resumePromptState.choice);
        } else if (e.key === 'Escape' || e.key === 'Backspace' || lower === 'b') {
          vibrateSoftToggle();
          setResumePromptState(null);
        }
        return;
      }

      if (e.key === 'Escape' || e.key === 'Backspace' || lower === 'b') {
        e.preventDefault();
        e.stopPropagation();
        e.stopImmediatePropagation();
        vibrateSoftBump();
        if (fullscreenPlayerOpen) {
          if (fsControlsVisible) {
            setFsControlsVisible(false);
            if (fsOsdTimerRef.current) window.clearTimeout(fsOsdTimerRef.current);
          } else {
            if (selectedItem && hlsVideoRef.current) {
              savePlaybackProgress(
                selectedItem.id,
                hlsVideoRef.current.currentTime,
                hlsVideoRef.current.duration
              );
            }
            setFullscreenPlayerOpen(false);
          }
        } else if (seasonMenuOpen) {
          setSeasonMenuOpen(false);
        } else if (episodeMenuOpen) {
          setEpisodeMenuOpen(false);
        } else if (selectedItem) {
          setSelectedItem(null);
          setPreviewPlaying(false);
        } else {
          onClose();
        }
        return;
      }

      if (lower === 't') {
        e.preventDefault();
        e.stopPropagation();
        e.stopImmediatePropagation();
        vibrateSoftToggle();
        setSearchKeyboardOpen(true);
        return;
      }

      if (selectedItem) {
        if (fullscreenPlayerOpen) {
          const v = hlsVideoRef.current;
          const seekPlayerDelta = (deltaSec: number) => {
            if (v) {
              const nextT = Math.max(0, Math.min(v.duration || 99999, v.currentTime + deltaSec));
              v.currentTime = nextT;
              setFsCurrentTime(nextT);
            } else if (fsIframeRef.current?.contentWindow) {
              const nextT = Math.max(0, fsCurrentTime + deltaSec);
              setFsCurrentTime(nextT);
              fsIframeRef.current.contentWindow.postMessage(
                JSON.stringify({ event: 'command', func: 'seekTo', args: [nextT, true] }),
                '*'
              );
            }
          };
          const canStepPrevNext =
            (selectedItem.mediaType === 'tvshows' && episodes.length > 1) || items.length > 1;
          const fsOrder: Array<'prevEp' | 'rw' | 'playPause' | 'ff' | 'nextEp' | 'cc' | 'aspect'> = [
            ...(canStepPrevNext ? (['prevEp'] as const) : []),
            'rw',
            'playPause',
            'ff',
            ...(canStepPrevNext ? (['nextEp'] as const) : []),
            'cc',
            'aspect',
          ];

          if (e.key === 'ArrowLeft') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            vibrateSoftToggle();
            if (!fsControlsVisible) {
              bumpFsOsd();
            } else {
              bumpFsOsd();
              setFsFocusedControl((cur) => {
                const idx = fsOrder.indexOf(cur);
                const safe = idx >= 0 ? idx : Math.max(0, fsOrder.indexOf('playPause'));
                return fsOrder[(safe - 1 + fsOrder.length) % fsOrder.length];
              });
            }
            return;
          }
          if (e.key === 'ArrowRight') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            vibrateSoftToggle();
            if (!fsControlsVisible) {
              bumpFsOsd();
            } else {
              bumpFsOsd();
              setFsFocusedControl((cur) => {
                const idx = fsOrder.indexOf(cur);
                const safe = idx >= 0 ? idx : Math.max(0, fsOrder.indexOf('playPause'));
                return fsOrder[(safe + 1) % fsOrder.length];
              });
            }
            return;
          }
          if (e.key === 'ArrowUp' || e.key === 'ArrowDown') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            vibrateSoftToggle();
            bumpFsOsd();
            return;
          }
          if (lower === ' ' || lower === 'enter' || lower === 'a' || lower === 'p') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            vibrateSoftToggle();
            if (!fsControlsVisible && lower !== 'p') {
              bumpFsOsd();
              return;
            }
            bumpFsOsd();
            const act = lower === 'p' ? 'playPause' : fsFocusedControl;
            if (act === 'prevEp') {
              void stepEpisode(-1);
            } else if (act === 'nextEp') {
              void stepEpisode(1);
            } else if (act === 'rw') {
              seekPlayerDelta(-10);
            } else if (act === 'ff') {
              seekPlayerDelta(10);
            } else if (act === 'cc') {
              cycleCcMode();
            } else if (act === 'aspect') {
              cycleAspectMode();
            } else {
              toggleFsPlayPause();
            }
            return;
          }
          bumpFsOsd();
          if (lower === 'c') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            cycleCcMode();
            return;
          }
          if (e.key === '[' || lower === 'q' || e.key === 'PageUp') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            if (!stepEpisode(-1) && v) {
              v.currentTime = Math.max(0, v.currentTime - 30);
            }
            return;
          }
          if (e.key === ']' || lower === 'e' || e.key === 'PageDown') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            if (!stepEpisode(1) && v) {
              v.currentTime = Math.min(v.duration || 99999, v.currentTime + 30);
            }
            return;
          }
          if (e.key === ',' || e.key === '<') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            if (!e.repeat) startCassetteScrub(-1);
            return;
          }
          if (e.key === '.' || e.key === '>') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            if (!e.repeat) startCassetteScrub(1);
            return;
          }
          if (lower === 'y' || lower === 'z') {
            e.preventDefault();
            e.stopPropagation();
            e.stopImmediatePropagation();
            cycleAspectMode();
            return;
          }
          return;
        }

        // Open Season dropdown 4-way controller navigation
        if (seasonMenuOpen && seasons.length > 0) {
          if (e.key === 'ArrowRight') {
            e.preventDefault();
            e.stopPropagation();
            vibrateSoftToggle();
            setSeasonOptionIdx((i) => (i + 1) % seasons.length);
            return;
          }
          if (e.key === 'ArrowLeft') {
            e.preventDefault();
            e.stopPropagation();
            vibrateSoftToggle();
            setSeasonOptionIdx((i) => (i - 1 + seasons.length) % seasons.length);
            return;
          }
          if (e.key === 'ArrowDown') {
            e.preventDefault();
            e.stopPropagation();
            vibrateSoftToggle();
            setSeasonOptionIdx((i) => Math.min(seasons.length - 1, i + 3));
            return;
          }
          if (e.key === 'ArrowUp') {
            e.preventDefault();
            e.stopPropagation();
            vibrateSoftToggle();
            setSeasonOptionIdx((i) => Math.max(0, i - 3));
            return;
          }
          if (e.key === 'Enter' || lower === 'a') {
            e.preventDefault();
            e.stopPropagation();
            const chosen = seasons[seasonOptionIdx] ?? seasons[0];
            setSeasonMenuOpen(false);
            if (chosen !== undefined) void changeSeason(chosen, true);
            else setDetailFocusZone('fullscreen');
            return;
          }
          return;
        }

        // Open Episode modal controller navigation + Immediate Auto-Play on select
        if (episodeMenuOpen && episodes.length > 0) {
          if (e.key === 'ArrowDown') {
            e.preventDefault();
            e.stopPropagation();
            vibrateSoftToggle();
            setEpisodeOptionIdx((i) => (i + 1) % episodes.length);
            return;
          }
          if (e.key === 'ArrowUp') {
            e.preventDefault();
            e.stopPropagation();
            vibrateSoftToggle();
            setEpisodeOptionIdx((i) => (i - 1 + episodes.length) % episodes.length);
            return;
          }
          if (e.key === 'Enter' || lower === 'a') {
            e.preventDefault();
            e.stopPropagation();
            const chosen = episodes[episodeOptionIdx] ?? episodes[0];
            setEpisodeMenuOpen(false);
            setSeriesSelectionConfirmed(true);
            if (chosen) void loadEpisodePlayer(chosen._id, true);
            return;
          }
          return;
        }

        if (lower === 'f' || lower === 'x') {
          e.preventDefault();
          e.stopPropagation();
          toggleFavorite(selectedItem);
          return;
        }
        if (lower === 'y' || lower === 'z') {
          e.preventDefault();
          e.stopPropagation();
          setSearchKeyboardOpen(true);
          return;
        }
        if (lower === 'p') {
          e.preventDefault();
          e.stopPropagation();
          togglePreviewPlayback();
          return;
        }

        const hasSeeMore = !detailLoading && (selectedItem.overview || '').trim().length > 90;
        const hasRightCol =
          hasSeeMore ||
          (selectedItem.mediaType === 'tvshows' && (seasons.length > 0 || episodes.length > 0));
        const rightZones: DetailFocusZone[] = [
          ...(hasSeeMore ? (['seemore'] as DetailFocusZone[]) : []),
          ...(selectedItem.mediaType === 'tvshows' && seasons.length > 0
            ? (['season'] as DetailFocusZone[])
            : []),
          ...(selectedItem.mediaType === 'tvshows' && episodes.length > 0
            ? (['episode'] as DetailFocusZone[])
            : []),
        ];
        const leftActionOrder: DetailFocusZone[] = ['fullscreen', 'favorite', 'download', 'back'];

        if (e.key === 'ArrowUp') {
          e.preventDefault();
          e.stopPropagation();
          vibrateSoftToggle();
          if (leftActionOrder.includes(detailFocusZone)) {
            setDetailFocusZone('preview');
          } else if (rightZones.includes(detailFocusZone)) {
            const idx = rightZones.indexOf(detailFocusZone);
            if (idx > 0) setDetailFocusZone(rightZones[idx - 1]);
            else setDetailFocusZone('preview');
          }
          return;
        }
        if (e.key === 'ArrowDown') {
          e.preventDefault();
          e.stopPropagation();
          vibrateSoftToggle();
          if (detailFocusZone === 'preview') {
            setDetailFocusZone('fullscreen');
          } else if (rightZones.includes(detailFocusZone)) {
            const idx = rightZones.indexOf(detailFocusZone);
            if (idx < rightZones.length - 1) setDetailFocusZone(rightZones[idx + 1]);
          } else if (hasRightCol && rightZones[0]) {
            setDetailFocusZone(rightZones[0]);
          }
          return;
        }
        if (e.key === 'ArrowLeft') {
          e.preventDefault();
          e.stopPropagation();
          vibrateSoftToggle();
          if (rightZones.includes(detailFocusZone)) {
            setDetailFocusZone('back');
            return;
          }
          const idx = leftActionOrder.indexOf(detailFocusZone);
          if (idx > 0) setDetailFocusZone(leftActionOrder[idx - 1]);
          else setDetailFocusZone('preview');
          return;
        }
        if (e.key === 'ArrowRight') {
          e.preventDefault();
          e.stopPropagation();
          vibrateSoftToggle();
          if (detailFocusZone === 'preview') {
            setDetailFocusZone('fullscreen');
            return;
          }
          const idx = leftActionOrder.indexOf(detailFocusZone);
          if (idx >= 0 && idx < leftActionOrder.length - 1) {
            setDetailFocusZone(leftActionOrder[idx + 1]);
          } else if (idx === leftActionOrder.length - 1 && rightZones[0]) {
            setDetailFocusZone(rightZones[0]);
          }
          return;
        }
        if (e.key === 'Enter' || lower === 'a') {
          e.preventDefault();
          e.stopPropagation();
          if (detailFocusZone === 'preview') {
            togglePreviewPlayback();
          } else if (detailFocusZone === 'favorite') {
            toggleFavorite(selectedItem);
          } else if (detailFocusZone === 'download') {
            toggleDownloadItem(selectedItem);
          } else if (detailFocusZone === 'back') {
            vibrateSoftBump();
            setSelectedItem(null);
            setPreviewPlaying(false);
          } else if (detailFocusZone === 'seemore') {
            vibrateSoftToggle();
            setDescExpanded((v) => !v);
          } else if (detailFocusZone === 'season') {
            vibrateSoftToggle();
            const curSIdx = Math.max(0, seasons.indexOf(currentSeason));
            setSeasonOptionIdx(curSIdx);
            setSeasonMenuOpen((o) => !o);
            setEpisodeMenuOpen(false);
          } else if (detailFocusZone === 'episode') {
            vibrateSoftToggle();
            const curEIdx = Math.max(0, episodes.findIndex((ep) => ep._id === activeEpisodeId));
            setEpisodeOptionIdx(curEIdx);
            setEpisodeMenuOpen((o) => !o);
            setSeasonMenuOpen(false);
          } else {
            handleWatchActivation();
          }
          return;
        }
        return;
      }

      if (lower === 'x') {
        e.preventDefault();
        e.stopPropagation();
        cycleGridZoom();
        return;
      }

      if (lower === 'y') {
        e.preventDefault();
        e.stopPropagation();
        if (activeTab === 'liveTv' && focusZone === 'grid') {
          const activeGridIdx = gridCols === 2 ? carouselPairIdx + focusedIdx : focusedIdx;
          const ch = pagedLiveChannels[activeGridIdx];
          if (ch) toggleLiveFavorite(ch);
        } else {
          setSearchKeyboardOpen(true);
        }
        return;
      }
      if (lower === 'z') {
        e.preventDefault();
        e.stopPropagation();
        setSearchKeyboardOpen(true);
        return;
      }

      if (lower === 'f') {
        e.preventDefault();
        e.stopPropagation();
        const activeGridIdx = gridCols === 2 ? carouselPairIdx + focusedIdx : focusedIdx;
        if (activeTab === 'liveTv') {
          const ch = pagedLiveChannels[activeGridIdx];
          if (ch) toggleLiveFavorite(ch);
        } else {
          const targetCard = items[activeGridIdx];
          if (targetCard) toggleFavorite(targetCard);
        }
        return;
      }

      if (lower === 'q' || e.key === '[') {
        e.preventDefault();
        e.stopPropagation();
        vibrateSoftToggle();
        setActiveLetter((cur) => stepAlphabetLetter(cur, -1));
        setPage(1);
        setFocusedIdx(0);
        return;
      }
      if (lower === 'e' || e.key === ']') {
        e.preventDefault();
        e.stopPropagation();
        vibrateSoftToggle();
        setActiveLetter((cur) => stepAlphabetLetter(cur, 1));
        setPage(1);
        setFocusedIdx(0);
        return;
      }

      const isLiveTab = activeTab === 'liveTv';
      const activeListCount = isLiveTab ? pagedLiveChannels.length : items.length;
      const activeTotalPages = isLiveTab ? liveTotalPages : totalPages;
      const activeHasMore = isLiveTab ? false : hasMore;

      if (e.key === 'PageUp' && page > 1) {
        e.preventDefault();
        e.stopPropagation();
        vibrateSoftToggle();
        setPage((p) => Math.max(1, p - 1));
        return;
      }
      if (e.key === 'PageDown' && (page < activeTotalPages || activeHasMore)) {
        e.preventDefault();
        e.stopPropagation();
        vibrateSoftToggle();
        setPage((p) => p + 1);
        return;
      }

      const cols = gridCols;
      if (focusZone === 'search') {
        if (e.key === 'ArrowDown') {
          e.preventDefault();
          e.stopPropagation();
          vibrateSoftToggle();
          setFocusZone('tabs');
        } else if (e.key === 'Enter' || lower === 'a') {
          e.preventDefault();
          e.stopPropagation();
          vibrateSoftToggle();
          setSearchKeyboardOpen(true);
        }
        return;
      }

      const hasGenreRibbon = activeTab === 'categories' || activeTab === 'anime' || activeTab === 'liveTv';

      if (focusZone === 'tabs') {
        if (e.key === 'ArrowRight') {
          e.preventDefault();
          e.stopPropagation();
          const idx = NETFLIX_TABS.findIndex((t) => t.id === activeTab);
          const next = NETFLIX_TABS[(Math.max(0, idx) + 1) % NETFLIX_TABS.length];
          switchSectionWithMemory(next.id, activeGenre, 'tabs');
        } else if (e.key === 'ArrowLeft') {
          e.preventDefault();
          e.stopPropagation();
          const idx = NETFLIX_TABS.findIndex((t) => t.id === activeTab);
          const prev = NETFLIX_TABS[(Math.max(0, idx) - 1 + NETFLIX_TABS.length) % NETFLIX_TABS.length];
          switchSectionWithMemory(prev.id, activeGenre, 'tabs');
        } else if (e.key === 'ArrowUp') {
          e.preventDefault();
          e.stopPropagation();
          vibrateSoftToggle();
          setFocusZone('search');
        } else if (e.key === 'ArrowDown' || e.key === 'Enter' || lower === 'a') {
          e.preventDefault();
          e.stopPropagation();
          vibrateSoftToggle();
          setFocusZone(hasGenreRibbon ? 'genres' : 'grid');
        }
        return;
      }

      if (focusZone === 'genres') {
        if (activeTab === 'anime') {
          const gIdx = ANIME_GENRE_FILTERS.findIndex((g) => g.id === activeAnimeGenre);
          if (e.key === 'ArrowRight') {
            e.preventDefault();
            e.stopPropagation();
            vibrateSoftToggle();
            setActiveAnimeGenre(ANIME_GENRE_FILTERS[(Math.max(0, gIdx) + 1) % ANIME_GENRE_FILTERS.length].id);
            setPage(1);
            setFocusedIdx(0);
          } else if (e.key === 'ArrowLeft') {
            e.preventDefault();
            e.stopPropagation();
            vibrateSoftToggle();
            setActiveAnimeGenre(
              ANIME_GENRE_FILTERS[(Math.max(0, gIdx) - 1 + ANIME_GENRE_FILTERS.length) % ANIME_GENRE_FILTERS.length].id
            );
            setPage(1);
            setFocusedIdx(0);
          } else if (e.key === 'ArrowUp') {
            e.preventDefault();
            e.stopPropagation();
            vibrateSoftToggle();
            setFocusZone('tabs');
          } else if (e.key === 'ArrowDown' || e.key === 'Enter' || lower === 'a') {
            e.preventDefault();
            e.stopPropagation();
            vibrateSoftToggle();
            setFocusZone('grid');
          }
          return;
        }
        if (activeTab === 'liveTv') {
          const gIdx = LIVE_TV_GENRES.findIndex((g) => g.id === activeLiveGenre);
          if (e.key === 'ArrowRight') {
            e.preventDefault();
            e.stopPropagation();
            vibrateSoftToggle();
            setActiveLiveGenre(LIVE_TV_GENRES[(Math.max(0, gIdx) + 1) % LIVE_TV_GENRES.length].id);
            setPage(1);
            setFocusedIdx(0);
          } else if (e.key === 'ArrowLeft') {
            e.preventDefault();
            e.stopPropagation();
            vibrateSoftToggle();
            setActiveLiveGenre(
              LIVE_TV_GENRES[(Math.max(0, gIdx) - 1 + LIVE_TV_GENRES.length) % LIVE_TV_GENRES.length].id
            );
            setPage(1);
            setFocusedIdx(0);
          } else if (e.key === 'ArrowUp') {
            e.preventDefault();
            e.stopPropagation();
            vibrateSoftToggle();
            setFocusZone('tabs');
          } else if (e.key === 'ArrowDown' || e.key === 'Enter' || lower === 'a') {
            e.preventDefault();
            e.stopPropagation();
            vibrateSoftToggle();
            setFocusZone('grid');
          }
          return;
        }
        const gIdx = GENRE_FILTERS.findIndex((g) => g.id === activeGenre);
        if (e.key === 'ArrowRight') {
          e.preventDefault();
          e.stopPropagation();
          switchSectionWithMemory('categories', GENRE_FILTERS[(Math.max(0, gIdx) + 1) % GENRE_FILTERS.length].id, 'genres');
        } else if (e.key === 'ArrowLeft') {
          e.preventDefault();
          e.stopPropagation();
          switchSectionWithMemory(
            'categories',
            GENRE_FILTERS[(Math.max(0, gIdx) - 1 + GENRE_FILTERS.length) % GENRE_FILTERS.length].id,
            'genres'
          );
        } else if (e.key === 'ArrowUp') {
          e.preventDefault();
          e.stopPropagation();
          vibrateSoftToggle();
          setFocusZone('tabs');
        } else if (e.key === 'ArrowDown' || e.key === 'Enter' || lower === 'a') {
          e.preventDefault();
          e.stopPropagation();
          vibrateSoftToggle();
          setFocusZone('grid');
        }
        return;
      }

      if (focusZone === 'alphabet') {
        if (e.key === 'ArrowLeft') {
          e.preventDefault();
          e.stopPropagation();
          vibrateSoftToggle();
          setActiveLetter((cur) => stepAlphabetLetter(cur, -1));
          setPage(1);
          setFocusedIdx(0);
        } else if (e.key === 'ArrowRight') {
          e.preventDefault();
          e.stopPropagation();
          vibrateSoftToggle();
          setActiveLetter((cur) => stepAlphabetLetter(cur, 1));
          setPage(1);
          setFocusedIdx(0);
        } else if (e.key === 'ArrowUp' || e.key === 'Enter' || lower === 'a') {
          e.preventDefault();
          e.stopPropagation();
          vibrateSoftToggle();
          setFocusZone('grid');
        }
        return;
      }

      if (gridCols === 2 && activeListCount > 0) {
        if (e.key === 'ArrowRight') {
          e.preventDefault();
          e.stopPropagation();
          vibrateSoftToggle();
          if (focusedIdx === 0 && activeListCount > carouselPairIdx + 1) {
            setFocusedIdx(1);
          } else if (carouselPairIdx + 2 < activeListCount) {
            setCarouselPairIdx((c) => c + 2);
            setFocusedIdx(0);
          } else if (page < activeTotalPages || activeHasMore) {
            setPage((p) => p + 1);
            setCarouselPairIdx(0);
            setFocusedIdx(0);
          }
          return;
        }
        if (e.key === 'ArrowLeft') {
          e.preventDefault();
          e.stopPropagation();
          vibrateSoftToggle();
          if (focusedIdx === 1) {
            setFocusedIdx(0);
          } else if (carouselPairIdx >= 2) {
            setCarouselPairIdx((c) => Math.max(0, c - 2));
            setFocusedIdx(1);
          } else if (page > 1) {
            setPage((p) => Math.max(1, p - 1));
            setCarouselPairIdx(0);
            setFocusedIdx(0);
          }
          return;
        }
      }

      if (e.key === 'ArrowRight' && activeListCount > 0) {
        e.preventDefault();
        e.stopPropagation();
        vibrateSoftToggle();
        if (focusedIdx % cols === cols - 1 && (page < activeTotalPages || activeHasMore)) {
          const row = Math.floor(focusedIdx / cols);
          pendingFocusIdxRef.current = row * cols;
          setPage((p) => p + 1);
        } else {
          setFocusedIdx((p) => (p + 1 < activeListCount ? p + 1 : 0));
        }
      } else if (e.key === 'ArrowLeft' && activeListCount > 0) {
        e.preventDefault();
        e.stopPropagation();
        vibrateSoftToggle();
        if (focusedIdx % cols === 0 && page > 1) {
          const row = Math.floor(focusedIdx / cols);
          pendingFocusIdxRef.current = row * cols + (cols - 1);
          setPage((p) => Math.max(1, p - 1));
        } else {
          setFocusedIdx((p) => (p - 1 >= 0 ? p - 1 : activeListCount - 1));
        }
      } else if (e.key === 'ArrowDown' && activeListCount > 0) {
        e.preventDefault();
        e.stopPropagation();
        vibrateSoftToggle();
        if (focusedIdx + cols < activeListCount) {
          setFocusedIdx((p) => p + cols);
        } else {
          setFocusZone('alphabet');
        }
      } else if (e.key === 'ArrowUp') {
        e.preventDefault();
        e.stopPropagation();
        vibrateSoftToggle();
        if (focusedIdx - cols >= 0) {
          setFocusedIdx((p) => p - cols);
        } else {
          setFocusZone(hasGenreRibbon ? 'genres' : 'tabs');
        }
      } else if (e.key === 'Enter' || lower === 'a') {
        const pickedIdx = gridCols === 2 ? carouselPairIdx + focusedIdx : focusedIdx;
        if (isLiveTab) {
          const ch = pagedLiveChannels[pickedIdx];
          if (ch) {
            e.preventDefault();
            e.stopPropagation();
            openLiveChannelFullscreen(ch, false);
          }
        } else if (items[pickedIdx]) {
          e.preventDefault();
          e.stopPropagation();
          openPreview(items[pickedIdx]);
        }
      }
    };

    const onKeyUp = (ev: KeyboardEvent) => {
      if (ev.key === ',' || ev.key === '<' || ev.key === '.' || ev.key === '>') {
        stopCassetteScrub();
      }
    };

    window.addEventListener('keydown', onKey, true);
    window.addEventListener('keyup', onKeyUp, true);
    return () => {
      window.removeEventListener('keydown', onKey, true);
      window.removeEventListener('keyup', onKeyUp, true);
      stopCassetteScrub();
    };
  }, [
    activeAnimeGenre,
    activeEpisodeId,
    activeGenre,
    activeLiveChannel,
    activeLiveGenre,
    activeTab,
    bumpFsOsd,
    carouselPairIdx,
    changeSeason,
    confirmDeleteCustomSource,
    confirmResumePrompt,
    currentSeason,
    customSourceKeyboardOpen,
    cycleAspectMode,
    cycleGridZoom,
    deleteSourceConfirm,
    detailFocusZone,
    detailLoading,
    embeds,
    enterFullscreen,
    episodeMenuOpen,
    episodeOptionIdx,
    episodes,
    focusZone,
    focusedIdx,
    fsControlsVisible,
    fsFocusedControl,
    fullscreenPlayerOpen,
    gridCols,
    handleWatchActivation,
    hasMore,
    items,
    liveTotalPages,
    liveTvFullscreenOpen,
    loadEpisodePlayer,
    onClose,
    openLiveChannelFullscreen,
    openPreview,
    page,
    pagedLiveChannels,
    resumePromptState,
    savePlaybackProgress,
    searchKeyboardOpen,
    seasonMenuOpen,
    seasonOptionIdx,
    seasons,
    selectedEmbedIdx,
    selectedItem,
    showLiveChannelBanner,
    startCassetteScrub,
    stepEpisode,
    stepLiveChannel,
    stopCassetteScrub,
    switchSectionWithMemory,
    toggleDownloadItem,
    toggleFavorite,
    toggleLiveFavorite,
    toggleFsPlayPause,
    togglePreviewPlayback,
    totalPages,
  ]);

  useEffect(() => {
    const onFrameMessage = (ev: MessageEvent) => {
      if (ev.data && typeof ev.data === 'object' && ev.data.type === 'skyline-browser-escape') {
        setFullscreenPlayerOpen(false);
      }
    };
    window.addEventListener('message', onFrameMessage);
    return () => window.removeEventListener('message', onFrameMessage);
  }, []);

  const h = metrics.viewportHeight;
  const padX = Math.max(24, Math.round(metrics.screenMargin * 0.9));
  const bg = '#141414';
  const cardBg = '#1F1F24';
  const netflixRed = '#E50914';

  const activeFullscreenUrl = useMemo(() => {
    if (!playEmbedUrl) return '';
    if (
      playEmbedUrl.startsWith('/api/video/hls') ||
      playEmbedUrl.startsWith('/api/lamovie/hls') ||
      playEmbedUrl.startsWith('/api/watched/hls')
    ) {
      return playEmbedUrl;
    }
    if (/^https?:\/\//i.test(playEmbedUrl)) {
      if (/(bysedikamoum\.com|mega\.nz\/embed|youtube\.com\/embed|voe\.sx|doodstream\.com|zarato\.top)/i.test(playEmbedUrl)) {
        return playEmbedUrl;
      }
      return `/api/lamovie/embed?url=${encodeURIComponent(playEmbedUrl)}`;
    }
    return playEmbedUrl;
  }, [playEmbedUrl]);

  const tryFailoverToAlternateServer = useCallback(() => {
    if (embeds.length < 2) return false;
    failedEmbedUrlsRef.current.add(playEmbedUrl);
    const nextIdx = embeds.findIndex(
      (emb, idx) => idx !== selectedEmbedIdx && emb.url && !failedEmbedUrlsRef.current.has(emb.url)
    );
    if (nextIdx >= 0 && embeds[nextIdx]) {
      setSelectedEmbedIdx(nextIdx);
      setPlayEmbedUrl(embeds[nextIdx].url);
      setFsVideoReady(false);
      return true;
    }
    return false;
  }, [embeds, playEmbedUrl, selectedEmbedIdx]);

  useEffect(() => {
    if (
      !fullscreenPlayerOpen ||
      fsVideoReady ||
      !resolvedStream ||
      resolvedStream.loading ||
      resolvedStream.kind !== 'iframe'
    ) {
      return;
    }
    const timer = window.setTimeout(() => {
      setFsVideoReady(true);
      setFsBackdropStage('playing');
    }, 3500);
    return () => window.clearTimeout(timer);
  }, [fullscreenPlayerOpen, fsVideoReady, resolvedStream]);

  // Fast Direct HLS/MP4 Stream Resolution for Watched.cx, Fli.cx, Levidia & LaMovie
  useEffect(() => {
    if (!fullscreenPlayerOpen || !playEmbedUrl) {
      setResolvedStream(null);
      return;
    }
    let decodedPlayUrl = playEmbedUrl;
    try {
      decodedPlayUrl = decodeURIComponent(playEmbedUrl);
    } catch {
      decodedPlayUrl = playEmbedUrl;
    }
    if (
      playEmbedUrl.startsWith('/api/video/hls') ||
      playEmbedUrl.startsWith('/api/lamovie/hls') ||
      playEmbedUrl.startsWith('/api/watched/hls') ||
      /\.(mp4|m3u8|webm)(\?|$)/i.test(decodedPlayUrl)
    ) {
      const isExplicitMp4 =
        playEmbedUrl.includes('kind=mp4') ||
        /voltality\.xyz/i.test(decodedPlayUrl) ||
        (/\.(mp4|webm|m4v)(\?|$)/i.test(decodedPlayUrl) && !decodedPlayUrl.includes('.m3u8'));
      const isExplicitM3u8 =
        !playEmbedUrl.includes('kind=mp4') &&
        (/\.m3u8(\?|$)/i.test(decodedPlayUrl) ||
          playEmbedUrl.startsWith('/api/video/hls') ||
          playEmbedUrl.startsWith('/api/lamovie/hls'));

      if (isExplicitMp4 || isExplicitM3u8) {
        setResolvedStream({
          loading: false,
          kind: isExplicitMp4 ? 'mp4' : 'hls',
          url: playEmbedUrl,
          fallbackEmbedUrl: playEmbedUrl,
        });
        return;
      }

      // Sniff proxy Content-Type so extensionless Watched/Anime MP4 links never hit hls.js
      let cancelled = false;
      setResolvedStream({ loading: true, kind: 'hls', url: '', fallbackEmbedUrl: playEmbedUrl });
      fetch(playEmbedUrl, { headers: { Range: 'bytes=0-1' } })
        .then((r) => {
          if (cancelled) return;
          const ct = (r.headers.get('content-type') || '').toLowerCase();
          const detectedKind =
            ct.includes('video/mp4') || ct.includes('video/webm') || ct.includes('octet-stream')
              ? 'mp4'
              : 'hls';
          setResolvedStream({
            loading: false,
            kind: detectedKind,
            url: playEmbedUrl,
            fallbackEmbedUrl: playEmbedUrl,
          });
        })
        .catch(() => {
          if (!cancelled) {
            setResolvedStream({
              loading: false,
              kind: 'hls',
              url: playEmbedUrl,
              fallbackEmbedUrl: playEmbedUrl,
            });
          }
        });
      return () => {
        cancelled = true;
      };
    }
    let cancelled = false;
    if (playEmbedUrl.startsWith('/api/video/resolve')) {
      setResolvedStream({ loading: true, kind: 'hls', url: '', fallbackEmbedUrl: activeFullscreenUrl });
      fetch(playEmbedUrl)
        .then((r) => (r.ok ? r.json() : null))
        .then((d: { ok?: boolean; kind?: 'hls' | 'mp4'; proxyUrl?: string; streamUrl?: string } | null) => {
          if (cancelled) return;
          if (d?.ok && (d.proxyUrl || d.streamUrl)) {
            setResolvedStream({
              loading: false,
              kind: d.kind || 'hls',
              url: d.proxyUrl || d.streamUrl!,
              fallbackEmbedUrl: activeFullscreenUrl,
            });
          } else {
            setResolvedStream({ loading: false, kind: 'iframe', url: activeFullscreenUrl, fallbackEmbedUrl: activeFullscreenUrl });
          }
        })
        .catch(() => {
          if (!cancelled) {
            setResolvedStream({ loading: false, kind: 'iframe', url: activeFullscreenUrl, fallbackEmbedUrl: activeFullscreenUrl });
          }
        });
      return () => {
        cancelled = true;
      };
    }

    setResolvedStream({
      loading: true,
      kind: 'iframe',
      url: '',
      fallbackEmbedUrl: activeFullscreenUrl,
    });
    const sp = selectedItem?.sourceProvider;
    const provHint =
      sp === 'fanpelis' || sp === 'watched' || sp === 'flicx' || sp === 'levidia' || sp === 'bingebang'
        ? `&provider=${sp}`
        : '';
    fetch(`/api/lamovie/stream?url=${encodeURIComponent(playEmbedUrl)}${provHint}`)
      .then((r) => (r.ok ? r.json() : null))
      .then(
        (
          data: {
            ok?: boolean;
            kind?: 'hls' | 'mp4';
            streamUrl?: string;
            proxyHlsUrl?: string;
            embedProxyUrl?: string;
          } | null
        ) => {
          if (cancelled) return;
          if (data?.ok && data.kind === 'hls' && data.proxyHlsUrl) {
            setResolvedStream({
              loading: false,
              kind: 'hls',
              url: data.proxyHlsUrl,
              fallbackEmbedUrl: data.embedProxyUrl || activeFullscreenUrl,
            });
          } else if (data?.ok && data.kind === 'mp4' && data.streamUrl) {
            setResolvedStream({
              loading: false,
              kind: 'mp4',
              url: data.streamUrl,
              fallbackEmbedUrl: data.embedProxyUrl || activeFullscreenUrl,
            });
          } else {
            setResolvedStream({
              loading: false,
              kind: 'iframe',
              url: data?.embedProxyUrl || activeFullscreenUrl,
              fallbackEmbedUrl: activeFullscreenUrl,
            });
          }
        }
      )
      .catch(() => {
        if (!cancelled) {
          setResolvedStream({
            loading: false,
            kind: 'iframe',
            url: activeFullscreenUrl,
            fallbackEmbedUrl: activeFullscreenUrl,
          });
        }
      });
    return () => {
      cancelled = true;
    };
  }, [activeFullscreenUrl, fullscreenPlayerOpen, playEmbedUrl, selectedItem?.id, selectedItem?.sourceProvider]);

  // Fetch & parse WebVTT cues when CC is toggled to English or Spanish
  useEffect(() => {
    if (!fullscreenPlayerOpen || ccMode === 'off') {
      setSubtitleCues([]);
      return;
    }
    const targetTrack =
      subtitles.find((t) => t.lang === ccMode) ||
      subtitles.find((t) => (t.label || '').toLowerCase().includes(ccMode === 'es' ? 'span' : 'eng')) ||
      subtitles[0];
    if (!targetTrack?.url) {
      setSubtitleCues([]);
      return;
    }
    let cancelled = false;
    const fetchUrl = targetTrack.url.startsWith('/api/')
      ? targetTrack.url
      : `/api/feeds/subtitle?url=${encodeURIComponent(targetTrack.url)}`;
    fetch(fetchUrl)
      .then((r) => (r.ok ? r.text() : ''))
      .then((txt) => {
        if (!cancelled) setSubtitleCues(parseVttCues(txt));
      })
      .catch(() => {
        if (!cancelled) setSubtitleCues([]);
      });
    return () => {
      cancelled = true;
    };
  }, [ccMode, fullscreenPlayerOpen, subtitles]);

  const activeSubtitleText = useMemo(() => {
    if (ccMode === 'off' || subtitleCues.length === 0) return '';
    const found = subtitleCues.find((c) => fsCurrentTime >= c.start && fsCurrentTime <= c.end);
    return found ? found.text : '';
  }, [ccMode, fsCurrentTime, subtitleCues]);

  // Attach hls.js: starts at highest HD quality (or saved cap), steps down only if buffer stalls repeat, never blanks video
  useEffect(() => {
    const videoEl = hlsVideoRef.current;
    if (!fullscreenPlayerOpen || !resolvedStream || !videoEl) return;
    if (resolvedStream.kind !== 'hls' && resolvedStream.kind !== 'mp4') return;

    setFsCurrentTime(0);
    setFsDuration(0);
    setFsPlaying(true);
    setFsControlsVisible(false);

    if (resolvedStream.kind === 'mp4') {
      videoEl.src = resolvedStream.url;
      videoEl.play().catch(() => {});
      return;
    }

    if (Hls.isSupported()) {
      const hls = new Hls({
        enableWorker: true,
        lowLatencyMode: false,
        startLevel: -1,
        abrEwmaDefaultEstimate: 12_000_000,
        abrBandWidthFactor: 0.92,
        abrBandWidthUpFactor: 0.85,
        capLevelToPlayerSize: false,
        maxBufferLength: 30,
      });
      const stallTimes: number[] = [];
      let cappedLevelIdx = -1;

      hlsInstanceRef.current = hls;
      hls.loadSource(resolvedStream.url);
      hls.attachMedia(videoEl);
      hls.on(Hls.Events.MANIFEST_PARSED, (_ev, data) => {
        if (Array.isArray(data.levels) && data.levels.length > 0) {
          const savedMaxH = readSavedHlsMaxHeight();
          let targetIdx = data.levels.length - 1;
          if (savedMaxH > 0) {
            for (let i = data.levels.length - 1; i >= 0; i--) {
              const h = Number(data.levels[i]?.height || 0);
              if (h > 0 && h <= savedMaxH) {
                targetIdx = i;
                break;
              }
            }
          }
          cappedLevelIdx = targetIdx;
          hls.autoLevelCapping = targetIdx;
          hls.startLevel = targetIdx;
          hls.loadLevel = targetIdx;
          hls.nextLoadLevel = targetIdx;
        }
        if (Array.isArray(hls.audioTracks) && hls.audioTracks.length > 1) {
          const idx = hls.audioTracks.findIndex((tr) => {
            const l = `${tr.lang || ''} ${tr.name || ''}`.toLowerCase();
            return audioLang === 'es' ? /\b(es|spa|lat|cast)/i.test(l) : /\b(en|eng|orig)/i.test(l);
          });
          if (idx >= 0) hls.audioTrack = idx;
        }
        videoEl.play().catch(() => {});
      });
      hls.on(Hls.Events.ERROR, (_ev, data) => {
        if (!data.fatal && data.details === Hls.ErrorDetails.BUFFER_STALLED_ERROR) {
          const now = Date.now();
          stallTimes.push(now);
          while (stallTimes.length > 0 && now - stallTimes[0] > 10_000) {
            stallTimes.shift();
          }
          if (stallTimes.length >= 2) {
            const cur = cappedLevelIdx >= 0 ? cappedLevelIdx : hls.currentLevel;
            if (cur > 0) {
              const lowerIdx = cur - 1;
              cappedLevelIdx = lowerIdx;
              hls.autoLevelCapping = lowerIdx;
              hls.nextLoadLevel = lowerIdx;
              const lowerH = Number(hls.levels?.[lowerIdx]?.height || 0);
              if (lowerH >= 240) saveHlsMaxHeight(lowerH);
              stallTimes.length = 0;
            }
          }
          return;
        }
        if (data.fatal) {
          hls.destroy();
          if (hlsInstanceRef.current === hls) hlsInstanceRef.current = null;
          if (!tryFailoverToAlternateServer()) {
            setResolvedStream((cur) =>
              cur
                ? { ...cur, kind: 'iframe', url: cur.fallbackEmbedUrl }
                : null
            );
          }
        }
      });
      return () => {
        if (hlsInstanceRef.current === hls) hlsInstanceRef.current = null;
        hls.destroy();
      };
    } else if (videoEl.canPlayType('application/vnd.apple.mpegurl')) {
      videoEl.src = resolvedStream.url;
      videoEl.play().catch(() => {});
    }
  }, [audioLang, fullscreenPlayerOpen, resolvedStream?.kind, resolvedStream?.url, tryFailoverToAlternateServer]);

  // Attach hls.js to Fullscreen Live TV / Live Sports player (High-Quality First + Saved Quality Cap)
  useEffect(() => {
    const videoEl = liveVideoRef.current;
    if (!liveTvFullscreenOpen || !activeLiveChannel || !videoEl) return;
    const target = activeLiveChannel.proxyHlsUrl || activeLiveChannel.streamUrl;
    if (!target) return;

    if (Hls.isSupported()) {
      const hls = new Hls({
        enableWorker: true,
        lowLatencyMode: true,
        startLevel: -1,
        abrEwmaDefaultEstimate: 12_000_000,
        abrBandWidthFactor: 0.92,
        abrBandWidthUpFactor: 0.85,
        capLevelToPlayerSize: false,
        maxBufferLength: 20,
      });
      const stallTimes: number[] = [];
      let cappedLevelIdx = -1;

      hls.loadSource(target);
      hls.attachMedia(videoEl);
      hls.on(Hls.Events.MANIFEST_PARSED, (_ev, data) => {
        if (Array.isArray(data.levels) && data.levels.length > 0) {
          const savedMaxH = readSavedHlsMaxHeight();
          let targetIdx = data.levels.length - 1;
          if (savedMaxH > 0) {
            for (let i = data.levels.length - 1; i >= 0; i--) {
              const h = Number(data.levels[i]?.height || 0);
              if (h > 0 && h <= savedMaxH) {
                targetIdx = i;
                break;
              }
            }
          }
          cappedLevelIdx = targetIdx;
          hls.autoLevelCapping = targetIdx;
          hls.startLevel = targetIdx;
          hls.loadLevel = targetIdx;
          hls.nextLoadLevel = targetIdx;
        }
        videoEl.play().catch(() => {});
      });
      hls.on(Hls.Events.ERROR, (_ev, data) => {
        if (!data.fatal && data.details === Hls.ErrorDetails.BUFFER_STALLED_ERROR) {
          const now = Date.now();
          stallTimes.push(now);
          while (stallTimes.length > 0 && now - stallTimes[0] > 10_000) {
            stallTimes.shift();
          }
          if (stallTimes.length >= 2) {
            const cur = cappedLevelIdx >= 0 ? cappedLevelIdx : hls.currentLevel;
            if (cur > 0) {
              const lowerIdx = cur - 1;
              cappedLevelIdx = lowerIdx;
              hls.autoLevelCapping = lowerIdx;
              hls.nextLoadLevel = lowerIdx;
              const lowerH = Number(hls.levels?.[lowerIdx]?.height || 0);
              if (lowerH >= 240) saveHlsMaxHeight(lowerH);
              stallTimes.length = 0;
            }
          }
          return;
        }
        if (data.fatal) {
          videoEl.src = target;
          videoEl.play().catch(() => {});
        }
      });
      return () => {
        hls.destroy();
      };
    } else {
      videoEl.src = target;
      videoEl.play().catch(() => {});
    }
  }, [liveTvFullscreenOpen, activeLiveChannel?.id, activeLiveChannel?.proxyHlsUrl, activeLiveChannel?.streamUrl]);

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label="Netflix Streaming Hub"
      data-testid="browser-view"
      className="animate-ns2-fade absolute inset-0 z-50 flex flex-col overflow-hidden select-none text-white"
      style={{ backgroundColor: bg }}
    >
      {/* Top Netflix Navigation + Search Bar */}
      <header
        className="shrink-0 flex items-center justify-between gap-3 border-b border-white/10"
        style={{
          paddingLeft: `${padX}px`,
          paddingRight: `${padX}px`,
          height: `${Math.max(54, Math.round(h * 0.11))}px`,
          background: 'linear-gradient(180deg, rgba(12,12,15,0.98) 0%, rgba(20,20,24,0.95) 100%)',
        }}
      >
        <div className="flex items-center gap-3 min-w-0">
          <span
            data-testid="netflix-brand-title"
            className="font-ud-bold tracking-wider uppercase shrink-0"
            style={{
              color: netflixRed,
              fontSize: `${Math.max(18, Math.round(h * 0.038))}px`,
              letterSpacing: '0.08em',
            }}
          >
            NETFLIX
          </span>

          <nav className="flex items-center gap-1 overflow-x-auto no-scrollbar py-1">
            {NETFLIX_TABS.map((tab) => {
              const active = activeTab === tab.id;
              return (
                <button
                  key={tab.id}
                  type="button"
                  data-testid={`netflix-tab-${tab.id}`}
                  onClick={() => switchSectionWithMemory(tab.id, activeGenre, 'grid')}
                  title={tab.label}
                  aria-label={tab.label}
                  className={`${
                    tab.iconOnly ? 'px-2 py-1.5' : 'px-2.5 py-1'
                  } rounded-md text-xs font-ud-semibold whitespace-nowrap cursor-pointer focus:outline-none transition-colors flex items-center gap-1.5 shrink-0`}
                  style={{
                    backgroundColor: active && focusZone === 'tabs' ? netflixRed : 'rgba(255,255,255,0.08)',
                    color: '#FFFFFF',
                    border: active
                      ? focusZone === 'tabs'
                        ? '2px solid #FFFFFF'
                        : `2px solid ${netflixRed}`
                      : '2px solid transparent',
                  }}
                >
                  {tab.id === 'forMe' && <Sparkles className="w-3.5 h-3.5" />}
                  {tab.id === 'all' && <Layers className="w-3.5 h-3.5" />}
                  {tab.id === 'favorites' && <Star className="w-3.5 h-3.5 fill-current" />}
                  {tab.id === 'history' && <Clock className="w-3.5 h-3.5" />}
                  {tab.id === 'downloads' && <Download className="w-3.5 h-3.5" />}
                  {tab.id === 'movies' && <Film className="w-3.5 h-3.5" />}
                  {tab.id === 'series' && <Tv className="w-3.5 h-3.5" />}
                  {tab.id === 'anime' && <Sparkles className="w-3.5 h-3.5 text-rose-400" />}
                  {tab.id === 'liveTv' && <Tv className="w-3.5 h-3.5 text-emerald-400" />}
                  {tab.id === 'estrenos' && <Sparkles className="w-3.5 h-3.5 text-amber-300" />}
                  {tab.id === 'tendencias' && <Flame className="w-3.5 h-3.5 text-orange-400" />}
                  {tab.id === 'categories' && <Sparkles className="w-3.5 h-3.5" />}
                  {!tab.iconOnly && <span>{tab.label}</span>}
                </button>
              );
            })}
          </nav>
        </div>

        <div className="flex items-center gap-1.5 shrink-0">
          <form onSubmit={submitSearch} className="flex items-center gap-1.5 shrink-0">
            <div className="relative flex items-center">
              <Search className="w-3.5 h-3.5 text-white/60 absolute left-2.5 pointer-events-none" />
              <input
                ref={searchInputRef}
                type="text"
                data-testid="netflix-search-input"
                value={searchDraft}
                onChange={(e) => setSearchDraft(e.target.value)}
                onFocus={() => setFocusZone('search')}
                placeholder="Search..."
                className={`pl-8 pr-2.5 py-1.5 rounded-md text-xs bg-white/10 text-white placeholder-white/50 focus:outline-none select-text transition-all ${
                  focusZone === 'search'
                    ? 'border-2 border-white ring-2 ring-white/40'
                    : 'border border-white/15 focus:border-[#E50914]'
                }`}
                style={{
                  width: '124px',
                  outline: 'none',
                }}
              />
            </div>
            <button
              type="button"
              data-testid="netflix-tv-mode-btn"
              onClick={() => void enterLiveTvMode()}
              title="TV Mode (Fullscreen Live TV / Left-Right Channel Zap)"
              aria-label="Live TV Mode"
              className="p-1.5 rounded-md bg-emerald-600/85 hover:bg-emerald-500 text-white cursor-pointer focus:outline-none flex items-center justify-center shrink-0"
            >
              <Tv className="w-4 h-4" />
            </button>
            <button
              type="button"
              data-testid="netflix-keyboard-btn"
              onClick={() => {
                vibrateSoftToggle();
                setSearchKeyboardOpen(true);
              }}
              title="On-Screen Controller Keyboard [Y]"
              className="p-1.5 rounded-md bg-white/10 hover:bg-white/20 text-white cursor-pointer focus:outline-none"
            >
              <Keyboard className="w-4 h-4" />
            </button>
            <button
              type="button"
              data-testid="netflix-add-source-btn"
              onClick={() => {
                vibrateSoftToggle();
                setCustomSourceKeyboardOpen(true);
              }}
              disabled={customSourceParsing}
              title="Add Custom Stream URL / Playlist / Fli.cx / Watched.cx URL"
              className="px-2 py-1.5 rounded-md text-xs font-ud-bold bg-white/15 hover:bg-white/25 text-white cursor-pointer focus:outline-none flex items-center gap-1 shrink-0 disabled:opacity-50"
            >
              <Plus className="w-3.5 h-3.5" />
              <span>{customSourceParsing ? 'Adding...' : 'Source'}</span>
            </button>
            <button
              type="submit"
              data-testid="netflix-search-submit"
              className="px-2.5 py-1.5 rounded-md text-xs font-ud-bold text-white cursor-pointer focus:outline-none hover:opacity-90"
              style={{ backgroundColor: netflixRed }}
            >
              Search
            </button>
          </form>
        </div>
      </header>

      {/* Custom Sources Management Bar (Left Red Delete Button per Source) */}
      {!selectedItem && customSources.length > 0 && (
        <div
          data-testid="netflix-custom-sources-bar"
          className="shrink-0 flex items-center gap-2 overflow-x-auto no-scrollbar py-1.5 border-b border-white/10 bg-[#17171C]"
          style={{ paddingLeft: `${padX}px`, paddingRight: `${padX}px` }}
        >
          <span className="text-[11px] font-ud-bold uppercase tracking-wider text-white/55 shrink-0">
            Sources:
          </span>
          {customSources.map((src) => (
            <div
              key={src.id}
              data-testid={`custom-source-chip-${src.id}`}
              className="inline-flex items-center rounded-md overflow-hidden border border-white/15 bg-white/8 shrink-0"
            >
              <button
                type="button"
                data-testid={`delete-custom-source-${src.id}`}
                onClick={() => {
                  vibrateSoftBump();
                  setDeleteSourceConfirm({ source: src, choice: 'no' });
                }}
                title={`Delete source ${src.name}`}
                aria-label={`Delete source ${src.name}`}
                className="px-2 py-1 bg-[#E50914] hover:bg-[#ff1b27] text-white cursor-pointer flex items-center justify-center focus:outline-none"
              >
                <Trash2 className="w-3.5 h-3.5" />
              </button>
              <span className="px-2.5 py-1 text-xs font-ud-semibold text-white/90 whitespace-nowrap max-w-[200px] truncate">
                {src.name} ({src.items.length})
              </span>
            </div>
          ))}
        </div>
      )}

      {customSourceNotice && (
        <div
          role="status"
          data-testid="netflix-custom-source-toast"
          className="absolute top-16 right-6 z-50 px-4 py-2 rounded-lg text-xs font-ud-bold text-white bg-black/90 border border-white/20 shadow-xl"
        >
          {customSourceNotice}
        </div>
      )}

      {/* Categories / Anime / Live TV Genre Filter Ribbon */}
      {activeTab === 'categories' && !selectedItem && (
        <div
          data-testid="netflix-genre-bar"
          className="shrink-0 flex items-center gap-2 overflow-x-auto no-scrollbar py-2 border-b border-white/10"
          style={{ paddingLeft: `${padX}px`, paddingRight: `${padX}px`, backgroundColor: '#19191E' }}
        >
          {GENRE_FILTERS.map((g) => {
            const active = activeGenre === g.id;
            return (
              <button
                key={g.id}
                ref={(el) => {
                  if (el && active && focusZone === 'genres') {
                    el.scrollIntoView({ block: 'nearest', inline: 'nearest', behavior: 'smooth' });
                  }
                }}
                type="button"
                data-testid={`netflix-genre-${g.id}`}
                onClick={() => switchSectionWithMemory('categories', g.id, 'genres')}
                className="px-3 py-1 rounded text-xs font-ud-semibold whitespace-nowrap cursor-pointer focus:outline-none shrink-0"
                style={{
                  backgroundColor: active && focusZone === 'genres' ? netflixRed : 'rgba(255,255,255,0.08)',
                  color: '#FFFFFF',
                  border: active
                    ? focusZone === 'genres'
                      ? '2px solid #FFFFFF'
                      : `2px solid ${netflixRed}`
                    : '2px solid transparent',
                }}
              >
                {g.label}
              </button>
            );
          })}
        </div>
      )}

      {activeTab === 'anime' && !selectedItem && (
        <div
          data-testid="netflix-anime-genre-bar"
          className="shrink-0 flex items-center gap-2 overflow-x-auto no-scrollbar py-2 border-b border-white/10"
          style={{ paddingLeft: `${padX}px`, paddingRight: `${padX}px`, backgroundColor: '#19191E' }}
        >
          {ANIME_GENRE_FILTERS.map((g) => {
            const active = activeAnimeGenre === g.id;
            return (
              <button
                key={g.id}
                ref={(el) => {
                  if (el && active && focusZone === 'genres') {
                    el.scrollIntoView({ block: 'nearest', inline: 'nearest', behavior: 'smooth' });
                  }
                }}
                type="button"
                data-testid={`netflix-anime-genre-${g.id}`}
                onClick={() => {
                  vibrateSoftToggle();
                  setActiveAnimeGenre(g.id);
                  setPage(1);
                  setFocusedIdx(0);
                  setFocusZone('grid');
                }}
                className="px-3 py-1 rounded text-xs font-ud-semibold whitespace-nowrap cursor-pointer focus:outline-none shrink-0"
                style={{
                  backgroundColor: active && focusZone === 'genres' ? netflixRed : 'rgba(255,255,255,0.08)',
                  color: '#FFFFFF',
                  border: active
                    ? focusZone === 'genres'
                      ? '2px solid #FFFFFF'
                      : `2px solid ${netflixRed}`
                    : '2px solid transparent',
                }}
              >
                {g.label}
              </button>
            );
          })}
        </div>
      )}

      {activeTab === 'liveTv' && !selectedItem && (
        <div
          data-testid="netflix-live-genre-bar"
          className="shrink-0 flex items-center gap-2 overflow-x-auto no-scrollbar py-2 border-b border-white/10"
          style={{ paddingLeft: `${padX}px`, paddingRight: `${padX}px`, backgroundColor: '#19191E' }}
        >
          {LIVE_TV_GENRES.map((g) => {
            const active = activeLiveGenre === g.id;
            return (
              <button
                key={g.id}
                ref={(el) => {
                  if (el && active && focusZone === 'genres') {
                    el.scrollIntoView({ block: 'nearest', inline: 'nearest', behavior: 'smooth' });
                  }
                }}
                type="button"
                data-testid={`netflix-live-genre-${g.id}`}
                onClick={() => {
                  vibrateSoftToggle();
                  setActiveLiveGenre(g.id);
                  setPage(1);
                  setFocusedIdx(0);
                  setFocusZone('grid');
                }}
                className="px-3 py-1 rounded text-xs font-ud-semibold whitespace-nowrap cursor-pointer focus:outline-none shrink-0"
                style={{
                  backgroundColor: active && focusZone === 'genres' ? '#10B981' : 'rgba(255,255,255,0.08)',
                  color: '#FFFFFF',
                  border: active
                    ? focusZone === 'genres'
                      ? '2px solid #FFFFFF'
                      : '2px solid #10B981'
                    : '2px solid transparent',
                }}
              >
                {g.label}
              </button>
            );
          })}
        </div>
      )}

      {/* Main Content: No-Scroll At-a-Glance Media Grid OR Game-Style In-Section Preview Window */}
      <div
        className={`flex-1 min-h-0 relative ${selectedItem ? 'overflow-y-auto no-scrollbar' : 'overflow-hidden'}`}
        style={{ paddingLeft: `${padX}px`, paddingRight: `${padX}px`, paddingTop: '12px', paddingBottom: '12px' }}
      >
        {selectedItem ? (
          <div data-testid="netflix-preview-page" className="flex flex-col md:flex-row gap-6 h-full">
            {/* Left / Top Preview Window (Click / A when selected -> Play/Pause Preview; Watch Fullscreen -> Stop Preview & Play Full Movie) */}
            <div className="md:w-[54%] flex flex-col gap-3 shrink-0">
              <div
                role="button"
                tabIndex={0}
                data-testid="netflix-preview-window"
                onClick={() => {
                  setDetailFocusZone('preview');
                  togglePreviewPlayback();
                }}
                onKeyDown={(e) => {
                  if (e.key === 'Enter' || e.key === ' ') {
                    e.preventDefault();
                    setDetailFocusZone('preview');
                    togglePreviewPlayback();
                  }
                }}
                className="relative w-full aspect-video rounded-xl overflow-hidden bg-black cursor-pointer group focus:outline-none transition-all"
                style={{
                  border: detailFocusZone === 'preview' ? '3px solid #FFFFFF' : `2px solid ${netflixRed}`,
                  boxShadow:
                    detailFocusZone === 'preview' ? '0 0 0 2px rgba(229,9,20,0.9)' : 'none',
                }}
              >
                <img
                  src={selectedItem.backdropUrl || selectedItem.posterUrl}
                  alt={selectedItem.title}
                  referrerPolicy="no-referrer"
                  className={`relative z-0 w-full h-full object-cover transition-opacity duration-500 ${
                    previewStream && previewPlaying && !fullscreenPlayerOpen && previewVideoReady
                      ? 'opacity-0'
                      : 'opacity-100'
                  }`}
                />
                {previewStream && previewPlaying && !fullscreenPlayerOpen && (
                  <div
                    className={`absolute inset-0 z-10 overflow-hidden transition-opacity duration-500 ${
                      previewVideoReady ? 'opacity-100' : 'opacity-0'
                    }`}
                  >
                    {previewStream.kind === 'youtube' && previewStream.youtubeId ? (
                      <iframe
                        ref={previewYtIframeRef}
                        key={`prev-${previewStream.youtubeId}`}
                        src={`https://www.youtube.com/embed/${previewStream.youtubeId}?autoplay=1&mute=1&controls=0&modestbranding=1&iv_load_policy=3&rel=0&playsinline=1&loop=1&playlist=${previewStream.youtubeId}&enablejsapi=1&origin=${encodeURIComponent(window.location.origin)}`}
                        title={`${selectedItem.title} Preview`}
                        onLoad={() => {
                          const win = previewYtIframeRef.current?.contentWindow;
                          win?.postMessage(JSON.stringify({ event: 'listening' }), '*');
                          win?.postMessage(JSON.stringify({ event: 'command', func: 'playVideo', args: [] }), '*');
                          startYoutubeFadeIn(win, previewMuted);
                          window.setTimeout(() => setPreviewVideoReady(true), 380);
                        }}
                        allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture"
                        className="w-full h-full border-0 scale-[1.12] pointer-events-none"
                      />
                    ) : (
                      <HlsVideoPlayer
                        src={previewStream.url}
                        kind={previewStream.kind === 'mp4' ? 'mp4' : 'hls'}
                        muted={previewMuted}
                        volume={0.55}
                        fadeVolume
                        fadeInOnReady
                        loop
                        autoPlay
                        onReady={() => setPreviewVideoReady(true)}
                        onError={() => {
                          setPreviewVideoReady(false);
                          setPreviewStream(null);
                        }}
                        wrapperClassName="w-full h-full"
                        className="w-full h-full object-cover pointer-events-none"
                      />
                    )}
                  </div>
                )}
                {/* Clean Cover Overlay Without Preview Playing Banner Text */}
                {previewStream ? (
                  <div
                    className="absolute inset-0 z-20 flex items-end justify-end p-3 pointer-events-none"
                    style={{
                      background:
                        'linear-gradient(180deg, rgba(0,0,0,0) 64%, rgba(0,0,0,0.58) 100%)',
                    }}
                  >
                    <div className="flex items-center gap-1.5 pointer-events-auto">
                      <button
                        type="button"
                        onClick={(ev) => {
                          ev.stopPropagation();
                          setPreviewMuted((m) => !m);
                        }}
                        className="inline-flex items-center gap-1 px-2.5 py-1 rounded-md text-xs font-ud-bold text-white bg-black/75 hover:bg-black cursor-pointer"
                      >
                        {previewMuted ? <VolumeX className="w-3.5 h-3.5" /> : <Volume2 className="w-3.5 h-3.5" />}
                        <span>{previewMuted ? 'Muted' : 'Audio'}</span>
                      </button>
                      <span
                        data-testid="netflix-preview-toggle"
                        className="inline-flex items-center gap-1.5 px-3 py-1 rounded-md text-xs font-ud-bold text-white"
                        style={{ backgroundColor: previewPlaying ? netflixRed : 'rgba(255,255,255,0.22)' }}
                      >
                        {previewPlaying ? <Pause className="w-3.5 h-3.5" /> : <Play className="w-3.5 h-3.5 fill-current" />}
                        <span>{previewPlaying ? 'Pause' : 'Play'}</span>
                      </span>
                    </div>
                  </div>
                ) : null}
              </div>

              {/* Action Buttons */}
              <div className="flex flex-wrap items-center gap-2">
                <button
                  type="button"
                  data-testid="netflix-watch-fullscreen"
                  onClick={handleWatchActivation}
                  className="inline-flex items-center gap-2 px-4 py-2.5 rounded-lg text-sm font-ud-bold text-white cursor-pointer focus:outline-none hover:opacity-90 transition-all duration-200"
                  style={{
                    backgroundColor: netflixRed,
                    border: detailFocusZone === 'fullscreen' ? '2px solid #FFFFFF' : '2px solid transparent',
                  }}
                >
                  <Play className="w-4 h-4 fill-current" />
                  <span>Watch</span>
                </button>

                <button
                  type="button"
                  data-testid="netflix-toggle-favorite"
                  onClick={() => toggleFavorite(selectedItem)}
                  className="inline-flex items-center gap-1.5 px-3.5 py-2.5 rounded-lg text-xs font-ud-semibold bg-white/10 hover:bg-white/20 text-white cursor-pointer focus:outline-none transition-all duration-200"
                  style={{
                    border: detailFocusZone === 'favorite' ? '2px solid #FFFFFF' : '2px solid transparent',
                  }}
                >
                  <Star
                    className={`w-4 h-4 ${isFavoriteItem(selectedItem) ? 'fill-amber-400 text-amber-400' : ''}`}
                  />
                  <span>{isFavoriteItem(selectedItem) ? 'Favorited' : 'Favorite'}</span>
                </button>

                <button
                  type="button"
                  data-testid="netflix-download-btn"
                  onClick={() => toggleDownloadItem(selectedItem)}
                  className="inline-flex items-center gap-1.5 px-3.5 py-2.5 rounded-lg text-xs font-ud-semibold bg-white/10 hover:bg-white/20 text-white cursor-pointer focus:outline-none transition-all duration-200"
                  style={{
                    border: detailFocusZone === 'download' ? '2px solid #FFFFFF' : '2px solid transparent',
                    backgroundColor: isDownloadedItem(selectedItem) ? 'rgba(16,185,129,0.22)' : 'rgba(255,255,255,0.1)',
                  }}
                >
                  {isDownloadedItem(selectedItem) ? (
                    <Check className="w-4 h-4 text-emerald-400" />
                  ) : (
                    <Download className="w-4 h-4" />
                  )}
                  <span>{isDownloadedItem(selectedItem) ? 'Downloaded' : 'Download'}</span>
                </button>

                <button
                  type="button"
                  onClick={() => {
                    vibrateSoftBump();
                    setSelectedItem(null);
                    setPreviewPlaying(false);
                  }}
                  className="px-3.5 py-2.5 rounded-lg text-xs font-ud-semibold bg-white/10 hover:bg-white/20 text-white cursor-pointer focus:outline-none transition-all duration-200"
                  style={{
                    border: detailFocusZone === 'back' ? '2px solid #FFFFFF' : '2px solid transparent',
                  }}
                >
                  Back
                </button>
              </div>
            </div>

            {/* Right Metadata, Synopsis, Servers & Series Episodes */}
            <div className="flex-1 min-w-0 flex flex-col gap-3 overflow-y-auto no-scrollbar pr-1">
              <div className="flex items-center gap-2 flex-wrap">
                <span
                  className="px-2.5 py-0.5 rounded text-[11px] font-ud-bold uppercase"
                  style={{ backgroundColor: netflixRed }}
                >
                  {`${selectedItem.mediaType === 'tvshows' ? 'Series' : 'Movie'} · ${
                    selectedItem.sourceLabel ||
                    formatProviderDisplayName(selectedItem.sourceProvider, selectedItem.channel)
                  }`}
                </span>
                {selectedItem.year && (
                  <span className="text-xs text-white/75 font-ud-semibold">{selectedItem.year}</span>
                )}
                {selectedItem.rating && (
                  <span className="text-xs font-ud-bold text-amber-400">★ {selectedItem.rating}</span>
                )}
                {selectedItem.runtime && (
                  <span className="text-xs text-white/75">{selectedItem.runtime}</span>
                )}
                {progressMap[selectedItem.id]?.timeSec >= 3 && (
                  <span
                    data-testid="netflix-detail-left-at"
                    className="inline-flex items-center gap-1 text-xs font-ud-bold text-emerald-400"
                  >
                    <Clock className="w-3.5 h-3.5" />
                    <span>Left at {formatPlayerTime(progressMap[selectedItem.id].timeSec)}</span>
                  </span>
                )}
              </div>

              <h2
                className="font-ud-bold leading-tight"
                style={{ fontSize: `${Math.max(20, Math.round(h * 0.04))}px` }}
              >
                {formatCleanMediaTitle(selectedItem.title, selectedItem.year).title}
              </h2>

              {(() => {
                const cleanGenres = cleanMediaGenres(selectedItem.genres, 3);
                if (cleanGenres.length === 0) return null;
                return (
                  <div
                    data-testid="netflix-detail-genres"
                    className="text-xs font-ud-semibold text-white/80 whitespace-nowrap truncate shrink-0"
                  >
                    {cleanGenres.join(' / ')}
                  </div>
                );
              })()}

              <div className="flex flex-col gap-1.5">
                <p className={`text-sm text-white/85 leading-relaxed ${descExpanded ? '' : 'line-clamp-3'}`}>
                  {detailLoading ? 'Loading streams & synopsis...' : selectedItem.overview}
                </p>
                {!detailLoading && (selectedItem.overview || '').trim().length > 90 && (
                  <button
                    type="button"
                    data-testid="netflix-see-more-btn"
                    onClick={() => {
                      vibrateSoftToggle();
                      setDetailFocusZone('seemore');
                      setDescExpanded((v) => !v);
                    }}
                    className="self-start px-2.5 py-0.5 rounded text-xs font-ud-bold text-white/90 hover:text-white bg-white/10 hover:bg-white/20 cursor-pointer focus:outline-none transition-colors shrink-0"
                    style={{
                      border:
                        detailFocusZone === 'seemore'
                          ? '2px solid #FFFFFF'
                          : '1px solid rgba(255,255,255,0.18)',
                    }}
                  >
                    {descExpanded ? 'See less' : 'See more'}
                  </button>
                )}
              </div>

              <div data-testid="netflix-audio-lang-selector" className="flex items-center gap-2 shrink-0 pt-0.5">
                <span className="text-[11px] font-ud-bold uppercase tracking-wider text-white/55 mr-1">
                  Audio
                </span>
                <button
                  type="button"
                  data-testid="netflix-audio-es"
                  onClick={() => selectAudioLanguage('es')}
                  className="px-3 py-1 rounded text-xs font-ud-bold cursor-pointer focus:outline-none transition-colors"
                  style={{
                    backgroundColor: audioLang === 'es' ? netflixRed : 'rgba(255,255,255,0.1)',
                    border: audioLang === 'es' ? '1.5px solid #FFFFFF' : '1.5px solid transparent',
                    color: '#FFFFFF',
                  }}
                >
                  Español
                </button>
                <button
                  type="button"
                  data-testid="netflix-audio-en"
                  onClick={() => selectAudioLanguage('en')}
                  className="px-3 py-1 rounded text-xs font-ud-bold cursor-pointer focus:outline-none transition-colors"
                  style={{
                    backgroundColor: audioLang === 'en' ? netflixRed : 'rgba(255,255,255,0.1)',
                    border: audioLang === 'en' ? '1.5px solid #FFFFFF' : '1.5px solid transparent',
                    color: '#FFFFFF',
                  }}
                >
                  English
                </button>
              </div>

              {/* Strictly 2 Single-Line Nintendo-Style Selectors Opening Spacious UserSelectOverlay Pickers */}
              {selectedItem.mediaType === 'tvshows' && (seasons.length > 0 || episodes.length > 0) && (
                <div data-testid="netflix-seasons-bar" className="flex flex-col gap-2 pt-1 shrink-0 relative">
                  <div>
                    <button
                      type="button"
                      data-testid={`netflix-season-${currentSeason}`}
                      onClick={() => {
                        vibrateSoftToggle();
                        setDetailFocusZone('season');
                        setSeasonOptionIdx(Math.max(0, seasons.indexOf(currentSeason)));
                        setSeasonMenuOpen(true);
                        setEpisodeMenuOpen(false);
                      }}
                      className="w-full h-10 px-3.5 rounded-lg flex items-center justify-between text-xs font-ud-bold text-white cursor-pointer focus:outline-none transition-all duration-200"
                      style={{
                        backgroundColor: '#111216',
                        border:
                          seasonMenuOpen || detailFocusZone === 'season'
                            ? '2px solid #FFFFFF'
                            : '1.5px solid rgba(255,255,255,0.2)',
                      }}
                    >
                      <span className="text-white/60 uppercase tracking-wider text-[11px]">Season</span>
                      <span className="flex items-center gap-2 text-white font-ud-bold">
                        <span>Season {currentSeason}</span>
                        <ChevronDown className="w-4 h-4" />
                      </span>
                    </button>
                  </div>

                  {episodes.length > 0 && (
                    <div>
                      <button
                        type="button"
                        data-testid="netflix-episode-dropdown"
                        onClick={() => {
                          vibrateSoftToggle();
                          setDetailFocusZone('episode');
                          const curIdx = episodes.findIndex((ep) => ep._id === activeEpisodeId);
                          setEpisodeOptionIdx(curIdx >= 0 ? curIdx : 0);
                          setEpisodeMenuOpen(true);
                          setSeasonMenuOpen(false);
                        }}
                        className="w-full h-10 px-3.5 rounded-lg flex items-center justify-between gap-3 text-xs font-ud-bold text-white cursor-pointer focus:outline-none transition-all duration-200"
                        style={{
                          backgroundColor: '#111216',
                          border:
                            episodeMenuOpen || detailFocusZone === 'episode'
                              ? '2px solid #FFFFFF'
                              : '1.5px solid rgba(255,255,255,0.2)',
                        }}
                      >
                        <span className="text-white/60 uppercase tracking-wider text-[11px] shrink-0">Episode</span>
                        <span className="flex items-center gap-2 min-w-0">
                          <span className="truncate">
                            {(() => {
                              const idx = episodes.findIndex((ep) => ep._id === activeEpisodeId);
                              const safeIdx = idx >= 0 ? idx : 0;
                              const curEp = episodes[safeIdx];
                              return curEp ? `${safeIdx + 1}. ${curEp.title}` : 'Select Episode';
                            })()}
                          </span>
                          <ChevronDown className="w-4 h-4 shrink-0" />
                        </span>
                      </button>
                    </div>
                  )}
                </div>
              )}
            </div>
          </div>
        ) : activeTab === 'liveTv' ? (
          liveChannelsLoading ? (
            <div className={`h-full grid gap-2 ${gridCols === 3 ? 'grid-cols-3 grid-rows-3' : 'grid-cols-4 grid-rows-4'}`}>
              {Array.from({ length: pageSize }).map((_, i) => (
                <div key={i} className="h-full min-h-0 rounded-lg bg-white/10 animate-pulse" />
              ))}
            </div>
          ) : pagedLiveChannels.length === 0 ? (
            <div className="flex flex-col items-center justify-center h-full gap-3 text-white/80">
              <Tv className="w-10 h-10 text-emerald-400" />
              {liveTvNeedsAuth ? (
                <form
                  onSubmit={submitWatchedAuth}
                  className="w-full max-w-sm rounded-xl bg-[#1A1C23] border border-white/15 p-5 flex flex-col gap-3 shadow-2xl"
                >
                  <div className="text-sm font-ud-bold text-white text-center">
                    Sign in to Watched.cx for Live TV &amp; Sports
                  </div>
                  <input
                    type="email"
                    value={watchedAuthEmail}
                    onChange={(e) => setWatchedAuthEmail(e.target.value)}
                    placeholder="Email address"
                    required
                    className="px-3 py-2 rounded-lg bg-black/50 border border-white/20 text-xs text-white focus:outline-none focus:border-emerald-400"
                  />
                  <input
                    type="password"
                    value={watchedAuthPassword}
                    onChange={(e) => setWatchedAuthPassword(e.target.value)}
                    placeholder="Password"
                    required
                    className="px-3 py-2 rounded-lg bg-black/50 border border-white/20 text-xs text-white focus:outline-none focus:border-emerald-400"
                  />
                  {watchedAuthError && (
                    <div className="text-xs text-red-400 text-center">{watchedAuthError}</div>
                  )}
                  <button
                    type="submit"
                    disabled={watchedAuthBusy}
                    className="py-2 rounded-lg text-xs font-ud-bold text-white bg-emerald-600 hover:bg-emerald-500 cursor-pointer disabled:opacity-50"
                  >
                    {watchedAuthBusy ? 'Connecting...' : 'Sign In & Load Channels'}
                  </button>
                </form>
              ) : (
                <div className="flex flex-col items-center gap-2.5">
                  <p className="text-sm font-ud-semibold text-white/65">
                    {liveChannelsAll.length === 0
                      ? 'Could not load live channels right now.'
                      : 'No live channels matched this filter.'}
                  </p>
                  <button
                    type="button"
                    onClick={() => void fetchLiveChannels(true)}
                    className="px-4 py-1.5 rounded-lg text-xs font-ud-bold text-white bg-emerald-600 hover:bg-emerald-500 cursor-pointer"
                  >
                    Retry Live Channels
                  </button>
                </div>
              )}
            </div>
          ) : (
            <div
              data-testid="netflix-live-grid"
              className={`h-full grid transition-all duration-200 ${
                gridCols === 2
                  ? 'grid-cols-2 grid-rows-1 gap-5'
                  : gridCols === 3
                    ? 'grid-cols-3 grid-rows-3 gap-2.5'
                    : 'grid-cols-4 grid-rows-4 gap-2'
              }`}
            >
              {pagedLiveChannels.slice(0, pageSize).map((ch, idx) => {
                const isFocused = focusZone === 'grid' && focusedIdx === idx;
                const isLiveFav = liveFavSet.has(ch.id);
                const epgInfo = liveEpgMap[ch.id];
                const bgArtwork = epgInfo?.posterUrl || ch.epgPosterUrl || ch.backdropUrl || ch.logoUrl;
                const hasLogoImg = Boolean(ch.logoUrl && !brokenLiveLogoIds[ch.id]);
                const programLabel = epgInfo?.programTitle || ch.epgTitle || ch.subtitle;
                return (
                  <button
                    key={ch.id}
                    type="button"
                    data-testid={`live-channel-card-${idx}`}
                    onMouseEnter={() => {
                      setFocusZone('grid');
                      setFocusedIdx(idx);
                    }}
                    onClick={() => openLiveChannelFullscreen(ch, false)}
                    className="relative flex flex-col h-full min-h-0 overflow-hidden rounded-lg text-left cursor-pointer focus:outline-none transition-transform duration-150"
                    style={{
                      backgroundColor: cardBg,
                      border: isFocused ? '3px solid #10B981' : '3px solid rgba(255,255,255,0.08)',
                    }}
                  >
                    <div className="relative w-full flex-1 min-h-0 bg-gradient-to-br from-[#131722] to-[#090B10] flex items-center justify-center overflow-hidden p-3">
                      {bgArtwork ? (
                        <img
                          src={bgArtwork}
                          alt=""
                          referrerPolicy="no-referrer"
                          className="absolute inset-0 w-full h-full object-cover blur-[2px] scale-105 opacity-45"
                        />
                      ) : null}
                      {hasLogoImg ? (
                        <img
                          src={ch.logoUrl}
                          alt={ch.title}
                          referrerPolicy="no-referrer"
                          onError={() =>
                            setBrokenLiveLogoIds((prev) => ({ ...prev, [ch.id]: true }))
                          }
                          className="relative z-10 max-h-[68%] max-w-[76%] object-contain drop-shadow-[0_2px_10px_rgba(0,0,0,0.9)]"
                        />
                      ) : (
                        <span className="relative z-10 px-2 text-center text-sm font-ud-bold text-white line-clamp-2 drop-shadow-[0_2px_8px_rgba(0,0,0,0.9)]">
                          {ch.title}
                        </span>
                      )}
                      <span
                        className="absolute top-1.5 left-1.5 z-20 px-2 py-0.5 rounded text-[10px] font-ud-bold text-white uppercase"
                        style={{ backgroundColor: ch.isLiveSport ? '#E50914' : '#059669' }}
                      >
                        {ch.isLiveSport ? 'LIVE SPORTS' : ch.genre}
                      </span>
                      <span
                        role="button"
                        aria-label={isLiveFav ? 'Unfavorite channel' : 'Favorite channel'}
                        onClick={(ev) => {
                          ev.stopPropagation();
                          toggleLiveFavorite(ch);
                        }}
                        className={`absolute top-1.5 right-1.5 z-20 p-1 rounded-full transition ${
                          isLiveFav
                            ? 'bg-black/75 text-[#E50914]'
                            : 'bg-black/50 text-white/55 hover:text-white'
                        }`}
                      >
                        <Heart className={`w-3.5 h-3.5 ${isLiveFav ? 'fill-current' : ''}`} />
                      </span>
                    </div>
                    <div className={`${gridCols === 4 ? 'px-2 py-1' : 'p-2'} flex flex-col gap-0.5 shrink-0`}>
                      {!hasLogoImg && (
                        <div className="text-xs font-ud-bold text-white line-clamp-1">{ch.title}</div>
                      )}
                      <div className="text-[11px] text-white/75 truncate">
                        {programLabel || ch.title}
                      </div>
                    </div>
                  </button>
                );
              })}
            </div>
          )
        ) : loading ? (
          <div className={`h-full grid gap-2 ${gridCols === 3 ? 'grid-cols-3 grid-rows-3' : 'grid-cols-4 grid-rows-4'}`}>
            {Array.from({ length: pageSize }).map((_, i) => (
              <div
                key={i}
                className="h-full min-h-0 rounded-lg bg-white/10 animate-pulse"
              />
            ))}
          </div>
        ) : items.length === 0 ? (
          <div className="flex flex-col items-center justify-center h-full gap-2 text-white/65">
            {activeTab === 'downloads' ? <Download className="w-9 h-9" /> : <Film className="w-9 h-9" />}
            <p className="text-sm font-ud-semibold text-center max-w-md">
              {activeTab === 'favorites'
                ? `No favorites matched${activeLetter !== 'All' ? ` under "${activeLetter}"` : ''}.`
                : activeTab === 'downloads'
                  ? `No offline downloads yet. Open any movie or series and choose Download to save it to ${downloadsLocation}.`
                  : `No titles found${activeLetter !== 'All' ? ` under "${activeLetter}"` : ''}. Try another letter or category.`}
            </p>
          </div>
        ) : gridCols === 2 ? (
          /* 2-Card Side-by-Side Carousel Zoom Mode with Zero Vertical Scroll */
          <div className="h-full flex flex-col justify-center overflow-hidden">
            <div className="flex items-center justify-between gap-3 h-full max-h-full">
              <button
                type="button"
                onClick={() => {
                  if (carouselPairIdx >= 2) {
                    setCarouselPairIdx((c) => Math.max(0, c - 2));
                    setFocusedIdx(0);
                  } else if (page > 1) {
                    setPage((p) => Math.max(1, p - 1));
                  }
                }}
                disabled={carouselPairIdx === 0 && page <= 1}
                className="p-2 rounded-full bg-white/10 hover:bg-white/20 disabled:opacity-30 cursor-pointer shrink-0"
                aria-label="Previous 2 titles"
              >
                <ChevronLeft className="w-5 h-5" />
              </button>

              <div
                data-testid="netflix-media-grid"
                className="flex-1 grid grid-cols-2 gap-5 transition-all duration-300 ease-out h-full py-2"
              >
                {items.slice(carouselPairIdx, carouselPairIdx + 2).map((item, idx) => {
                  const isFocused = focusZone === 'grid' && focusedIdx === idx;
                  const isFav = isFavoriteItem(item);
                  return (
                    <button
                      key={item.id}
                      type="button"
                      data-testid={`netflix-card-${idx}`}
                      onMouseEnter={() => {
                        setFocusZone('grid');
                        setFocusedIdx(idx);
                      }}
                      onClick={() => openPreview(item)}
                      className="relative flex flex-col h-full min-h-0 overflow-hidden rounded-xl text-left cursor-pointer focus:outline-none transition-all duration-300"
                      style={{
                        backgroundColor: cardBg,
                        transform: isFocused ? 'scale(1.015)' : 'scale(0.99)',
                        border: isFocused ? `3px solid ${netflixRed}` : '3px solid rgba(255,255,255,0.1)',
                      }}
                    >
                      <div className="relative w-full flex-1 min-h-0 bg-black overflow-hidden">
                        <img
                          src={item.backdropUrl || item.posterUrl}
                          alt={item.title}
                          referrerPolicy="no-referrer"
                          className="w-full h-full object-cover"
                        />
                        <span
                          className="absolute top-2 left-2 px-2.5 py-0.5 rounded text-xs font-ud-bold text-white uppercase"
                          style={{
                            backgroundColor:
                              item.sourceProvider === 'flicx'
                                ? '#10B981'
                                : item.sourceProvider === 'watched'
                                  ? '#14B8A6'
                                  : item.sourceProvider === 'bingebang'
                                      ? '#6366F1'
                                      : item.sourceProvider === 'levidia'
                                        ? '#F97316'
                                        : item.sourceProvider === 'custom'
                                          ? '#F59E0B'
                                          : item.sourceProvider === 'fanpelis'
                                            ? '#0EA5E9'
                                            : item.sourceProvider === 'combined'
                                              ? '#8B5CF6'
                                              : 'rgba(229,9,20,0.9)',
                          }}
                        >
                          {item.mediaType === 'tvshows' ? 'Series' : 'Movie'}
                        </span>
                        {progressMap[item.id]?.timeSec >= 3 && (
                          <span className="absolute bottom-2 left-2 px-2 py-0.5 rounded text-[11px] font-ud-bold bg-black/80 text-emerald-400 flex items-center gap-1">
                            <Clock className="w-3 h-3" />
                            <span>Left at {formatPlayerTime(progressMap[item.id].timeSec)}</span>
                          </span>
                        )}
                        {isFav && (
                          <span className="absolute top-2 right-2 p-1.5 rounded-full bg-black/75 text-amber-400">
                            <Star className="w-3.5 h-3.5 fill-current" />
                          </span>
                        )}
                      </div>
                      <div className="p-3.5 flex flex-col gap-1 shrink-0">
                        <div className="text-base font-ud-bold text-white line-clamp-1">
                          {formatCleanMediaTitle(item.title, item.year).title}
                        </div>
                        <div className="text-xs text-white/65 truncate">
                          {[
                            item.sourceLabel || formatProviderDisplayName(item.sourceProvider, item.channel),
                            item.year,
                            cleanMediaGenres(item.genres, 1)[0],
                          ]
                            .filter(Boolean)
                            .join(' · ')}
                        </div>
                      </div>
                    </button>
                  );
                })}
              </div>

              <button
                type="button"
                onClick={() => {
                  vibrateSoftToggle();
                  if (carouselPairIdx + 2 < items.length) {
                    setCarouselPairIdx((c) => c + 2);
                    setFocusedIdx(0);
                  } else if (page < totalPages || hasMore) {
                    setPage((p) => p + 1);
                  }
                }}
                disabled={carouselPairIdx + 2 >= items.length && page >= totalPages && !hasMore}
                className="p-2 rounded-full bg-white/10 hover:bg-white/20 disabled:opacity-30 cursor-pointer shrink-0"
                aria-label="Next 2 titles"
              >
                <ChevronRight className="w-5 h-5" />
              </button>
            </div>
          </div>
        ) : (
          <div
            data-testid="netflix-media-grid"
            className={`h-full grid transition-all duration-200 ${
              gridCols === 3 ? 'grid-cols-3 grid-rows-3 gap-2.5' : 'grid-cols-4 grid-rows-4 gap-2'
            }`}
          >
            {items.slice(0, pageSize).map((item, idx) => {
              const isFocused = focusZone === 'grid' && focusedIdx === idx;
              const isFav = isFavoriteItem(item);
              return (
                <button
                  key={item.id}
                  type="button"
                  data-testid={`netflix-card-${idx}`}
                  onMouseEnter={() => {
                    setFocusZone('grid');
                    setFocusedIdx(idx);
                  }}
                  onClick={() => openPreview(item)}
                  className="relative flex flex-col h-full min-h-0 overflow-hidden rounded-lg text-left cursor-pointer focus:outline-none transition-transform duration-150"
                  style={{
                    backgroundColor: cardBg,
                    border: isFocused ? `3px solid ${netflixRed}` : '3px solid rgba(255,255,255,0.08)',
                  }}
                >
                  <div className="relative w-full flex-1 min-h-0 bg-black overflow-hidden">
                    <img
                      src={item.backdropUrl || item.posterUrl}
                      alt={item.title}
                      referrerPolicy="no-referrer"
                      className="w-full h-full object-cover"
                    />
                    <span
                      className="absolute top-1.5 left-1.5 px-2 py-0.5 rounded text-[10px] font-ud-bold text-white uppercase"
                      style={{
                        backgroundColor:
                          item.sourceProvider === 'flicx'
                            ? '#10B981'
                            : item.sourceProvider === 'watched'
                              ? '#14B8A6'
                              : item.sourceProvider === 'bingebang'
                                  ? '#6366F1'
                                  : item.sourceProvider === 'levidia'
                                    ? '#F97316'
                                    : item.sourceProvider === 'custom'
                                      ? '#F59E0B'
                                      : item.sourceProvider === 'fanpelis'
                                        ? '#0EA5E9'
                                        : item.sourceProvider === 'combined'
                                          ? '#8B5CF6'
                                          : 'rgba(229,9,20,0.9)',
                      }}
                    >
                      {item.mediaType === 'tvshows' ? 'Series' : 'Movie'}
                    </span>
                    {progressMap[item.id]?.timeSec >= 3 && (
                      <span className="absolute bottom-1.5 left-1.5 px-1.5 py-0.5 rounded text-[10px] font-ud-bold bg-black/80 text-emerald-400 flex items-center gap-1">
                        <Clock className="w-2.5 h-2.5" />
                        <span>Left at {formatPlayerTime(progressMap[item.id].timeSec)}</span>
                      </span>
                    )}
                    {isFav && (
                      <span className="absolute top-1.5 right-1.5 p-1 rounded-full bg-black/75 text-amber-400">
                        <Star className="w-3 h-3 fill-current" />
                      </span>
                    )}
                  </div>
                  <div className={`${gridCols === 4 ? 'px-2 py-1' : 'p-2'} flex flex-col gap-0.5 shrink-0`}>
                    <div className="flex items-center justify-between gap-1">
                      <span className="text-xs font-ud-bold text-white line-clamp-1">
                        {formatCleanMediaTitle(item.title, item.year).title}
                      </span>
                      {activeTab === 'downloads' && (
                        <button
                          type="button"
                          onClick={(ev) => {
                            ev.stopPropagation();
                            toggleDownloadItem(item);
                          }}
                          title="Remove offline download"
                          className="p-1 rounded bg-white/10 hover:bg-red-500/80 text-white/80 hover:text-white cursor-pointer shrink-0"
                        >
                          <Trash2 className="w-3 h-3" />
                        </button>
                      )}
                    </div>
                    <div className="text-[11px] text-white/60 truncate">
                      {activeTab === 'downloads' && 'savedPath' in item
                        ? `${(item as DownloadedMediaItem).sizeLabel} · Offline Ready`
                        : [
                            item.sourceLabel || formatProviderDisplayName(item.sourceProvider, item.channel),
                            item.year,
                            cleanMediaGenres(item.genres, 1)[0],
                          ]
                            .filter(Boolean)
                            .join(' · ')}
                    </div>
                  </div>
                </button>
              );
            })}
          </div>
        )}
      </div>

      {/* A-Z Alphabet Filter Bar BELOW Grid with Page Arrows & Page Indicator */}
      {!selectedItem && (
        <div
          data-testid="netflix-alphabet-bar"
          className="shrink-0 py-1.5 flex items-center gap-2 border-t border-white/10"
          style={{
            paddingLeft: `${padX}px`,
            paddingRight: `${padX}px`,
            backgroundColor: '#151519',
            outline: focusZone === 'alphabet' ? `2px solid ${netflixRed}` : 'none',
          }}
        >
          <button
            type="button"
            data-testid="netflix-prev-page"
            disabled={page <= 1}
            onClick={() => {
              vibrateSoftToggle();
              setPage((p) => Math.max(1, p - 1));
            }}
            title="Previous Page"
            aria-label="Previous page"
            className="flex items-center justify-center w-7 h-7 rounded bg-white/10 hover:bg-white/20 disabled:opacity-35 text-white cursor-pointer shrink-0 focus:outline-none"
          >
            <ChevronLeft className="w-4 h-4" />
          </button>

          <div className="flex-1 flex items-center justify-between gap-0.5 overflow-x-auto no-scrollbar">
            {ESHOP_ALPHABET_LETTERS.map((ltr) => {
              const isSel = activeLetter === ltr;
              return (
                <button
                  key={ltr}
                  type="button"
                  data-testid={`netflix-letter-${ltr}`}
                  onClick={() => {
                    vibrateSoftToggle();
                    setActiveLetter(ltr);
                    setPage(1);
                    setFocusedIdx(0);
                  }}
                  className="px-1.5 py-0.5 rounded text-[11px] font-ud-bold cursor-pointer focus:outline-none transition-colors shrink-0"
                  style={{
                    backgroundColor: isSel ? netflixRed : 'transparent',
                    color: isSel ? '#FFFFFF' : '#9CA3AF',
                  }}
                >
                  {ltr}
                </button>
              );
            })}
          </div>

          <span
            data-testid="netflix-page-indicator"
            className="text-xs font-mono-tabular text-white/80 px-1.5 shrink-0"
          >
            Page {page} / {activeTab === 'liveTv' ? liveTotalPages : totalPages}
            {activeTab !== 'liveTv' && hasMore && page >= totalPages ? '+' : ''} ·{' '}
            {activeTab === 'liveTv' ? filteredLiveChannels.length : totalCount}
          </span>

          <button
            type="button"
            data-testid="netflix-next-page"
            disabled={activeTab === 'liveTv' ? page >= liveTotalPages : page >= totalPages && !hasMore}
            onClick={() => {
              vibrateSoftToggle();
              setPage((p) => p + 1);
            }}
            title="Next Page"
            aria-label="Next page"
            className="flex items-center justify-center w-7 h-7 rounded bg-white/10 hover:bg-white/20 disabled:opacity-35 text-white cursor-pointer shrink-0 focus:outline-none"
          >
            <ChevronRight className="w-4 h-4" />
          </button>
        </div>
      )}

      {/* Bottom Controller Help */}
      <footer
        className="shrink-0 border-t border-white/10"
        style={{ paddingLeft: `${padX}px`, paddingRight: `${padX}px`, backgroundColor: '#101013' }}
      >
        <div
          className="flex items-center justify-between"
          style={{ height: `${Math.max(40, Math.round(h * 0.082))}px` }}
        >
          <div className="flex items-center gap-3">
            <BottomControllerGlyph size={metrics.helpIconSize} color="#FFFFFF" />
          </div>

          <div className="flex items-center gap-5">
            {!selectedItem && (
              <button
                type="button"
                onClick={cycleGridZoom}
                className="flex items-center gap-1.5 cursor-pointer hover:opacity-80 focus:outline-none"
              >
                <SwitchPdfIcon
                  button="X"
                  size={Math.max(18, Math.round(metrics.helpIconSize * 0.62))}
                  fillColor="#FFFFFF"
                  cutoutColor="#101013"
                />
                <span className="text-xs font-ud-semibold">Grid</span>
              </button>
            )}

            <button
              type="button"
              onClick={() => {
                if (activeTab === 'liveTv' && focusZone === 'grid') {
                  const activeIdx = gridCols === 2 ? carouselPairIdx + focusedIdx : focusedIdx;
                  if (pagedLiveChannels[activeIdx]) toggleLiveFavorite(pagedLiveChannels[activeIdx]);
                } else {
                  vibrateSoftToggle();
                  setSearchKeyboardOpen(true);
                }
              }}
              className="flex items-center gap-1.5 cursor-pointer hover:opacity-80 focus:outline-none"
            >
              <SwitchPdfIcon
                button="Y"
                size={Math.max(18, Math.round(metrics.helpIconSize * 0.62))}
                fillColor="#FFFFFF"
                cutoutColor="#101013"
              />
              <span className="text-xs font-ud-semibold">
                {activeTab === 'liveTv' && focusZone === 'grid' ? 'Favorite' : 'Search'}
              </span>
            </button>

            <button
              type="button"
              onClick={() => {
                if (selectedItem) toggleFavorite(selectedItem);
                else if (activeTab === 'liveTv') {
                  const activeIdx = gridCols === 2 ? carouselPairIdx + focusedIdx : focusedIdx;
                  if (pagedLiveChannels[activeIdx]) toggleLiveFavorite(pagedLiveChannels[activeIdx]);
                } else {
                  const activeIdx = gridCols === 2 ? carouselPairIdx + focusedIdx : focusedIdx;
                  if (items[activeIdx]) toggleFavorite(items[activeIdx]);
                }
              }}
              className="flex items-center gap-1.5 cursor-pointer hover:opacity-80 focus:outline-none"
            >
              <span className="text-xs font-ud-semibold text-white/85">[F] Favorite</span>
            </button>

            <button
              type="button"
              data-testid="browser-back-button"
              onClick={() => {
                vibrateSoftBump();
                if (fullscreenPlayerOpen) {
                  if (selectedItem && hlsVideoRef.current) {
                    savePlaybackProgress(
                      selectedItem.id,
                      hlsVideoRef.current.currentTime,
                      hlsVideoRef.current.duration
                    );
                  }
                  setFullscreenPlayerOpen(false);
                } else if (selectedItem) {
                  setSelectedItem(null);
                  setPreviewPlaying(false);
                } else onClose();
              }}
              className="flex items-center gap-1.5 cursor-pointer hover:opacity-80 focus:outline-none"
            >
              <SwitchPdfIcon
                button="B"
                size={Math.max(18, Math.round(metrics.helpIconSize * 0.62))}
                fillColor="#FFFFFF"
                cutoutColor="#101013"
              />
              <span className="text-xs font-ud-semibold">Back</span>
            </button>

            <button
              type="button"
              onClick={() => {
                if (selectedItem) {
                  if (detailFocusZone === 'preview') togglePreviewPlayback();
                  else handleWatchActivation();
                } else if (items[gridCols === 2 ? carouselPairIdx + focusedIdx : focusedIdx]) {
                  openPreview(items[gridCols === 2 ? carouselPairIdx + focusedIdx : focusedIdx]);
                }
              }}
              className="flex items-center gap-1.5 cursor-pointer hover:opacity-80 focus:outline-none"
            >
              <SwitchPdfIcon
                button="A"
                size={Math.max(18, Math.round(metrics.helpIconSize * 0.62))}
                fillColor="#FFFFFF"
                cutoutColor="#101013"
              />
              <span className="text-xs font-ud-semibold">
                {selectedItem
                  ? detailFocusZone === 'preview'
                    ? previewPlaying
                      ? 'Pause Preview'
                      : 'Play Preview'
                    : 'Watch'
                  : 'Preview'}
              </span>
            </button>
          </div>
        </div>
      </footer>

      {/* Spacious Dark Nintendo UserSelectOverlay-Style Season Picker */}
      {selectedItem && seasonMenuOpen && seasons.length > 0 && (
        <div
          className="absolute inset-0 z-40 bg-black/55 backdrop-blur-sm flex items-end justify-center"
          onClick={() => setSeasonMenuOpen(false)}
        >
          <div
            className="w-full max-h-[60%] bg-[#22242A] border-t border-[#3B3F4A] flex flex-col"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="px-8 py-4 border-b border-[#3B3F4A] flex items-center justify-between">
              <h3 className="text-xl font-ud-bold text-[#F3F4F6]">Select Season</h3>
              <span className="text-xs font-ud-semibold text-[#9CA3AF]">A Select · B Cancel</span>
            </div>
            <div className="px-8 py-4 overflow-y-auto grid grid-cols-3 gap-3">
              {seasons.map((sNum, idx) => (
                <button
                  key={sNum}
                  ref={(el) => {
                    if (el && seasonOptionIdx === idx) {
                      el.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
                    }
                  }}
                  type="button"
                  onClick={() => {
                    vibrateSoftToggle();
                    setSeasonMenuOpen(false);
                    void changeSeason(sNum, true);
                  }}
                  className="px-4 py-3.5 rounded-lg text-left text-sm font-ud-bold flex items-center justify-between cursor-pointer transition-all duration-150"
                  style={{
                    backgroundColor: currentSeason === sNum ? netflixRed : '#2C2F37',
                    border: seasonOptionIdx === idx ? '2.5px solid #FFFFFF' : '1.5px solid #3B3F4A',
                    color: '#F3F4F6',
                  }}
                >
                  <span>Season {sNum}</span>
                  {currentSeason === sNum && <span className="text-[11px] uppercase">Active</span>}
                </button>
              ))}
            </div>
          </div>
        </div>
      )}

      {/* Spacious Dark Nintendo UserSelectOverlay-Style Episode Picker */}
      {selectedItem && episodeMenuOpen && episodes.length > 0 && (
        <div
          className="absolute inset-0 z-40 bg-black/55 backdrop-blur-sm flex items-end justify-center"
          onClick={() => setEpisodeMenuOpen(false)}
        >
          <div
            className="w-full max-h-[68%] bg-[#22242A] border-t border-[#3B3F4A] flex flex-col"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="px-8 py-4 border-b border-[#3B3F4A] flex items-center justify-between">
              <h3 className="text-xl font-ud-bold text-[#F3F4F6]">Season {currentSeason} · Episodes</h3>
              <span className="text-xs font-ud-semibold text-[#9CA3AF]">A Play · B Cancel</span>
            </div>
            <div className="px-8 py-4 overflow-y-auto flex flex-col gap-2">
              {episodes.map((ep, idx) => {
                const activeEp = activeEpisodeId === ep._id;
                return (
                  <button
                    key={ep._id}
                    ref={(el) => {
                      if (el && episodeOptionIdx === idx) {
                        el.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
                      }
                    }}
                    type="button"
                    onClick={() => {
                      vibrateAppLaunch();
                      setEpisodeMenuOpen(false);
                      setSeriesSelectionConfirmed(true);
                      void loadEpisodePlayer(ep._id, true);
                    }}
                    className="w-full px-4 py-3 rounded-lg text-left text-sm font-ud-semibold flex items-center justify-between gap-3 cursor-pointer transition-all duration-150 shrink-0"
                    style={{
                      backgroundColor: activeEp ? netflixRed : '#2C2F37',
                      border: episodeOptionIdx === idx ? '2.5px solid #FFFFFF' : '1.5px solid #3B3F4A',
                      color: '#F3F4F6',
                    }}
                  >
                    <span className="truncate">{idx + 1}. {ep.title}</span>
                    {activeEp && <Play className="w-4 h-4 fill-current shrink-0" />}
                  </button>
                );
              })}
            </div>
          </div>
        </div>
      )}

      {/* Centered Black Nintendo UserSelectOverlay-Style "Continue where you left?" Card */}
      {resumePromptState && (
        <div
          data-testid="netflix-resume-overlay"
          className="absolute inset-0 z-50 bg-black/70 backdrop-blur-md flex items-center justify-center p-6 animate-ns2-fade"
          onClick={() => setResumePromptState(null)}
        >
          <div
            className="w-full max-w-md rounded-2xl bg-[#0B0C10] border-2 border-[#3B3F4A] px-8 py-7 flex flex-col items-center text-center gap-4 shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            <h3 className="text-xl font-ud-bold text-white tracking-tight">
              Continue where you left?
            </h3>
            <div className="flex flex-col items-center gap-1">
              <div className="text-3xl font-mono-tabular font-ud-bold text-white tracking-wider">
                {formatPlayerTime(resumePromptState.timeSec)}
              </div>
              {resumePromptState.episodeLabel && (
                <div className="text-xs font-ud-semibold text-white/65">
                  {resumePromptState.episodeLabel}
                </div>
              )}
            </div>
            <div className="flex items-center justify-center gap-4 w-full pt-2">
              <button
                type="button"
                data-testid="netflix-resume-yes"
                onClick={() => confirmResumePrompt('yes')}
                onMouseEnter={() =>
                  setResumePromptState((cur) => (cur ? { ...cur, choice: 'yes' } : null))
                }
                className="min-w-[120px] px-6 py-2.5 rounded-lg text-sm font-ud-bold text-white cursor-pointer focus:outline-none transition-transform active:scale-95"
                style={{
                  backgroundColor: '#00A859',
                  border:
                    resumePromptState.choice === 'yes'
                      ? '3px solid #FFFFFF'
                      : '2px solid transparent',
                }}
              >
                Yes
              </button>
              <button
                type="button"
                data-testid="netflix-resume-no"
                onClick={() => confirmResumePrompt('no')}
                onMouseEnter={() =>
                  setResumePromptState((cur) => (cur ? { ...cur, choice: 'no' } : null))
                }
                className="min-w-[120px] px-6 py-2.5 rounded-lg text-sm font-ud-bold text-white cursor-pointer focus:outline-none transition-transform active:scale-95"
                style={{
                  backgroundColor: '#E60012',
                  border:
                    resumePromptState.choice === 'no'
                      ? '3px solid #FFFFFF'
                      : '2px solid transparent',
                }}
              >
                No
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Yes / No Confirmation Window Card to Delete Custom Source */}
      {deleteSourceConfirm && (
        <div
          data-testid="netflix-delete-source-overlay"
          className="absolute inset-0 z-50 bg-black/72 backdrop-blur-md flex items-center justify-center p-6 animate-ns2-fade"
          onClick={() => setDeleteSourceConfirm(null)}
        >
          <div
            className="w-full max-w-md rounded-2xl bg-[#101218] border-2 border-[#3B3F4A] px-8 py-7 flex flex-col items-center text-center gap-4 shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="w-11 h-11 rounded-full bg-[#E50914]/20 border border-[#E50914]/60 flex items-center justify-center text-[#E50914]">
              <Trash2 className="w-5 h-5" />
            </div>
            <h3 className="text-xl font-ud-bold text-white tracking-tight">
              Delete Custom Source?
            </h3>
            <div className="flex flex-col items-center gap-1 max-w-full">
              <div className="text-sm font-ud-bold text-white/95 truncate max-w-full">
                {deleteSourceConfirm.source.name}
              </div>
              <div className="text-xs text-white/55 truncate max-w-full">
                {deleteSourceConfirm.source.url}
              </div>
              <div className="text-xs text-white/70 mt-1">
                This will remove its streams and catalog entries from Netflix immediately.
              </div>
            </div>
            <div className="flex items-center justify-center gap-4 w-full pt-2">
              <button
                type="button"
                data-testid="netflix-delete-source-yes"
                onClick={() => confirmDeleteCustomSource(deleteSourceConfirm.source)}
                onMouseEnter={() =>
                  setDeleteSourceConfirm((cur) => (cur ? { ...cur, choice: 'yes' } : null))
                }
                className="min-w-[120px] px-6 py-2.5 rounded-lg text-sm font-ud-bold text-white cursor-pointer focus:outline-none transition-transform active:scale-95"
                style={{
                  backgroundColor: '#E50914',
                  border:
                    deleteSourceConfirm.choice === 'yes'
                      ? '3px solid #FFFFFF'
                      : '2px solid transparent',
                }}
              >
                Yes
              </button>
              <button
                type="button"
                data-testid="netflix-delete-source-no"
                onClick={() => setDeleteSourceConfirm(null)}
                onMouseEnter={() =>
                  setDeleteSourceConfirm((cur) => (cur ? { ...cur, choice: 'no' } : null))
                }
                className="min-w-[120px] px-6 py-2.5 rounded-lg text-sm font-ud-bold text-white cursor-pointer focus:outline-none transition-transform active:scale-95"
                style={{
                  backgroundColor: '#2C2F37',
                  border:
                    deleteSourceConfirm.choice === 'no'
                      ? '3px solid #FFFFFF'
                      : '2px solid transparent',
                }}
              >
                No
              </button>
            </div>
          </div>
        </div>
      )}

      {/* On-Screen Switch Keyboard Modal for Search */}
      {searchKeyboardOpen && (
        <SwitchKeyboardModal
          title="Search Movies & Series"
          initialValue={searchDraft}
          palette={palette}
          metrics={metrics}
          onConfirm={(val) => {
            const q = val.trim();
            setSearchDraft(q);
            setSearchKeyboardOpen(false);
            if (q) {
              setCommittedQuery(q);
              setActiveLetter('All');
              setActiveGenre('all');
              setActiveTab('search');
              setSelectedItem(null);
              setFullscreenPlayerOpen(false);
              setPage(1);
              setFocusZone('grid');
            }
          }}
          onClose={() => setSearchKeyboardOpen(false)}
        />
      )}

      {/* On-Screen Switch Keyboard Modal for Pasting / Adding Source URL */}
      {customSourceKeyboardOpen && (
        <SwitchKeyboardModal
          title="Add Source URL (Paste Link / M3U / Fli.cx / Watched)"
          initialValue=""
          placeholder="https://fli.cx/... or https://watched.cx/... or .m3u8"
          isUrlMode
          palette={palette}
          metrics={metrics}
          onConfirm={(val) => {
            setCustomSourceKeyboardOpen(false);
            void addCustomSourceUrl(val);
          }}
          onClose={() => setCustomSourceKeyboardOpen(false)}
        />
      )}

      {/* Flat Nintendo Switch Dark-Transparent Fullscreen Media Player + 4 Aspect Ratio Modes */}
      {fullscreenPlayerOpen && selectedItem && (
        <div
          data-testid="streaming-fullscreen-player"
          className="absolute inset-0 z-50 bg-black flex items-center justify-center overflow-hidden"
        >
          {/* Ambient Lightened Frosted Glass Backdrop Visible Around/Behind Video Bars */}
          {(selectedItem.backdropUrl || selectedItem.posterUrl) && (
            <div className="absolute inset-0 z-0 pointer-events-none overflow-hidden">
              <img
                src={selectedItem.backdropUrl || selectedItem.posterUrl}
                alt=""
                referrerPolicy="no-referrer"
                className={`w-full h-full object-cover scale-105 transition-all duration-700 ${
                  fsVideoReady || fsBackdropStage === 'playing'
                    ? fsAspectMode === 'framed'
                      ? 'blur-sm opacity-75'
                      : fsAspectMode === '16:9' || fsAspectMode === '1:1'
                        ? 'blur-md opacity-70'
                        : 'blur-sm opacity-20'
                    : fsBackdropStage === 'frosted'
                      ? 'blur-md opacity-75'
                      : 'blur-0 opacity-85'
                }`}
              />
              <div
                className="absolute inset-0 transition-opacity duration-700"
                style={{
                  background:
                    fsAspectMode === 'framed'
                      ? 'radial-gradient(circle at center, rgba(10,12,18,0.06) 40%, rgba(6,8,14,0.34) 100%)'
                      : 'radial-gradient(circle at center, rgba(10,12,18,0.08) 38%, rgba(6,8,14,0.42) 100%)',
                }}
              />
            </div>
          )}

          {/* Video Viewport with Reordered Aspect Ratios: 1) 16:9 Normal, 2) Stretch to fit, 3) Framed Top/Bottom Frosted Bars, 4) 1:1 */}
          <div className="relative z-10 w-full h-full flex items-center justify-center">
            {resolvedStream?.loading || (detailLoading && !activeFullscreenUrl) ? null : resolvedStream &&
              (resolvedStream.kind === 'hls' || resolvedStream.kind === 'mp4') ? (
              <div
                data-testid={`player-aspect-frame-${fsAspectMode}`}
                className={`relative flex items-center justify-center overflow-hidden transition-all duration-300 opacity-100 ${
                  fsAspectMode === '1:1'
                    ? 'aspect-square h-full max-w-full bg-transparent'
                    : fsAspectMode === '16:9'
                      ? 'aspect-video w-full max-w-full max-h-full bg-transparent'
                      : fsAspectMode === 'framed'
                        ? 'aspect-video w-full max-w-full max-h-[72%] border-y border-white/15 bg-black/25 shadow-2xl'
                        : 'w-full h-full'
                }`}
              >
                <video
                  ref={hlsVideoRef}
                  data-testid="streaming-hls-video"
                  autoPlay
                  playsInline
                  onTimeUpdate={() => {
                    if (!hlsVideoRef.current) return;
                    const t = hlsVideoRef.current.currentTime;
                    const dur = hlsVideoRef.current.duration;
                    setFsCurrentTime(t);
                    const now = Date.now();
                    if (selectedItem && now - lastProgressSaveMsRef.current >= 2000 && t >= 3) {
                      lastProgressSaveMsRef.current = now;
                      savePlaybackProgress(selectedItem.id, t, dur);
                    }
                  }}
                  onLoadedMetadata={() => {
                    const v = hlsVideoRef.current;
                    if (v && pendingSeekTimeRef.current !== null && pendingSeekTimeRef.current > 0) {
                      const seekTarget = pendingSeekTimeRef.current;
                      pendingSeekTimeRef.current = null;
                      v.currentTime = seekTarget;
                      setFsCurrentTime(seekTarget);
                    }
                  }}
                  onDurationChange={() => {
                    if (hlsVideoRef.current && Number.isFinite(hlsVideoRef.current.duration)) {
                      setFsDuration(hlsVideoRef.current.duration);
                    }
                  }}
                  onPlaying={() => {
                    setFsPlaying(true);
                    setFsVideoReady(true);
                    setFsBackdropStage('playing');
                  }}
                  onCanPlay={() => {
                    const v = hlsVideoRef.current;
                    if (v && pendingSeekTimeRef.current !== null && pendingSeekTimeRef.current > 0) {
                      const seekTarget = pendingSeekTimeRef.current;
                      pendingSeekTimeRef.current = null;
                      v.currentTime = seekTarget;
                      setFsCurrentTime(seekTarget);
                    }
                    setFsVideoReady(true);
                    setFsBackdropStage('playing');
                  }}
                  onPause={() => {
                    setFsPlaying(false);
                    if (selectedItem && hlsVideoRef.current) {
                      savePlaybackProgress(
                        selectedItem.id,
                        hlsVideoRef.current.currentTime,
                        hlsVideoRef.current.duration
                      );
                    }
                  }}
                  onEnded={() => {
                    void stepEpisode(1);
                  }}
                  onClick={(e) => {
                    e.stopPropagation();
                    const v = hlsVideoRef.current;
                    if (!v) return;
                    if (v.paused) {
                      v.play().catch(() => {});
                      setFsPlaying(true);
                    } else {
                      v.pause();
                      setFsPlaying(false);
                    }
                  }}
                  className={`w-full h-full bg-transparent ${
                    fsAspectMode === 'fill' ? 'object-fill' : 'object-contain'
                  }`}
                />
              </div>
            ) : (resolvedStream?.url || activeFullscreenUrl) ? (
              <div
                data-testid={`player-aspect-frame-${fsAspectMode}`}
                className={`relative flex items-center justify-center overflow-hidden transition-all duration-500 ${
                  fsVideoReady ? 'opacity-100' : 'opacity-0'
                } ${
                  fsAspectMode === '1:1'
                    ? 'aspect-square h-full max-w-full bg-transparent'
                    : fsAspectMode === '16:9'
                      ? 'aspect-video w-full max-w-full max-h-full bg-transparent'
                      : fsAspectMode === 'framed'
                        ? 'aspect-video w-full max-w-full max-h-[72%] border-y border-white/15 bg-black/25 shadow-2xl'
                        : 'w-full h-full'
                }`}
              >
                <iframe
                  ref={fsIframeRef}
                  src={resolvedStream?.url || activeFullscreenUrl}
                  title={`${selectedItem.title} Fullscreen Player`}
                  onError={() => {
                    if (!tryFailoverToAlternateServer()) {
                      setFsVideoReady(true);
                      setFsBackdropStage('playing');
                    }
                  }}
                  onLoad={() => {
                    setFsVideoReady(true);
                    setFsBackdropStage('playing');
                    fsIframeRef.current?.contentWindow?.postMessage(
                      JSON.stringify({ event: 'listening' }),
                      '*'
                    );
                  }}
                  allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share; fullscreen"
                  referrerPolicy="strict-origin-when-cross-origin"
                  allowFullScreen
                  className="w-full h-full border-0 bg-transparent"
                />
              </div>
            ) : null}
          </div>

          {/* Active Subtitle Cue Rendering */}
          {ccMode !== 'off' && activeSubtitleText && (
            <div
              data-testid="streaming-subtitle-overlay"
              className={`absolute inset-x-10 z-[27] pointer-events-none flex justify-center transition-all duration-200 ${
                fsControlsVisible || scrubDirection !== 0 ? 'bottom-36' : 'bottom-10'
              }`}
            >
              <div className="px-4 py-1.5 rounded-md bg-black/75 text-white text-center text-base sm:text-xl font-ud-semibold leading-snug whitespace-pre-line drop-shadow-[0_2px_8px_rgba(0,0,0,0.95)]">
                {activeSubtitleText}
              </div>
            </div>
          )}

          {/* Smooth Lightened Frosted Glass Scrim While Resolving / Switching */}
          <div
            className={`absolute inset-0 z-20 pointer-events-none backdrop-blur-md bg-black/15 transition-opacity duration-700 ${
              frostedTransition ||
              ((resolvedStream?.loading ||
                (detailLoading && !activeFullscreenUrl) ||
                Boolean(resolvedStream?.url || activeFullscreenUrl)) &&
                !fsVideoReady &&
                fsBackdropStage === 'frosted')
                ? 'opacity-100'
                : 'opacity-0'
            }`}
          />

          {/* Corner Vignettes + Bottom-Left "You're watching" Split Title/Info + Bottom-Right ParadiseTV Logo */}
          {(() => {
            const cleanMeta = formatCleanMediaTitle(selectedItem.title, selectedItem.year);
            const titleLines = splitMediaTitleLines(cleanMeta.title);
            const isSeries = selectedItem.mediaType === 'tvshows' && episodes.length > 0;
            const epIdx = isSeries ? episodes.findIndex((ep) => ep._id === activeEpisodeId) : -1;
            const safeEpIdx = epIdx >= 0 ? epIdx : 0;
            const activeEp = isSeries ? episodes[safeEpIdx] : null;
            const epLabel = activeEp
              ? `S${currentSeason} · E${safeEpIdx + 1}${activeEp.title ? ` — ${activeEp.title}` : ''}`
              : null;
            const infoVisible = (fsTitleOverlayVisible || !fsVideoReady) && fsOverlayFrostedIn;
            // Maintain ParadiseTV logo visible in corner whenever fullscreen playback is active
            const logoVisible = fsLogoOverlayVisible || fullscreenPlayerOpen;
            const resolvedLogo = detailLogoUrl || selectedItem.logoUrl;

            return (
              <div
                aria-hidden="true"
                className="absolute inset-0 z-[25] pointer-events-none opacity-100"
              >
                {/* Bottom-left radial vignette so bottom-left title sits crisply over video */}
                <div
                  className={`absolute inset-0 transition-opacity duration-700 ${
                    infoVisible ? 'opacity-100' : 'opacity-0'
                  }`}
                  style={{
                    background:
                      'radial-gradient(ellipse 75% 65% at 0% 100%, rgba(0,0,0,0.88) 0%, rgba(0,0,0,0.52) 42%, rgba(0,0,0,0.14) 68%, rgba(0,0,0,0) 90%)',
                  }}
                />
                {/* Bottom-right radial vignette for ParadiseTV intro; fades out cleanly leaving ONLY ParadiseTV corner logo */}
                <div
                  className={`absolute inset-0 transition-opacity duration-700 ${
                    infoVisible ? 'opacity-100' : 'opacity-0'
                  }`}
                  style={{
                    background:
                      'radial-gradient(ellipse 68% 58% at 100% 100%, rgba(0,0,0,0.88) 0%, rgba(0,0,0,0.5) 42%, rgba(0,0,0,0.14) 68%, rgba(0,0,0,0) 90%)',
                  }}
                />

                {/* Bottom-Left Title / Official Artwork Logo & Metadata Overlay */}
                <div
                  data-testid="paradise-tv-lower-third"
                  className={`absolute left-8 sm:left-10 max-w-[66%] flex flex-col items-start text-left transition-all duration-700 ease-out ${
                    fsControlsVisible || scrubDirection !== 0 ? 'bottom-36' : 'bottom-7'
                  } ${
                    infoVisible
                      ? 'opacity-100 blur-0 translate-y-0 scale-100'
                      : 'opacity-0 blur-md translate-y-2 scale-[0.98]'
                  }`}
                >
                  <div className="text-xs sm:text-sm font-ud-bold uppercase tracking-[0.22em] text-white/80 mb-1.5 drop-shadow-[0_1px_6px_rgba(0,0,0,0.9)]">
                    You&rsquo;re watching
                  </div>
                  {resolvedLogo ? (
                    <img
                      src={resolvedLogo}
                      alt={cleanMeta.title}
                      referrerPolicy="no-referrer"
                      data-testid="watched-title-logo"
                      className="max-h-20 sm:max-h-24 w-auto max-w-[340px] object-contain mb-1.5 drop-shadow-[0_3px_16px_rgba(0,0,0,0.92)]"
                    />
                  ) : (
                    <>
                      <h2 className="font-ud-bold font-bold text-white text-3xl sm:text-5xl leading-[1.02] tracking-[-0.03em] drop-shadow-[0_3px_16px_rgba(0,0,0,0.92)]">
                        {titleLines.mainLine}
                      </h2>
                      {titleLines.subLine && (
                        <div className="mt-0.5 font-ud-semibold text-white/90 text-lg sm:text-2xl leading-snug tracking-[-0.01em] drop-shadow-[0_2px_10px_rgba(0,0,0,0.9)]">
                          {titleLines.subLine}
                        </div>
                      )}
                    </>
                  )}
                  <div className="mt-1.5 flex flex-wrap items-center gap-x-2.5 gap-y-0.5 text-xs sm:text-sm font-ud-medium text-white/75 drop-shadow-[0_2px_8px_rgba(0,0,0,0.9)]">
                    {cleanMeta.year && <span>{cleanMeta.year}</span>}
                    {cleanMeta.year && epLabel && <span className="text-white/45">•</span>}
                    {epLabel && (
                      <span data-testid="fullscreen-episode-label" className="text-white/85">
                        {epLabel}
                      </span>
                    )}
                  </div>
                </div>

                {/* Bottom-Right ParadiseTV Logo (Pinned Visible Throughout Playback) */}
                <div
                  className={`absolute right-8 sm:right-10 transition-all duration-700 ease-out ${
                    fsControlsVisible || scrubDirection !== 0 ? 'bottom-36' : 'bottom-7'
                  } ${
                    logoVisible
                      ? 'opacity-100 blur-0 translate-y-0 scale-100'
                      : 'opacity-0 blur-md translate-y-2 scale-[0.98]'
                  }`}
                >
                  <img
                    src="/assets/paradise-tv-logo.png"
                    alt="ParadiseTV"
                    data-testid="paradise-tv-logo"
                    className="h-16 sm:h-20 w-auto object-contain select-none drop-shadow-[0_3px_14px_rgba(0,0,0,0.9)]"
                  />
                </div>
              </div>
            );
          })()}

          {/* Flat Dark UserSelectOverlay-Style Media Controls Overlay */}
          {fullscreenPlayerOpen && (
            <div
              className={`absolute inset-x-0 bottom-0 z-30 transition-opacity duration-300 ease-out ${
                fsControlsVisible || scrubDirection !== 0 ? 'opacity-100' : 'opacity-0 pointer-events-none'
              }`}
              onClick={(e) => e.stopPropagation()}
            >
              <div className="w-full bg-[#22242A]/95 border-t border-[#3B3F4A] px-8 py-4 flex flex-col gap-3">
                {/* Row 1: Scrubber + Start - End Time (native HLS/MP4 streams) */}
                {(resolvedStream?.kind === 'hls' || resolvedStream?.kind === 'mp4') && (
                  <div className="flex items-center gap-3">
                    <span className="text-xs font-mono-tabular text-white w-12 text-right shrink-0">
                      {formatPlayerTime(fsCurrentTime)}
                    </span>
                    <input
                      type="range"
                      min={0}
                      max={fsDuration || 100}
                      value={fsCurrentTime}
                      onChange={(e) => {
                        const val = Number(e.target.value);
                        if (hlsVideoRef.current) hlsVideoRef.current.currentTime = val;
                        setFsCurrentTime(val);
                        bumpFsOsd();
                      }}
                      className="flex-1 h-2 bg-white/25 rounded-full appearance-none cursor-pointer accent-white"
                    />
                    <span className="text-xs font-mono-tabular text-white/75 w-12 shrink-0">
                      {formatPlayerTime(fsDuration)}
                    </span>
                  </div>
                )}

                {/* Row 2: Big Flat Nintendo Black Buttons with Clear D-Pad Focus Ring */}
                <div className="flex items-center justify-between gap-3">
                  <div className="flex items-center gap-2.5">
                    {((selectedItem.mediaType === 'tvshows' && episodes.length > 1) || items.length > 1) && (
                      <button
                        type="button"
                        data-testid="streaming-prev-btn"
                        onClick={() => {
                          setFsFocusedControl('prevEp');
                          void stepEpisode(-1);
                          bumpFsOsd();
                        }}
                        className={`h-11 px-3.5 rounded-lg bg-[#111216] flex items-center justify-center text-white cursor-pointer focus:outline-none transition ${
                          fsFocusedControl === 'prevEp'
                            ? 'border-2 border-white ring-2 ring-white/70 bg-black'
                            : 'border border-white/25 hover:border-white'
                        }`}
                        aria-label="Previous"
                      >
                        <SkipBack className="w-5 h-5" />
                      </button>
                    )}

                    <button
                      type="button"
                      data-testid="streaming-rw-btn"
                      onPointerDown={() => {
                        setFsFocusedControl('rw');
                        if (hlsVideoRef.current) {
                          startCassetteScrub(-1);
                        } else if (fsIframeRef.current?.contentWindow) {
                          const nextT = Math.max(0, fsCurrentTime - 10);
                          setFsCurrentTime(nextT);
                          fsIframeRef.current.contentWindow.postMessage(
                            JSON.stringify({ event: 'command', func: 'seekTo', args: [nextT, true] }),
                            '*'
                          );
                        }
                        bumpFsOsd();
                      }}
                      onPointerUp={stopCassetteScrub}
                      onPointerLeave={stopCassetteScrub}
                      onPointerCancel={stopCassetteScrub}
                      className={`h-11 px-4 rounded-lg flex items-center justify-center text-white cursor-pointer focus:outline-none transition ${
                        fsFocusedControl === 'rw' && scrubDirection !== -1 ? 'ring-2 ring-white/70' : ''
                      }`}
                      style={{
                        backgroundColor: scrubDirection === -1 ? netflixRed : '#111216',
                        border:
                          scrubDirection === -1 || fsFocusedControl === 'rw'
                            ? '2px solid #FFFFFF'
                            : '1.5px solid rgba(255,255,255,0.25)',
                      }}
                      aria-label="Cassette Rewind (L2)"
                    >
                      <Rewind className="w-5 h-5" />
                    </button>

                    <button
                      type="button"
                      data-testid="streaming-play-pause-btn"
                      onClick={() => {
                        setFsFocusedControl('playPause');
                        toggleFsPlayPause();
                        bumpFsOsd();
                      }}
                      className={`h-11 w-16 rounded-lg bg-[#111216] flex items-center justify-center text-white cursor-pointer focus:outline-none hover:bg-black transition ${
                        fsFocusedControl === 'playPause'
                          ? 'border-2 border-white ring-2 ring-white/75'
                          : 'border border-white/40'
                      }`}
                      aria-label={fsPlaying ? 'Pause' : 'Play'}
                    >
                      {fsPlaying ? <Pause className="w-5 h-5" /> : <Play className="w-5 h-5 fill-current" />}
                    </button>

                    <button
                      type="button"
                      data-testid="streaming-ff-btn"
                      onPointerDown={() => {
                        setFsFocusedControl('ff');
                        if (hlsVideoRef.current) {
                          startCassetteScrub(1);
                        } else if (fsIframeRef.current?.contentWindow) {
                          const nextT = Math.max(0, fsCurrentTime + 10);
                          setFsCurrentTime(nextT);
                          fsIframeRef.current.contentWindow.postMessage(
                            JSON.stringify({ event: 'command', func: 'seekTo', args: [nextT, true] }),
                            '*'
                          );
                        }
                        bumpFsOsd();
                      }}
                      onPointerUp={stopCassetteScrub}
                      onPointerLeave={stopCassetteScrub}
                      onPointerCancel={stopCassetteScrub}
                      className={`h-11 px-4 rounded-lg flex items-center justify-center text-white cursor-pointer focus:outline-none transition ${
                        fsFocusedControl === 'ff' && scrubDirection !== 1 ? 'ring-2 ring-white/70' : ''
                      }`}
                      style={{
                        backgroundColor: scrubDirection === 1 ? netflixRed : '#111216',
                        border:
                          scrubDirection === 1 || fsFocusedControl === 'ff'
                            ? '2px solid #FFFFFF'
                            : '1.5px solid rgba(255,255,255,0.25)',
                      }}
                      aria-label="Cassette Fast Forward (R2)"
                    >
                      <FastForward className="w-5 h-5" />
                    </button>

                    {((selectedItem.mediaType === 'tvshows' && episodes.length > 1) || items.length > 1) && (
                      <button
                        type="button"
                        data-testid="streaming-next-btn"
                        onClick={() => {
                          setFsFocusedControl('nextEp');
                          void stepEpisode(1);
                          bumpFsOsd();
                        }}
                        className={`h-11 px-3.5 rounded-lg bg-[#111216] flex items-center justify-center text-white cursor-pointer focus:outline-none transition ${
                          fsFocusedControl === 'nextEp'
                            ? 'border-2 border-white ring-2 ring-white/70 bg-black'
                            : 'border border-white/25 hover:border-white'
                        }`}
                        aria-label="Next"
                      >
                        <SkipForward className="w-5 h-5" />
                      </button>
                    )}

                    <span className="text-xs font-ud-semibold text-white/85 truncate max-w-[220px] ml-1">
                      {formatCleanMediaTitle(selectedItem.title, selectedItem.year).title}
                    </span>
                  </div>

                  <div className="flex items-center gap-2 shrink-0">
                    {/* Audio Language 2-Button Toggle */}
                    <div className="flex items-center rounded-lg overflow-hidden border border-white/25 bg-[#111216]">
                      <button
                        type="button"
                        data-testid="osd-audio-es"
                        onClick={() => {
                          selectAudioLanguage('es');
                          bumpFsOsd();
                        }}
                        className="h-11 px-2.5 text-xs font-ud-bold cursor-pointer focus:outline-none"
                        style={{
                          backgroundColor: audioLang === 'es' ? netflixRed : 'transparent',
                          color: '#FFFFFF',
                        }}
                      >
                        ES
                      </button>
                      <button
                        type="button"
                        data-testid="osd-audio-en"
                        onClick={() => {
                          selectAudioLanguage('en');
                          bumpFsOsd();
                        }}
                        className="h-11 px-2.5 text-xs font-ud-bold cursor-pointer focus:outline-none"
                        style={{
                          backgroundColor: audioLang === 'en' ? netflixRed : 'transparent',
                          color: '#FFFFFF',
                        }}
                      >
                        EN
                      </button>
                    </div>

                    {/* CC Subtitles Button: Off -> EN -> ES -> Off */}
                    <button
                      type="button"
                      data-testid="streaming-cc-toggle"
                      onClick={() => {
                        setFsFocusedControl('cc');
                        cycleCcMode();
                        bumpFsOsd();
                      }}
                      className={`h-11 px-3 rounded-lg flex items-center justify-center text-xs font-ud-bold text-white cursor-pointer focus:outline-none shrink-0 transition ${
                        fsFocusedControl === 'cc'
                          ? 'border-2 border-white ring-2 ring-white/70'
                          : 'border border-white/25 hover:border-white'
                      }`}
                      style={{
                        backgroundColor: ccMode !== 'off' ? netflixRed : '#111216',
                      }}
                      aria-label="Toggle Subtitles (CC)"
                      title={
                        ccMode === 'off'
                          ? 'CC: Off'
                          : ccMode === 'en'
                            ? 'CC: English'
                            : 'CC: Español'
                      }
                    >
                      {ccMode === 'off' ? 'CC' : ccMode === 'en' ? 'CC · EN' : 'CC · ES'}
                    </button>

                    {/* Single In-Place Cycling Aspect Ratio Icon (No Text) */}
                    <button
                      type="button"
                      data-testid="streaming-aspect-toggle"
                      onClick={() => {
                        setFsFocusedControl('aspect');
                        cycleAspectMode();
                        bumpFsOsd();
                      }}
                      className={`h-11 w-11 rounded-lg bg-[#111216] flex items-center justify-center text-white cursor-pointer focus:outline-none shrink-0 transition ${
                        fsFocusedControl === 'aspect'
                          ? 'border-2 border-white ring-2 ring-white/70 bg-black'
                          : 'border border-white/25 hover:border-white'
                      }`}
                      aria-label="Cycle Aspect Ratio"
                      title={fsAspectMode}
                    >
                      {fsAspectMode === '16:9' ? (
                        <RectangleHorizontal className="w-5 h-5" />
                      ) : fsAspectMode === '1:1' ? (
                        <Square className="w-5 h-5" />
                      ) : fsAspectMode === 'framed' ? (
                        <Minimize className="w-5 h-5" />
                      ) : (
                        <Maximize className="w-5 h-5" />
                      )}
                    </button>
                  </div>
                </div>
              </div>
            </div>
          )}
        </div>
      )}

      {/* Fullscreen Live TV / Live Sports TV Mode with Seamless Left/Right Channel Zapping & EPG Artwork */}
      {liveTvFullscreenOpen && activeLiveChannel && (() => {
        const activeEpg = liveEpgMap[activeLiveChannel.id];
        const epgPoster =
          activeEpg?.posterUrl ||
          activeLiveChannel.epgPosterUrl ||
          activeLiveChannel.backdropUrl ||
          activeLiveChannel.logoUrl;
        const epgProgram = activeEpg?.programTitle || activeLiveChannel.epgTitle || activeLiveChannel.subtitle;
        const epgTime = activeEpg?.timeRange || activeLiveChannel.epgTimeRange || '';
        const epgDesc = activeEpg?.programDescription || activeLiveChannel.epgDescription || '';
        const hasLogoImg = Boolean(activeLiveChannel.logoUrl && !brokenLiveLogoIds[activeLiveChannel.id]);
        const isLiveFav = liveFavSet.has(activeLiveChannel.id);

        return (
          <div
            data-testid="live-tv-fullscreen-player"
            onClick={() => showLiveChannelBanner()}
            className="absolute inset-0 z-50 bg-black flex items-center justify-center overflow-hidden"
          >
            {epgPoster ? (
              <div className="absolute inset-0 z-0 pointer-events-none overflow-hidden">
                <img
                  src={epgPoster}
                  alt=""
                  referrerPolicy="no-referrer"
                  className="w-full h-full object-cover scale-110 blur-xl opacity-50"
                />
                <div className="absolute inset-0 bg-black/35" />
              </div>
            ) : null}

            <div
              className={`relative z-10 flex items-center justify-center overflow-hidden transition-all duration-300 ${
                fsAspectMode === '1:1'
                  ? 'aspect-square h-full max-w-full'
                  : fsAspectMode === '16:9'
                    ? 'aspect-video w-full max-w-full max-h-full'
                    : fsAspectMode === 'framed'
                      ? 'aspect-video w-full max-w-full max-h-[72%] border-y border-white/15 bg-black/25 shadow-2xl'
                      : 'w-full h-full'
              }`}
            >
              <video
                ref={liveVideoRef}
                data-testid="live-tv-hls-video"
                autoPlay
                playsInline
                onPlaying={() => setLiveChannelReady(true)}
                onCanPlay={() => setLiveChannelReady(true)}
                className={`w-full h-full bg-transparent ${
                  fsAspectMode === 'fill' ? 'object-fill' : 'object-contain'
                }`}
              />
            </div>

            {/* Fast Frosted Glass Zapping Transition Scrim (Never hides video once playing) */}
            <div
              className={`absolute inset-0 z-20 pointer-events-none backdrop-blur-xl bg-black/25 transition-opacity duration-200 ${
                liveZapTransition || !liveChannelReady ? 'opacity-100' : 'opacity-0'
              }`}
            />

            {/* Seamless Left/Right Zapping Hint & Channel Banner (Fades Cleanly After 3.8s; ParadiseTV Watermark Always Stays) */}
            <div aria-hidden="true" className="absolute inset-0 z-[25] pointer-events-none">
              <div
                className={`absolute left-8 sm:left-10 bottom-7 max-w-[66%] flex flex-col items-start text-left transition-all duration-300 ${
                  liveBannerVisible || !liveChannelReady || liveZapTransition
                    ? 'opacity-100 translate-y-0'
                    : 'opacity-0 translate-y-2'
                }`}
              >
                <div className="flex items-center gap-2 mb-2">
                  <span
                    className="px-2 py-0.5 rounded text-[11px] font-ud-bold uppercase tracking-wider text-white"
                    style={{ backgroundColor: activeLiveChannel.isLiveSport ? '#E50914' : '#059669' }}
                  >
                    {activeLiveChannel.isLiveSport ? 'LIVE SPORTS' : 'LIVE TV'}
                  </span>
                  {epgTime && (
                    <span className="px-2 py-0.5 rounded text-[11px] font-ud-bold bg-black/65 text-emerald-300">
                      {epgTime}
                    </span>
                  )}
                  <span
                    className={`flex items-center gap-1 px-2 py-0.5 rounded text-[11px] font-ud-bold ${
                      isLiveFav ? 'bg-[#E50914]/90 text-white' : 'bg-black/55 text-white/80'
                    }`}
                  >
                    <Heart className={`w-3 h-3 ${isLiveFav ? 'fill-current' : ''}`} />
                    <span>{isLiveFav ? 'Favorited (Y)' : 'Y Favorite'}</span>
                  </span>
                  <span className="text-xs font-ud-semibold text-white/75 uppercase tracking-wider">
                    Left / Right Switch · B Back
                  </span>
                </div>
                <div className="flex items-center gap-4">
                  {hasLogoImg ? (
                    <img
                      src={activeLiveChannel.logoUrl}
                      alt={activeLiveChannel.title}
                      referrerPolicy="no-referrer"
                      onError={() =>
                        setBrokenLiveLogoIds((prev) => ({ ...prev, [activeLiveChannel.id]: true }))
                      }
                      className="h-14 sm:h-16 w-auto max-w-[190px] object-contain drop-shadow-[0_2px_12px_rgba(0,0,0,0.95)]"
                    />
                  ) : (
                    <h2 className="font-ud-bold text-white text-2xl sm:text-4xl leading-tight drop-shadow-[0_2px_12px_rgba(0,0,0,0.9)]">
                      {activeLiveChannel.title}
                    </h2>
                  )}
                  <div className="min-w-0">
                    {epgProgram && (
                      <div className="font-ud-bold text-white text-base sm:text-xl leading-snug drop-shadow-[0_2px_10px_rgba(0,0,0,0.95)] truncate max-w-[460px]">
                        {epgProgram}
                      </div>
                    )}
                    {epgDesc && (
                      <div className="text-xs text-white/75 line-clamp-1 max-w-[460px] drop-shadow-[0_1px_6px_rgba(0,0,0,0.9)]">
                        {epgDesc}
                      </div>
                    )}
                  </div>
                </div>
              </div>

              <div className="absolute right-8 sm:right-10 bottom-7 opacity-100">
                <img
                  src="/assets/paradise-tv-logo.png"
                  alt="ParadiseTV"
                  data-testid="live-tv-paradise-logo"
                  className="h-16 sm:h-20 w-auto object-contain select-none drop-shadow-[0_3px_14px_rgba(0,0,0,0.9)]"
                />
              </div>
            </div>
          </div>
        );
      })()}
    </div>
  );
}
