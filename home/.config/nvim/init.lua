-- =============================================================================
-- Neovim Configuration (Neovim 0.12+ Native-First)
-- =============================================================================

-- Ensure mise shims and GOPATH/bin are on PATH in all launch contexts (GUI, tmux,
-- non-login shells, and when switching directories with per-project mise.toml files)
local gopath = vim.env.GOPATH or (vim.env.HOME .. "/go")
local gobin = vim.env.GOBIN or (gopath .. "/bin")
vim.env.GOPATH = gopath
vim.env.GOBIN = gobin
if vim.uv.fs_stat(gobin) then
    vim.env.PATH = gobin .. ":" .. (vim.env.PATH or "")
end

local mise_data = vim.env.MISE_DATA_DIR
    or ((vim.env.XDG_DATA_HOME or (vim.env.HOME .. "/.local/share")) .. "/mise")
local mise_shims = mise_data .. "/shims"
if vim.uv.fs_stat(mise_shims) then
    vim.env.PATH = mise_shims .. ":" .. (vim.env.PATH or "")
end

-- Disable unused legacy remote-plugin providers (all plugins here are Lua)
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_node_provider = 0
vim.g.loaded_python3_provider = 0

-- Leader keys
vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- Built-in netrw file explorer settings
vim.g.netrw_banner = 0
vim.g.netrw_liststyle = 3
vim.g.netrw_winsize = 25

-- -----------------------------------------------------------------------------
-- Options
-- -----------------------------------------------------------------------------
local opt = vim.opt

-- Line numbers
opt.number = true
opt.relativenumber = true

-- Tabs & indentation
opt.tabstop = 4
opt.shiftwidth = 4
opt.expandtab = true
opt.smartindent = true

-- Line wrapping
opt.wrap = false

-- Search & grep
opt.ignorecase = true
opt.smartcase = true
if vim.fn.executable("rg") == 1 then
    opt.grepprg = "rg --vimgrep --smart-case"
    opt.grepformat = "%f:%l:%c:%m"
end

-- Appearance & native indent guides
opt.signcolumn = "yes"
opt.cursorline = true
opt.scrolloff = 8
opt.sidescrolloff = 8
opt.winborder = "rounded"
opt.pumborder = "rounded"
opt.list = true
opt.listchars = { tab = "│ ", leadmultispace = "│   ", trail = "·", nbsp = "␣" }

-- Files & undo
opt.swapfile = false
opt.backup = false
opt.undofile = true

-- Splits
opt.splitright = true
opt.splitbelow = true

-- Clipboard (use system clipboard)
opt.clipboard = "unnamedplus"

-- Timing
opt.updatetime = 250
opt.timeoutlen = 300

-- Native autocompletion & fuzzy cmdline completion (Neovim 0.12+)
opt.autocomplete = true
opt.completeopt = "menu,menuone,noselect,fuzzy,popup"
opt.wildoptions = "pum,fuzzy"

-- Built-in Catppuccin Mocha colorscheme (shipped in Neovim 0.12+)
opt.background = "dark"
vim.cmd.colorscheme("catppuccin")

-- -----------------------------------------------------------------------------
-- Key Mappings
-- -----------------------------------------------------------------------------
local keymap = vim.keymap.set

-- File explorer (built-in netrw)
keymap("n", "<leader>e", "<cmd>Lexplore<cr>", { desc = "Toggle sidebar file explorer" })
keymap("n", "<leader>E", "<cmd>Explore<cr>", { desc = "Open file explorer" })

-- Window navigation
keymap("n", "<C-h>", "<C-w>h", { desc = "Move to left window" })
keymap("n", "<C-j>", "<C-w>j", { desc = "Move to lower window" })
keymap("n", "<C-k>", "<C-w>k", { desc = "Move to upper window" })
keymap("n", "<C-l>", "<C-w>l", { desc = "Move to right window" })

