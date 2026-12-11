return {
    "yetone/avante.nvim",
    build = vim.fn.has("win32") ~= 0
        and "powershell -ExecutionPolicy Bypass -File Build.ps1 -BuildFromSource false"
        or "make",
    event = "VeryLazy",
    -- version = false, -- Never set this value to "*"! Never!
    version = "v0.1.1",
    ---@module 'avante'
    ---@type avante.Config
    opts = {
        mode = "legacy",
        provider = "copilot",
        behaviour = {
            auto_suggestions = false,
            auto_suggestions_respect_ignore = true,
            auto_set_highlight_group = true,
            auto_set_keymaps = true,
            auto_apply_diff_after_generation = false,
            support_paste_from_clipboard = false,
            minimize_diff = true,
        },
        repo_map = {
            ignore_patterns = { "%.git", "%.worktree", "__pycache__", "node_modules", "%.env", "%.env%.[^/]+" },
        },
        selector = {
            exclude_auto_select = { "env", "dotenv" },
        },
        mappings = {
            diff = {
                ours = "co",
                theirs = "ct",
                all_theirs = "ca",
                both = "cb",
                cursor = "cc",
                next = "]x",
                prev = "[x",
            },
            submit = {
                normal = "<CR>",
                insert = "<C-s>",
            },
            sidebar = {
                apply_all = "A",
                apply_cursor = "a",
                switch_windows = "<Tab>",
                reverse_switch_windows = "<S-Tab>",
                close = { "<Esc>", "q" },
            },
        },
        windows = {
            position = "right",
            width = 30,
            sidebar_header = {
                align = "center",
                rounded = true,
            },
            input = {
                prefix = "> ",
                height = 8,
            },
            edit = {
                border = "rounded",
                start_insert = true,
            },
            ask = {
                floating = false,
                start_insert = true,
                border = "rounded",
            },
        },
    },
    config = function(_, opts)
        local function is_env_file(path)
            if not path or path == "" then
                return false
            end
            local name = vim.fn.fnamemodify(path, ":t")
            return name == ".env" or name:match("^%.env%.") ~= nil or name:match("%.env$") ~= nil
        end

        local function is_current_buf_env()
            return is_env_file(vim.api.nvim_buf_get_name(0))
        end

        require("avante").setup(opts)

        local helpers = require("avante.llm_tools.helpers")
        local orig_is_ignored = helpers.is_ignored
        helpers.is_ignored = function(abs_path)
            if is_env_file(abs_path) then
                return true
            end
            return orig_is_ignored(abs_path)
        end

        local file_selector = require("avante.file_selector")
        local orig_add_selected_file = file_selector.add_selected_file
        file_selector.add_selected_file = function(self, filepath)
            if is_env_file(filepath) then
                vim.notify("Avante: blocked .env file from context", vim.log.levels.WARN)
                return
            end
            return orig_add_selected_file(self, filepath)
        end

        local selection = require("avante.selection")
        local orig_show_hints = selection.show_shortcuts_hints_popup
        selection.show_shortcuts_hints_popup = function(self)
            if is_current_buf_env() then
                return
            end
            return orig_show_hints(self)
        end

        local avante_api = require("avante.api")
        for _, method in ipairs({ "ask", "edit", "refresh" }) do
            local orig = avante_api[method]
            avante_api[method] = function(...)
                if is_current_buf_env() then
                    if method ~= "refresh" then
                        vim.notify("Avante is disabled in .env files", vim.log.levels.WARN)
                    end
                    return false
                end
                return orig(...)
            end
        end
    end,
    dependencies = {
        "nvim-lua/plenary.nvim",
        "MunifTanjim/nui.nvim",
        "nvim-tree/nvim-web-devicons",
        "ibhagwan/fzf-lua",
        "zbirenbaum/copilot.lua",
        "MeanderingProgrammer/render-markdown.nvim",
    },
}
