-- Install dependencies: ./install.sh
require("vim._core.ui2").enable()

vim.g.mapleader = " "

vim.opt.mouse = ""

vim.opt.spell = true
vim.opt.spelllang = "en,ru"
-- Store zg additions in the repo
vim.opt.spellfile = vim.fn.stdpath("config") .. "/spell/en.utf-8.add"

-- Backup
vim.opt.writebackup = false
vim.opt.swapfile = false

-- Line numbers
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.signcolumn = "no" -- do dot display sign column to have more horizontal space

-- Folding
vim.opt.foldmethod = "indent"
vim.opt.foldenable = false -- Don't fold everything on open
vim.opt.foldlevel = 99 -- Start with all folds open

vim.api.nvim_command("autocmd ColorScheme * highlight VertSplit guibg=bg guifg=white")

-- Wrapping
vim.opt.wrap = false -- disable soft wrapping at the edge of the screen
vim.opt.linebreak = true -- do not wrap in the middle of a word when soft wrapping is enabled
vim.opt.breakindent = true -- preserve indentation of softly wrapped lines
-- move through softly wrapped lines more naturally
vim.keymap.set("n", "k", "v:count == 0 ? 'gk' : 'k'", { expr = true, silent = true })
vim.keymap.set("n", "j", "v:count == 0 ? 'gj' : 'j'", { expr = true, silent = true })

-- Search / substitute
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.inccommand = "split" -- preview substitutions
vim.opt.gdefault = true

-- Indentation
vim.opt.expandtab = true
vim.opt.shiftwidth = 4
vim.opt.softtabstop = 4
vim.opt.tabstop = 4

-- Decrease update time
vim.opt.updatetime = 100

-- Don't lose selection when shifting blocks
vim.keymap.set("x", "<", "<gv", { silent = true })
vim.keymap.set("x", ">", ">gv", { silent = true })

-- Ignore Ctrl+Space and its Ctrl+@ encoding so accidental presses do not repeat text or leave Insert mode.
vim.keymap.set("i", "<C-Space>", "<Nop>", { silent = true })
vim.keymap.set("i", "<C-@>", "<Nop>", { silent = true })

-- Let native autocomplete open completion menus while typing so this config does not need a custom TextChangedI trigger.
vim.opt.completeopt = { "menu", "menuone", "noselect", "popup", "fuzzy" }
vim.opt.autocomplete = true

-- Feed filesystem paths into native autocomplete because built-in file completion only runs after <C-x><C-f>.
function FilePathComplete(findstart, base)
	if findstart == 1 then
		-- Start completion only inside slash/tilde path tokens so normal dot completion stays with LSP.
		local line = vim.fn.getline(".")
		local col = vim.fn.col(".") - 1
		local before_cursor = line:sub(1, col)
		local start = before_cursor:find("[^%s\"'`()%[%]{}<>]*[/~][^%s\"'`()%[%]{}<>]*$")
		return start and start - 1 or -3
	end

	-- Split the typed path so suggestions scan one directory and replace the whole path token.
	local dir_prefix, file_prefix = base:match("^(.*[/\\])([^/\\]*)$")
	if not dir_prefix then
		dir_prefix = "~/"
		file_prefix = ""
	end

	-- Expand the typed directory prefix for scanning while keeping the inserted completion text as typed.
	local scan_dir = vim.fn.expand(dir_prefix)
	local ok, iterator = pcall(vim.fs.dir, scan_dir)
	if not ok then
		return { words = {}, refresh = "always" }
	end

	-- Return matching directory entries as completion items for native autocomplete.
	local matches = {}
	for name, type in iterator do
		if vim.startswith(name, file_prefix) then
			local is_dir = type == "directory"
			local suffix = is_dir and "/" or ""
			table.insert(matches, {
				word = dir_prefix .. name .. suffix,
				abbr = name .. suffix,
				kind = is_dir and "d" or "f",
				menu = "[path]",
			})
		end
	end

	-- Sort directories first so path traversal stays predictable in the completion menu.
	table.sort(matches, function(a, b)
		if a.kind ~= b.kind then
			return a.kind == "d"
		end
		return a.word < b.word
	end)

	return { words = matches, refresh = "always" }
end

-- Neovim deduplicates completion sources, so re-sourcing keeps a single path source.
vim.opt.complete:append("Fv:lua.FilePathComplete")

-- Enable built-in LSP completion on attach so native completion and manual omni-complete can use server results.
vim.api.nvim_create_autocmd("LspAttach", {
	callback = function(ev)
		local client = vim.lsp.get_client_by_id(ev.data.client_id)
		if client and client:supports_method("textDocument/completion") then
			vim.lsp.completion.enable(true, client.id, ev.buf, {
				autotrigger = true,
			})
		end
	end,
})

-- Keep context-sensitive Tab completion; expression mappings expand the returned keycodes.
vim.keymap.set("i", "<Tab>", function()
	local completion = vim.fn.complete_info({ "pum_visible", "selected", "matches" })
	-- Handle the open menu before path detection so member-access dots do not discard suggestions.
	if completion.pum_visible == 1 then
		-- Accept a sole visible match instead of cycling a highlighted or inserted match back to the typed text.
		if #completion.matches == 1 then
			return completion.selected == -1 and "<C-n><C-y>" or "<C-y>"
		end
		return "<C-n>"
	end

	local col = vim.fn.col(".") - 1
	local line = vim.fn.getline(".")
	local before_cursor = line:sub(1, col)

	-- Start file completion for path-like tokens and select its first item despite global `noselect`.
	local is_path_context = before_cursor:match("%S*[/.~]%S*$") ~= nil
	if is_path_context then
		return "<C-x><C-f><C-n>"
	end

	if col == 0 or line:sub(col, col):match("%s") then
		return "<Tab>"
	else
		return "<C-x><C-o>"
	end
end, { expr = true, silent = true })
vim.keymap.set("i", "<S-Tab>", function()
	return vim.fn.pumvisible() == 1 and "<C-p>" or "<S-Tab>"
end, { expr = true, silent = true })

