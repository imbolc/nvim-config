-- Run from the repository root: vim --appimage-extract-and-run --headless -u NONE -i NONE -l tests/markdown_links.lua
-- Check native gf and the warning adjustment using a todo stored outside the working project.
local source = table.concat(vim.fn.readfile("init.lua"), "\n")
local setup = assert(source:match('(vim%.lsp%.config%("marksman",.-)\n%-%- Attach buffer%-local'))
local original_cwd = vim.fn.getcwd()
local root = vim.fn.tempname()
local directories, files = {}, {}
local function directory(path)
	assert(vim.fn.mkdir(path, "p") == 1)
	table.insert(directories, path)
end
local function file(path, lines)
	assert(vim.fn.writefile(lines or { "# Target" }, path) == 0)
	table.insert(files, path)
end

-- Keep the source in a nested todo folder and the target in a separate project.
for _, path in ipairs({ "", "/todo", "/todo/plans", "/project", "/project/crates", "/project/crates/strategy" }) do
	directory(root .. path)
end
file(root .. "/todo/plans/project.md", { "[Strategy rules](crates/strategy/AGENTS.md)", "[Local](local.md)" })
file(root .. "/todo/plans/local.md")
file(root .. "/project/crates/strategy/AGENTS.md")
vim.cmd.cd(vim.fn.fnameescape(root .. "/project"))
vim.cmd.edit(vim.fn.fnameescape(root .. "/todo/plans/project.md"))
local document = vim.api.nvim_get_current_buf()

-- Native lookup searches the document directory and working directory without custom mappings or parsers.
vim.api.nvim_win_set_cursor(0, { 1, 20 })
vim.cmd("normal! gf")
assert(vim.api.nvim_buf_get_name(0) == root .. "/project/crates/strategy/AGENTS.md")
vim.api.nvim_set_current_buf(document)
vim.api.nvim_win_set_cursor(0, { 2, 10 })
vim.cmd("normal! gf")
assert(vim.api.nvim_buf_get_name(0) == root .. "/todo/plans/local.md")

-- Observe the forwarded diagnostics without requiring a running language server.
local received
vim.lsp.handlers["textDocument/publishDiagnostics"] = function(err, result, ctx, config)
	received = { err = err, result = result, ctx = ctx, config = config }
end
assert(loadstring(setup))()

-- Only missing-document warnings for existing project targets may be removed.
local handler = vim.lsp.config.marksman.handlers["textDocument/publishDiagnostics"]
local diagnostics = {}
for _, link in ipairs({
	"crates/strategy/AGENTS.md",
	"missing.md",
	"local.md",
	"crates",
	"https://example.com/AGENTS.md",
}) do
	table.insert(diagnostics, { message = "Link to non-existent document '" .. link .. "'", code = "2" })
end
table.insert(diagnostics, { message = "Link to non-existent heading 'missing'", code = "3" })
local ctx, config = { client_id = -1 }, { test = true }
handler(nil, { uri = vim.uri_from_bufnr(document), version = 7, diagnostics = diagnostics }, ctx, config)
assert(#received.result.diagnostics == #diagnostics - 1, "Unexpected diagnostic filtering")
assert(received.result.diagnostics[1].message:find("'missing.md'", 1, true))
assert(received.result.version == 7 and received.ctx == ctx and received.config == config)
local err = { message = "Server error" }
handler(err, nil, ctx, config)
assert(received.err == err and received.result == nil)

-- Remove only the files and directories created by this check, leaving the current directory first.
vim.cmd.cd(vim.fn.fnameescape(original_cwd))
for _, path in ipairs(files) do
	assert(vim.uv.fs_unlink(path))
end
for i = #directories, 1, -1 do
	assert(vim.uv.fs_rmdir(directories[i]))
end
print("Markdown project links regression check passed")
