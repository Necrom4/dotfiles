return {
	{
		"catppuccin/nvim",
		enabled = false,
	},
	-- refactoring.nvim uses vim.async; avoid shadowing nvim-ufo's promise-async.
	{
		"lewis6991/async.nvim",
		enabled = false,
	},
}
