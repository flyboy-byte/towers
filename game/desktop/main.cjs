// Towers desktop app: starts the war room, shows the game in its own window,
// stops the server on quit. Run it with the system's electron.
const { app, BrowserWindow, Menu, dialog, shell } = require('electron');
const { spawn } = require('node:child_process');
const net = require('node:net');
const path = require('node:path');

const repo = path.resolve(__dirname, '../..');
let lan = process.argv.includes('--lan');
let server = null, win = null;

const free = (port) => new Promise((ok) => {
  const probe = net.createServer().once('error', () => ok(false)).once('listening', () => probe.close(() => ok(true)));
  probe.listen(port, '0.0.0.0');
});

async function startServer() {
  // agents' join commands name the port, so keep 8000 unless something else has it
  let port = 8000;
  while (port < 8020 && !(await free(port))) port++;
  server = spawn(path.join(repo, '.venv/bin/python'), ['-u', '-m', 'arena.warroom', '--port', String(port), ...(lan ? ['--lan'] : [])], { cwd: repo });
  let log = '';
  return new Promise((ok, fail) => {
    const read = (d) => {
      log = (log + d).slice(-2000);
      // load only once our own server says it is up, never whatever else holds a port
      if (/Uvicorn running|Host screen:/.test(log)) setTimeout(() => ok(`http://127.0.0.1:${port}/?lang=en`), 600);
    };
    server.stdout.on('data', read);
    server.stderr.on('data', read);
    server.once('error', fail);
    server.once('exit', () => fail(new Error(log || 'the server stopped')));
  });
}

function stopServer() {
  if (server) { server.removeAllListeners('exit'); server.kill(); server = null; }
}

async function open() {
  try {
    const url = await startServer();
    await win.loadURL(url);
  } catch (error) {
    dialog.showErrorBox('Towers could not start', `${error.message}\n\nRun game/install.sh once, then try again.`);
    app.quit();
  }
}

function menu() {
  Menu.setApplicationMenu(Menu.buildFromTemplate([
    { label: 'Game', submenu: [
      { label: 'New battle', accelerator: 'CmdOrCtrl+N', click: () => win.reload() },
      { label: 'Friends on my network can join', type: 'checkbox', checked: lan, click: (item) => { lan = item.checked; stopServer(); open(); } },
      { type: 'separator' }, { role: 'quit' },
    ] },
    { label: 'View', submenu: [{ role: 'togglefullscreen' }, { role: 'resetZoom' }, { role: 'zoomIn' }, { role: 'zoomOut' }] },
  ]));
}

app.setName('Towers');
if (!app.requestSingleInstanceLock()) app.quit();
else {
  app.on('second-instance', () => { if (win) { win.restore(); win.focus(); } });
  app.whenReady().then(() => {
    menu();
    win = new BrowserWindow({ width: 1280, height: 800, backgroundColor: '#181613', icon: path.join(__dirname, 'towers.png'), autoHideMenuBar: false,
      webPreferences: { sandbox: true, contextIsolation: true, nodeIntegration: false } });
    win.maximize();
    // the window only ever shows the local game; other links open in the browser
    win.webContents.on('will-navigate', (e, url) => { if (!url.startsWith('http://127.0.0.1:')) e.preventDefault(); });
    win.webContents.setWindowOpenHandler(({ url }) => { if (url.startsWith('https://')) shell.openExternal(url); return { action: 'deny' }; });
    open();
  });
  app.on('window-all-closed', () => app.quit());
  app.on('quit', stopServer);
}
