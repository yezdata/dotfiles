-- Global background transparency; edit here and restart.
local transparent = false

local default = "vscode"
local state_file = vim.fn.stdpath("state") .. "/colorscheme"

-- Each entry: { name, plugin, apply? }. `apply` overrides `:colorscheme <name>`.
local themes = {
    { "tokyonight-night", "tokyonight.nvim" },
    { "tokyonight-storm", "tokyonight.nvim" },
    { "tokyonight-moon",  "tokyonight.nvim" },
    {
        "vscode",
        "vscode.nvim",
        function()
            vim.o.background = "dark"
            require("vscode").load("dark")
        end,
    },
    {
        "vscode-light",
        "vscode.nvim",
        function()
            vim.o.background = "light"
            require("vscode").load("light")
        end,
    },
    { "vesper",                    "vesper.nvim" },
    { "ashen",                     "ashen.nvim" },
    { "monoglow",                  "monoglow.nvim" },
    { "monoglow-z",                "monoglow.nvim" },
    { "monoglow-lack",             "monoglow.nvim" },
    { "monoglow-void",             "monoglow.nvim" },
    { "monoglow-light",            "monoglow.nvim" },
    { "github_dark",               "github-theme" },
    { "github_dark_default",       "github-theme" },
    { "github_dark_dimmed",        "github-theme" },
    { "github_dark_high_contrast", "github-theme" },
    { "github_light",              "github-theme" },
    { "github_light_default",      "github-theme" },
    {
        "noirbuddy",
        "noirbuddy.nvim",
        function()
            require("noirbuddy").setup()
            if transparent then
                for _, group in ipairs({ "Normal", "NormalNC", "NormalFloat", "SignColumn", "EndOfBuffer" }) do
                    vim.api.nvim_set_hl(0, group, { bg = "NONE" })
                end
            end
        end,
    },
}

local function find(name)
    for _, theme in ipairs(themes) do
        if theme[1] == name then
            return theme
        end
    end
end

local function read_saved()
    local ok, lines = pcall(vim.fn.readfile, state_file)
    return ok and lines[1] or nil
end

-- Mirrors the tokyonight `styles` below for every other colorscheme, keeping each theme's colors.
local style_rules = {
    { patterns = { "^Comment$", "^@comment$", "^@comment%.documentation$" },                       italic = true },
    { patterns = { "^Keyword$", "^Conditional$", "^@keyword" },                                    bold = true },
    { patterns = { "^Function$", "^@function", "^@lsp%.type%.function$", "^@lsp%.type%.method$" }, bold = true },
}

local function style_groups()
    local warn = vim.api.nvim_get_hl(0, { name = "DiagnosticWarn", link = false })
    vim.api.nvim_set_hl(0, "ModifiedFile", { fg = warn.fg, bold = true })
    for name in pairs(vim.api.nvim_get_hl(0, {})) do
        for _, rule in ipairs(style_rules) do
            for _, pattern in ipairs(rule.patterns) do
                if name:find(pattern) then
                    local hl = vim.api.nvim_get_hl(0, { name = name, link = false })
                    hl.bold = rule.bold or hl.bold
                    hl.italic = rule.italic or hl.italic
                    vim.api.nvim_set_hl(0, name, hl)
                end
            end
        end
    end
end

vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("ColorschemeStyles", { clear = true }),
    callback = style_groups,
})

local function apply(name, persist)
    local theme = find(name) or find(default)
    require("lazy").load({ plugins = { theme[2] } })
    if theme[3] then
        theme[3]()
    else
        vim.cmd.colorscheme(theme[1])
    end
    style_groups()
    if package.loaded["lualine"] then
        local lualine = require("lualine")
        lualine.setup(lualine.get_config())
    end
    if persist then
        pcall(vim.fn.writefile, { theme[1] }, state_file)
    end
end

vim.api.nvim_create_autocmd("Signal", {
    pattern = "SIGUSR1",
    group = vim.api.nvim_create_augroup("ColorschemeReload", { clear = true }),
    callback = function()
        vim.schedule(function()
            local saved = read_saved()
            if saved then
                apply(saved, false)
                vim.cmd.redraw()
            end
        end)
    end,
})

local function pick()
    vim.ui.select(
        vim.tbl_map(function(theme) return theme[1] end, themes),
        { prompt = "Colorscheme" },
        function(choice)
            if choice then
                apply(choice, true)
            end
        end
    )
end

vim.api.nvim_create_user_command("Theme", function(opts)
    if opts.args == "" then
        pick()
    else
        apply(opts.args, true)
    end
end, {
    nargs = "?",
    desc = "Switch colorscheme (picker without argument)",
    complete = function()
        return vim.tbl_map(function(theme) return theme[1] end, themes)
    end,
})

vim.keymap.set("n", "<leader>ct", pick, { desc = "Pick colorscheme" })

return {
    {
        "folke/tokyonight.nvim",
        lazy = false,
        priority = 1000,
        opts = {
            transparent = transparent,
            styles = {
                comments = { italic = true },
                keywords = { bold = true },
                conditionals = { bold = true },
                functions = { bold = true },
                sidebars = "transparent",
                floats = "transparent",
            },
            lualine_bold = true,
        },
        config = function(_, opts)
            require("tokyonight").setup(opts)
            apply(read_saved() or default, false)
        end,
    },
    {
        "Mofiqul/vscode.nvim",
        lazy = true,
        opts = { transparent = transparent, italic_comments = true, terminal_colors = true },
    },
    {
        "datsfilipe/vesper.nvim",
        main = "vesper",
        lazy = true,
        opts = { transparent = transparent },
    },
    {
        "ficcdaf/ashen.nvim",
        main = "ashen",
        lazy = true,
        opts = { transparent = transparent },
    },
    {
        "wnkz/monoglow.nvim",
        main = "monoglow",
        lazy = true,
        opts = { transparent = transparent },
    },
    {
        "projekt0n/github-nvim-theme",
        name = "github-theme",
        lazy = true,
        opts = { options = { transparent = transparent } },
    },
    {
        "jesseleite/noirbuddy.nvim",
        lazy = true,
        dependencies = { "tjdevries/colorbuddy.nvim" },
    },
}
