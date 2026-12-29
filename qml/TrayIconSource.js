.pragma library

// Only installed theme icons may reach the shared shell's image decoder.
// Never forward application-controlled paths, fallback names, or opaque SNI
// handles: even a qsimage handle can load a file through a named overlay.
var fallbackName = "application-x-executable";

function isValidThemeName(name) {
    if (typeof name !== "string" || name.length === 0 || name.length > 128)
        return false;
    // No URL decoding: escaped separators, schemes, fragments, and filesystem
    // names must not acquire meaning in Qt or Quickshell after validation.
    return /^[A-Za-z0-9]/.test(name) && !/[^A-Za-z0-9_.-]/.test(name);
}

function isSymbolicName(name) {
    return typeof name === "string" && name.endsWith("-symbolic");
}

function extractThemeName(source) {
    const prefix = "image://icon/";
    if (typeof source !== "string" || source.length > 4096 || !source.startsWith(prefix))
        return "";

    const name = source.slice(prefix.length).split("?")[0];
    return isValidThemeName(name) ? name : "";
}

function providerUrl(name) {
    if (!isValidThemeName(name) || name === fallbackName)
        return "image://icon/" + fallbackName;
    return "image://icon/" + name + "?fallback=" + fallbackName;
}

function normalizeToken(value) {
    return String(value || "").trim().toLowerCase().replace(/\.desktop$/, "");
}

function stripCountSuffix(value) {
    return String(value || "").trim().replace(/\s*\([0-9]+\)\s*$/, "").trim();
}

function pushUnique(list, value) {
    const normalized = normalizeToken(value);
    if (normalized !== "" && list.indexOf(normalized) === -1)
        list.push(normalized);
}

function isChromeHostId(itemId) {
    return /^chrome_status_icon_[0-9]{1,6}$/.test(String(itemId || ""));
}

function lookupCandidates(itemId, itemLabel, itemTitle) {
    const id = String(itemId || "").trim();
    const label = stripCountSuffix(itemLabel);
    const title = stripCountSuffix(itemTitle);
    const candidates = [];

    if (isChromeHostId(id)) {
        // Chromium-based browsers share chrome_status_icon_<n>. Use their
        // visible label/title first so Brave, Vivaldi, Edge, etc. resolve to
        // their own installed desktop entry instead of Google Chrome.
        pushUnique(candidates, label);
        pushUnique(candidates, title);
        return candidates;
    }

    pushUnique(candidates, id);
    const strippedStatus = id.replace(/_status_icon_[0-9]{1,6}$/, "");
    pushUnique(candidates, strippedStatus);
    const strippedClient = strippedStatus.replace(/-client-[0-9]{1,6}$/, "");
    pushUnique(candidates, strippedClient);
    const strippedInstance = strippedClient.replace(/[_-][0-9]{1,6}$/, "");
    pushUnique(candidates, strippedInstance);
    pushUnique(candidates, title);
    pushUnique(candidates, label);
    return candidates;
}

function entryPriority(entry) {
    const id = normalizeToken(entry ? entry.id : "");
    const name = normalizeToken(entry ? entry.name : "");
    let score = 0;
    if (entry && entry.noDisplay === true)
        score += 4;
    if (id.indexOf("urlhandler") !== -1 || id.indexOf("url-handler") !== -1 || id.indexOf("handler") !== -1 || name.indexOf("url handler") !== -1)
        score += 2;
    return score;
}

function pickBestEntry(matches) {
    if (!matches || matches.length === 0)
        return null;
    if (matches.length === 1)
        return matches[0];
    const sorted = matches.slice().sort(function (a, b) {
        const diff = entryPriority(a) - entryPriority(b);
        if (diff !== 0)
            return diff;
        return normalizeToken(a.id).localeCompare(normalizeToken(b.id));
    });
    if (entryPriority(sorted[0]) < entryPriority(sorted[1]))
        return sorted[0];
    // Multiple distinct entries with identical priority share the same icon.
    const firstIcon = String(sorted[0].icon || "");
    for (let i = 1; i < sorted.length; i++) {
        if (String(sorted[i].icon || "") !== firstIcon)
            return null;
    }
    return sorted[0];
}