-- Splits
vim.opt.splitbelow = true
vim.opt.splitright = true

vim.keymap.set("n", "<C-h>", "<C-w>h", { silent = true })
vim.keymap.set("n", "<C-j>", "<C-w>j", { silent = true })
vim.keymap.set("n", "<C-k>", "<C-w>k", { silent = true })
vim.keymap.set("n", "<C-l>", "<C-w>l", { silent = true })

vim.keymap.set("n", "<C-Up>", ":resize +3<CR>", { silent = true })
vim.keymap.set("n", "<C-Down>", ":resize -3<CR>", { silent = true })
vim.keymap.set("n", "<C-Left>", ":vertical resize +3<CR>", { silent = true })
vim.keymap.set("n", "<C-Right>", ":vertical resize -3<CR>", { silent = true })

-- disable ex mode
vim.keymap.set("n", "Q", "<nop>", { silent = true })
vim.keymap.set("n", "q:", "<nop>", { silent = true })

-- Switching between tabs by <tab> / <shift-tab>
vim.keymap.set("n", "<tab>", "gt", { silent = true })
vim.keymap.set("n", "<s-tab>", "gT", { silent = true })

-- Copy selection to the system clipboard
vim.keymap.set({ "v" }, "<leader>y", '"+y', { silent = true })

-- Copy the current buffer's full path into the primary selection (*) register
vim.keymap.set("n", "<leader>yf", function()
	-- Skip unnamed buffers so we don't yank empty paths.
	local path = vim.fn.expand("%:.")
	if path == "" then
		return
	end
	vim.fn.setreg("+", path)
	vim.notify(string.format("Copied: %s", path))
end, { silent = true })

