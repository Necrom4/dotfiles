return {
	"carldaws/miser.nvim",
	config = function()
		require("miser").setup({
			-- LazyVim (conform / LSP, <leader>cf) already handles formatting
			auto_format = false,
			-- Rustaceanvim owns the Rust client; miser still manages other LSPs.
			registry = {
				["rust-analyzer"] = { lsp = false },
			},
		})
	end,
}
