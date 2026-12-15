(() => {
  'use strict';

  const REPO = 'TMPJ-eng/ZKVdrive';
  const LATEST_RELEASE_API = `https://api.github.com/repos/${REPO}/releases/latest`;
  const RELEASES_PAGE = `https://github.com/${REPO}/releases`;

  const PLATFORMS = [
    {
      id: 'macos',
      label: 'macOS (Standard)',
      subtitle: '1-click auto-update & folder drag-and-drop (.dmg)',
      matchers: [/macos\.dmg$/i, /macos.*\.(zip|pkg|tar\.gz)$/i, /darwin/i],
    },
    {
      id: 'macos-sandboxed',
      label: 'macOS (Strict Sandbox)',
      subtitle: 'Maximum macOS App Sandbox isolation (.dmg)',
      matchers: [/macos-sandboxed\.dmg$/i],
    },
    {
      id: 'windows',
      label: 'Windows',
      subtitle: 'Windows 10 / 11 • 1-click auto-update (.zip)',
      matchers: [/\.msix$/i, /\.exe$/i, /windows.*\.zip$/i, /win64/i],
    },
    {
      id: 'linux',
      label: 'Linux',
      subtitle: 'Linux x64 • 1-click auto-update (.tar.gz)',
      matchers: [/\.AppImage$/i, /\.deb$/i, /linux.*\.tar\.gz$/i, /linux.*\.zip$/i],
    },
    {
      id: 'android',
      label: 'Android',
      subtitle: 'Universal / ARM64 APK',
      matchers: [/\.apk$/i, /android/i],
    },
    {
      id: 'ios',
      label: 'iOS',
      subtitle: 'Unsigned IPA (SideStore / AltStore / TrollStore)',
      matchers: [/\.ipa$/i, /ios/i],
    },
  ];

  let cachedRelease = null;
  let cachedChecksums = new Map();
  let detectedOs = 'macos';

  function tr(key, vars) {
    return window.ZkvI18n ? window.ZkvI18n.t(key, vars) : key;
  }

  function currentLocaleTag() {
    return window.ZkvI18n ? window.ZkvI18n.getLang() : 'en';
  }

  function initTheme() {
    const saved = localStorage.getItem('zkvdrive-theme');
    if (saved === 'light' || saved === 'dark') {
      document.documentElement.setAttribute('data-theme', saved);
    }

    const btn = document.getElementById('theme-toggle');
    if (!btn) return;
    btn.addEventListener('click', () => {
      const current = document.documentElement.getAttribute('data-theme');
      const systemDark = window.matchMedia('(prefers-color-scheme: dark)').matches;
      const isDarkNow = current ? current === 'dark' : systemDark;
      const next = isDarkNow ? 'light' : 'dark';
      document.documentElement.setAttribute('data-theme', next);
      localStorage.setItem('zkvdrive-theme', next);
    });
  }

  function detectOS() {
    const ua = navigator.userAgent || '';
    const platform =
      (navigator.userAgentData && navigator.userAgentData.platform) ||
      navigator.platform ||
      '';
    const combined = `${platform} ${ua}`.toLowerCase();

    if (/iphone|ipad|ipod/.test(combined) || (platform === 'MacIntel' && navigator.maxTouchPoints > 1)) {
      return 'ios';
    }
    if (/android/.test(combined)) return 'android';
    if (/mac/.test(combined)) return 'macos';
    if (/win/.test(combined)) return 'windows';
    if (/linux|x11/.test(combined)) return 'linux';
    return 'macos';
  }

  function formatBytes(bytes) {
    if (!bytes || bytes <= 0) return '';
    if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
    return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
  }

  function formatDate(isoString) {
    if (!isoString) return '';
    try {
      return new Intl.DateTimeFormat(currentLocaleTag(), {
        year: 'numeric',
        month: 'long',
        day: 'numeric',
      }).format(new Date(isoString));
    } catch (_) {
      return isoString;
    }
  }

  function findAssetForPlatform(assets, platform) {
    for (const regex of platform.matchers) {
      const found = assets.find((a) => regex.test(a.name) && !/\.sha256$/i.test(a.name));
      if (found) return found;
    }
    return null;
  }

  function extractChecksums(release) {
    const map = new Map();
    const assets = Array.isArray(release.assets) ? release.assets : [];

    for (const asset of assets) {
      if (typeof asset.digest === 'string' && asset.digest.startsWith('sha256:')) {
        map.set(asset.name, asset.digest.slice('sha256:'.length));
      }
    }

    if (typeof release.body === 'string') {
      const lineRegex = /([a-fA-F0-9]{64})\s+\*?([^\s\r\n`]+)/g;
      let match;
      while ((match = lineRegex.exec(release.body)) !== null) {
        const hash = match[1].toLowerCase();
        const fileName = match[2];
        if (!map.has(fileName)) {
          map.set(fileName, hash);
        }
      }
    }

    return map;
  }

  function escapeHtml(str) {
    return String(str)
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
  }

  function renderAllDynamic() {
    const heroMeta = document.getElementById('hero-version-meta');
    const releaseSubtitle = document.getElementById('release-status-subtitle');

    if (cachedRelease) {
      if (heroMeta) {
        heroMeta.textContent = tr('heroLatestMeta', {
          tag: cachedRelease.tag_name,
          date: formatDate(cachedRelease.published_at),
        });
      }
      if (releaseSubtitle) {
        releaseSubtitle.textContent = tr('dlVersionReady', {
          tag: cachedRelease.tag_name,
        });
      }
    } else {
      if (heroMeta) heroMeta.textContent = tr('heroNoReleaseMeta');
      if (releaseSubtitle) releaseSubtitle.textContent = tr('dlNoReleaseYet');
    }

    renderRecommended(detectedOs, cachedRelease);
    renderPlatforms(detectedOs, cachedRelease);
    renderChecksums(cachedChecksums, cachedRelease);
  }

  function safeExternalHref(url) {
    if (typeof url !== 'string') return RELEASES_PAGE;
    try {
      const parsed = new URL(url);
      if (
        parsed.protocol === 'https:' &&
        (parsed.hostname === 'github.com' ||
          parsed.hostname.endsWith('.githubusercontent.com'))
      ) {
        return parsed.toString();
      }
    } catch (_) {}
    return RELEASES_PAGE;
  }

  function renderPlatforms(os, release) {
    const grid = document.getElementById('platforms-grid');
    if (!grid) return;

    const assets = release && Array.isArray(release.assets) ? release.assets : [];
    grid.innerHTML = PLATFORMS.map((p) => {
      const asset = findAssetForPlatform(assets, p);
      const isCurrent = p.id === os;
      const href = asset ? safeExternalHref(asset.browser_download_url) : RELEASES_PAGE;
      const meta = asset
        ? `${escapeHtml(asset.name)} (${formatBytes(asset.size)})`
        : p.subtitle;
      const cta = asset ? tr('btnDownload') : tr('btnViewReleases');

      return `
        <div class="card platform-card ${isCurrent ? 'is-current' : ''}">
          <div class="platform-top">
            <span class="platform-name">${escapeHtml(p.label)}</span>
            ${isCurrent ? `<span class="pill">${escapeHtml(tr('yourOs'))}</span>` : ''}
          </div>
          <div class="platform-meta">${meta}</div>
          <a class="btn ${isCurrent ? 'btn-primary' : 'btn-secondary'} btn-sm" href="${escapeHtml(href)}" target="_blank" rel="noopener noreferrer">
            ${escapeHtml(cta)}
          </a>
        </div>
      `;
    }).join('');
  }

  function renderChecksums(checksums, release) {
    const container = document.getElementById('checksums-content');
    if (!container) return;

    const assets = release && Array.isArray(release.assets) ? release.assets : [];
    const shaFileAsset = assets.find((a) => /sha256|checksum/i.test(a.name));

    if (checksums.size === 0) {
      if (shaFileAsset) {
        container.innerHTML = `
          <p class="muted">
            ${escapeHtml(tr('shaDownloadManifest'))}
            <a href="${escapeHtml(safeExternalHref(shaFileAsset.browser_download_url))}" target="_blank" rel="noopener noreferrer">
              <code>${escapeHtml(shaFileAsset.name)}</code>
            </a>
          </p>
        `;
      } else {
        container.innerHTML = `<p class="muted">${escapeHtml(tr('shaNoneYet'))}</p>`;
      }
      return;
    }

    const rows = Array.from(checksums.entries())
      .map(
        ([fileName, hash]) => `
        <div class="checksum-row" dir="ltr">
          <div>
            <div class="checksum-file">${escapeHtml(fileName)}</div>
            <div class="checksum-hash">${escapeHtml(hash)}</div>
          </div>
          <button class="copy-btn" type="button" data-copy="${escapeHtml(hash)}">${escapeHtml(tr('btnCopy'))}</button>
        </div>
      `
      )
      .join('');

    container.innerHTML = `<div class="checksum-list">${rows}</div>`;

    container.querySelectorAll('.copy-btn').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const value = btn.getAttribute('data-copy');
        if (!value) return;
        try {
          await navigator.clipboard.writeText(value);
          btn.textContent = tr('btnCopied');
          setTimeout(() => {
            btn.textContent = tr('btnCopy');
          }, 1800);
        } catch (_) {}
      });
    });
  }

  function renderRecommended(os, release) {
    const platform = PLATFORMS.find((p) => p.id === os) || PLATFORMS[0];
    const badge = document.getElementById('detected-os-badge');
    const title = document.getElementById('recommended-title');
    const desc = document.getElementById('recommended-desc');
    const btn = document.getElementById('recommended-btn');
    const heroBtn = document.getElementById('hero-primary-cta');
    const heroLabel = document.getElementById('hero-primary-label');

    if (badge) badge.textContent = tr('detectedOs', { os: platform.label });

    const assets = release && Array.isArray(release.assets) ? release.assets : [];
    const asset = findAssetForPlatform(assets, platform);

    if (release && asset) {
      if (title) title.textContent = tr('recTitleVersion', { tag: release.tag_name, os: platform.label });
      if (desc) desc.textContent = `${asset.name} • ${formatBytes(asset.size)} • ${formatDate(release.published_at)}`;
      if (btn) {
        btn.href = safeExternalHref(asset.browser_download_url);
        btn.textContent = tr('btnDownloadFor', { os: platform.label });
      }
      if (heroBtn) heroBtn.href = safeExternalHref(asset.browser_download_url);
      if (heroLabel) heroLabel.textContent = `${tr('btnDownloadFor', { os: platform.label })} (${release.tag_name})`;
    } else if (release) {
      if (title) title.textContent = tr('recTitleVersion', { tag: release.tag_name, os: platform.label });
      if (desc) desc.textContent = tr('recDescOpenRelease', { os: platform.label });
      if (btn) {
        btn.href = safeExternalHref(release.html_url);
        btn.textContent = tr('btnOpenRelease', { tag: release.tag_name });
      }
      if (heroLabel) heroLabel.textContent = tr('btnOpenRelease', { tag: release.tag_name });
    } else {
      if (title) title.textContent = tr('recTitleFallback', { os: platform.label });
      if (desc) desc.textContent = tr('recDescFallback');
      if (btn) {
        btn.href = RELEASES_PAGE;
        btn.textContent = tr('btnViewReleases');
      }
      if (heroLabel) heroLabel.textContent = tr('btnDownloadFor', { os: platform.label });
    }
  }

  async function loadLatestRelease() {
    detectedOs = detectOS();
    try {
      const response = await fetch(LATEST_RELEASE_API, {
        headers: { Accept: 'application/vnd.github+json' },
      });
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      cachedRelease = await response.json();
      cachedChecksums = extractChecksums(cachedRelease);
    } catch (_) {
      cachedRelease = null;
      cachedChecksums = new Map();
    }
    renderAllDynamic();
  }

  document.addEventListener('DOMContentLoaded', () => {
    initTheme();
    if (window.ZkvI18n) {
      window.ZkvI18n.onChange(() => renderAllDynamic());
    }
    loadLatestRelease();
  });
})();
