
local wezterm = require 'wezterm'
local act = wezterm.action
local config = wezterm.config_builder()

-- ==================================================
-- Shell
-- ==================================================

config.default_prog = { 'pwsh.exe', '-NoLogo' }

-- ==================================================
-- Launch menu
-- ==================================================

config.launch_menu = {
    {
        label = 'PowerShell 7',
        args = { 'pwsh.exe', '-NoLogo' },
        domain = { DomainName = 'local' },
    },
    {
        label = 'Windows PowerShell 5.1',
        args = { 'powershell.exe', '-NoLogo' },
        domain = { DomainName = 'local' },
    },
    {
        label = 'Command Prompt',
        args = { 'cmd.exe' },
        domain = { DomainName = 'local' },
    },
    {
        label = 'Git Bash',
        domain = { DomainName = 'local' },
        args = {
            'C:\\Program Files\\Git\\bin\\bash.exe',
            '--login',
            '-i',
        },
    },
}

-- Discover installed distributions; Docker's internal distros are not shells.
config.wsl_domains = {}
for _, dom in ipairs(wezterm.default_wsl_domains()) do
    if not dom.distribution:match('^docker%-desktop') then
        dom.default_cwd = '~'
        table.insert(config.wsl_domains, dom)
        table.insert(config.launch_menu, {
            label = 'WSL: ' .. dom.distribution,
            domain = { DomainName = dom.name },
            cwd = '~',
        })
    end
end

-- ==================================================
-- Appearance
-- ==================================================

config.color_scheme = 'Catppuccin Mocha'
config.font = wezterm.font('JetBrainsMono Nerd Font Mono')
config.font_size = 14.0
config.line_height = 1.15

config.window_background_opacity = 0.95

config.window_padding = {
    left = 10,
    right = 10,
    top = 8,
    bottom = 8,
}

config.enable_scroll_bar = false

-- ==================================================
-- Tab bar
-- ==================================================

config.enable_tab_bar = true
config.use_fancy_tab_bar = true
config.hide_tab_bar_if_only_one_tab = false
config.show_new_tab_button_in_tab_bar = true

config.window_frame = {
    font = wezterm.font({
        family = 'JetBrainsMono Nerd Font Mono',
        weight = 'Bold',
    }),
    font_size = 11.0,
}

-- ==================================================
-- Status bar
-- ==================================================

-- Refresh every second
config.status_update_interval = 1000

-- Catppuccin Mocha colors
local colors = {
    base = '#1e1e2e',
    mauve = '#cba6f7',
    blue = '#89b4fa',
    green = '#a6e3a1',
    yellow = '#f9e2af',
}

-- Friendly names for common shells and processes
local process_names = {
    ['pwsh.exe'] = 'PowerShell 7',
    ['powershell.exe'] = 'PowerShell 5.1',
    ['cmd.exe'] = 'CMD',
    ['bash.exe'] = 'Bash',
    ['wsl.exe'] = 'WSL',
    ['wslhost.exe'] = 'WSL',
    ['zsh'] = 'Zsh',
    ['fish'] = 'Fish',
    ['node.exe'] = 'Node.js',
    ['java.exe'] = 'Java',
    ['python.exe'] = 'Python',
    ['nvim.exe'] = 'Neovim',
    ['git.exe'] = 'Git',
    ['docker.exe'] = 'Docker',
    ['k6.exe'] = 'k6',
}

wezterm.on('update-status', function(window, pane)

    -- Active workspace
    local workspace = window:active_workspace()

    -- Number of panes in the active tab
    local tab = window:active_tab()
    local pane_count = tab and #tab:panes() or 1

    -- Use singular or plural as appropriate
    local pane_text = tostring(pane_count)
        .. (pane_count == 1 and ' pane' or ' panes')

    -- Active foreground process
    local process = pane:get_foreground_process_name()

    if process then
        -- Extract executable name from Windows or Linux path
        process = process:match('([^/\\]+)$') or process

        -- Convert executable name to a friendly name
        process = process_names[process:lower()] or process
    else
        process = 'Pane ' .. tostring(pane:pane_id())
    end

    -- Local date and time
    local datetime = wezterm.strftime('%a, %b %d | %I:%M %p')

    -- Display status segments
    window:set_right_status(wezterm.format {

        -- Workspace
        { Background = { Color = colors.mauve } },
        { Foreground = { Color = colors.base } },
        { Attribute = { Intensity = 'Bold' } },
        { Text = ' 󰆍 ' .. workspace .. ' ' },

        -- Pane count
        { Background = { Color = colors.blue } },
        { Foreground = { Color = colors.base } },
        { Text = ' 󰓩 ' .. pane_text .. ' ' },

        -- Active shell or process
        { Background = { Color = colors.green } },
        { Foreground = { Color = colors.base } },
        { Text = '  ' .. process .. ' ' },

        -- Date and time
        { Background = { Color = colors.yellow } },
        { Foreground = { Color = colors.base } },
        { Text = ' 󰥔 ' .. datetime .. ' ' },
    })
end)

