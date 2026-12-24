-- Isolated demo, run from the repo root: nvim --clean -u demo/init.lua
local demo = vim.fs.dirname(vim.fs.abspath(debug.getinfo(1, "S").source:sub(2)))

vim.opt.runtimepath:prepend(vim.fs.dirname(demo))
-- Optional file icons, borrowed from the installed copy.
vim.opt.runtimepath:append(vim.fn.expand("~/.local/share/nvim/lazy/nvim-web-devicons"))

vim.o.number = true
vim.o.swapfile = false
vim.o.laststatus = 3
vim.o.cmdheight = 0
require("vim._core.ui2").enable({ msg = { targets = "msg" } })

-- Option+Tab is here because terminals often take Ctrl+Tab for their own tabs.
require("ctrl-tab").setup({
  next = { "<C-Tab>", "<M-Tab>" },
  prev = { "<C-S-Tab>", "<M-S-Tab>" },
})

-- Tune how long to hold before the list shows, e.g. :Delay 250
vim.api.nvim_create_user_command("Delay", function(o)
  require("ctrl-tab").config.delay = assert(tonumber(o.args), "expected milliseconds")
end, { nargs = 1 })

vim.api.nvim_create_autocmd("VimEnter", {
  callback = function()
    for _, file in ipairs({ "styles.css", "main.py", "web/index.ts", "api/index.ts", "server.lua", "TRY-ME.md" }) do
      vim.cmd.edit(vim.fn.fnameescape(vim.fs.joinpath(demo, "files", file)))
    end
  end,
  nested = true,
})
