import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris

Item {
    id: state
    visible: false

    // Set by shell.qml: true only when at least one monitor is on WS 10
    property bool activeOnAnyScreen: false
    property bool scratchpadFocused: false
    property bool scratchpadHovered: false

    readonly property string repoDir: Quickshell.env("WS10_DASHBOARD_DIR")
        || ((Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/quickshell/ws10-dashboard")
    readonly property string scriptsDir: repoDir + "/scripts"
    readonly property string dataDir: repoDir + "/data"

    // --- User configuration (data/config.json) ---
    property var config: ({
        weather: { card_title: "WEATHER", city: "London" },
        cards: {
            lab_title: "LAB & HOMELAB STATUS",
            projects_title: "PROJECTS HUB & DEV BOARD",
            logs_title: "SYSTEM LOGS",
            toggles_title: "QUICK TOGGLES & AUTOMATION"
        },
        toggles: []
    })

    // --- System & Homelab Metrics ---
    property real cpuPct: 0
    property var cpuHistory: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    property var ram: ({ percent: 0, used_gb: 0, total_gb: 0 })
    property var gpu: ({ busy: 0, temp: 0, vram_used_mb: 0, vram_total_mb: 0, available: false })
    property var disks: ({ root_pct: 0, home_pct: 0 })
    property var services: ({
        tailscale: { state: "offline", detail: "CHECKING..." },
        node: { state: "offline", detail: "OFFLINE" },
        web: { state: "offline", detail: "IDLE" },
        process: { state: "offline", detail: "IDLE" },
        ollama: { state: "offline", detail: "IDLE" }
    })
    property var projects: []
    property var logs: []
    property bool gameModeOn: false
    property bool noiseSuppressOn: false

    // --- Weather ---
    property var weather: ({
        city: "London",
        temp: "--°C",
        condition: "Loading...",
        humidity: "--%",
        wind: "-- km/h",
        sunset: "--:--",
        forecast: []
    })

    // --- Todos, Agenda, Pomodoro ---
    property var todos: []
    property var agenda: []
    property int pomoCompletedToday: 0
    property int pomoDailyGoal: 4
    property int pomoRemainingSec: 25 * 60
    property bool pomoRunning: false
    property bool pomoBreakMode: false

    // --- PipeWire Audio ---
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property int volumePct: (sink && sink.audio) ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool sinkMuted: (sink && sink.audio) ? sink.audio.muted : false
    readonly property bool micMuted: (source && source.audio) ? source.audio.muted : false
    readonly property string activeSinkName: sink ? (sink.nickname || sink.description || sink.name || "").toLowerCase() : ""

    function setVolume(pct) {
        if (sink && sink.audio) {
            sink.audio.muted = false;
            sink.audio.volume = Math.max(0.0, Math.min(1.0, pct / 100.0));
        }
    }

    function toggleMicMute() {
        if (source && source.audio) {
            source.audio.muted = !source.audio.muted;
        }
    }

    function selectOutputCategory(category) {
        if (!Pipewire.nodes || !Pipewire.nodes.values) return;
        let candidates = [];
        for (let i = 0; i < Pipewire.nodes.values.length; i++) {
            let n = Pipewire.nodes.values[i];
            if (n.isSink && !n.isStream && n.audio) {
                candidates.push(n);
            }
        }
        if (candidates.length === 0) return;

        let match = null;
        for (let i = 0; i < candidates.length; i++) {
            let label = ((candidates[i].nickname || "") + " " + (candidates[i].description || "") + " " + (candidates[i].name || "")).toLowerCase();
            if (category === "bluetooth" && (label.includes("bluez") || label.includes("bluetooth") || label.includes("bt"))) {
                match = candidates[i]; break;
            }
            if (category === "headphones" && (label.includes("headphone") || label.includes("headset") || label.includes("ear") || label.includes("usb"))) {
                match = candidates[i]; break;
            }
            if (category === "speakers" && (label.includes("speaker") || label.includes("analog") || label.includes("alc") || label.includes("built-in"))) {
                match = candidates[i]; break;
            }
        }
        if (match) {
            Pipewire.preferredDefaultAudioSink = match;
        } else if (category === "speakers") {
            Pipewire.preferredDefaultAudioSink = candidates[0];
        } else {
            notifyUser("Audio (" + category + ")", "No " + category + " device is connected in PipeWire.");
        }
    }

    function outputCategoryActive() {
        if (activeSinkName.includes("bluez") || activeSinkName.includes("bluetooth")) return "bluetooth";
        if (activeSinkName.includes("headphone") || activeSinkName.includes("headset") || activeSinkName.includes("usb")) return "headphones";
        return "speakers";
    }

    // --- MPRIS Media ---
    readonly property var activePlayer: {
        if (!Mpris.players || !Mpris.players.values || Mpris.players.values.length === 0) return null;
        for (let i = 0; i < Mpris.players.values.length; i++) {
            if (Mpris.players.values[i].isPlaying) return Mpris.players.values[i];
        }
        return Mpris.players.values[0];
    }
    readonly property bool mediaPlaying: activePlayer ? activePlayer.isPlaying : false
    readonly property string trackDisplay: {
        if (!activePlayer) return "No media playing";
        let t = activePlayer.trackTitle || "Unknown Track";
        let a = activePlayer.trackArtist || "";
        return a ? (t + " - " + a) : t;
    }
    readonly property string trackArtUrl: activePlayer ? (activePlayer.trackArtUrl || "") : ""

    function mediaToggle() { if (activePlayer && activePlayer.canTogglePlaying) activePlayer.togglePlaying(); }
    function mediaNext() { if (activePlayer && activePlayer.canGoNext) activePlayer.next(); }
    function mediaPrev() { if (activePlayer && activePlayer.canGoPrevious) activePlayer.previous(); }

    // --- Actions & Persistence ---
    function runAction(actionName, arg) {
        let args = ["python3", scriptsDir + "/actions.py", actionName];
        if (arg !== undefined && arg !== "") args.push(arg);
        actionProc.command = args;
        actionProc.running = true;
        delayedRefreshTimer.restart();
    }

    function addTodo(text) {
        let clean = text.trim();
        if (!clean) return;
        todoProc.command = ["python3", scriptsDir + "/todos_ctl.py", "add", clean];
        todoProc.running = true;
    }

    function toggleTodo(id) {
        todoProc.command = ["python3", scriptsDir + "/todos_ctl.py", "toggle", id];
        todoProc.running = true;
    }

    function deleteTodo(id) {
        todoProc.command = ["python3", scriptsDir + "/todos_ctl.py", "delete", id];
        todoProc.running = true;
    }

    function notifyUser(title, body) {
        notifyProc.command = ["notify-send", "-a", "WS10 Dashboard", title, body];
        notifyProc.running = true;
    }

    // --- Pomodoro ---
    function pomoStart() { pomoRunning = true; }
    function pomoPause() { pomoRunning = false; }
    function pomoReset() {
        pomoRunning = false;
        pomoRemainingSec = pomoBreakMode ? 5 * 60 : 25 * 60;
    }
    function pomoBreak() {
        pomoRunning = false;
        pomoBreakMode = !pomoBreakMode;
        pomoRemainingSec = pomoBreakMode ? 5 * 60 : 25 * 60;
    }
    function formatPomo(sec) {
        let m = Math.floor(sec / 60);
        let s = sec % 60;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }

    Timer {
        id: pomoTicker
        interval: 1000
        repeat: true
        running: state.pomoRunning
        onTriggered: {
            if (state.pomoRemainingSec > 1) {
                state.pomoRemainingSec -= 1;
            } else {
                state.pomoRunning = false;
                if (!state.pomoBreakMode) {
                    pomoProc.command = ["python3", state.scriptsDir + "/pomodoro_ctl.py", "complete"];
                    pomoProc.running = true;
                    state.notifyUser("Pomodoro complete", "Focus session finished. Take a break.");
                    state.pomoBreakMode = true;
                    state.pomoRemainingSec = 5 * 60;
                } else {
                    state.notifyUser("Break finished", "Ready for the next focus session.");
                    state.pomoBreakMode = false;
                    state.pomoRemainingSec = 25 * 60;
                }
            }
        }
    }

    // --- File Watchers (reactive, zero polling) ---
    FileView {
        id: configFile
        path: state.dataDir + "/config.json"
        watchChanges: true
        onFileChanged: {
            reload();
            if (state.activeOnAnyScreen) {
                if (!metricsProc.running) metricsProc.running = true;
                weatherProc.command = ["python3", state.scriptsDir + "/fetch_weather.py", "--force"];
                if (!weatherProc.running) weatherProc.running = true;
            }
        }
        onTextChanged: {
            try {
                let parsed = JSON.parse(text());
                if (parsed && typeof parsed === "object") state.config = parsed;
            } catch (e) {}
        }
    }

    FileView {
        id: todosFile
        path: state.dataDir + "/todos.json"
        watchChanges: true
        onFileChanged: reload()
        onTextChanged: {
            try {
                let parsed = JSON.parse(text());
                if (Array.isArray(parsed)) state.todos = parsed;
            } catch (e) {}
        }
    }

    FileView {
        id: agendaFile
        path: state.dataDir + "/agenda.json"
        watchChanges: true
        onFileChanged: reload()
        onTextChanged: {
            try {
                let parsed = JSON.parse(text());
                if (Array.isArray(parsed)) state.agenda = parsed;
            } catch (e) {}
        }
    }

    FileView {
        id: pomoFile
        path: state.dataDir + "/pomodoro.json"
        watchChanges: true
        onFileChanged: reload()
        onTextChanged: {
            try {
                let parsed = JSON.parse(text());
                if (parsed && parsed.completed_today !== undefined) {
                    state.pomoCompletedToday = parsed.completed_today;
                    state.pomoDailyGoal = parsed.daily_goal || 4;
                }
            } catch (e) {}
        }
    }

    // --- Pollers (ONLY active when WS 10 is visible!) ---
    onActiveOnAnyScreenChanged: {
        if (activeOnAnyScreen) {
            if (!metricsProc.running) metricsProc.running = true;
            if (!weatherProc.running) weatherProc.running = true;
            if (!pomoProc.running) {
                pomoProc.command = ["python3", scriptsDir + "/pomodoro_ctl.py", "get"];
                pomoProc.running = true;
            }
        }
    }

    Timer {
        id: metricsTimer
        interval: 2000
        repeat: true
        running: state.activeOnAnyScreen
        onTriggered: {
            if (!metricsProc.running) metricsProc.running = true;
        }
    }

    Timer {
        id: weatherTimer
        interval: 900000 // 15 min
        repeat: true
        running: state.activeOnAnyScreen
        onTriggered: {
            if (!weatherProc.running) weatherProc.running = true;
        }
    }

    Timer {
        id: delayedRefreshTimer
        interval: 800
        repeat: false
        onTriggered: {
            if (!metricsProc.running) metricsProc.running = true;
        }
    }

    Process {
        id: metricsProc
        command: ["python3", state.scriptsDir + "/collect_metrics.py"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    state.cpuPct = d.cpu || 0;
                    let hist = state.cpuHistory.slice(1);
                    hist.push(state.cpuPct);
                    state.cpuHistory = hist;
                    if (d.ram) state.ram = d.ram;
                    if (d.gpu) state.gpu = d.gpu;
                    if (d.disks) state.disks = d.disks;
                    if (d.services) state.services = d.services;
                    if (d.projects) state.projects = d.projects;
                    if (d.logs) state.logs = d.logs;
                    state.gameModeOn = Boolean(d.gamemode);
                    state.noiseSuppressOn = Boolean(d.noise_suppress);
                } catch (e) {}
            }
        }
    }

    Process {
        id: weatherProc
        command: ["python3", state.scriptsDir + "/fetch_weather.py"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    let w = JSON.parse(text);
                    if (w && w.city) state.weather = w;
                } catch (e) {}
            }
        }
    }

    Process {
        id: todoProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text);
                    if (Array.isArray(parsed)) state.todos = parsed;
                } catch (e) {}
            }
        }
    }

    Process {
        id: pomoProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text);
                    if (parsed && parsed.completed_today !== undefined) {
                        state.pomoCompletedToday = parsed.completed_today;
                        state.pomoDailyGoal = parsed.daily_goal || 4;
                    }
                } catch (e) {}
            }
        }
    }

    Process { id: actionProc }
    Process { id: notifyProc }
}