-- Configure a notes-only keymap that copies a GitHub link for the current note.
local NOTES_ROOT = vim.fn.expand("~/proj/notes")
-- Use an autocmd to attach the mapping only for buffers inside the notes folder.
local notes_link_augroup = vim.api.nvim_create_augroup("notes-link", { clear = true })
vim.api.nvim_create_autocmd({ "BufRead", "BufNewFile" }, {
	group = notes_link_augroup,
	callback = function()
		-- Avoid redefining the mapping when the same buffer is revisited.
		if vim.b.notes_link_mapped then
			return
		end
		-- Only set the mapping when the current buffer is within the notes root.
		local path = vim.fn.expand("%:p")
		if path == "" then
			return
		end
		if path ~= NOTES_ROOT and not vim.startswith(path, NOTES_ROOT .. "/") then
			return
		end

		-- Mark the buffer so we only set the mapping once per notes buffer.
		vim.b.notes_link_mapped = true

		vim.keymap.set("n", "<leader>yl", function()
			-- Build and copy the notes URL relative to the notes root.
			local note_path = vim.fn.expand("%:p")
			if note_path == "" then
				return
			end
			local rel_path = note_path:sub(#NOTES_ROOT + 2)
			local url = string.format("https://github.com/imbolc/notes/tree/main/%s", rel_path)
			vim.fn.setreg("+", url)
			vim.notify(string.format("Copied: %s", url))
		end, { silent = true, buffer = 0, desc = "Copy Notes Link" })
	end,
})

-- Show status line only if there are at least two windows
vim.opt.laststatus = 1

-- Hide command line until typing a command or recording a script
vim.opt.cmdheight = 0
vim.cmd("autocmd RecordingEnter * set cmdheight=1")
vim.cmd("autocmd RecordingLeave * set cmdheight=0")

-- Use Neovim's xclip provider for clipboard and primary-selection registers.
vim.g.clipboard = "xclip"

-- Templates
local templates_augroup = vim.api.nvim_create_augroup("templates", { clear = true })
vim.api.nvim_create_autocmd("BufNewFile", {
	group = templates_augroup,
	pattern = "*.sh",
	desc = "Load skeleton for shell scripts",
	command = "0r ~/.config/nvim/templates/skeleton.sh",
})

--------------------------------
-- File type related settings --
--------------------------------
-- Treat `.env.local` files as shell scripts so they get sh highlighting/completion in this setup.
vim.filetype.add({
	filename = {
		[".env.local"] = "sh",
	},
})

vim.api.nvim_create_autocmd("FileType", {
	pattern = "sql",
	callback = function()
		vim.bo.commentstring = "-- %s"
		-- Use <leader>x for run commands to keep <leader>r for LSP rename.
		vim.api.nvim_buf_set_keymap(
			0,
			"n",
			"<leader>x",
			':silent w | !db="sandbox_$$" && createdb "$db" && psql -v ON_ERROR_STOP=1 -d "$db" -f %:S; rc=$?; dropdb --force "$db"; exit "$rc"<CR>',
			{ noremap = true, silent = true }
		)
	end,
})
vim.cmd([[au FileType lua map <buffer> <leader>x :w\| :source  %<cr>]])
vim.cmd([[au FileType rust map <buffer> <leader>x :w\|! DATABASE_URL=postgres:/// rust-script %<cr>]])
vim.cmd([[au FileType sh map <buffer> <leader>x :w\|!sh %<cr>]])
vim.cmd([[au FileType python map <buffer> <leader>x :w\|!python3 %<cr>]])
vim.cmd([[au FileType html map <buffer> <leader>x :w\|!open %<cr>]])
vim.cmd([[au FileType javascript map <buffer> <leader>x :w\|!node %<cr>]])
-- Embed local GitHub styling and Mermaid so preview styling and diagrams work offline.
vim.api.nvim_create_autocmd("FileType", {
	pattern = "markdown",
	callback = function(ev)
		vim.wo.spell = true
		vim.wo.conceallevel = 0
		vim.keymap.set("n", "<leader>x", function()
			-- Writing an issue buffer sends its text, so save only real files and preview issue drafts unsent.
			if vim.bo.buftype == "" then
				vim.cmd.write()
			end
			-- Emit task-list checkboxes with the classes used by the bundled GitHub stylesheet.
			local result = vim.system({ "comrak", "--unsafe", "-e", "table,footnotes,tasklist", "--tasklist-classes" }, {
				stdin = table.concat(vim.api.nvim_buf_get_lines(ev.buf, 0, -1, false), "\n"),
				text = true,
			}):wait()
			if result.code ~= 0 then
				vim.notify(result.stderr, vim.log.levels.ERROR)
				return
			end
			local assets = vim.fn.stdpath("config") .. "/assets/markdown/"
			local html = table.concat({
				'<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">',
				"<!--",
				table.concat(vim.fn.readfile(assets .. "LICENSES.txt"), "\n"),
				"--><title>Markdown preview</title><style>",
				table.concat(vim.fn.readfile(assets .. "github-markdown.css"), "\n"),
				".markdown-body { box-sizing: border-box; max-width: 980px; margin: 0 auto; padding: 32px; }",
				'</style></head><body class="markdown-body">',
				result.stdout,
				"<script>",
				table.concat(vim.fn.readfile(assets .. "mermaid.min.js"), "\n"),
				"</script><script>",
				-- Use plain diagram text because Comrak wraps code in syntax-highlighting spans.
				[[document.querySelectorAll('pre > code.language-mermaid').forEach(code => {
    const pre = code.parentElement;
    pre.className = 'mermaid';
    pre.textContent = code.textContent;
});
mermaid.initialize({startOnLoad: false, theme: matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'default'});
mermaid.run();]],
				"</script></body></html>",
			}, "\n")
			local preview = "/tmp/vim.md.html"
			assert(vim.fn.writefile(vim.split(html, "\n", { plain = true }), preview) == 0)
			local _, err = vim.ui.open(preview)
			if err then
				vim.notify(err, vim.log.levels.ERROR)
			end
		end, { buffer = ev.buf, desc = "Preview Markdown" })
	end,
})
vim.cmd([[
    au FileType yaml setlocal wrap
    au FileType yaml setlocal spell
]])
vim.api.nvim_create_autocmd({ "FileType" }, {
	desc = "Force commentstring to include spaces",
	callback = function(event)
		local cs = vim.bo[event.buf].commentstring
		vim.bo[event.buf].commentstring = cs:gsub("(%S)%%s", "%1 %%s"):gsub("%%s(%S)", "%%s %1")
	end,
})

--- Opens the centralized project TODO, or searches local TODO/README files outside ~/proj projects.
---
--- @param in_split boolean  If true, open file in a vsplit; otherwise, open in current window.
--- @param or_readme boolean  If true, also consider README.md outside ~/proj projects.
--- @param show_errors boolean  If true, notify user if no file is found outside ~/proj projects.
function OpenTodo(in_split, or_readme, show_errors)
	-- Share one todo path across a project's subfolders, opening a new buffer when the file is missing.
	local projects_dir = vim.fn.expand("~/proj/")
	local project = vim.fn.getcwd():match("^" .. vim.pesc(projects_dir) .. "([^/]+)")
	if project then
		-- Keep clone instructions visible and copyable in a read-only scratch buffer until the directory exists.
		if vim.fn.isdirectory(projects_dir .. "todo") == 0 then
			local bufnr = vim.api.nvim_create_buf(false, true)
			vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, {
				"# Error: todo folder is missing",
				"",
				"`~/proj/todo` folder is missing. Clone it with:",
				"",
				"```sh",
				"git clone git@github.com:imbolc/todo.git ~/proj/todo",
				"```",
			})
			vim.bo[bufnr].bufhidden = "wipe"
			vim.bo[bufnr].readonly = true
			vim.bo[bufnr].modifiable = false
			if in_split then
				vim.cmd.vsplit()
			end
			vim.api.nvim_win_set_buf(0, bufnr)
			-- Apply Markdown window settings to the displayed instructions.
			vim.bo[bufnr].filetype = "markdown"
			return
		end
		local filename = projects_dir .. "todo/" .. project .. ".md"
		vim.cmd((in_split and "vsplit" or "edit") .. " " .. vim.fn.fnameescape(filename))
		-- Seed missing todo files with a heading while preserving edits in an unsaved buffer.
		if vim.fn.getftype(filename) == "" and not vim.bo.modified then
			vim.api.nvim_buf_set_lines(0, 0, -1, false, { "# " .. project .. " todo" })
		end
		return
	end

	local possible_files = {
		".todo",
		".todo.txt",
		".todo.md",
		"todo.txt",
		"todo.md",
		"TODO.txt",
		"TODO.md",
		"var/todo.txt",
		"var/todo.md",
	}
	if or_readme then
		table.insert(possible_files, "README.md")
	end

	for _, filename in ipairs(possible_files) do
		-- vim.print(filename)
		if vim.fn.filereadable(filename) == 1 then
			vim.cmd((in_split and "vsplit" or "edit") .. " " .. filename)
			return
		end
	end

	if show_errors then
		vim.notify("No TODO file found\n", vim.log.levels.ERROR)
	end
end

vim.keymap.set("n", "<leader>t", "<cmd>lua OpenTodo(true, false, true)<cr>", { silent = true })
vim.keymap.set("n", "<leader>T", "<cmd>vs ~/proj/todo/_root.md<cr>", { silent = true })

vim.api.nvim_create_autocmd("VimEnter", {
	callback = function()
		if vim.fn.argc() == 0 then
			vim.defer_fn(function()
				OpenTodo(false, true, false)
			end, 0)
		end
	end,
})

-- Run a git-native-issue command for the issue buffers below and return its output.
local function git_issue(...)
	local result = vim.system({ "git", "issue", ... }, { text = true }):wait()
	-- Require an error text too, since `ls --format full` exits with 1 when the last issue has no metadata.
	if result.code ~= 0 and result.stderr ~= "" then
		error(vim.trim(result.stderr), 0)
	end
	return vim.trim(result.stdout)
end

-- Format an elapsed duration in seconds as a compact relative age for the issue list column.
local function format_age(seconds)
	local diff = math.max(0, seconds)
	-- Use 1/12th of a 365-day year for months so ages step cleanly from 11mo to 1y.
	for _, unit in ipairs({
		{ 31536000, "y" },
		{ 2628000, "mo" },
		{ 604800, "w" },
		{ 86400, "d" },
		{ 3600, "h" },
		{ 60, "m" },
	}) do
		if diff >= unit[1] then
			return math.floor(diff / unit[1]) .. unit[2]
		end
	end
	return "now"
end

-- Read each issue's latest commit timestamp directly from refs/issues/ because `git issue ls` omits dates.
local function issue_updated_times()
	local result = vim.system(
		{ "git", "for-each-ref", "--format=%(refname:lstrip=2) %(authordate:unix)", "refs/issues/" },
		{ text = true }
	):wait()
	if result.code ~= 0 then
		error(vim.trim(result.stderr), 0)
	end
	local updated = {}
	for uuid, ts in result.stdout:gmatch("(%S+) (%d+)") do
		updated[uuid:sub(1, 7)] = tonumber(ts)
	end
	return updated
end

-- Namespace for highlighting issue list metadata (ID, age, state, and trailing tags).
local issue_ns = vim.api.nvim_create_namespace("git_issue_list")

-- Parse the indented metadata line emitted by `git issue ls --format full` into display tags.
local function parse_issue_detail(detail)
	local s = " " .. vim.trim(detail)
	local milestone, priority, assignee
	s = s:gsub(" milestone:(.*)$", function(v)
		milestone = v
		return ""
	end)
	s = s:gsub(" priority:(%S+)$", function(v)
		priority = v
		return ""
	end)
	s = s:gsub(" assignee:(%S+)$", function(v)
		assignee = v
		return ""
	end)
	local labels = s:match("^ labels:(.*)$")

	local tags = {}
	if labels and labels ~= "" then
		vim.list_extend(tags, vim.split(labels, ",%s*"))
	end
	if assignee and assignee ~= "" then
		table.insert(tags, "assignee=" .. assignee)
	end
	if priority and priority ~= "" then
		table.insert(tags, "priority=" .. priority)
	end
	if milestone and milestone ~= "" then
		table.insert(tags, "milestone=" .. milestone)
	end
	return tags
end

-- Return the 1-based byte offset of the space immediately before the title on a list line.
local function list_title_start(line)
	local prefix_end = line and line:match("^%x%x%x%x%x%x%x +%S+()")
	if not prefix_end then
		return nil
	end
	return line:match("^ %[closed%]()", prefix_end) or prefix_end
end

-- Highlight list metadata (ID, age, state, and trailing tags) so issue titles stand out while skimming.
local function apply_list_highlights(buf, meta)
	vim.api.nvim_buf_clear_namespace(buf, issue_ns, 0, -1)
	local lines = vim.api.nvim_buf_get_lines(buf, 0, #meta, false)
	for i, item in ipairs(meta) do
		local line = lines[i]
		local title_gap = list_title_start(line)
		if title_gap then
			local row = i - 1
			-- Dim ID, relative age, and optional `[closed]` tag together before the title.
			vim.api.nvim_buf_set_extmark(buf, issue_ns, row, 0, { end_col = title_gap - 1, hl_group = "Comment" })
			-- Skip the title's exact byte length so ` · ` inside a title is never highlighted as metadata.
			local pos = title_gap + item.title_len
			for _, tag in ipairs(item.tags) do
				local sep_end = pos + #" · "
				local tag_end = sep_end + #tag
				if tag_end > #line then
					break
				end
				vim.api.nvim_buf_set_extmark(buf, issue_ns, row, pos, { end_col = sep_end, hl_group = "Comment" })
				vim.api.nvim_buf_set_extmark(buf, issue_ns, row, sep_end, { end_col = tag_end, hl_group = "Identifier" })
				pos = tag_end
			end
		end
	end
end

-- Validate buffer edits on `:w` and return queued title edits plus any new issue or comment added at the end.
local function collect_issue_writes(buf, name, is_list)
	local edit_err = "Only titles and text added at the end can be sent, undo the other changes first"
	local shown_lines = vim.split(vim.b[buf].issue_shown, "\n", { plain = true })
	local buf_lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
	if #buf_lines < #shown_lines then
		error(edit_err, 0)
	end

	local meta = is_list and (vim.b[buf].issue_meta or {}) or {}
	local title_edits = {}
	for i = 1, #shown_lines - 1 do
		if buf_lines[i] ~= shown_lines[i] then
			if is_list and meta[i] then
				local title_gap = list_title_start(shown_lines[i])
				local prefix = title_gap and shown_lines[i]:sub(1, title_gap)
				local suffix = title_gap and shown_lines[i]:sub(title_gap + meta[i].title_len + 1)
				if
					not prefix
					or not vim.startswith(buf_lines[i], prefix)
					or (suffix ~= "" and not vim.endswith(buf_lines[i], suffix))
					or #buf_lines[i] < #prefix + #suffix
				then
					error(edit_err, 0)
				end
				local old_title = shown_lines[i]:sub(#prefix + 1, #shown_lines[i] - #suffix)
				local new_title = vim.trim(buf_lines[i]:sub(#prefix + 1, #buf_lines[i] - #suffix))
				if new_title == "" then
					error("Issue title cannot be empty", 0)
				end
				if new_title ~= old_title then
					table.insert(title_edits, { id = shown_lines[i]:sub(1, 7), title = new_title })
				end
			elseif not is_list and i == 3 and vim.startswith(shown_lines[3], "Title:   ") then
				local new_title = buf_lines[3]:match("^Title:%s*(.*)$")
				if not new_title then
					error(edit_err, 0)
				end
				new_title = vim.trim(new_title)
				if new_title == "" then
					error("Issue title cannot be empty", 0)
				end
				if new_title ~= vim.trim(shown_lines[3]:sub(10)) then
					table.insert(title_edits, { id = name, title = new_title })
				end
			else
				error(edit_err, 0)
			end
		end
	end
	return title_edits, vim.trim(table.concat(buf_lines, "\n", #shown_lines))
end

-- Parse a formatted issue list line into its ID, closed flag, and title/metadata text.
local function parse_issue_line(line)
	local id, age, rest = line:match("^(%x%x%x%x%x%x%x) +(%S+) (.*)$")
	if not id or (age ~= "now" and age ~= "?" and not age:find("^%d+[mhdwy]$") and not age:find("^%d+mo$")) then
		return nil
	end
	local closed = vim.startswith(rest, "[closed] ")
	return id, closed, closed and rest:sub(10) or rest
end

-- Return true when an `issue://` buffer name is a list rather than a single issue.
local function is_issue_list(name)
	return vim.list_contains({ "open", "closed", "all" }, name)
end

-- Restore the window's wrap setting if it was enabled for an issue detail buffer.
local function restore_issue_wrap()
	if vim.w.issue_prev_wrap ~= nil then
		-- Use opt_local instead of vim.wo so changing wrap never mutates the global default for new tabs.
		vim.opt_local.wrap = vim.w.issue_prev_wrap
		vim.w.issue_prev_wrap = nil
	end
end

-- Show issues as buffers, so that usual Vim commands are enough to read and write them: `issue://open`, `issue://closed`,
-- and `issue://all` list issues, and `issue://<id>` shows one. Text written at the end becomes a new issue or a comment.
local function edit_issue(ev)
	local name = ev.match:match("^issue://(.*)")
	local is_list = is_issue_list(name)
	local bo = vim.bo[ev.buf]

	if ev.event == "BufWriteCmd" then
		-- Validate all changes before touching Git so invalid edits never leave partial updates behind.
		local title_edits, text = collect_issue_writes(ev.buf, name, is_list)
		for _, edit in ipairs(title_edits) do
			git_issue("edit", edit.id, "-t", edit.title)
		end
		if text ~= "" then
			if is_list then
				-- Split the text like a commit message: the first line is the title, the rest is the description.
				local title, body = text:match("^([^\n]*)\n*(.*)$")
				git_issue("create", title, "-m", body)
			else
				git_issue("comment", name, "-m", text)
			end
		end
	elseif ev.event == "BufReadCmd" or bo.modified then
		-- Loading needs nothing here, since entering the buffer follows and fills it. On later visits, keep unsent text.
		return
	end

	-- Replace the buffer text, leaving nothing to send, and nothing to undo, since undo would not change the issues.
	local function show(text)
		local undolevels = bo.undolevels
		bo.undolevels = -1
		vim.api.nvim_buf_set_lines(ev.buf, 0, -1, false, vim.split(text, "\n"))
		bo.undolevels = undolevels
		bo.modified = false
		vim.b[ev.buf].issue_shown = text
	end
	if is_list then
		-- Format each issue onto one line with a relative update age, `[closed]` only when closed, and ` · ` tags.
		local raw = git_issue("ls", "--state", name, "--format", "full")
		local list, meta = "", {}
		if raw ~= "" then
			local items = {}
			for _, line in ipairs(vim.split(raw, "\n", { plain = true })) do
				local id, state, title = line:match("^(%x+) %[(.-)%] (.*)$")
				if id then
					table.insert(items, { id = id, state = state, title = title, tags = {} })
				elseif line:find("^ +") and #items > 0 then
					items[#items].tags = parse_issue_detail(line)
				end
			end
			local updated, now = issue_updated_times(), os.time()
			local lines = {}
			for i, item in ipairs(items) do
				local age = updated[item.id] and format_age(now - updated[item.id]) or "?"
				local parts = vim.list_extend({ item.title }, item.tags)
				lines[i] = ("%s %4s %s%s"):format(
					item.id,
					age,
					item.state == "closed" and "[closed] " or "",
					table.concat(parts, " · ")
				)
				meta[i] = { title_len = #item.title, tags = item.tags }
			end
			list = table.concat(lines, "\n")
		end
		-- New issues are open, so do not invite to write them where they would not show up.
		local hint = name == "closed" and "" or "<!-- Write a new issue below, title first, and send it with :w -->"
		show(vim.trim(list .. "\n\n" .. hint) .. "\n")
		vim.b[ev.buf].issue_meta = meta
		apply_list_highlights(ev.buf, meta)

		-- Open an issue with Enter as well as with `gf`, keeping its usual move down on other lines.
		vim.keymap.set("n", "<CR>", function()
			return parse_issue_line(vim.fn.getline(".")) and "0gf" or "<CR>"
		end, { buffer = ev.buf, expr = true, desc = "Open issue" })
	else
		show(git_issue("show", name) .. "\n\n<!-- Write a comment below and send it with :w -->\n")
	end
	bo.buftype = "acwrite"
	bo.filetype = "markdown"
	-- Let `gf` open the issue ID under the cursor, or the first one on the line, so that any column of a list works.
	bo.includeexpr = [[substitute(v:fname .. ' ' .. getline('.'), '.\{-}\(\x\{7}\).*', 'issue://\1', '')]]

	-- Close or reopen the issue under the cursor in a list, or the shown one.
	vim.keymap.set("n", "<leader>c", function()
		local id, reopen, rest
		if is_list then
			id, reopen, rest = parse_issue_line(vim.fn.getline("."))
		else
			local state
			id, state = vim.fn.getline(1):match("(%x+) %[(.-)%]")
			reopen = state == "closed"
		end
		if bo.modified then
			vim.notify("Send your text with :w first", vim.log.levels.WARN)
		elseif id then
			git_issue("state", id, reopen and "--open" or "--close")
			if is_list then
				-- Relabel the line instead of reloading, so a closed issue stays listed and the same key can reopen it.
				local lines = vim.split(vim.b[ev.buf].issue_shown, "\n", { plain = true })
				lines[vim.fn.line(".")] = ("%s %4s %s%s"):format(id, "now", reopen and "" or "[closed] ", rest)
				show(table.concat(lines, "\n"))
				apply_list_highlights(ev.buf, vim.b[ev.buf].issue_meta or {})
			else
				vim.cmd.edit()
			end
		end
	end, { buffer = ev.buf, silent = true, desc = "Close or reopen issue" })
end

-- Refresh issues on every visit, to show changes made elsewhere while staying on the same line.
vim.api.nvim_create_autocmd({ "BufReadCmd", "BufEnter", "BufWriteCmd" }, {
	pattern = "issue://*",
	callback = function(ev)
		-- Report failures as plain messages instead of Lua stack traces, keeping unsent text in the buffer.
		local ok, err = pcall(edit_issue, ev)
		if not ok then
			vim.notify(err, vim.log.levels.ERROR)
		end
	end,
})

-- Soft-wrap issue detail buffers and restore the window's previous wrap setting when switching away.
vim.api.nvim_create_autocmd("BufEnter", {
	callback = function(ev)
		local name = vim.api.nvim_buf_get_name(ev.buf):match("^issue://(.*)")
		if name and not is_issue_list(name) then
			if vim.w.issue_prev_wrap == nil then
				vim.w.issue_prev_wrap = vim.wo.wrap
			end
			vim.opt_local.wrap = true
		else
			restore_issue_wrap()
		end
	end,
})

-- Restore wrap before the next buffer's FileType autocmds run so filetypes like yaml can enable wrap.
vim.api.nvim_create_autocmd("BufWinLeave", {
	pattern = "issue://*",
	callback = function(ev)
		if vim.api.nvim_get_current_buf() == ev.buf then
			restore_issue_wrap()
		end
	end,
})

-- Carry the saved wrap state across splits of an issue detail window so the new split does not leak wrap.
vim.api.nvim_create_autocmd("WinNew", {
	callback = function()
		if vim.api.nvim_win_get_config(0).relative ~= "" then
			return
		end
		local prev = vim.fn.win_getid(vim.fn.winnr("#"))
		if prev > 0 and vim.w[prev].issue_prev_wrap ~= nil then
			vim.w.issue_prev_wrap = vim.w[prev].issue_prev_wrap
		end
	end,
})

vim.keymap.set("n", "<leader>i", "<cmd>tabedit issue://open<cr>", { silent = true, desc = "List Issues" })

-------------
-- Plugins --
-------------
local plugins = {
	{ src = "https://github.com/dhruvasagar/vim-table-mode" },
	{ src = "https://github.com/hat0uma/csvview.nvim" }, -- Display CSV/TSV files as tables with borders.
	{ src = "https://github.com/ibhagwan/fzf-lua" },
	{ src = "https://github.com/j-hui/fidget.nvim" },
	{ src = "https://github.com/junegunn/vim-slash" }, -- Automatically remove search selection.
	{ src = "https://github.com/nativerv/cyrillic.nvim" },
	{ src = "https://github.com/nvim-treesitter/nvim-treesitter" },
	{ src = "https://github.com/saecki/crates.nvim" },
	{ src = "https://github.com/sainnhe/everforest" },
	{ src = "https://github.com/stevearc/conform.nvim" },
	{ src = "https://github.com/stevearc/oil.nvim" },
}

-- Respect --noplugin by skipping package installation, loading, and plugin-specific setup when plugin loading is disabled.
local plugin_loading_enabled = vim.o.loadplugins

-- Keep event-loaded packages out of the eager vim.pack loader so their startup cost stays deferred.
local deferred_plugins = {
	["crates.nvim"] = true,
	["cyrillic.nvim"] = true,
}

if plugin_loading_enabled then
	vim.api.nvim_create_autocmd("PackChanged", {
		callback = function(ev)
			-- Keep installed parsers compatible when nvim-treesitter is installed or updated.
			local name, kind = ev.data.spec.name, ev.data.kind
			if name ~= "nvim-treesitter" or (kind ~= "install" and kind ~= "update") then
				return
			end

			vim.schedule(function()
				if pcall(vim.cmd, "packadd nvim-treesitter") then
					pcall(vim.cmd, "TSUpdate")
				end
			end)
		end,
	})

	-- Install missing plugins without a prompt and load eager plugins for the setup below.
	vim.pack.add(plugins, {
		confirm = false,
		load = function(plugin)
			-- Let explicit autocmds below load deferred packages only when their old Lazy events would have run.
			if deferred_plugins[plugin.spec.name] then
				return
			end

			-- Load every other native package immediately so explicit setup calls below can require plugin modules.
			vim.cmd.packadd(plugin.spec.name)
		end,
	})

	-- Load the configured colorscheme after vim.pack makes the theme package available.
	vim.cmd([[colorscheme everforest]])

	-- Load and watch the persisted theme after colorscheme packages are available.
	local theme_file = vim.fn.expand("~/.config/nvim/theme.lua")
	if vim.fn.filereadable(theme_file) == 0 then
		-- Create the file before watching it so changes also work on a fresh installation.
		vim.fn.writefile({}, theme_file, "a")
	end
	local function load_theme()
		-- Report invalid theme edits without breaking startup or later reloads.
		local ok, err_msg = pcall(dofile, theme_file)
		if not ok then
			vim.notify("Error loading theme file: " .. err_msg, vim.log.levels.ERROR)
		end
	end
	local theme_watcher = assert(vim.uv.new_fs_event())
	local ok, err = theme_watcher:start(
		theme_file,
		{},
		vim.schedule_wrap(function(watch_err, _, events)
			if watch_err then
				vim.notify("Error watching theme file: " .. watch_err, vim.log.levels.ERROR)
				theme_watcher:stop()
			elseif events.change then
				load_theme()
			end
		end)
	)
	if not ok then
		vim.notify("Error watching theme file: " .. err, vim.log.levels.ERROR)
	end
	vim.api.nvim_create_autocmd("VimLeavePre", {
		once = true,
		callback = function()
			-- Closing the watcher releases its handle and stops notifications on exit.
			theme_watcher:close()
		end,
	})
	load_theme()

	-- Configure table-mode's Markdown-compatible corner character before the plugin creates tables.
	vim.g.table_mode_corner = "|"

	-- Use bordered columns and enable CSVView automatically when CSV or TSV buffers open.
	local csvview = require("csvview")
	-- Fit CSV columns to their contents without extra padding.
	csvview.setup({
		view = {
			display_mode = "border",
			min_column_width = 1,
			spacing = 0,
		},
	})
	vim.api.nvim_create_autocmd("FileType", {
		group = vim.api.nvim_create_augroup("csvview-auto-enable", { clear = true }),
		pattern = { "csv", "tsv" },
		callback = function(ev)
			csvview.enable(ev.buf)
		end,
	})

	-- Configure crates.nvim only on the first Cargo.toml read.
	vim.api.nvim_create_autocmd("BufRead", {
		pattern = "Cargo.toml",
		once = true,
		callback = function()
			-- Load and configure crates.nvim when a Cargo manifest opens, preserving the previous Lazy BufRead event.
			vim.cmd.packadd("crates.nvim")
			require("crates").setup()
		end,
	})

	-- Configure Oil as the directory editor and expose the existing project drawer keymap.
	require("oil").setup({
		view_options = {
			show_hidden = true,
		},
	})
	vim.keymap.set("n", "<leader>d", ":Oil --preview<cr>", { silent = true })

	-- Configure Conform as the external formatter orchestrator for project filetypes.
	require("conform").setup({
		formatters_by_ft = {
			css = { "biome" },
			html = { "global_prettier" },
			javascript = { "biome", "biome-organize-imports" },
			json = { "biome" },
			jsonc = { "biome" },
			json5 = { "global_prettier" },
			lua = { "stylua" },
			-- Format Markdown with rumdl and keep Conform responsible for fenced code.
			markdown = function(bufnr)
				-- Skip injected formatting when markdown contains rust,ignore fenced blocks so Conform does not modify or drop ignored Rust examples.
				for _, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)) do
					if line:match("^```%s*rust%s*,%s*ignore[%w_,%-]*%s*$") then
						return { "rumdl" }
					end
				end
				-- Format fenced code before prose reflow changes its line positions.
				return { "injected", "rumdl" }
			end,
			python = { "ruff_format", "ruff_organize_imports" },
			-- Format Rust and opted-in Topcoat macros, then injected code such as SQLx queries.
			rust = { "rustfmt_nightly", "topcoat", "injected" },
			sh = { "shfmt" },
			-- Format SQL with sqruff through the existing format-on-save pipeline.
			sql = { "sqruff" },
			toml = { "taplo" },
			vue = { "global_prettier" },
			yaml = { "global_prettier" },
		},
		formatters = {
			global_prettier = {
				command = "/usr/bin/nodejs",
				-- Consult only .prettierignore: by default Prettier also skips gitignored files, silently leaving e.g. a local config.json5 unformatted.
				args = { "/usr/local/bin/prettier", "--ignore-path=.prettierignore", "--stdin-filepath", "$FILENAME" },
				stdin = true,
			},
			sqruff = {
				-- Keep formatted SQL when Sqruff reports remaining lint violations with exit code 1.
				exit_codes = { 0, 1 },
			},
			taplo = {
				-- Mirror the buffer's effective indent settings so TOML format-on-save keeps following Neovim's .editorconfig values.
				args = function(_, ctx)
					-- Fall back to tabstop when shiftwidth is zero so Taplo still receives a concrete indentation width.
					local indent_width = ctx.shiftwidth > 0 and ctx.shiftwidth or vim.bo[ctx.buf].tabstop
					-- Build Taplo's indent string from the current buffer options so tabs and spaces both stay in sync with .editorconfig.
					local indent_string = vim.bo[ctx.buf].expandtab and string.rep(" ", indent_width) or "\t"
					return {
						"format",
						"--stdin-filepath",
						ctx.filename,
						"--option",
						"indent_string=" .. indent_string,
						"-",
					}
				end,
				stdin = true,
			},
			rustfmt_nightly = {
				-- Use nightly rustfmt directly for normal Rust formatting in buffers and Markdown code fences.
				command = "rustup",
				args = { "run", "nightly", "rustfmt", "--emit", "stdout" },
				stdin = true,
			},
			topcoat = {
				-- Format macro bodies only in projects with a Topcoat.toml marker, after rustfmt has formatted the Rust code.
				command = "topcoat",
				args = { "fmt", "--stdin" },
				stdin = true,
				cwd = require("conform.util").root_file({ "Topcoat.toml" }),
				require_cwd = true,
			},
			rumdl = {
				-- Emit only formatted Markdown; Conform already passes the buffer filename for config discovery.
				append_args = { "--silent" },
			},
		},
		format_on_save = {
			-- Allow time for Markdown and injected code formatters to finish before saving.
			timeout_ms = 3000,
			lsp_fallback = true,
		},
	})

	-- Reuse formatters_by_ft for injected code while ignoring snippet formatting errors.
	require("conform").formatters.injected = {
		options = {
			ignore_errors = true,
		},
	}

	local treesitter = require("nvim-treesitter")

	-- Install parsers into Neovim's site directory so parser binaries are runtime data instead of files inside the plugin checkout.
	treesitter.setup({
		install_dir = vim.fn.stdpath("data") .. "/site",
	})

	-- Share the supported filetypes so parser installation and highlighting stay in sync.
	local treesitter_filetypes = {
		"css",
		"html",
		"javascript",
		"json",
		"json5",
		"jsonc",
		"lua",
		"markdown",
		"python",
		"query",
		"rust",
		"scss",
		"sh",
		"sql",
		"svelte",
		"toml",
		"typescript",
		"vue",
		"yaml",
	}

	-- Resolve aliases such as sh to bash and jsonc to json before installing parsers and their dependencies.
	treesitter.install(vim.tbl_map(vim.treesitter.language.get_lang, treesitter_filetypes))

	-- Enable native Nvim Tree-sitter highlighting for filetypes whose parsers are managed by nvim-treesitter or bundled with Nvim.
	vim.api.nvim_create_autocmd("FileType", {
		pattern = treesitter_filetypes,
		callback = function(ev)
			-- Keep files usable while missing parsers install asynchronously.
			if
				not pcall(function()
					if ev.match == "rust" then
						-- Replace upstream's first macro rule with our SQLx-aware rule so Rust strings cannot cover SQL highlights.
						vim.treesitter.query.get("rust", "injections").query:disable_pattern(1)
					end
					vim.treesitter.start(ev.buf)
				end)
			then
				return
			end

			-- Preserve the previous Tree-sitter indentation behavior using the new nvim-treesitter indentation entry point.
			vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
		end,
	})

	local fzf_lua = require("fzf-lua")
	local actions = require("fzf-lua.actions")

	-- Configure fzf-lua to keep skim-backed file and grep pickers with tab-opening file actions.
	fzf_lua.setup({
		fzf_bin = "sk", -- use skim instead of fzf
		actions = {
			files = {
				true, -- inherit default bindings
				["enter"] = actions.file_tabedit, -- open in a tab on Enter
			},
		},
		defaults = {
			file_icons = false,
		},
		files = {
			-- Rank complete paths with skim_v2, preferring shorter paths when scores tie.
			fzf_opts = { ["--algo"] = "skim_v2", ["--tiebreak"] = "score,length,begin,end" },
		},
	})

	-- Map the main file finder to fzf-lua's files picker.
	vim.keymap.set("n", "<leader>f", function()
		fzf_lua.files()
	end, { silent = true, desc = "Find Files" })

	-- Map the notes finder to fzf-lua with the notes directory as its working tree.
	vim.keymap.set("n", "<leader>n", function()
		fzf_lua.files({ cwd = NOTES_ROOT })
	end, { silent = true, desc = "Find Notes" })

	-- Map live grep to fzf-lua's project text search picker.
	vim.keymap.set("n", "<leader>g", function()
		fzf_lua.live_grep()
	end, { silent = true, desc = "Live Grep" })

	-- Keep Fidget as the notification and LSP progress UI because native progress is not visible with this minimal statusline setup.
	require("fidget").setup()

	-- Defer Cyrillic keyboard helpers until after startup so the vim.pack migration keeps Lazy's VeryLazy timing.
	vim.api.nvim_create_autocmd("VimEnter", {
		once = true,
		callback = function()
			-- Load Cyrillic keyboard helpers after startup to preserve Lazy's deferred VeryLazy timing.
			vim.cmd.packadd("cyrillic.nvim")
			require("cyrillic").setup({
				no_cyrillic_abbrev = false, -- default
			})
		end,
	})
end

-- Native LSP configuration uses ~/.config/nvim/lsp/*.lua files and does not require a plugin wrapper.
vim.diagnostic.config({
	virtual_text = true,
	signs = true,
	update_in_insert = true,
})

-- Native gf opens todo links from the working directory; suppress Marksman's false missing-document warnings for those files.
vim.lsp.config("marksman", {
	handlers = {
		["textDocument/publishDiagnostics"] = function(err, result, ctx, config)
			if result then
				result.diagnostics = vim.tbl_filter(function(diagnostic)
					local link = diagnostic.message:match("^Link to non%-existent document '(.+)'$")
					return not (link and vim.fn.filereadable(link) == 1)
				end, result.diagnostics)
			end
			return vim.lsp.handlers["textDocument/publishDiagnostics"](err, result, ctx, config)
		end,
	},
})

-- Attach buffer-local LSP mappings whenever a native LSP client starts for a buffer.
vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("UserLspConfig", {}),
	callback = function(ev)
		local function map(mode, lhs, rhs)
			-- Apply a consistent buffer-local LSP mapping shape for every attached server.
			vim.keymap.set(mode, lhs, rhs, { buffer = ev.buf, silent = true })
		end

		-- LSP keybindings.
		map("n", "gD", vim.lsp.buf.declaration)
		map("n", "gd", vim.lsp.buf.definition)
		map("n", "gi", vim.lsp.buf.implementation)
		map("n", "<C-k>", vim.lsp.buf.signature_help)
		map("n", "<leader>D", vim.lsp.buf.type_definition)
		map("n", "<leader>r", vim.lsp.buf.rename)
		map("n", "<leader>a", vim.lsp.buf.code_action)
		map("n", "gr", vim.lsp.buf.references)
		map("n", "<leader>e", vim.diagnostic.open_float)
		map("n", "<leader>q", vim.diagnostic.setloclist)
		-- Use the format-on-save chain for manual formatting, with LSP fallback for other filetypes.
		map("n", "<leader>lf", function()
			require("conform").format({ async = true, lsp_format = "fallback" })
		end)
	end,
})

-- Enable LSP servers using native configuration files from the lsp/ directory.
local servers = {
	"bashls",
	"biome",
	"denols",
	"lua_ls",
	"marksman",
	"ruff",
	"rust_analyzer",
	"typos_lsp",
	"vuels",
}

vim.lsp.enable(servers)