-- Resize windows with arrows
keymap("n", "<C-Up>", "<cmd>resize +2<cr>", { desc = "Increase window height" })
keymap("n", "<C-Down>", "<cmd>resize -2<cr>", { desc = "Decrease window height" })
keymap("n", "<C-Left>", "<cmd>vertical resize -2<cr>", { desc = "Decrease window width" })
keymap("n", "<C-Right>", "<cmd>vertical resize +2<cr>", { desc = "Increase window width" })

-- Buffer navigation
keymap("n", "<S-l>", "<cmd>bnext<cr>", { desc = "Next buffer" })
keymap("n", "<S-h>", "<cmd>bprevious<cr>", { desc = "Previous buffer" })
keymap("n", "<leader>bd", "<cmd>bdelete<cr>", { desc = "Delete buffer" })

-- Clear search highlight
keymap("n", "<leader>h", "<cmd>nohlsearch<cr>", { desc = "Clear search" })

-- Better indenting (stay in visual mode)
keymap("v", "<", "<gv", { desc = "Indent left" })
keymap("v", ">", ">gv", { desc = "Indent right" })

-- Move lines up/down
keymap("v", "J", ":m '>+1<CR>gv=gv", { silent = true, desc = "Move line down" })
keymap("v", "K", ":m '<-2<CR>gv=gv", { silent = true, desc = "Move line up" })

-- Keep cursor centered
keymap("n", "<C-d>", "<C-d>zz")
keymap("n", "<C-u>", "<C-u>zz")
keymap("n", "n", "nzzzv")
keymap("n", "N", "Nzzzv")

-- Quick save & quit
keymap("n", "<leader>w", "<cmd>w<cr>", { desc = "Save file" })
keymap("n", "<leader>q", "<cmd>q<cr>", { desc = "Quit" })

-- Native completion popup & vim.snippet navigation
keymap("i", "<C-j>", function() return vim.fn.pumvisible() == 1 and "<C-n>" or "<C-j>" end, { expr = true })
keymap("i", "<C-k>", function() return vim.fn.pumvisible() == 1 and "<C-p>" or "<C-k>" end, { expr = true })
keymap("i", "<CR>", function()
    if vim.fn.pumvisible() == 1 and vim.fn.complete_info({ "selected" }).selected ~= -1 then
        return "<C-y>"
    end
    return "<CR>"
end, { expr = true })
keymap({ "i", "s" }, "<Tab>", function()
    if vim.fn.pumvisible() == 1 then
        return "<C-n>"
    elseif vim.snippet.active({ direction = 1 }) then
        return "<cmd>lua vim.snippet.jump(1)<cr>"
    end
    return "<Tab>"
end, { expr = true })
keymap({ "i", "s" }, "<S-Tab>", function()
    if vim.fn.pumvisible() == 1 then
        return "<C-p>"
    elseif vim.snippet.active({ direction = -1 }) then
        return "<cmd>lua vim.snippet.jump(-1)<cr>"
    end
    return "<S-Tab>"
end, { expr = true })

-- -----------------------------------------------------------------------------
-- Diagnostics
-- -----------------------------------------------------------------------------
vim.diagnostic.config({
    severity_sort = true,
    virtual_text = true,
})

-- -----------------------------------------------------------------------------
-- Built-in Plugin Manager (vim.pack — Neovim 0.12+)
-- -----------------------------------------------------------------------------
vim.api.nvim_create_autocmd("PackChanged", {
    group = vim.api.nvim_create_augroup("UserPackHooks", { clear = true }),
    callback = function(ev)
        local name, kind = ev.data.spec.name, ev.data.kind
        if name == "telescope-fzf-native.nvim" and (kind == "install" or kind == "update") then
            vim.system({ "make" }, { cwd = ev.data.path }):wait()
        elseif name == "nvim-treesitter" and kind == "update" then
            if not ev.data.active then
                vim.cmd.packadd("nvim-treesitter")
            end
            vim.cmd("TSUpdate")
        end
    end,
})

