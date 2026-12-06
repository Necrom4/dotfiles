return {
	"mrcjkb/rustaceanvim",
	optional = true,
	opts = function(_, opts)
		local logfile = vim.fn.tempname() .. "-rust-analyzer.log"
		opts.server = opts.server or {}
		opts.server.cmd = function()
			local filename = vim.api.nvim_buf_get_name(0)
			local cwd = filename ~= "" and vim.fs.dirname(filename) or vim.fn.getcwd()
			if vim.fn.executable("mise") == 1 then
				local result = vim.system({ "mise", "where", "rust-analyzer" }, { cwd = cwd, text = true }):wait()
				if result.code == 0 then
					local root = vim.trim(result.stdout)
					for _, path in ipairs({ root .. "/rust-analyzer", root .. "/bin/rust-analyzer" }) do
						if vim.fn.executable(path) == 1 then
							return { path, "--log-file", logfile }
						end
					end
				end
			end
			local path = vim.fn.exepath("rust-analyzer")
			return { path ~= "" and path or "rust-analyzer", "--log-file", logfile }
		end
	end,
}
