const { app, BrowserWindow, shell, ipcMain } = require('electron');
const path = require('path');
const fs = require('fs');

if (!app.requestSingleInstanceLock()) app.quit();

// Remember whether the player likes fullscreen (it starts fullscreen the first time).
const prefsFile = () => path.join(app.getPath('userData'), 'window.json');
function loadPrefs() { try { return JSON.parse(fs.readFileSync(prefsFile(), 'utf8')); } catch (e) { return {}; } }
function savePrefs(p) { try { fs.writeFileSync(prefsFile(), JSON.stringify(p)); } catch (e) { /* not fatal */ } }

let win;
function createWindow() {
  const prefs = loadPrefs();
  win = new BrowserWindow({
    width: 1440,
    height: 860,
    minWidth: 960,
    minHeight: 620,
    title: 'Cabin Keeper',
    backgroundColor: '#0B1020',
    autoHideMenuBar: true,
    fullscreen: prefs.fullscreen !== false,
    show: false,
    icon: path.join(__dirname, 'icon.png'),
    webPreferences: {
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: true,
      backgroundThrottling: false,
      preload: path.join(__dirname, 'preload.js'),
    },
  });
  win.setMenu(null);
  win.loadFile(path.join(__dirname, 'index.html'));
  win.once('ready-to-show', () => win.show());

  const toggle = () => {
    const on = !win.isFullScreen();
    win.setFullScreen(on);
    if (!on) win.webContents.executeJavaScript('document.fullscreenElement && document.exitFullscreen()').catch(() => {});
    return on;
  };
  const changed = on => { savePrefs({ ...loadPrefs(), fullscreen: on }); win.webContents.send('fs-changed', on); };
  win.on('enter-full-screen', () => changed(true));
  win.on('leave-full-screen', () => changed(false));
  ipcMain.handle('fs-toggle', () => toggle());
  ipcMain.handle('fs-get', () => win.isFullScreen());
  ipcMain.handle('app-quit', () => app.quit());   // "Quit" on the title menu

  // F11 or Alt+Enter toggle fullscreen; Ctrl+R / F5 reload are left out so a stray key can't interrupt a run.
  win.webContents.on('before-input-event', (e, input) => {
    if (input.type === 'keyDown' && (input.key === 'F11' || (input.alt && input.key === 'Enter'))) {
      toggle();
      e.preventDefault();
    }
  });
  // Open any outside link in the real browser, never inside the game window.
  win.webContents.setWindowOpenHandler(({ url }) => { shell.openExternal(url); return { action: 'deny' }; });
  win.webContents.on('will-navigate', (e, url) => { if (!url.startsWith('file:')) { e.preventDefault(); shell.openExternal(url); } });
}

app.on('second-instance', () => { if (win) { if (win.isMinimized()) win.restore(); win.focus(); } });
app.whenReady().then(createWindow);
app.on('window-all-closed', () => app.quit());
