-- Run from the repository root: vim --appimage-extract-and-run --headless -u NONE -i NONE -l tests/issues.lua
-- Drive the issue mappings with real git-native-issue output, like a user typing in Neovim.
local source = table.concat(vim.fn.readfile("init.lua"), "\n")
assert(not source:find("opt.autowrite", 1, true), "'autowrite' would send unfinished comments")
vim.g.mapleader = " "
vim.opt.wrap = false -- match init.lua's default so issue detail wrapping is actually exercised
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
assert(
	vim.fn.getline(1):find("^%x%x%x%x%x%x%x  now title$")
		and not shows("[open]")
		and not shows("paragraph")
		and not vim.bo.modified
		and changes() == 1,
	notified
)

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
assert(vim.api.nvim_buf_get_name(0) == "issue://open" and vim.fn.getline(1):find("^<!%-%-"), vim.fn.getline(1))

-- Closing or reopening from a list keeps the issue there, so pressing the same key again reverts it.
keys(":e issue://closed<CR>")
assert(vim.fn.getline(1):find("^%x%x%x%x%x%x%x  now %[closed%] title$"), vim.fn.getline(1))
assert(not shows("<!--"), "A new issue would not show up in the closed list")
keys("<leader>c")
assert(
	vim.fn.getline(1):find("^%x%x%x%x%x%x%x  now title$")
		and not shows("[open]")
		and git("issue", "ls"):find("[open] title", 1, true)
		and changes() == 4,
	notified
)
keys("<leader>c")
assert(vim.fn.getline(1):find("^%x%x%x%x%x%x%x  now %[closed%] title$") and git("issue", "ls") == "" and changes() == 5, notified)
keys("<leader>c")
assert(vim.fn.getline(1):find("^%x%x%x%x%x%x%x  now title$") and changes() == 6, notified)
-- Undo cannot change the stored state, so it must not change the shown one either.
keys("u")
assert(vim.fn.getline(1):find("^%x%x%x%x%x%x%x  now title$") and not vim.bo.modified)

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
assert(shows("  now added elsewhere · bug · priority=high\n") and not shows("[open]"), notified)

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

-- Lists stay sorted by creation while showing right-aligned relative update ages and `[closed]` after the age.
local now = os.time()
local function git_at(ts, ...)
	local result = vim.system({ "git", ... }, {
		text = true,
		env = { GIT_AUTHOR_DATE = tostring(ts) .. " +0000", GIT_COMMITTER_DATE = tostring(ts) .. " +0000" },
	}):wait()
	assert(result.code == 0, result.stderr)
	return vim.trim(result.stdout)
end
local year_old_id = git_at(now - 364 * 86400, "issue", "create", "nearly a year old"):match("(%x+)$")
local old_id = git_at(now - 3 * 86400, "issue", "create", "older 100% [closed] issue"):match("(%x+)$")
local mid_id = git_at(now - 2 * 86400, "issue", "create", "middle closed issue"):match("(%x+)$")
git_at(now - 2 * 3600, "issue", "state", mid_id, "--close")
-- Commenting on the older issue refreshes its update age without moving it above newer issues.
git_at(now - 30 * 60, "issue", "comment", old_id, "-m", "recent reply")
keys(":e issue://all<CR>")
local all_lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
assert(not shows("[open]"), "List should hide [open]")
local mid_line, old_line, year_old_line
for i, line in ipairs(all_lines) do
	if vim.startswith(line, mid_id) then
		mid_line = i
		assert(line == mid_id .. "   2h [closed] middle closed issue", line)
	elseif vim.startswith(line, old_id) then
		old_line = i
		assert(line == old_id .. "  30m older 100% [closed] issue", line)
	elseif vim.startswith(line, year_old_id) then
		year_old_line = i
		assert(line == year_old_id .. " 11mo nearly a year old", line)
	end
end
assert(mid_line and old_line and year_old_line and mid_line < old_line and old_line < year_old_line, "Creation order broke")
-- Closing and reopening in a list updates the age to `now` and preserves `%` and `[closed]` inside the title.
vim.api.nvim_win_set_cursor(0, { old_line, 0 })
keys("<leader>c")
assert(vim.fn.getline(old_line) == old_id .. "  now [closed] older 100% [closed] issue", vim.fn.getline(old_line))
keys("<leader>c")
assert(vim.fn.getline(old_line) == old_id .. "  now older 100% [closed] issue", vim.fn.getline(old_line))

