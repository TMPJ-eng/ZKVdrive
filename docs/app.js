(() => {
  'use strict';

  const REPO = 'TMPJ-eng/ZKVdrive';
  const LATEST_RELEASE_API = `https://api.github.com/repos/${REPO}/releases/latest`;
  const RELEASES_PAGE = `https://github.com/${REPO}/releases`;

  const PLATFORMS = [
    {
      id: 'macos',
      label: 'macOS',
      subtitle: 'Apple Silicon & Intel (.dmg / .zip)',
      matchers: [/\.dmg$/i, /macos.*\.(zip|pkg|tar\.gz)$/i, /darwin/i],
    },
    {
      id: 'windows',
      label: 'Windows',
      subtitle: 'Windows 10 / 11 (.exe / .msix / .zip)',
      matchers: [/\.msix$/i, /\.exe$/i, /windows.*\.zip$/i, /win64/i],
    },
    {
      id: 'linux',
      label: 'Linux',
      subtitle: 'AppImage / .deb / .tar.gz',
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
      subtitle: 'iPhone & iPad (.ipa)',
      matchers: [/\.ipa$/i, /ios/i],
    },
  ];

  // ---------------------------------------------------------------------------
  // Theme toggle (respects prefers-color-scheme by default)
  // ---------------------------------------------------------------------------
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

  // ---------------------------------------------------------------------------
  // Visitor OS Detection
  // ---------------------------------------------------------------------------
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
      return new Intl.DateTimeFormat('en-US', {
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

  // Extracts SHA-256 hashes from GitHub asset `digest` field or release body.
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

  function renderPlatforms(detectedOs, release) {
    const grid = document.getElementById('platforms-grid');
    if (!grid) return;

    const assets = release && Array.isArray(release.assets) ? release.assets : [];
    const cardsHtml = PLATFORMS.map((p) => {
      const asset = findAssetForPlatform(assets, p);
      const isCurrent = p.id === detectedOs;
      const href = asset ? asset.browser_download_url : RELEASES_PAGE;
      const meta = asset
        ? `${escapeHtml(asset.name)} (${formatBytes(asset.size)})`
        : p.subtitle;
      const cta = asset ? 'Download' : 'View Releases';

      return `
        <div class="card platform-card ${isCurrent ? 'is-current' : ''}">
          <div class="platform-top">
            <span class="platform-name">${escapeHtml(p.label)}</span>
            ${isCurrent ? '<span class="pill">Your OS</span>' : ''}
          </div>
          <div class="platform-meta">${meta}</div>
          <a class="btn ${isCurrent ? 'btn-primary' : 'btn-secondary'} btn-sm" href="${escapeHtml(href)}" target="_blank" rel="noopener noreferrer">
            ${cta}
          </a>
        </div>
      `;
    }).join('');

    grid.innerHTML = cardsHtml;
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
            Download the checksum manifest for this release:
            <a href="${escapeHtml(shaFileAsset.browser_download_url)}" target="_blank" rel="noopener noreferrer">
              <code>${escapeHtml(shaFileAsset.name)}</code>
            </a>
          </p>
        `;
      } else {
        container.innerHTML = `
          <p class="muted">
            SHA-256 checksums will appear here automatically as soon as a binary release is published on
            <a href="${RELEASES_PAGE}" target="_blank" rel="noopener noreferrer">GitHub Releases</a>.
          </p>
        `;
      }
      return;
    }

    const rows = Array.from(checksums.entries())
      .map(
        ([fileName, hash]) => `
        <div class="checksum-row">
          <div>
            <div class="checksum-file">${escapeHtml(fileName)}</div>
            <div class="checksum-hash">${escapeHtml(hash)}</div>
          </div>
          <button class="copy-btn" type="button" data-copy="${escapeHtml(hash)}">Copy</button>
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
          btn.textContent = 'Copied ✓';
          setTimeout(() => {
            btn.textContent = 'Copy';
          }, 1800);
        } catch (_) {}
      });
    });
  }

  function renderRecommended(detectedOs, release) {
    const platform = PLATFORMS.find((p) => p.id === detectedOs) || PLATFORMS[0];
    const badge = document.getElementById('detected-os-badge');
    const title = document.getElementById('recommended-title');
    const desc = document.getElementById('recommended-desc');
    const btn = document.getElementById('recommended-btn');
    const heroBtn = document.getElementById('hero-primary-cta');
    const heroLabel = document.getElementById('hero-primary-label');

    if (badge) badge.textContent = `Detected OS: ${platform.label}`;

    const assets = release && Array.isArray(release.assets) ? release.assets : [];
    const asset = findAssetForPlatform(assets, platform);

    if (release && asset) {
      if (title) title.textContent = `ZKVdrive ${release.tag_name} for ${platform.label}`;
      if (desc) desc.textContent = `${asset.name} • ${formatBytes(asset.size)} • Released ${formatDate(release.published_at)}`;
      if (btn) {
        btn.href = asset.browser_download_url;
        btn.textContent = `Download for ${platform.label}`;
      }
      if (heroBtn) heroBtn.href = asset.browser_download_url;
      if (heroLabel) heroLabel.textContent = `Download for ${platform.label} (${release.tag_name})`;
    } else if (release) {
      if (title) title.textContent = `ZKVdrive ${release.tag_name} (${platform.label})`;
      if (desc) desc.textContent = `Browse available files for ${platform.label} on the GitHub Release page.`;
      if (btn) {
        btn.href = release.html_url || RELEASES_PAGE;
        btn.textContent = `Open Release ${release.tag_name}`;
      }
      if (heroLabel) heroLabel.textContent = `Download ZKVdrive ${release.tag_name}`;
    } else {
      if (title) title.textContent = `ZKVdrive for ${platform.label}`;
      if (desc) desc.textContent = 'No binary release published yet — check GitHub Releases or build from source.';
      if (btn) {
        btn.href = RELEASES_PAGE;
        btn.textContent = 'View GitHub Releases';
      }
      if (heroLabel) heroLabel.textContent = `Download for ${platform.label}`;
    }
  }

  async function loadLatestRelease() {
    const detectedOs = detectOS();
    const heroMeta = document.getElementById('hero-version-meta');
    const releaseSubtitle = document.getElementById('release-status-subtitle');

    try {
      const response = await fetch(LATEST_RELEASE_API, {
        headers: { Accept: 'application/vnd.github+json' },
      });

      if (!response.ok) {
        throw new Error(`HTTP ${response.status}`);
      }

      const release = await response.json();
      const checksums = extractChecksums(release);

      if (heroMeta) {
        heroMeta.textContent = `Latest version: ${release.tag_name} • Published ${formatDate(release.published_at)}`;
      }
      if (releaseSubtitle) {
        releaseSubtitle.textContent = `Version ${release.tag_name} available for direct download from GitHub Releases.`;
      }

      renderRecommended(detectedOs, release);
      renderPlatforms(detectedOs, release);
      renderChecksums(checksums, release);
    } catch (_) {
      if (heroMeta) {
        heroMeta.textContent = 'Open-source code on GitHub • Official binary releases coming soon';
      }
      if (releaseSubtitle) {
        releaseSubtitle.textContent = 'Official binaries will appear here automatically once the first GitHub Release is published.';
      }
      renderRecommended(detectedOs, null);
      renderPlatforms(detectedOs, null);
      renderChecksums(new Map(), null);
    }
  }

  document.addEventListener('DOMContentLoaded', () => {
    initTheme();
    loadLatestRelease();
  });
})();
