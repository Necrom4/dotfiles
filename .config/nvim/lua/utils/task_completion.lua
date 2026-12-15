local M = {}

local values = {
	status = { "inbox", "todo", "active", "backlog", "waiting", "done", "canceled" },
	priority = { "none", "low", "medium", "high", "urgent" },
}

function M.new()
	return setmetatable({}, { __index = M })
end

function M:get_completions(ctx, callback)
	if vim.bo[ctx.bufnr].filetype ~= "markdown" then
		callback({ items = {}, is_incomplete_forward = true })
		return
	end
	local lines = vim.api.nvim_buf_get_lines(ctx.bufnr, 0, ctx.cursor[1], false)
	local prefix = ctx.line:sub(1, ctx.cursor[2])
	local field, partial = prefix:match("^%s*([%w_]+):%s*([%w_]*)$")
	if lines[1] ~= "---" or not values[field] then
		callback({ items = {}, is_incomplete_forward = true })
		return
	end
	for i = 2, #lines - 1 do
		if lines[i] == "---" or lines[i] == "..." then
			callback({ items = {}, is_incomplete_forward = true })
			return
		end
	end
	local items = {}
	for _, value in ipairs(values[field]) do
		if value:find(partial, 1, true) == 1 then
			table.insert(items, {
				label = value,
				kind = vim.lsp.protocol.CompletionItemKind.EnumMember,
				textEdit = {
					newText = value,
					range = {
						start = { line = ctx.cursor[1] - 1, character = ctx.cursor[2] - #partial },
						["end"] = { line = ctx.cursor[1] - 1, character = ctx.cursor[2] },
					},
				},
			})
		end
	end
	callback({ items = items, is_incomplete_forward = true })
end

return M