local gh = function(repo)
    return "https://github.com/" .. repo
end

vim.pack.add({
    -- Fuzzy finder
    gh("nvim-lua/plenary.nvim"),
    gh("nvim-telescope/telescope-fzf-native.nvim"),
    { src = gh("nvim-telescope/telescope.nvim"), version = vim.version.range("*") },

    -- Treesitter parser & query installer (highlighting/folding/selection are native)
    gh("nvim-treesitter/nvim-treesitter"),

    -- LSP server definitions (binaries managed by mise)
    gh("neovim/nvim-lspconfig"),

    -- Git & editing (commenting gc/gcc is native)
    gh("lewis6991/gitsigns.nvim"),
    { src = gh("kylechui/nvim-surround"), version = vim.version.range("4.x") },

    -- Debugging (DAP)
    gh("nvim-neotest/nvim-nio"),
    gh("mfussenegger/nvim-dap"),
    gh("rcarriga/nvim-dap-ui"),
    gh("leoluz/nvim-dap-go"),
    gh("mfussenegger/nvim-dap-python"),
}, { confirm = false })

-- -----------------------------------------------------------------------------
-- Plugin Configuration
-- -----------------------------------------------------------------------------

-- Telescope
local telescope = require("telescope")
local actions = require("telescope.actions")
telescope.setup({
    defaults = {
        mappings = {
            i = {
                ["<C-j>"] = actions.move_selection_next,
                ["<C-k>"] = actions.move_selection_previous,
                ["<C-q>"] = actions.send_selected_to_qflist + actions.open_qflist,
            },
        },
        file_ignore_patterns = { "node_modules", ".git/", "vendor/" },
    },
})
pcall(telescope.load_extension, "fzf")

keymap("n", "<leader>ff", "<cmd>Telescope find_files<cr>", { desc = "Find files" })
keymap("n", "<leader>fg", "<cmd>Telescope live_grep<cr>", { desc = "Live grep" })
keymap("n", "<leader>fb", "<cmd>Telescope buffers<cr>", { desc = "Find buffers" })
keymap("n", "<leader>fh", "<cmd>Telescope help_tags<cr>", { desc = "Help tags" })
keymap("n", "<leader>fr", "<cmd>Telescope oldfiles<cr>", { desc = "Recent files" })
keymap("n", "<leader>fc", "<cmd>Telescope grep_string<cr>", { desc = "Find word under cursor" })
keymap("n", "<leader>fd", "<cmd>Telescope diagnostics<cr>", { desc = "Diagnostics" })
keymap("n", "<leader>fs", "<cmd>Telescope lsp_document_symbols<cr>", { desc = "Document symbols" })
keymap("n", "<leader>?", "<cmd>Telescope keymaps<cr>", { desc = "Search keymaps" })

-- Treesitter (install parsers for non-bundled languages; enable native highlighting)
require("nvim-treesitter").install({
    "bash", "c", "css", "dockerfile", "go", "gomod", "gosum", "hcl",
    "html", "javascript", "json", "lua", "markdown", "markdown_inline",
    "python", "ruby", "rust", "terraform", "toml", "tsx", "typescript",
    "vim", "vimdoc", "yaml",
})

vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("UserTreesitter", { clear = true }),
    callback = function(ev)
        pcall(vim.treesitter.start, ev.buf)
    end,
})

-- Native LSP (Neovim 0.11/0.12 vim.lsp.config + vim.lsp.enable + vim.lsp.completion)
-- Built-in defaults on attach:
--   K (hover), grn (rename), gra (code action), grr (references),
--   gri (implementation), grt (type definition), grx (codelens),
--   gO (document symbols), [d / ]d (diagnostics), <C-s> (insert signature help)
vim.lsp.config("lua_ls", {
    settings = {
        Lua = {
            runtime = { version = "LuaJIT" },
            workspace = {
                library = { vim.env.VIMRUNTIME },
                checkThirdParty = false,
            },
            telemetry = { enable = false },
        },
    },
})

vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("UserLspConfig", { clear = true }),
    callback = function(ev)
        local client = vim.lsp.get_client_by_id(ev.data.client_id)
        if client and client:supports_method("textDocument/completion") then
            vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
        end

        local map = function(mode, lhs, rhs, desc)
            keymap(mode, lhs, rhs, { buf = ev.buf, silent = true, desc = desc })
        end

        map("n", "gD", vim.lsp.buf.declaration, "Go to declaration")
        map("n", "gd", vim.lsp.buf.definition, "Go to definition")
        map("n", "gi", vim.lsp.buf.implementation, "Go to implementation")
        map("n", "<C-s>", vim.lsp.buf.signature_help, "Signature help")
        map("n", "<leader>D", vim.lsp.buf.type_definition, "Type definition")
        map("n", "<leader>rn", vim.lsp.buf.rename, "Rename")
        map({ "n", "v" }, "<leader>ca", vim.lsp.buf.code_action, "Code action")
        map("n", "<leader>lf", function() vim.lsp.buf.format({ async = true }) end, "Format")
        map("n", "<leader>ld", vim.diagnostic.open_float, "Line diagnostics")
    end,
})

vim.lsp.enable({
    "gopls",
    "pyright",
    "ruby_lsp",
    "bashls",
    "terraformls",
    "lua_ls",
    "rust_analyzer",
    "ts_ls",
    "jsonls",
    "yamlls",
})

-- Git signs
require("gitsigns").setup({
    signs = {
        add = { text = "│" },
        change = { text = "│" },
        delete = { text = "_" },
        topdelete = { text = "‾" },
        changedelete = { text = "~" },
    },
    on_attach = function(bufnr)
        local gs = require("gitsigns")
        local map = function(mode, lhs, rhs, desc)
            keymap(mode, lhs, rhs, { buf = bufnr, desc = desc })
        end

        map("n", "]c", function()
            if vim.wo.diff then
                vim.cmd.normal({ "]c", bang = true })
            else
                gs.nav_hunk("next")
            end
        end, "Next hunk")

        map("n", "[c", function()
            if vim.wo.diff then
                vim.cmd.normal({ "[c", bang = true })
            else
                gs.nav_hunk("prev")
            end
        end, "Previous hunk")

        map("n", "<leader>gs", gs.stage_hunk, "Stage hunk")
        map("n", "<leader>gr", gs.reset_hunk, "Reset hunk")
        map("n", "<leader>gp", gs.preview_hunk, "Preview hunk")
        map("n", "<leader>gb", function() gs.blame_line({ full = true }) end, "Blame line")
    end,
})

-- Debugging (DAP)
local dap = require("dap")
local dapui = require("dapui")

dapui.setup()

dap.listeners.after.event_initialized["dapui_config"] = function()
    dapui.open()
end
dap.listeners.before.event_terminated["dapui_config"] = function()
    dapui.close()
end
dap.listeners.before.event_exited["dapui_config"] = function()
    dapui.close()
end

require("dap-go").setup()
local python_bin = vim.fn.exepath("python3") ~= "" and "python3" or "python"
require("dap-python").setup(python_bin)

keymap("n", "<leader>db", dap.toggle_breakpoint, { desc = "Toggle breakpoint" })
keymap("n", "<leader>dc", dap.continue, { desc = "Continue" })
keymap("n", "<leader>di", dap.step_into, { desc = "Step into" })
keymap("n", "<leader>do", dap.step_over, { desc = "Step over" })
keymap("n", "<leader>dO", dap.step_out, { desc = "Step out" })
keymap("n", "<leader>dr", dap.repl.open, { desc = "Open REPL" })
keymap("n", "<leader>du", dapui.toggle, { desc = "Toggle DAP UI" })
