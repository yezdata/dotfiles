return {
    {
        "zbirenbaum/copilot.lua",
        cmd = "Copilot",
        event = "InsertEnter",
        config = function()
            require("copilot").setup({
                panel = { enabled = false },
                filetypes = {
                    env = false,
                    dotenv = false,
                },
                should_attach = function(bufnr, bufname)
                    if not vim.bo[bufnr].buflisted or vim.bo[bufnr].buftype ~= "" then
                        return false
                    end
                    local name = vim.fn.fnamemodify(bufname, ":t")
                    if name == ".env" or name:match("^%.env%.") or name:match("%.env$") then
                        return false
                    end
                    return true
                end,
                server_opts_overrides = {
                    settings = {
                        telemetry = {
                            telemetryLevel = "off",
                        },
                    },
                },
                suggestion = {
                    enabled = true,
                    auto_trigger = true,
                    debounce = 75,
                    keymap = {
                        -- suggest = "<M-n>",
                        accept = "<M-l>",
                        accept_word = "<M-k>",
                        accept_line = false,
                        next = "<M-n>",
                        prev = "<M-p>",
                        dismiss = "<M-e>",
                    },
                },
            })
        end,
    },
}