-- Issue details soft-wrap without leaking wrap to lists, splits, new tabs, or other buffers.
assert(not vim.wo.wrap and not vim.go.wrap, "Issue list and global default should stay unwrapped")
keys("<CR>")
assert(vim.api.nvim_buf_get_name(0) == "issue://" .. old_id and vim.wo.wrap and not vim.go.wrap, "Issue detail should wrap locally")
local detail_win = vim.api.nvim_get_current_win()
-- Splitting from a detail buffer must keep the detail wrapped and restore unwrapped state in the new split.
vim.cmd("vsplit | enew")
assert(not vim.wo.wrap, "New split from an issue detail should not leak wrap")
assert(vim.wo[detail_win].wrap, "Leaving focus to another split should keep the issue detail wrapped")
vim.cmd.close()
-- Returning from a detail buffer restores `nowrap`, and revisiting an unsent draft wraps again.
keys("Godraft<Esc><C-^>")
assert(vim.api.nvim_buf_get_name(0) == "issue://all" and not vim.wo.wrap, "Returning to list should restore nowrap")
keys("<C-^>")
assert(vim.api.nvim_buf_get_name(0) == "issue://" .. old_id and vim.bo.modified and vim.wo.wrap, "Draft detail should wrap")
keys(":e!<CR><C-^>")
assert(not vim.wo.wrap, "List should remain unwrapped")
-- Entering a detail buffer from a wrapped window preserves that window's wrap setting on return.
vim.cmd.enew()
vim.opt_local.wrap = true
keys(":e issue://" .. old_id .. "<CR>")
assert(vim.wo.wrap)
keys("<C-^>")
assert(vim.wo.wrap, "Previously wrapped window should stay wrapped after leaving issue detail")
vim.opt_local.wrap = false

-- Labels and structured fields render as `Title · tag · key=value` and highlight exact spans even when titles contain ` · `.
local issue_ns = vim.api.nvim_get_namespaces().git_issue_list
local function line_marks(lnum)
	local line = vim.fn.getline(lnum)
	local marks = vim.api.nvim_buf_get_extmarks(0, issue_ns, { lnum - 1, 0 }, { lnum - 1, -1 }, { details = true })
	return vim.tbl_map(function(mark)
		return { line:sub(mark[3] + 1, mark[4].end_col), mark[4].hl_group }
	end, marks)
end
local meta_id = git(
	"issue",
	"create",
	"a · b",
	"-l",
	"bug",
	"-l",
	"area=ui",
	"-a",
	"alice@example.com",
	"-p",
	"critical",
	"--milestone",
	"v1 launch"
):match("(%x+)$")
keys(":e issue://open<CR>")
local meta_line, high_line
for i, line in ipairs(vim.api.nvim_buf_get_lines(0, 0, -1, false)) do
	if vim.startswith(line, meta_id) then
		meta_line = i
	elseif line:find("added elsewhere", 1, true) then
		high_line = i
	end
end
assert(meta_line and high_line)
assert(
	vim.fn.getline(meta_line)
		== meta_id .. "  now a · b · bug · area=ui · assignee=alice@example.com · priority=critical · milestone=v1 launch",
	vim.fn.getline(meta_line)
)
local expected_tags = {
	{ " · ", "Comment" },
	{ "bug", "Identifier" },
	{ " · ", "Comment" },
	{ "area=ui", "Identifier" },
	{ " · ", "Comment" },
	{ "assignee=alice@example.com", "Identifier" },
	{ " · ", "Comment" },
	{ "priority=critical", "Identifier" },
	{ " · ", "Comment" },
	{ "milestone=v1 launch", "Identifier" },
}
assert(vim.deep_equal(line_marks(meta_line), vim.list_extend({ { meta_id .. "  now", "Comment" } }, expected_tags)))
local high_marks = line_marks(high_line)
assert(vim.deep_equal(high_marks[#high_marks], { "priority=high", "Identifier" }))
-- Closing in place shifts highlight spans past `[closed]` without misaligning trailing tags.
vim.api.nvim_win_set_cursor(0, { meta_line, 0 })
keys("<leader>c")
assert(
	vim.deep_equal(
		line_marks(meta_line),
		vim.list_extend({ { meta_id .. "  now [closed]", "Comment" } }, expected_tags)
	)
)
keys("<leader>c")
assert(vim.deep_equal(line_marks(meta_line), vim.list_extend({ { meta_id .. "  now", "Comment" } }, expected_tags)))

-- Missing issues report the command's own error.
keys(":e issue://abcdef0<CR>")
assert(notified:find("not found", 1, true))

print("Issue regression check passed")
