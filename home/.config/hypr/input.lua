-- -----------------------------------------------------
-- Input
-- -----------------------------------------------------

hl.config({
    input = {
        kb_layout    = "de",
        kb_variant   = "",
        kb_model     = "",
        kb_options   = "grp:win_space_toggle",
        kb_rules     = "",

        -- Numpad liefert Ziffern statt Pfeiltasten. Ohne das springt man z. B. im
        -- WLAN-Passwortfeld der Statusleiste mit 2/4/6/8 aus dem Feld (Pfeil-Navigation).
        numlock_by_default = true,

        follow_mouse = 1,

        sensitivity  = 0.2, -- -1.0 - 1.0, 0 means no modification.

        touchpad     = {
            natural_scroll = true,
        },
    },
})
