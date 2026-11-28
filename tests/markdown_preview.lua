-- Run from the repository root: vim --appimage-extract-and-run --headless -u NONE -i NONE -l tests/markdown_preview.lua
-- Exercise the preview mapping with real Comrak output and assets, while capturing browser opening and file output.
local source = table.concat(vim.fn.readfile("init.lua"), "\n")
local setup = assert(source:match("(%-%- Embed local GitHub styling.-)\nvim%.cmd%(%[%[\n    au FileType yaml"))
vim.g.mapleader = " "
vim.fn.stdpath = function()
	return vim.fn.getcwd()
end
assert(loadstring(setup))()
local html, opened
vim.fn.writefile = function(lines)
	html = table.concat(lines, "\n")
	return 0
end
vim.ui.open = function()
	opened = true
end
local path = vim.fn.tempname() .. " with spaces.md"
vim.cmd.edit(vim.fn.fnameescape(path))
vim.api.nvim_buf_set_lines(0, 0, -1, false, {
	"# Preview",
	"",
	"- [ ] Pending",
	"- [x] Done",
	"- Regular item",
	"",
	"```mermaid",
	"flowchart LR",
	"A --> B",
	"```",
})
vim.bo.filetype = "markdown"
local render = assert(vim.fn.maparg(" x", "n", false, true).callback)
render()
assert(opened and not vim.bo.modified)
assert(html:find("<h1>Preview</h1>", 1, true) and html:find('class="language-mermaid"', 1, true))
assert(not html:find("\0", 1, true), "Embedded assets contain NUL bytes")
for _, asset in ipairs({ "github-markdown.css", "mermaid.min.js", "LICENSES.txt" }) do
	assert(html:find(table.concat(vim.fn.readfile("assets/markdown/" .. asset), "\n"), 1, true))
end
assert(not html:find("<script[^>]+src=") and not html:find("<link[^>]+href="), "Preview loads external assets")

-- Failed rendering must report the error without writing or opening a replacement preview.
local previous, notified = html, false
opened = false
vim.system = function()
	return {
		wait = function()
			return { code = 1, stderr = "Comrak failed" }
		end,
	}
end
vim.notify = function(message, level)
	assert(message == "Comrak failed" and level == vim.log.levels.ERROR)
	notified = true
end
render()
assert(notified and not opened and html == previous)
assert(vim.uv.fs_unlink(path))

-- Task-list classes let the stylesheet display checkboxes in place of bullets.
local task_item = '<li class="task-list-item"><input type="checkbox" class="task-list-item-checkbox"'
assert(html:find(task_item .. ' disabled="" /> Pending</li>', 1, true), "Missing unchecked task")
assert(html:find(task_item .. ' checked="" disabled="" /> Done</li>', 1, true), "Missing checked task")
assert(html:find("<li>Regular item</li>", 1, true))
print("Offline Markdown preview regression check passed")
