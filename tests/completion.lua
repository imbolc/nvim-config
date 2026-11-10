-- Run from the repository root: vim --appimage-extract-and-run --headless -u NONE -i NONE -l tests/completion.lua
-- Exercise native completion and the real Tab mappings without plugins or a language server.
local source = table.concat(vim.fn.readfile("init.lua"), "\n")
local setup = assert(source:match("(%-%- Let native autocomplete.-)\n%-%- Splits"))
assert(loadstring(setup))()
vim.opt.expandtab = true
vim.opt.shiftwidth = 4
vim.opt.softtabstop = 4
vim.opt.tabstop = 4
vim.opt.showmode = false
vim.opt.shortmess:append("c")

-- Insert-mode commands let the checks supply suggestions and inspect the menu without accepting it.
local suggestions, start, observed
function CompletionTestStart()
	vim.fn.complete(start, suggestions)
end
function CompletionTestObserve()
	observed = { line = vim.fn.getline("."), visible = vim.fn.pumvisible() }
end
function CompletionTestOmni(findstart)
	return findstart == 1 and 0 or { "apple", "apricot" }
end

local function check(name, prefix, words, keys, expected, visible, offset)
	vim.cmd("enew!")
	vim.bo.omnifunc = "v:lua.CompletionTestOmni"
	suggestions, start, observed = words, offset or 1, nil
	local complete = words and "<Cmd>lua CompletionTestStart()<CR>" or ""
	-- Flush typed text before evaluating expression mappings, matching a real keypress after typing.
	local observe = "<Cmd>lua CompletionTestObserve()<CR>"
	vim.fn.feedkeys(
		vim.keycode("i" .. prefix .. complete .. observe .. keys .. observe .. "<Esc>"),
		"xt"
	)
	assert(observed.line == expected, name .. ": expected " .. vim.inspect(expected) .. ", got " .. vim.inspect(observed.line))
	assert(observed.visible == visible, name .. ": unexpected completion menu visibility")
end

-- A sole match must be accepted whether unselected, highlighted, inserted, or left after filtering.
check("unselected match", "ap", { "apple" }, "<Tab>", "apple", 0)
check("highlighted match", "ap", { "apple" }, "<Down><Tab>", "apple", 0)
check("inserted match", "ap", { "apple" }, "<C-n><Tab>", "apple", 0)
check("filtered match", "ap", { "apple", "apricot" }, "<Down>p<Tab>", "apple", 0)
check("member match", "obj.ap", { "apple" }, "<Tab>", "obj.apple", 0, 5)

-- Multiple suggestions still cycle in either direction, including after a member-access dot.
check("first match", "ap", { "apple", "apricot" }, "<Tab>", "apple", 1)
check("next match", "ap", { "apple", "apricot" }, "<Tab><Tab>", "apricot", 1)
check("previous match", "ap", { "apple", "apricot" }, "<Tab><Tab><S-Tab>", "apple", 1)
check("next member", "obj.ap", { "apple", "apricot" }, "<Tab><Tab>", "obj.apricot", 1, 5)

-- Real path-source items and native file completion both keep their selected filename.
local paths = FilePathComplete(0, "./READ").words
assert(#paths == 1 and paths[1].word == "./README.md")
check("path source", "./READ", paths, "<Tab>", "./README.md", 0)
check("highlighted path", "./READ", paths, "<Down><Tab>", "./README.md", 0)
check("start file completion", "./READ", nil, "<Tab>", "./README.md", 1)
check("accept file completion", "./READ", nil, "<Tab><Tab>", "./README.md", 0)

-- Without an open menu, Tab retains indentation and manual omni completion.
check("indentation", "", nil, "<Tab>", "    ", 0)
check("manual omni completion", "ap", nil, "<Tab><Tab>", "apple", 1)
print("Native Tab completion regression check passed")