function desktopIconName(entries, itemId, itemLabel, itemTitle) {
    if (!entries || !entries.length)
        return "";
    const validEntries = [];
    for (let i = 0; i < entries.length; i++) {
        const entry = entries[i];
        if (!entry)
            continue;
        const icon = String(entry.icon || "");
        if (!isValidThemeName(icon))
            continue;
        validEntries.push(entry);
    }
    if (validEntries.length === 0)
        return "";

    const candidates = lookupCandidates(itemId, itemLabel, itemTitle);
    if (candidates.length === 0)
        return "";

    // Pass 1: exact desktop id or StartupWMClass match.
    for (let c = 0; c < candidates.length; c++) {
        const token = candidates[c];
        const matches = [];
        for (let i = 0; i < validEntries.length; i++) {
            const entry = validEntries[i];
            if (normalizeToken(entry.id) === token || normalizeToken(entry.startupClass) === token)
                matches.push(entry);
        }
        const best = pickBestEntry(matches);
        if (best)
            return String(best.icon);
    }

    // Pass 2: exact desktop Name match (e.g. Brave -> brave-browser.desktop).
    for (let c = 0; c < candidates.length; c++) {
        const token = candidates[c];
        const matches = [];
        for (let i = 0; i < validEntries.length; i++) {
            if (normalizeToken(validEntries[i].name) === token)
                matches.push(validEntries[i]);
        }
        const best = pickBestEntry(matches);
        if (best)
            return String(best.icon);
    }

    // Pass 3: unique reverse-DNS suffix on desktop id (e.g. md.obsidian.Obsidian).
    for (let c = 0; c < candidates.length; c++) {
        const token = candidates[c];
        const matches = [];
        for (let i = 0; i < validEntries.length; i++) {
            const id = normalizeToken(validEntries[i].id);
            const dot = id.lastIndexOf(".");
            if (dot > 0 && id.slice(dot + 1) === token)
                matches.push(validEntries[i]);
        }
        const best = pickBestEntry(matches);
        if (best)
            return String(best.icon);
    }

    // Pass 4: unique leading word match on desktop Name (e.g. "Brave" -> "Brave Web Browser").
    for (let c = 0; c < candidates.length; c++) {
        const token = candidates[c];
        if (token.length < 3)
            continue;
        const matches = [];
        for (let i = 0; i < validEntries.length; i++) {
            const name = normalizeToken(validEntries[i].name);
            if (name.indexOf(token + " ") === 0)
                matches.push(validEntries[i]);
        }
        const best = pickBestEntry(matches);
        if (best)
            return String(best.icon);
    }

    return "";
}

function chromeThemeIcons(itemLabel) {
    const label = String(itemLabel || "").toLowerCase();
    if (label.indexOf("chromium") !== -1)
        return ["chromium"];
    if (label.indexOf("brave") !== -1)
        return ["brave-desktop", "brave-browser"];
    if (label.indexOf("vivaldi") !== -1)
        return ["vivaldi"];
    if (label.indexOf("edge") !== -1)
        return ["microsoft-edge"];
    if (label.indexOf("opera") !== -1)
        return ["opera"];
    return ["google-chrome"];
}

function staticFallbackIcons(itemId, itemLabel) {
    const id = String(itemId || "");
    // Known apps whose SNI items provide a pixmap or file path instead of a
    // theme icon name. Used when no matching desktop entry is available.
    if (/^Roam_status_icon_[0-9]{1,6}$/.test(id))
        return ["roam"];
    if (isChromeHostId(id))
        return chromeThemeIcons(itemLabel);
    if (/^superwhisper$/.test(id))
        return ["superwhisper"];
    return [];
}

function fallbackCandidates(entries, itemId, itemLabel, itemTitle) {
    const result = [];
    const desktopIcon = desktopIconName(entries, itemId, itemLabel, itemTitle);
    if (isValidThemeName(desktopIcon))
        result.push(desktopIcon);
    const statics = staticFallbackIcons(itemId, itemLabel || itemTitle);
    for (let i = 0; i < statics.length; i++) {
        if (isValidThemeName(statics[i]) && result.indexOf(statics[i]) === -1)
            result.push(statics[i]);
    }
    return result;
}

