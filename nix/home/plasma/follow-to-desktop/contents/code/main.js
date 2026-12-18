// Meta+Shift+N: sends the active window to desktop N and switches to that
// desktop, so the window and you end up in the same place.
// KWin only ships "Window to Desktop N", which moves the window but leaves
// you where you were.
function moveAndFollow(n) {
    const desktop = workspace.desktops[n - 1];
    if (!desktop) return;
    const win = workspace.activeWindow;
    if (win && !win.specialWindow && !win.onAllDesktops) {
        win.desktops = [desktop];
    }
    workspace.currentDesktop = desktop;
    if (win) workspace.activeWindow = win;
}

for (let i = 1; i <= 9; i++) {
    const n = i;
    registerShortcut(
        "Move Window and Follow to Desktop " + n,
        "Move window to desktop " + n + " and follow it",
        "Meta+Shift+" + n,
        function () { moveAndFollow(n); }
    );
}
