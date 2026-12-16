-- Run from the repository root: vim --appimage-extract-and-run --headless -u NONE -i NONE -l tests/issues.lua
-- Drive the issue mappings with real git-native-issue output, like a user typing in Neovim.
local source = table.concat(vim.fn.readfile("init.lua"), "\n")
assert(not source:find("opt.autowrite", 1, true), "'autowrite' would send unfinished comments")
vim.g.mapleader = " "
assert(loadstring(assert(source:match('\n(%-%- Run a git%-native%-issue command.-desc = "List Issues" }%))'))))()
-- Load the Markdown preview too, because it usually writes the buffer first.
assert(loadstring(assert(source:match("(%-%- Embed local GitHub styling.-)\nvim%.cmd%(%[%[\n    au FileType yaml"))))()

-- Point Git at a temporary repository explicitly, since commit hooks can export the GIT_DIR of the real one.
local repo = vim.fn.tempname()
vim.env.GIT_DIR = repo
vim.env.GIT_CONFIG_GLOBAL = "/dev/null"
for _, role in ipairs({ "AUTHOR", "COMMITTER" }) do
	vim.env["GIT_" .. role .. "_NAME"] = "Test"
	vim.env["GIT_" .. role .. "_EMAIL"] = "test@example.com"
end
local function git(...)
	local result = vim.system({ "git", ... }, { text = true }):wait()
	assert(result.code == 0, result.stderr)
	return vim.trim(result.stdout)
end
git("init", "--quiet", "--bare", repo)

-- Capture notifications and preview output instead of showing them or opening a browser.
local notified, html
vim.notify = function(message)
	notified = message
end
vim.fn.stdpath = function()
	return vim.fn.getcwd()
end
vim.fn.writefile = function(lines)
	html = table.concat(lines, "\n")
	return 0
end
vim.ui.open = function() end

local function keys(input)
	notified = nil
	vim.api.nvim_feedkeys(vim.keycode(input), "xt", false)
end
local function shows(text)
	return table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"):find(text, 1, true) ~= nil
end
-- Count every stored change, so unexpected sends fail even when the buffer looks right.
local function changes()
	return tonumber(git("rev-list", "--count", "--glob=refs/issues/*"))
end

-- Text written below an empty list becomes an issue: the first line is the title and the rest is the description.
keys("<leader>i")
assert(vim.api.nvim_buf_get_name(0) == "issue://open" and vim.fn.getline(1):find("^<!%-%-"), notified)
keys("Gititle<CR><CR>First *paragraph*<CR><CR>Second<Esc>:w<CR>")
assert(shows("[open] title") and not shows("paragraph") and not vim.bo.modified and changes() == 1, notified)

-- `gf` opens an issue from any column of its line; a title-only list also covers the misleading `ls` exit code.
keys("gg$gf")
local issue = vim.api.nvim_buf_get_name(0)
assert(issue:match("^issue://%x+$") and shows("Title:   title") and shows("First *paragraph*\n\nSecond"), notified)

-- Undo must stop at the loaded text.
keys("u")
assert(shows("Title:   title") and not vim.bo.modified)

-- Unfinished comments stay unsent when previewed or when closing the issue is attempted.
keys("Goa comment<Esc>")
keys("<leader>x")
assert(html:find("a comment", 1, true) and vim.bo.modified and changes() == 1)
keys("<leader>c")
assert(notified:find(":w", 1, true) and vim.bo.modified and changes() == 1)
keys("<C-^><C-^>")
assert(shows("a comment") and vim.bo.modified and changes() == 1, "Leaving an issue lost its unsent text")
keys(":w<CR>")
assert(shows("  a comment\n") and not vim.bo.modified and changes() == 2, notified)

-- Rejected text must stay in the buffer, whether it changes the shown part or Git refuses it.
keys("ggdd:w<CR>")
assert(notified:find("Only text added at the end", 1, true) and vim.bo.modified and changes() == 2)
keys("uGotext<CR>State: closed<Esc>:w<CR>")
assert(notified:find("trailers", 1, true) and shows("State: closed") and vim.bo.modified and changes() == 2)
keys(":e!<CR>")

-- Closing from an issue removes it from the list of open ones on the next visit.
keys("<leader>c")
assert(shows("[closed]") and changes() == 3, notified)
keys("<C-^>")
assert(vim.api.nvim_buf_get_name(0) == "issue://open" and not shows("] title"))

-- Closing or reopening from a list keeps the issue there, so pressing the same key again reverts it.
keys(":e issue://closed<CR>")
assert(not shows("<!--"), "A new issue would not show up in the closed list")
keys("<leader>c")
assert(shows("[open] title") and git("issue", "ls"):find("[open] title", 1, true) and changes() == 4, notified)
keys("<leader>c")
assert(shows("[closed] title") and git("issue", "ls") == "" and changes() == 5, notified)
keys("<leader>c")
assert(shows("[open] title") and changes() == 6, notified)
-- Undo cannot change the stored state, so it must not change the shown one either.
keys("u")
assert(shows("[open] title") and not vim.bo.modified)

-- Edits to the listed issues are never sent, and an unsent new issue blocks closing.
keys("ggx:w<CR>")
assert(notified:find("Only text added at the end", 1, true) and changes() == 6)
keys("uGodraft<Esc>gg<leader>c")
assert(notified:find(":w", 1, true) and shows("draft") and changes() == 6)
keys(":e!<CR>")

-- `:wq` sends a comment and closes the issue's tab.
local tabs = #vim.api.nvim_list_tabpages()
keys(":tabedit " .. issue .. "<CR>Golast comment<Esc>:wq<CR>")
assert(changes() == 7 and #vim.api.nvim_list_tabpages() == tabs, notified)

-- Opening the list again refreshes it even while another tab still shows the old one.
keys("<leader>i")
git("issue", "create", "added elsewhere", "--label", "bug", "--priority", "high")
keys("<leader>i")
assert(shows("[open] added elsewhere  labels:bug priority:high\n"), notified)

-- Enter opens an issue from any column, and coming back stays on its line, so that `<leader>c` closes the same issue.
vim.cmd.tabonly() -- another tab with the same list would hide a lost position
keys("2G$")
local id = vim.fn.getline("."):match("^%x+")
keys("<CR>")
assert(vim.api.nvim_buf_get_name(0) == "issue://" .. id, notified)
keys("<C-^>")
assert(vim.fn.getline("."):find(id, 1, true) == 1, "Coming back moved the cursor to another issue")

-- Enter still moves down from the hint.
assert(vim.fn.search("^<!--") > 0)
keys("<CR>")
assert(vim.api.nvim_buf_get_name(0) == "issue://open" and vim.fn.line(".") == vim.fn.line("$"))

-- Missing issues report the command's own error.
keys(":e issue://abcdef0<CR>")
assert(notified:find("not found", 1, true))

print("Issue regression check passed")
