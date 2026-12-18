// Meta+Shift+N: manda la ventana activa al escritorio N y cambia a ese
// escritorio, de modo que la ventana y tú acabáis en el mismo sitio.
// KWin solo trae "Window to Desktop N", que mueve la ventana pero te deja
// donde estabas.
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
        "Mover ventana al escritorio " + n + " y seguirla",
        "Meta+Shift+" + n,
        function () { moveAndFollow(n); }
    );
}
