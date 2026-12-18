# Seed colours for matugen — the only hex colours allowed in the repo outside
# the templates next to this file (enforced by the no-hex-colors hook).
{
  # Used when the wallpaper yields no usable source colour, or is missing.
  fallback = "#8caaee";

  # Semantic colours Material 3 lacks. matugen harmonises them towards the
  # source colour and emits <name>, <name>_container, on_<name>… The base
  # tones are One Dark's, the nvim theme.
  custom = {
    red = "#e06c75";
    green = "#98c379";
    yellow = "#e5c07b";
    blue = "#61afef";
    magenta = "#c678dd";
    cyan = "#56b6c2";
  };
}