-- ==================================================
-- Keyboard shortcuts
-- ==================================================

config.keys = {

    -- Smart Ctrl+C: Copy selection or interrupt
    {
        key = 'c',
        mods = 'CTRL',
        action = wezterm.action_callback(function(window, pane)
            if window:get_selection_text_for_pane(pane) ~= '' then
                window:perform_action(
                    act.CopyTo 'Clipboard', pane
                )
                window:perform_action(
                    act.ClearSelection, pane
                )
            else
                window:perform_action(
                    act.SendKey {
                        key = 'c',
                        mods = 'CTRL'
                    }, pane
                )
            end
        end),
    },

    -- Ctrl+V: Paste
    {
        key = 'v',
        mods = 'CTRL',
        action = act.PasteFrom 'Clipboard',
    },

    -- Split pane to the right (50%)
    {
        key = 'Enter',
        mods = 'ALT',
        action = act.SplitHorizontal {
            domain = 'CurrentPaneDomain',
        },
    },

    -- Split pane below (50%)
    {
        key = '\\',
        mods = 'ALT',
        action = act.SplitVertical {
            domain = 'CurrentPaneDomain',
        },
    },

    -- Split pane to the right (30%)
    {
        key = '-',
        mods = 'ALT',
        action = act.SplitPane {
            direction = 'Right',
            size = { Percent = 30 },
            command = { domain = 'CurrentPaneDomain' },
        },
    },

    -- Split pane below (30%)
    {
        key = '=',
        mods = 'ALT',
        action = act.SplitPane {
            direction = 'Down',
            size = { Percent = 30 },
            command = { domain = 'CurrentPaneDomain' },
        },
    },

    -- Close current pane
    {
        key = 'w',
        mods = 'ALT',
        action = act.CloseCurrentPane {
            confirm = true,
        },
    },

    -- Zoom/unzoom current pane
    {
        key = 'z',
        mods = 'ALT',
        action = act.TogglePaneZoomState,
    },

    -- Create new tab
    {
        key = 't',
        mods = 'ALT',
        action = act.SpawnTab 'CurrentPaneDomain',
    },

    -- Close current tab
    {
        key = 'q',
        mods = 'ALT',
        action = act.CloseCurrentTab {
            confirm = true,
        },
    },

    -- Switch to last active tab
    {
        key = 'Tab',
        mods = 'CTRL',
        action = act.ActivateLastTab,
    },

    -- Move tab left
    {
        key = 'LeftArrow',
        mods = 'CTRL|ALT',
        action = act.MoveTabRelative(-1),
    },

    -- Move tab right
    {
        key = 'RightArrow',
        mods = 'CTRL|ALT',
        action = act.MoveTabRelative(1),
    },

    -- Command palette
    {
        key = 'p',
        mods = 'CTRL|SHIFT',
        action = act.ActivateCommandPalette,
    },

    -- Open shell launch menu
    {
        key = 'l',
        mods = 'ALT',
        action = act.ShowLauncherArgs {
            flags = 'FUZZY|LAUNCH_MENU_ITEMS',
            title = 'Select a Shell',
        },
    },
}

-- ==================================================
-- Pane navigation and resizing
-- ==================================================

for _, direction in ipairs({
    'Left', 'Right', 'Up', 'Down'
}) do

    -- Navigate between panes
    table.insert(config.keys, {
        key = direction .. 'Arrow',
        mods = 'ALT',
        action = act.ActivatePaneDirection(direction),
    })

    -- Resize current pane
    table.insert(config.keys, {
        key = direction .. 'Arrow',
        mods = 'ALT|SHIFT',
        action = act.AdjustPaneSize {
            direction, 5
        },
    })
end

-- ==================================================
-- Tab navigation
-- ==================================================

for i = 0, 7 do

    -- Switch to tab
    table.insert(config.keys, {
        key = tostring(i + 1),
        mods = 'ALT',
        action = act.ActivateTab(i),
    })

    -- Move current tab to position
    table.insert(config.keys, {
        key = tostring(i + 1),
        mods = 'CTRL|ALT',
        action = act.MoveTab(i),
    })
end

-- ==================================================
-- Mouse bindings
-- ==================================================

config.mouse_bindings = {

    -- Right-click to paste
    {
        event = {
            Down = {
                streak = 1,
                button = 'Right',
            },
        },
        mods = 'NONE',
        action = act.PasteFrom 'Clipboard',
    },
}

-- Prefer Ubuntu WSL when available; otherwise use Windows.
config.default_domain = 'local'

for _, dom in ipairs(config.wsl_domains or {}) do
    if dom.distribution == 'Ubuntu'
        or dom.distribution:match('^Ubuntu%-') then
        config.default_domain = dom.name
        break
    end
end


return config
