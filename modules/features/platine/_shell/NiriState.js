.pragma library
// Pure reducer over niri's JSON event stream. Shared by the shell and the node test.

function empty() {
    return { workspaces: {}, windows: {}, casts: {} };
}

function apply(state, event) {
    const kind = Object.keys(event)[0];
    const e = event[kind];
    if (kind === "WorkspacesChanged") {
        state.workspaces = {};
        e.workspaces.forEach(function (w) { state.workspaces[w.id] = w; });
    } else if (kind === "WorkspaceActivated") {
        const out = state.workspaces[e.id] ? state.workspaces[e.id].output : null;
        Object.keys(state.workspaces).forEach(function (id) {
            const w = state.workspaces[id];
            if (w.output === out) w.is_active = (w.id === e.id);
            if (e.focused) w.is_focused = (w.id === e.id);
        });
    } else if (kind === "WorkspaceActiveWindowChanged") {
        if (state.workspaces[e.workspace_id]) state.workspaces[e.workspace_id].active_window_id = e.active_window_id;
    } else if (kind === "WindowsChanged") {
        state.windows = {};
        e.windows.forEach(function (w) { state.windows[w.id] = w; });
    } else if (kind === "WindowOpenedOrChanged") {
        state.windows[e.window.id] = e.window;
    } else if (kind === "WindowClosed") {
        delete state.windows[e.id];
    } else if (kind === "WindowFocusChanged") {
        Object.keys(state.windows).forEach(function (id) {
            state.windows[id].is_focused = (state.windows[id].id === e.id);
        });
    } else if (kind === "CastsChanged") {
        state.casts = {};
        e.casts.forEach(function (c) { state.casts[c.stream_id] = c; });
    } else if (kind === "CastStartedOrChanged") {
        state.casts[e.cast.stream_id] = e.cast;
    } else if (kind === "CastStopped") {
        delete state.casts[e.stream_id];
    } else if (kind === "WindowLayoutsChanged") {
        e.changes.forEach(function (c) {
            if (state.windows[c[0]]) state.windows[c[0]].layout = c[1];
        });
    }
    return state;
}

// Columns of the active workspace on an output: [{width, focused}], in layout order.
function columns(state, output) {
    let ws = null;
    Object.keys(state.workspaces).forEach(function (id) {
        const w = state.workspaces[id];
        if (w.output === output && w.is_active) ws = w;
    });
    if (!ws) return [];
    const cols = {};
    Object.keys(state.windows).forEach(function (id) {
        const w = state.windows[id];
        if (w.workspace_id !== ws.id || w.is_floating || !w.layout || !w.layout.pos_in_scrolling_layout) return;
        const c = w.layout.pos_in_scrolling_layout[0];
        if (!cols[c]) cols[c] = { index: c, width: w.layout.tile_size[0], focused: false };
        if (w.id === ws.active_window_id) cols[c].focused = true;
    });
    return Object.keys(cols).map(function (k) { return cols[k]; })
        .sort(function (a, b) { return a.index - b.index; });
}

// True while something is capturing the screen (screencast, window cast, wlr-screencopy).
function casting(state) {
    return Object.keys(state.casts).some(function (id) { return state.casts[id].is_active; });
}
