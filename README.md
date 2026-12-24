# ctrl-tab-nvim

VS Code style Ctrl+Tab for Neovim: switch between recent files, and land on the selected one when you release Ctrl.

- **Tap** Ctrl+Tab to jump to the previous file. No window shows.
- **Hold** Ctrl and tap Tab to walk a centered list of open files, most recent first. Release Ctrl to switch.
- Add **Shift** to walk the other way.
- **Esc** cancels, **Enter** switches right away. Any other key switches, then runs in that file.

## Requirements

- macOS, for switching on release. Neovim does not report key releases ([neovim#27509](https://github.com/neovim/neovim/issues/27509)), so the plugin asks macOS whether the modifier is still down.
- On other systems and over SSH, the list shows at once and the switch happens after a short pause instead.
- A terminal that can send Ctrl+Tab to Neovim. See [Terminal setup](#terminal-setup).
- Optional: [nvim-web-devicons](https://github.com/nvim-tree/nvim-web-devicons) for file icons.

Developed and tested on Neovim 0.13.

## Install

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "jsun969/ctrl-tab-nvim",
  main = "ctrl-tab",
  lazy = false,
  opts = {},
}
```

With another plugin manager, call `require("ctrl-tab").setup()` at startup, so that it can track file order from the beginning.

## Options

These are the defaults:

```lua
require("ctrl-tab").setup({
  delay = 150, -- ms the modifier must be held before the list shows
  timeout = 500, -- ms without a key press before switching, when releases can't be detected
  next = { "<C-Tab>" },
  prev = { "<C-S-Tab>" },
})
```

`next` and `prev` take any keys with Ctrl, Option or Cmd. For example, `<M-Tab>` switches when you release Option.

## Terminal setup

Many terminals use Ctrl+Tab for their own tabs, so Neovim never sees it.

### Ghostty

```
keybind = ctrl+tab=unbind
keybind = ctrl+shift+tab=unbind
```

### Rex

This sends Ctrl+Tab to Neovim when it is focused, and switches Rex tabs otherwise. Add it to `~/.config/rex/init.lua`, then run `rex config reload`:

```lua
local function tab_key(key, focus)
  rex.bind(key, function(ctx)
    local p = rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id })
    if p and p.foreground and p.foreground.name == "nvim" then return false end
    rex.session[focus]{ wrap = true }
    return true
  end)
end
tab_key("ctrl+tab", "focus_next_window")
tab_key("ctrl+shift+tab", "focus_previous_window")
```

## Try it without installing

The demo loads only this plugin and opens a few sample files:

```sh
git clone https://github.com/jsun969/ctrl-tab-nvim
cd ctrl-tab-nvim
nvim --clean -u demo/init.lua
```
