.pragma library

// Only installed theme icons may reach the shared shell's image decoder.
// Never forward application-controlled paths, fallback names, or opaque SNI
// handles: even a qsimage handle can load a file through a named overlay.
var fallbackName = "application-x-executable";

function chromeThemeIcon(itemLabel) {
    const label = String(itemLabel || "").toLowerCase();
    if (label.indexOf("chromium") !== -1)
        return "chromium";
    if (label.indexOf("brave") !== -1)
        return "brave-browser";
    if (label.indexOf("vivaldi") !== -1)
        return "vivaldi";
    if (label.indexOf("edge") !== -1)
        return "microsoft-edge";
    if (label.indexOf("opera") !== -1)
        return "opera";
    return "google-chrome";
}

function fallbackSource(itemId, itemLabel) {
    const id = String(itemId || "");
    // Known apps whose SNI items provide a pixmap or file path instead of a
    // theme icon name. Map each exact ID to a fixed installed theme icon
    // instead of decoding application-supplied pixmaps or file paths.
    if (/^Roam_status_icon_[0-9]{1,6}$/.test(id))
        return "image://icon/roam?fallback=" + fallbackName;
    if (/^chrome_status_icon_[0-9]{1,6}$/.test(id))
        return "image://icon/" + chromeThemeIcon(itemLabel) + "?fallback=" + fallbackName;
    if (/^superwhisper$/.test(id))
        return "image://icon/superwhisper?fallback=" + fallbackName;
    return "image://icon/" + fallbackName;
}

function themeSource(source, itemId, itemLabel) {
    const prefix = "image://icon/";
    if (typeof source !== "string" || source.length > 4096 || !source.startsWith(prefix))
        return fallbackSource(itemId, itemLabel);

    const name = source.slice(prefix.length).split("?")[0];
    // No URL decoding: escaped separators, schemes, fragments, and filesystem
    // names must not acquire meaning in Qt or Quickshell after validation.
    if (name.length > 128 || !/^[A-Za-z0-9]/.test(name) || /[^A-Za-z0-9_.-]/.test(name))
        return fallbackSource(itemId, itemLabel);

    return prefix + name + "?fallback=" + fallbackName;
}
