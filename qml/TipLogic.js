.pragma library

// A tip has a stable ID so dismissing it does not hide future tips.
function select(tips, dismissed) {
    const ignored = dismissed || [];
    for (const tip of tips || []) {
        if (tip && tip.eligible === true && ignored.indexOf(tip.id) === -1)
            return tip;
    }
    return null;
}

function dockOverlap(state) {
    const workspaceMatches = !!state && (state.dockOnAllWorkspaces === true || state.workspaceMode === "floating");
    return !!state && state.dockEnabled === true && state.dockPosition === "bottom" && state.dockAutohide === false && state.barPosition === "bottom" && workspaceMatches && state.fullscreenMode === 0 && state.screenName !== "";
}

function dockActionCommands(position, useVisibility) {
    if (["left", "top", "right"].indexOf(position) === -1)
        return [];
    const hideCommand = useVisibility === true ? ["omarchy", "dock", "visibility", "hidden"] : ["omarchy", "dock", "autohide", "on"];
    return [["omarchy", "dock", "position", position], hideCommand];
}