function resolveIcon(source, itemId, itemLabel, itemTitle, resolver) {
    const named = extractThemeName(source);
    if (named !== "") {
        if (resolver) {
            const indexed = typeof resolver.trustedUrl === "function" ? String(resolver.trustedUrl(named) || "") : "";
            if (indexed !== "")
                return {
                    source: indexed,
                    iconName: named,
                    symbolic: isSymbolicName(named)
                };
            const inTheme = typeof resolver.hasThemeIcon === "function" ? resolver.hasThemeIcon(named) === true : true;
            if (inTheme)
                return {
                    source: providerUrl(named),
                    iconName: named,
                    symbolic: isSymbolicName(named)
                };
            // Theme name is missing from installed themes (for example, a
            // private IconThemePath was stripped). Fall through to installed
            // desktop-entry lookup instead of immediately showing the generic icon.
        } else {
            return {
                source: providerUrl(named),
                iconName: named,
                symbolic: isSymbolicName(named)
            };
        }
    }

    const entries = resolver && resolver.entries ? resolver.entries : [];
    const candidates = fallbackCandidates(entries, itemId, itemLabel, itemTitle);
    if (resolver) {
        for (let i = 0; i < candidates.length; i++) {
            const candidate = candidates[i];
            const indexed = typeof resolver.trustedUrl === "function" ? String(resolver.trustedUrl(candidate) || "") : "";
            if (indexed !== "")
                return {
                    source: indexed,
                    iconName: candidate,
                    symbolic: isSymbolicName(candidate)
                };
            if (typeof resolver.hasThemeIcon === "function" && resolver.hasThemeIcon(candidate) === true)
                return {
                    source: providerUrl(candidate),
                    iconName: candidate,
                    symbolic: isSymbolicName(candidate)
                };
        }
        const genericIndexed = typeof resolver.trustedUrl === "function" ? String(resolver.trustedUrl(fallbackName) || "") : "";
        return {
            source: genericIndexed !== "" ? genericIndexed : providerUrl(fallbackName),
            iconName: fallbackName,
            symbolic: false
        };
    }

    const chosen = candidates.length > 0 ? candidates[0] : fallbackName;
    return {
        source: providerUrl(chosen),
        iconName: chosen,
        symbolic: isSymbolicName(chosen)
    };
}

function themeSource(source, itemId, itemLabel, itemTitle, resolver) {
    return resolveIcon(source, itemId, itemLabel, itemTitle, resolver).source;
}

// Compute optical scale and ink center from a 32-bit RGBA pixel buffer so
// padded app icons (such as 512x512 themed SVGs or 22x22 status icons) match
// the painted visual extent of OpticalStatusGlyph and BarIconContent.
function opticalBoundsFromRgba(data, width, height) {
    const fallback = {
        scale: 1,
        centerX: 0.5,
        centerY: 0.5
    };
    const w = Number(width) || 0;
    const h = Number(height) || 0;
    if (!data || w <= 0 || h <= 0 || data.length < w * h * 4)
        return fallback;

    function scan(threshold) {
        let minX = w;
        let maxX = -1;
        let minY = h;
        let maxY = -1;
        for (let y = 0; y < h; y++) {
            const row = y * w;
            for (let x = 0; x < w; x++) {
                if (data[(row + x) * 4 + 3] >= threshold) {
                    if (x < minX)
                        minX = x;
                    if (x > maxX)
                        maxX = x;
                    if (y < minY)
                        minY = y;
                    if (y > maxY)
                        maxY = y;
                }
            }
        }
        return maxX >= minX && maxY >= minY ? {
            minX: minX,
            maxX: maxX,
            minY: minY,
            maxY: maxY
        } : null;
    }

    // Prefer solid visual edges (ignoring soft anti-aliased halos), falling
    // back to a lower threshold for translucent icons.
    const box = scan(96) || scan(24);
    if (!box)
        return fallback;

    const inkW = box.maxX - box.minX + 1;
    const inkH = box.maxY - box.minY + 1;
    const fill = Math.max(inkW / w, inkH / h);
    if (!isFinite(fill) || fill <= 0)
        return fallback;

    const scale = Math.min(1.5, Math.max(1.0, 1.0 / fill));
    return {
        scale: scale,
        centerX: (box.minX + box.maxX + 1) / (2 * w),
        centerY: (box.minY + box.maxY + 1) / (2 * h)
    };
}
