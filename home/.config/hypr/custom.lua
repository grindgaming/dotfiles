local function read_file(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local s = f:read("*l")
    f:close()
    return s
end

-- Per-machine switches in ~/.config/ml4w/settings/ (set by "dotfiles restore"):
--   hardware-mode             beauty | performance
--   nvidia-dgpu               on | off (off = keep the NVIDIA dGPU asleep)
--   live-wallpaper-autostart  on | off
local function setting(name, default)
    local s = read_file(os.getenv("HOME") .. "/.config/ml4w/settings/" .. name)
    return s and s:match("^%s*(.-)%s*$") or default
end

-- Fill the wallpaper on newly connected monitors
hl.on("monitor.added", function ()
    hl.exec_cmd("sleep 1 && ~/.config/hypr/scripts/wallpaper-fill.sh")
    -- Only a restart for monitors plugged in later: at login this event also
    -- fires for the built-in screen, before hyprland.start has started it
    hl.exec_cmd("pgrep -x mpvpaper >/dev/null && sleep 2 && ~/.config/hypr/scripts/live-wallpaper.sh")
end)

-- ssh-agent (systemd-User-Socket) für alle Programme der Sitzung
hl.env("SSH_AUTH_SOCK", os.getenv("XDG_RUNTIME_DIR") .. "/ssh-agent.socket")

hl.on("hyprland.start", function ()
    hl.exec_cmd("sleep 5 && ~/.config/hypr/scripts/wallpaper-fill.sh")
    -- Video wallpaper on top of awww (see scripts/live-wallpaper.sh)
    if setting("live-wallpaper-autostart", "on") == "on" then
        hl.exec_cmd("sleep 2 && ~/.config/hypr/scripts/live-wallpaper.sh")
    end
    -- SSH-Schlüssel einmal pro Anmeldung entsperren (ssh-agent.socket, rofi fragt)
    hl.exec_cmd("~/.config/hypr/scripts/ssh-entsperren.sh")
    -- Systemupdate-Erinnerung: fragt, wenn das letzte Update >= 3 Tage her ist
    hl.exec_cmd("~/.config/hypr/scripts/system-update.sh --check")
end)

-- Keep the NVIDIA dGPU asleep: Hyprland and apps use only the AMD iGPU.
-- Start programs on the dGPU explicitly with: nvidia-run <program>
--
-- Only applied with nvidia-dgpu = off on AMD iGPU + NVIDIA dGPU machines,
-- so restoring these dotfiles on other hardware leaves the GPU setup untouched.
--
-- Skipped when a monitor is connected to the dGPU at login: its outputs (HDMI)
-- only work if Hyprland opens that card. Plugged in later = log in again.

-- Find the DRM cards by PCI vendor. Detected on every start because
-- card0/card1 can swap between boots.
local amd_card, has_nvidia, nvidia_monitor
for n = 0, 9 do
    local vendor = read_file("/sys/class/drm/card" .. n .. "/device/vendor")
    if vendor == "0x1002" and not amd_card then
        amd_card = "/dev/dri/card" .. n
    elseif vendor == "0x10de" then
        has_nvidia = true
        for _, kind in ipairs({ "HDMI-A", "DP" }) do
            for i = 1, 4 do
                local connector = "/sys/class/drm/card" .. n .. "-" .. kind .. "-" .. i
                if read_file(connector .. "/status") == "connected" then
                    nvidia_monitor = true
                end
            end
        end
    end
end

local mesa_egl = "/usr/share/glvnd/egl_vendor.d/50_mesa.json"
local radeon_vk = "/usr/share/vulkan/icd.d/radeon_icd.json"

if setting("nvidia-dgpu", "on") == "off" and amd_card and has_nvidia
    and not nvidia_monitor and read_file(mesa_egl) and read_file(radeon_vk) then
    -- Only open the AMD card.
    hl.env("AQ_DRM_DEVICES", amd_card)
    -- Hide the NVIDIA EGL/Vulkan drivers from apps by default; otherwise GTK4/
    -- Vulkan apps (e.g. swaync) open /dev/nvidia0 and keep the GPU awake.
    hl.env("__EGL_VENDOR_LIBRARY_FILENAMES", mesa_egl)
    hl.env("VK_DRIVER_FILES", radeon_vk)
end

-- Slightly more see-through windows.
hl.config({
    decoration = {
        active_opacity = 0.85,
        inactive_opacity = 0.65,
    },
})

-- Performance mode: no blur and no shadows (saves GPU work). In beauty mode
-- the blur/shadow settings of the ML4W decoration variant apply unchanged.
if setting("hardware-mode", "beauty") == "performance" then
    hl.config({
        decoration = {
            blur = { enabled = false },
            shadow = { enabled = false },
        },
    })
end

-- Firefox: fully opaque and no blur while it is the focused window.
hl.window_rule({
    name = "firefox-no-blur-focused",
    match = { class = "firefox", focus = true },
    no_blur = true,
    opacity = "1.0 override",
})

-- Transparency switch (Quickshell sidebar, scripts/transparenz.sh): while the
-- flag exists, no blur and fully opaque windows. Removing the flag and
-- reloading restores the values above.
local transparenz_flag = io.open(os.getenv("HOME") .. "/.cache/ml4w/hyprland-dotfiles/transparenz-aus", "r")
if transparenz_flag then
    transparenz_flag:close()
    hl.config({
        decoration = {
            blur = { enabled = false },
            active_opacity = 1.0,
            inactive_opacity = 1.0,
            fullscreen_opacity = 1.0,
        },
    })
end

-- Touchpad an/aus mit Super + P (gegen versehentliche Klicks beim Spielen).
-- Nach Neuanmeldung oder "hyprctl reload" ist das Touchpad immer wieder an.
local touchpad_an = true
function touchpad_umschalten()
    local gefunden = false
    for _, geraet in ipairs(hl.get_devices()) do
        if geraet.name and geraet.name:lower():find("touchpad", 1, true) then
            gefunden = true
            hl.device({ name = geraet.name, enabled = not touchpad_an })
        end
    end
    if not gefunden then
        hl.exec_cmd("notify-send -t 2000 Touchpad 'Kein Touchpad gefunden'")
        return
    end
    touchpad_an = not touchpad_an
    hl.exec_cmd("notify-send -t 2000 Touchpad " .. (touchpad_an and "eingeschaltet" or "ausgeschaltet"))
end
hl.bind("SUPER + P", touchpad_umschalten, { description = "Touchpad an/aus" })
