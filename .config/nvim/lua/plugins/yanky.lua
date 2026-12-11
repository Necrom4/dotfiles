return {
	"gbprod/yanky.nvim",
	opts = function(_, opts)
		opts.ring = vim.tbl_deep_extend("force", opts.ring or {}, {
			permanent_wrapper = require("yanky.wrappers").remove_carriage_return,
		})
	end,
	keys = {
		{
			"p",
			function()
				local namespace = vim.api.nvim_create_namespace("nvim.multicursor")
				local cursors = vim.api.nvim_buf_get_extmarks(0, namespace, 0, -1, { limit = 1 })
				-- Native put keeps the per-cursor yanks even with unnamedplus.
				return #cursors > 0 and "p" or "<Plug>(YankyPutAfter)"
			end,
			expr = true,
			desc = "Put Text After Cursor",
		},
		{ "<leader>p", mode = { "n", "x" }, false },
		{ ">p", false },
		{ "<p", false },
		{ ">P", false },
		{ "<P", false },
		{
			"<leader>hy",
			function()
				Snacks.picker.yanky()
			end,
			mode = { "n", "x" },
			desc = "Yank History",
		},
		{ "g>p", "<Plug>(YankyPutIndentAfterShiftRight)", desc = "Put and Indent Right" },
		{ "g<p", "<Plug>(YankyPutIndentAfterShiftLeft)", desc = "Put and Indent Left" },
		{ "g>P", "<Plug>(YankyPutIndentBeforeShiftRight)", desc = "Put Before and Indent Right" },
		{ "g<P", "<Plug>(YankyPutIndentBeforeShiftLeft)", desc = "Put Before and Indent Left" },
	},
}
