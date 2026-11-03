-- Run from the repository root with the Rust Tree-sitter parser installed:
-- vim --appimage-extract-and-run --headless -u NONE -i NONE -l tests/sql_injections.lua
-- Check both string forms for every supported sqlx macro, including the SQL language metadata.
local query =
	vim.treesitter.query.parse("rust", table.concat(vim.fn.readfile("after/queries/rust/injections.scm"), "\n"))
local lines, expected = { "fn main() {" }, {}
for _, name in ipairs({
	"query",
	"query_as",
	"query_as_unchecked",
	"query_scalar",
	"query_scalar_unchecked",
	"query_unchecked",
}) do
	for _, literal in ipairs({ '"%s"', 'r"%s"', 'r#"%s"#' }) do
		local sql = "SELECT '" .. name .. "'"
		table.insert(lines, "sqlx::" .. name .. "!(" .. literal:format(sql) .. ");")
		table.insert(expected, sql)
	end
end

-- Similar names, other namespaces, and ordinary strings must not receive this injection.
table.insert(lines, [[other::query!("SELECT 1"); sqlx::query_extra!(r"SELECT 2"); sqlx::execute!("SELECT 3");]])
table.insert(lines, [[let plain = "SELECT 4"; }]])
local source = table.concat(lines, "\n")
local parser = vim.treesitter.get_string_parser(source, "rust")
local tree = parser:parse()[1]
local actual = {}
for id, node, metadata in query:iter_captures(tree:root(), source) do
	if query.captures[id] == "injection.content" and metadata["injection.language"] == "sql" then
		table.insert(actual, vim.treesitter.get_node_text(node, source))
	end
end
assert(vim.deep_equal(actual, expected), "SQL injections missed a string form or matched an unrelated macro")

-- Run the configured FileType callback with this checkout's injections and the installed upstream queries.
vim.opt.runtimepath:remove(vim.fn.stdpath("config") .. "/after")
vim.opt.runtimepath:append(vim.fn.getcwd() .. "/after")
local config = table.concat(vim.fn.readfile("init.lua"), "\n")
local setup = assert(config:match("(%-%- Enable native Nvim Tree%-sitter highlighting.-)\n\tlocal fzf_lua"))
assert(loadstring("local treesitter_filetypes = { 'rust' }\n" .. setup))()
local buf = vim.api.nvim_create_buf(false, true)
vim.api.nvim_set_current_buf(buf)
vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
vim.bo[buf].filetype = "rust"
local buffer_parser = vim.treesitter.get_parser(buf)
buffer_parser:parse(true)
local rust = assert(buffer_parser:children().rust, "Unrelated macros lost Rust highlighting")

-- Reject overlapping Rust injections regardless of highlight traversal order.
for row = 1, #expected do
	local col = assert(lines[row + 1]:find("SELECT", 1, true)) - 1
	assert(not rust:contains({ row, col, row, col + 1 }), "A SQLx query was also injected as Rust")
end
vim.api.nvim_buf_delete(buf, { force = true })

print("SQL injection regression check passed")
