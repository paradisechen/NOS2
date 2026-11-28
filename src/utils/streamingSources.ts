import type { LaMovieMediaItem, LiveTvChannelItem, SubtitleTrackItem } from '../types/skyline.ts';
import { cleanMediaGenres, MOVIEDECK_TMDB_API_BASE, MOVIEDECK_TMDB_API_KEY, parseMovieDeckTmdbItems, type RawTmdbMediaItem } from './moviedeckParser.ts';
import { isSafeExternalHttpUrl } from './browserHelper.ts';
import { normalizeWatchedChannelGenre, sortLiveTvChannels } from './watchedParser.ts';

const DEFAULT_UA =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';

export const FLICX_ORIGIN = 'https://fli.cx';
export const BINGEBANG_ORIGIN = 'https://bingebang.sx';
export const LEVIDIA_ORIGIN = 'https://www.levidia.ch';
export const SPACEDOM_ORIGIN = 'https://spacedom.live';
export const VDRK_SUB_BASE = 'https://sub.vdrk.site/v2';

export interface RedirectChainResult {
  finalUrl: string;
  status: number;
  html: string;
  cookies: string;
}

function mergeCookieStrings(existing: string, incomingSetCookies: string[]): string {
  const jar = new Map<string, string>();
  for (const part of existing.split(';')) {
    const eq = part.indexOf('=');
    if (eq > 0) {
      jar.set(part.slice(0, eq).trim(), part.slice(eq + 1).trim());
    }
  }
  for (const raw of incomingSetCookies) {
    const first = String(raw || '').split(';')[0].trim();
    const eq = first.indexOf('=');
    if (eq > 0) {
      jar.set(first.slice(0, eq).trim(), first.slice(eq + 1).trim());
    }
  }
  return Array.from(jar.entries())
    .map(([k, v]) => `${k}=${v}`)
    .join('; ');
}

function getResponseSetCookies(res: Response): string[] {
  const hdrs = res.headers as Headers & { getSetCookie?: () => string[] };
  if (typeof hdrs.getSetCookie === 'function') {
    return hdrs.getSetCookie();
  }
  const single = res.headers.get('set-cookie');
  return single ? single.split(/,(?=\s*[A-Za-z0-9_.-]+=)/) : [];
}

function extractJsOrMetaRedirect(html: string, baseUrl: string): string | null {
  if (!html) return null;
  const metaMatch = html.match(
    /<meta[^>]+http-equiv=["']?refresh["']?[^>]+content=["']?\s*\d*\s*;\s*url=([^"'\s>]+)/i
  );
  const jsMatch =
    html.match(/location\.(?:replace|assign)\(\s*["']([^"']+)["']\s*\)/i) ||
    html.match(/window\.location(?:\.href)?\s*=\s*["']([^"']+)["']/i) ||
    html.match(/<iframe[^>]+src=["']([^"']+)["']/i);
  const raw = (metaMatch?.[1] || jsMatch?.[1] || '').trim();
  if (!raw || raw === 'about:blank' || raw.startsWith('javascript:')) return null;
  try {
    const abs = new URL(raw.startsWith('//') ? `https:${raw}` : raw, baseUrl).toString();
    return isSafeExternalHttpUrl(abs) ? abs : null;
  } catch {
    return null;
  }
}

export async function resolveRedirectChain(
  startUrl: string,
  opts?: {
    referer?: string;
    cookies?: string;
    maxHops?: number;
    timeoutMs?: number;
    extraHeaders?: Record<string, string>;
  }
): Promise<RedirectChainResult> {
  const maxHops = opts?.maxHops ?? 6;
  const timeoutMs = opts?.timeoutMs ?? 6000;
  let currentUrl = startUrl;
  let referer = opts?.referer || startUrl;
  let cookies = opts?.cookies || '';
  let lastStatus = 0;
  let lastHtml = '';

  for (let hop = 0; hop < maxHops; hop++) {
    if (!isSafeExternalHttpUrl(currentUrl)) break;
    const res = await fetch(currentUrl, {
      method: 'GET',
      redirect: 'manual',
      signal: AbortSignal.timeout(timeoutMs),
      headers: {
        'User-Agent': DEFAULT_UA,
        Accept: 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        Referer: referer,
        ...(cookies ? { Cookie: cookies } : {}),
        ...(opts?.extraHeaders || {}),
      },
    });
    lastStatus = res.status;
    cookies = mergeCookieStrings(cookies, getResponseSetCookies(res));

    const location = res.headers.get('location');
    if (res.status >= 300 && res.status < 400 && location) {
      try {
        const nextAbs = new URL(location.startsWith('//') ? `https:${location}` : location, currentUrl).toString();
        if (!isSafeExternalHttpUrl(nextAbs) || nextAbs === currentUrl) break;
        referer = currentUrl;
        currentUrl = nextAbs;
        continue;
      } catch {
        break;
      }
    }

    lastHtml = await res.text().catch(() => '');
    const chk = lastHtml.match(/_3chk\(\s*['"]([a-zA-Z0-9_-]+)['"]\s*,\s*['"]([a-zA-Z0-9_-]+)['"]\s*\)/);
    if (chk) {
      cookies = mergeCookieStrings(cookies, [`${chk[1]}=${chk[2]}`]);
    }

    if (/\.(?:m3u8|mp4|webm|mkv)(\?|$)/i.test(currentUrl)) {
      break;
    }

    const htmlNext = extractJsOrMetaRedirect(lastHtml, currentUrl);
    if (htmlNext && htmlNext !== currentUrl && !/accounts\.|doubleclick|googlesyndication/i.test(htmlNext)) {
      referer = currentUrl;
      currentUrl = htmlNext;
      continue;
    }
    break;
  }

  return {
    finalUrl: currentUrl,
    status: lastStatus,
    html: lastHtml,
    cookies,
  };
}

function safeImageProxy(rawUrl: string): string {
  if (!rawUrl || !isSafeExternalHttpUrl(rawUrl)) return '';
  return `/api/feeds/image?url=${encodeURIComponent(rawUrl)}`;
}

// ============================================================================
// 1. Fli.cx Catalog, Search & Direct .m3u8 / Subtitle Track Extractor
// ============================================================================
interface FliCxSearchResult {
  id?: string;
  slug?: string;
  title?: string;
  year?: number;
  rating?: number;
  runtime?: number;
  genres?: string[];
  still?: string;
  poster?: string;
  type?: string;
  kind?: string;
}

export function normalizeFliCxItem(raw: FliCxSearchResult, fallbackType: 'movies' | 'tvshows' = 'movies'): LaMovieMediaItem | null {
  const slug = String(raw?.slug || '').trim();
  const title = String(raw?.title || '').trim();
  const imdbId = String(raw?.id || '').trim();
  if (!slug || !title) return null;

  const typeStr = String(raw?.kind || raw?.type || '').toLowerCase();
  const mediaType: 'movies' | 'tvshows' =
    typeStr === 'tv' || typeStr === 'series' || typeStr === 'show' || fallbackType === 'tvshows'
      ? 'tvshows'
      : 'movies';

  const rawPoster = imdbId
    ? `https://s.fli.cx/a/poster/medium/${encodeURIComponent(imdbId)}/img`
    : String(raw?.poster || raw?.still || '');
  const rawBackdrop =
    String(raw?.still || '').startsWith('http')
      ? String(raw.still)
      : imdbId
        ? `https://s.fli.cx/a/background/medium/${encodeURIComponent(imdbId)}/img`
        : rawPoster;

  const genres = cleanMediaGenres(Array.isArray(raw?.genres) ? raw.genres : [], 3);
  const numericPostId =
    Math.abs(
      slug.split('').reduce((acc, ch) => ((acc * 31 + ch.charCodeAt(0)) & 0x7fffffff), 7)
    ) || 10001;

  return {
    id: `flicx-${mediaType}-${slug}`,
    postId: numericPostId,
    slug,
    imdbId: /^tt\d+/i.test(imdbId) ? imdbId : undefined,
    mediaType,
    sourceProvider: 'flicx',
    sourceLabel: 'Fli.cx',
    sourceLabels: ['Fli.cx'],
    title,
    overview: `${title}${raw?.year ? ` (${raw.year})` : ''} streaming in English HD.`,
    posterUrl: safeImageProxy(rawPoster) || '/src/assets/images/cover_crimson_odyssey_1795374633248.jpg',
    backdropUrl: safeImageProxy(rawBackdrop) || safeImageProxy(rawPoster) || '/src/assets/images/cover_azure_horizon_1795374632225.jpg',
    rawPosterUrl: rawPoster,
    rawBackdropUrl: rawBackdrop,
    rating: raw?.rating ? Number(raw.rating).toFixed(1) : undefined,
    runtime: raw?.runtime ? `${Math.round(Number(raw.runtime))} min` : undefined,
    genres: genres.length > 0 ? genres : [mediaType === 'tvshows' ? 'Series' : 'Movies'],
    year: raw?.year ? String(raw.year) : undefined,
    pageUrl: `${FLICX_ORIGIN}/watch/${encodeURIComponent(slug)}`,
    channel: 'Fli.cx',
  };
}

export function cleanAnimeSearchTitle(rawTitle: string): string {
  return String(rawTitle || '')
    .replace(/^anime-/i, '')
    .replace(/\(\s*(?:19|20)\d{2}\s*\)/g, ' ')
    .replace(/:\s*(?:The\s+)?(?:Final\s+)?(?:Season|Part|Cour|Arc|Chapter)\b.*$/i, '')
    .replace(/\b(?:The\s+)?Final\s+Season\b.*$/i, '')
    .replace(/\b(?:Season|Part|Cour)\s*\d+\b.*$/i, '')
    .replace(/\b(?:2nd|3rd|4th|5th)\s*Season\b.*$/i, '')
    .replace(/:\s*(?:Entertainment District|Swordsmith Village|Hashira Training|Shibuya Incident|Culling Game|War of the Three Titans|Thousand-Year Blood War).*$/i, '')
    .replace(/[-_]+/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function scoreFliCxCandidate(item: LaMovieMediaItem, query: string, mediaType?: 'movies' | 'tvshows'): number {
  const norm = (s: string) =>
    s
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, ' ')
      .trim();
  const q = norm(query);
  const t = norm(item.title);
  let score = 0;
  if (mediaType && item.mediaType === mediaType) score += 200;
  if (t === q) score += 1000;
  else if (t.startsWith(q)) score += 600;
  else if (t.includes(q)) score += 350;
  // Penalize audio books, documentaries, behind-the-scenes specials
  if (/audio edition|audiobook|full cast|creating|making of|behind the|inside |return to |reunion|special/i.test(item.title)) {
    score -= 700;
  }
  if (/^tt\d+/i.test(item.slug)) {
    score -= 120;
  }
  if (item.year && Number(item.year) >= 1990) score += 20;
  return score;
}

export async function searchFliCxCatalog(query: string): Promise<LaMovieMediaItem[]> {
  const cleanQ = query.trim();
  if (!cleanQ) return [];
  try {
    const r = await fetch(`${FLICX_ORIGIN}/api/search?q=${encodeURIComponent(cleanQ)}`, {
      signal: AbortSignal.timeout(4500),
      headers: { 'User-Agent': DEFAULT_UA, Referer: `${FLICX_ORIGIN}/discover` },
    });
    if (!r.ok) return [];
    const json = (await r.json()) as { results?: FliCxSearchResult[] };
    const out: LaMovieMediaItem[] = [];
    for (const raw of json.results || []) {
      const mapped = normalizeFliCxItem(raw);
      if (mapped) out.push(mapped);
    }
    out.sort((a, b) => scoreFliCxCandidate(b, cleanQ) - scoreFliCxCandidate(a, cleanQ));
    return out;
  } catch {
    return [];
  }
}

export async function fetchFliCxDiscoverCatalog(limit = 30): Promise<LaMovieMediaItem[]> {
  try {
    const r = await fetch(`${FLICX_ORIGIN}/discover`, {
      signal: AbortSignal.timeout(5500),
      headers: {
        RSC: '1',
        'User-Agent': DEFAULT_UA,
        Accept: 'text/x-component, text/html, */*',
      },
    });
    if (!r.ok) return [];
    const text = await r.text();
    const out: LaMovieMediaItem[] = [];
    const seen = new Set<string>();
    const slugRe = /\{"id":"(tt\d+|[^"]+)","slug":"([^"]+)","title":"([^"]+)"(?:,"year":(\d+))?/g;
    let m: RegExpExecArray | null;
    while ((m = slugRe.exec(text)) !== null) {
      const id = m[1];
      const slug = m[2];
      const title = m[3];
      const year = m[4] ? Number(m[4]) : undefined;
      if (seen.has(slug)) continue;
      seen.add(slug);
      const item = normalizeFliCxItem({ id, slug, title, year });
      if (item) out.push(item);
      if (out.length >= limit) break;
    }
    return out;
  } catch {
    return [];
  }
}

export async function resolveFliCxWatchBundle(
  slugOrTitle: string,
  mediaType: 'movies' | 'tvshows',
  season = 1,
  episode = 1
): Promise<{ streamUrl: string; subtitles: SubtitleTrackItem[]; slug: string }> {
  const rawInput = slugOrTitle.trim();
  if (!rawInput) return { streamUrl: '', subtitles: [], slug: '' };

  const candidateSlugs: string[] = [];
  if (/\s/.test(rawInput) || /^\d+$/.test(rawInput)) {
    const cleanQuery = cleanAnimeSearchTitle(rawInput.replace(/^\d+$/, '').trim() || rawInput);
    const matches = await searchFliCxCatalog(cleanQuery);
    const sorted = [...matches].sort(
      (a, b) => scoreFliCxCandidate(b, cleanQuery, mediaType) - scoreFliCxCandidate(a, cleanQuery, mediaType)
    );
    for (const cand of sorted.slice(0, 3)) {
      if (cand.slug && !candidateSlugs.includes(cand.slug)) {
        candidateSlugs.push(cand.slug);
      }
    }
  } else {
    candidateSlugs.push(rawInput);
  }

  for (const cleanSlug of candidateSlugs) {
    const pathsToTry =
      mediaType === 'tvshows'
        ? [
            `${FLICX_ORIGIN}/watch/${encodeURIComponent(cleanSlug)}/s${season}e${episode}`,
            `${FLICX_ORIGIN}/watch/${encodeURIComponent(cleanSlug)}?s=${season}&e=${episode}`,
            `${FLICX_ORIGIN}/watch/${encodeURIComponent(cleanSlug)}`,
          ]
        : [`${FLICX_ORIGIN}/watch/${encodeURIComponent(cleanSlug)}`];

    for (const watchUrl of pathsToTry) {
    try {
      const r = await fetch(watchUrl, {
        signal: AbortSignal.timeout(5500),
        redirect: 'follow',
        headers: {
          RSC: '1',
          'User-Agent': DEFAULT_UA,
          Referer: `${FLICX_ORIGIN}/discover`,
        },
      });
      if (!r.ok) continue;
      const text = await r.text();
      const srcMatch =
        text.match(/"sources":\[\{"src":"([^"]+\.m3u8[^"]*)"/) ||
        text.match(/(\/api\/s\/[^"'\s\\<>]+\.m3u8(?:\?[^"'\s\\<>]*)?)/);
      let streamUrl = '';
      if (srcMatch?.[1]) {
        const rawSrc = srcMatch[1].replace(/\\u0026/g, '&').replace(/\\\//g, '/');
        streamUrl = rawSrc.startsWith('http') ? rawSrc : new URL(rawSrc, FLICX_ORIGIN).toString();
      }
      const subtitles: SubtitleTrackItem[] = [];
      const tracksMatch = text.match(/"textTracks":(\[[^\]]*\])/);
      if (tracksMatch?.[1]) {
        try {
          const parsedTracks = JSON.parse(tracksMatch[1]) as Array<{ src?: string; label?: string; srclang?: string; lang?: string }>;
          for (const t of parsedTracks) {
            if (!t?.src) continue;
            const rawLang = String(t.srclang || t.lang || t.label || '').toLowerCase();
            const lang: 'en' | 'es' | null =
              rawLang.startsWith('en') || rawLang.includes('english')
                ? 'en'
                : rawLang.startsWith('es') || rawLang.includes('span') || rawLang.includes('espa')
                  ? 'es'
                  : null;
            if (!lang) continue;
            const absSub = t.src.startsWith('http') ? t.src : new URL(t.src, FLICX_ORIGIN).toString();
            subtitles.push({
              lang,
              label: t.label || (lang === 'es' ? 'Español' : 'English'),
              url: `/api/feeds/subtitle?url=${encodeURIComponent(absSub)}`,
            });
          }
        } catch {
          // ignore malformed track JSON
        }
      }
      if (streamUrl) {
        return { streamUrl, subtitles, slug: cleanSlug };
      }
    } catch {
      // try next path
    }
    }
  }
  return { streamUrl: '', subtitles: [], slug: candidateSlugs[0] || '' };
}

// ============================================================================
// 2. BingeBang.sx Open Discover API
// ============================================================================
export async function fetchBingeBangDiscover(
  mediaType: 'movies' | 'tvshows',
  page = 1,
  tmdbGenreId?: number
): Promise<LaMovieMediaItem[]> {
  try {
    const endpoint = mediaType === 'tvshows' ? 'tv' : 'movie';
    const genreQ = tmdbGenreId ? `&with_genres=${tmdbGenreId}` : '';
    const r = await fetch(`${BINGEBANG_ORIGIN}/api/discover/${endpoint}?page=${page}${genreQ}`, {
      signal: AbortSignal.timeout(5000),
      headers: { 'User-Agent': DEFAULT_UA, Referer: `${BINGEBANG_ORIGIN}/explore` },
    });
    if (!r.ok) return [];
    const json = (await r.json()) as { results?: RawTmdbMediaItem[] };
    const mapped = parseMovieDeckTmdbItems(Array.isArray(json.results) ? json.results : [], mediaType);
    return mapped.map((item) => ({
      ...item,
      id: `bingebang-${item.mediaType}-${item.postId}`,
      sourceProvider: 'bingebang' as const,
      sourceLabel: 'BingeBang',
      sourceLabels: ['BingeBang'],
      pageUrl: `${BINGEBANG_ORIGIN}/${mediaType === 'tvshows' ? 'tv' : 'movie'}/${item.postId}`,
      channel: 'BingeBang',
    }));
  } catch {
    return [];
  }
}

// ============================================================================
// 3. Levidia.ch Catalog & `_3chk` -> `go.php` -> `wootly.ch` Direct MP4 Unwrapper
// ============================================================================
export async function fetchLevidiaCatalog(
  mediaType: 'movies' | 'tvshows' = 'movies',
  page = 1
): Promise<LaMovieMediaItem[]> {
  const view = mediaType === 'tvshows' ? 'episodes' : 'movies';
  const url = `${LEVIDIA_ORIGIN}/levidia?v=${view}${page > 1 ? `&page=${page}` : ''}`;
  try {
    const r = await fetch(url, {
      signal: AbortSignal.timeout(5000),
      headers: { 'User-Agent': DEFAULT_UA, Referer: `${LEVIDIA_ORIGIN}/levidia` },
    });
    if (!r.ok) return [];
    const html = await r.text();
    const out: LaMovieMediaItem[] = [];
    const seen = new Set<string>();
    const re =
      /<a[^>]+href=["'](https?:\/\/www\.levidia\.ch\/(?:movie|tv-show)\.php\?watch=([^"']+))["'][^>]*>([\s\S]*?)<\/a>/gi;
    let m: RegExpExecArray | null;
    while ((m = re.exec(html)) !== null) {
      const pageUrl = m[1];
      const slug = m[2];
      const rawText = m[3].replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim();
      if (!rawText || seen.has(slug)) continue;
      seen.add(slug);
      const yearMatch = rawText.match(/\(\s*((?:19|20)\d{2})\s*\)/);
      const cleanTitle = rawText.replace(/\(\s*(?:19|20)\d{2}\s*\)/g, '').trim();
      const postId =
        Math.abs(slug.split('').reduce((acc, ch) => ((acc * 33 + ch.charCodeAt(0)) & 0x7fffffff), 13)) || 50001;
      out.push({
        id: `levidia-${mediaType}-${slug}`,
        postId,
        slug,
        mediaType,
        sourceProvider: 'levidia',
        sourceLabel: 'Levidia',
        sourceLabels: ['Levidia'],
        title: cleanTitle,
        overview: `${cleanTitle} streaming in English HD via Levidia.`,
        posterUrl: '/src/assets/images/cover_crimson_odyssey_1795374633248.jpg',
        backdropUrl: '/src/assets/images/cover_azure_horizon_1795374632225.jpg',
        rawPosterUrl: '',
        rawBackdropUrl: '',
        genres: [mediaType === 'tvshows' ? 'Series' : 'Movies'],
        year: yearMatch?.[1],
        pageUrl,
        channel: 'Levidia',
      });
      if (out.length >= 24) break;
    }
    return out;
  } catch {
    return [];
  }
}

export async function resolveLevidiaDirectStream(levidiaPageUrl: string): Promise<string> {
  if (!isSafeExternalHttpUrl(levidiaPageUrl)) return '';
  try {
    const pageRes = await fetch(levidiaPageUrl, {
      signal: AbortSignal.timeout(5500),
      headers: { 'User-Agent': DEFAULT_UA, Referer: `${LEVIDIA_ORIGIN}/levidia` },
    });
    if (!pageRes.ok) return '';
    let cookies = mergeCookieStrings('', getResponseSetCookies(pageRes));
    const html = await pageRes.text();
    const chk = html.match(/_3chk\(\s*['"]([a-zA-Z0-9_-]+)['"]\s*,\s*['"]([a-zA-Z0-9_-]+)['"]\s*\)/);
    if (chk) {
      cookies = mergeCookieStrings(cookies, [`${chk[1]}=${chk[2]}`]);
    }
    const goLinks = Array.from(
      html.matchAll(/href=["'](https?:\/\/www\.levidia\.ch\/go\.php\?url=[^"']+)["'][^>]*class=["'][^"']*xflv/gi)
    ).map((m) => m[1]);

    for (const goUrl of goLinks.slice(0, 3)) {
      const chain = await resolveRedirectChain(goUrl, {
        referer: levidiaPageUrl,
        cookies,
        maxHops: 4,
        timeoutMs: 5000,
      });
      if (/wootly\.ch/i.test(chain.finalUrl)) {
        const wHtml = chain.html;
        const iframeSrc =
          wHtml.match(/<iframe[^>]+src=["']([^"']*web\.wootly\.ch[^"']+)["']/i)?.[1] || chain.finalUrl;
        const embRes = await fetch(iframeSrc, {
          signal: AbortSignal.timeout(5000),
          headers: { 'User-Agent': DEFAULT_UA, Referer: chain.finalUrl },
        }).catch(() => null);
        if (!embRes || !embRes.ok) continue;
        const embCookies = mergeCookieStrings('', getResponseSetCookies(embRes));
        const embHtml = await embRes.text();
        const hid = embHtml.match(/name=["']([^"']+)["']\s+value=["']([^"']*)["']/i);
        if (!hid) continue;
        const postRes = await fetch(embRes.url || iframeSrc, {
          method: 'POST',
          signal: AbortSignal.timeout(5000),
          headers: {
            'User-Agent': DEFAULT_UA,
            Referer: embRes.url || iframeSrc,
            Origin: 'https://web.wootly.ch',
            'Content-Type': 'application/x-www-form-urlencoded',
            ...(embCookies ? { Cookie: embCookies } : {}),
          },
          body: `${encodeURIComponent(hid[1])}=${encodeURIComponent(hid[2])}`,
        }).catch(() => null);
        if (!postRes || !postRes.ok) continue;
        const postHtml = await postRes.text();
        const grabPath = postHtml.match(/["']((?:https?:\/\/[^"'\s]+)?\/?grabm\?[^"'\s]+)["']/i)?.[1];
        if (grabPath) {
          const grabAbs = grabPath.startsWith('http')
            ? grabPath
            : new URL(grabPath.startsWith('/') ? grabPath : `/${grabPath}`, postRes.url || iframeSrc).toString();
          if (isSafeExternalHttpUrl(grabAbs)) {
            const finalChain = await resolveRedirectChain(grabAbs, {
              referer: postRes.url || iframeSrc,
              cookies: embCookies,
              maxHops: 3,
              timeoutMs: 4500,
            }).catch(() => null);
            return finalChain?.finalUrl || grabAbs;
          }
        }
      }
    }
  } catch {
    // ignore Levidia resolution errors
  }
  return '';
}

// ============================================================================
// 4. Spacedom Safe Guarded Fetcher (handles Cloudflare cleanly without hanging)
// ============================================================================
export async function fetchSpacedomSafe(pathname: string): Promise<string> {
  try {
    const url = `${SPACEDOM_ORIGIN}${pathname.startsWith('/') ? pathname : `/${pathname}`}`;
    const r = await fetch(url, {
      signal: AbortSignal.timeout(2200),
      headers: {
        'User-Agent': DEFAULT_UA,
        Accept: 'text/html,application/json,*/*',
      },
    });
    if (!r.ok) return '';
    const txt = await r.text();
    if (/Just a moment|cf_chl_|__cf_chl/i.test(txt)) return '';
    return txt;
  } catch {
    return '';
  }
}

// ============================================================================
// 5. Subtitles (sub.vdrk.site EN / ES) + SRT -> WebVTT Converter
// ============================================================================
export async function fetchVdrkSubtitles(
  tmdbId: number,
  mediaType: 'movies' | 'tvshows',
  season = 1,
  episode = 1
): Promise<SubtitleTrackItem[]> {
  if (!tmdbId || tmdbId <= 0) return [];
  const url =
    mediaType === 'tvshows'
      ? `${VDRK_SUB_BASE}/tv/${tmdbId}/${season}/${episode}`
      : `${VDRK_SUB_BASE}/movie/${tmdbId}`;
  try {
    const r = await fetch(url, {
      signal: AbortSignal.timeout(4000),
      headers: { 'User-Agent': DEFAULT_UA, Accept: 'application/json' },
    });
    if (!r.ok) return [];
    const list = (await r.json()) as Array<{ label?: string; file?: string }>;
    if (!Array.isArray(list)) return [];
    const out: SubtitleTrackItem[] = [];
    let hasEn = false;
    let hasEs = false;
    for (const entry of list) {
      const fileUrl = String(entry?.file || '').trim();
      const labelRaw = String(entry?.label || '').trim();
      if (!fileUrl || !isSafeExternalHttpUrl(fileUrl)) continue;
      const low = labelRaw.toLowerCase();
      if (!hasEn && (low === 'english' || low.startsWith('english') || low === 'en')) {
        hasEn = true;
        out.push({
          lang: 'en',
          label: 'English',
          url: `/api/feeds/subtitle?url=${encodeURIComponent(fileUrl)}`,
        });
      } else if (
        !hasEs &&
        (low.includes('spanish') || low.includes('espa') || low.includes('latino') || low === 'es')
      ) {
        hasEs = true;
        out.push({
          lang: 'es',
          label: 'Español',
          url: `/api/feeds/subtitle?url=${encodeURIComponent(fileUrl)}`,
        });
      }
      if (hasEn && hasEs) break;
    }
    return out;
  } catch {
    return [];
  }
}

export function convertSrtToVtt(rawText: string): string {
  const clean = String(rawText || '').replace(/^\uFEFF/, '').replace(/\r\n/g, '\n');
  if (/^WEBVTT/i.test(clean.trimStart())) {
    return clean;
  }
  const converted = clean.replace(/(\d{2}:\d{2}:\d{2}),(\d{3})/g, '$1.$2');
  return `WEBVTT\n\n${converted}`;
}

// ============================================================================
// 6. Public M3U Live TV Catalog (ensures ALL Live TV channels A-Z populate & play!)
// ============================================================================
export function parseLiveTvM3u(m3uText: string, maxItems = 5000): LiveTvChannelItem[] {
  if (!m3uText) return [];
  const lines = m3uText.split(/\r?\n/);
  const channels: LiveTvChannelItem[] = [];
  const seenTitles = new Set<string>();
  let pendingTitle = '';
  let pendingLogo = '';
  let pendingGroup = '';
  let pendingTvgId = '';

  for (const rawLine of lines) {
    const line = rawLine.trim();
    if (!line) continue;
    if (line.startsWith('#EXTINF:')) {
      const logoMatch = line.match(/tvg-logo=["']([^"']+)["']/i);
      const grpMatch = line.match(/group-title=["']([^"']+)["']/i);
      const idMatch = line.match(/tvg-id=["']([^"']+)["']/i);
      const commaIdx = line.lastIndexOf(',');
      pendingLogo = logoMatch?.[1]?.trim() || '';
      pendingGroup = grpMatch?.[1]?.trim() || '';
      pendingTvgId = idMatch?.[1]?.trim() || '';
      pendingTitle = commaIdx >= 0 ? line.slice(commaIdx + 1).replace(/\s*\(\d+p\)\s*/gi, '').replace(/\s*\[Not 24\/7\]\s*/gi, '').trim() : '';
    } else if (!line.startsWith('#') && /^https?:\/\//i.test(line)) {
      if (!isSafeExternalHttpUrl(line)) continue;
      if (/\.mpd(\?|$)/i.test(line)) continue;
      const title = pendingTitle || `Live Channel ${channels.length + 1}`;
      const normKey = title.toLowerCase();
      if (seenTitles.has(normKey)) {
        pendingTitle = '';
        pendingLogo = '';
        pendingTvgId = '';
        continue;
      }
      seenTitles.add(normKey);
      const genre = normalizeWatchedChannelGenre([pendingGroup, title], '');
      const cleanLogo = pendingLogo && isSafeExternalHttpUrl(pendingLogo) ? pendingLogo : '';
      channels.push({
        id: `iptv-${channels.length}-${title.replace(/[^a-z0-9]/gi, '').slice(0, 12)}`,
        channelKey: `iptv_${channels.length}`,
        tvgId: pendingTvgId || undefined,
        title,
        subtitle: `${genre} · LIVE`,
        genre,
        isLiveSport: genre === 'Sports',
        logoUrl: cleanLogo,
        backdropUrl: cleanLogo,
        streamUrl: line,
        proxyHlsUrl: `/api/watched/hls?url=${encodeURIComponent(line)}`,
        accentColor: '#E50914',
      });
      pendingTitle = '';
      pendingLogo = '';
      pendingTvgId = '';
      if (channels.length >= maxItems) break;
    }
  }
  return channels;
}

export async function fetchPublicLiveTvChannels(): Promise<LiveTvChannelItem[]> {
  const m3uUrls = [
    'https://iptv-org.github.io/iptv/countries/us.m3u',
    'https://iptv-org.github.io/iptv/languages/spa.m3u',
  ];
  const results = await Promise.all(
    m3uUrls.map((u) =>
      fetch(u, { signal: AbortSignal.timeout(7500), headers: { 'User-Agent': DEFAULT_UA } })
        .then((r) => (r.ok ? r.text() : ''))
        .catch(() => '')
    )
  );
  const merged: LiveTvChannelItem[] = [];
  const seen = new Set<string>();
  for (const txt of results) {
    for (const ch of parseLiveTvM3u(txt, 5000)) {
      const k = ch.title.toLowerCase();
      if (seen.has(k)) continue;
      seen.add(k);
      merged.push(ch);
    }
  }
  return sortLiveTvChannels(merged);
}

export async function resolveTmdbIdByTitle(title: string, mediaType: 'movies' | 'tvshows'): Promise<number> {
  const clean = cleanAnimeSearchTitle(title);
  if (!clean) return 0;
  try {
    const ep = mediaType === 'tvshows' ? '/search/tv' : '/search/movie';
    const r = await fetch(
      `${MOVIEDECK_TMDB_API_BASE}${ep}?api_key=${MOVIEDECK_TMDB_API_KEY}&query=${encodeURIComponent(clean)}&include_adult=false`,
      { signal: AbortSignal.timeout(3500) }
    );
    if (!r.ok) return 0;
    const json = (await r.json()) as { results?: Array<{ id?: number }> };
    return Number(json?.results?.[0]?.id || 0);
  } catch {
    return 0;
  }
}

export async function resolveTmdbLocalizedTitles(
  title: string,
  mediaType: 'movies' | 'tvshows',
  knownTmdbId = 0
): Promise<{ tmdbId: number; enTitle: string; esTitle: string }> {
  const clean = cleanAnimeSearchTitle(title);
  let tmdbId = knownTmdbId;
  if (!tmdbId && clean) {
    tmdbId = await resolveTmdbIdByTitle(clean, mediaType);
  }
  if (!tmdbId) {
    return { tmdbId: 0, enTitle: clean, esTitle: clean };
  }
  try {
    const ep = mediaType === 'tvshows' ? `/tv/${tmdbId}` : `/movie/${tmdbId}`;
    const [enRes, esRes] = await Promise.all([
      fetch(`${MOVIEDECK_TMDB_API_BASE}${ep}?api_key=${MOVIEDECK_TMDB_API_KEY}&language=en-US`, {
        signal: AbortSignal.timeout(3500),
      }).catch(() => null),
      fetch(`${MOVIEDECK_TMDB_API_BASE}${ep}?api_key=${MOVIEDECK_TMDB_API_KEY}&language=es-MX`, {
        signal: AbortSignal.timeout(3500),
      }).catch(() => null),
    ]);
    const enJson = enRes && enRes.ok ? ((await enRes.json()) as { title?: string; name?: string }) : null;
    const esJson = esRes && esRes.ok ? ((await esRes.json()) as { title?: string; name?: string }) : null;
    const enTitle = String(enJson?.title || enJson?.name || clean).trim();
    const esTitle = String(esJson?.title || esJson?.name || enTitle || clean).trim();
    return { tmdbId, enTitle, esTitle };
  } catch {
    return { tmdbId, enTitle: clean, esTitle: clean };
  }
}
