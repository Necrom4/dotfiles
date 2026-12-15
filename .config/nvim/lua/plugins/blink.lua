local function inside_wiki_link(buf, line, col)
	return vim.bo[buf].filetype == "markdown" and line:sub(1, col):match("%[%[[^%]]*$") ~= nil
end

return {
	{
		"MattiasMTS/cmp-dbee",
		dependencies = {
			{ "kndndrj/nvim-dbee" },
		},
		ft = "sql",
		opts = {},
	},
	{
		"saghen/blink.cmp",
		dependencies = {
			{
				"saghen/blink.compat",
				lazy = true,
			},
			"hrsh7th/cmp-calc",
			"bydlw98/blink-cmp-env",
			"newtoallofthis123/blink-cmp-fuzzy-path",
			"Kaiser-Yang/blink-cmp-git",
			"folke/lazydev.nvim",
			"mikavilpas/blink-ripgrep.nvim",
			"rafamadriz/friendly-snippets",
			"ribru17/blink-cmp-spell",
			"archie-judd/blink-cmp-words",
			"marcoSven/blink-cmp-yanky",
		},
		opts = {
			enabled = function()
				return vim.b.completion ~= false and not vim.tbl_contains({ "typr" }, vim.bo.filetype)
			end,
			keymap = {
				preset = "none",
				["<Tab>"] = { "snippet_forward", "select_next", "fallback" },
				["<S-Tab>"] = { "snippet_backward", "select_prev", "fallback" },
				["<C-j>"] = { "select_next", "fallback" },
				["<C-k>"] = { "select_prev", "fallback" },
				["<C-n>"] = {
					function(cmp)
						return cmp.select_next({ jump_by = "source_id" })
					end,
					"fallback",
				},
				["<CR>"] = { "accept", "fallback" },
				["<C-c>"] = { "cancel", "fallback" },
				["<C-e>"] = { "hide", "fallback" },
				-- Keep manual completion available without swallowing native <C-d> indent.
				["<C-Space>"] = { "show", "fallback" },
				["<C-d>"] = { "show_documentation", "hide_documentation", "fallback" },
				["<C-t>"] = {
					function(cmp)
						return cmp.show({ providers = { "snippets" } })
					end,
					"fallback",
				},
			},
			appearance = {
				nerd_font_variant = "mono",
			},
			cmdline = {
				completion = {
					list = { selection = { preselect = false } },
					menu = { auto_show = true },
				},
			},
			completion = {
				accept = {
					auto_brackets = {
						enabled = true,
					},
				},
				documentation = {
					auto_show = true,
					auto_show_delay_ms = 100,
					window = {
						border = "rounded",
					},
				},
				list = { selection = { preselect = false } },
				ghost_text = { enabled = true, show_without_selection = true },
				menu = {
					draw = {
						treesitter = { "lsp" },
						columns = {
							{ "label", "label_description", gap = 1 },
							{ "kind_icon" },
						},
					},
					border = "rounded",
				},
			},
			signature = { enabled = true },
			sources = {
				-- Spell sources are available in every filetype, but their providers
				-- remain disabled until spelling is toggled on with <leader>us.
				default = function()
					if inside_wiki_link(0, vim.api.nvim_get_current_line(), vim.api.nvim_win_get_cursor(0)[2]) then
						return { "lsp" }
					end
					local base = {
						"buffer",
						"calc",
						"env",
						"fuzzy-path",
						"git",
						"lazydev",
						"lsp",
						"path",
						"snippets",
						"spell",
						"thesaurus",
						"task_metadata",
						"yank",
					}
					if not require("utils.git").is_yadm_repo() then
						table.insert(base, "ripgrep")
					end
					return base
				end,
				per_filetype = {
					sql = { "dbee", "buffer" },
				},
				-- score_offset ladder. Ghost text always previews items[1], so anything
				-- ranked above `snippets` suppresses snippet previews. Utility sources
				-- are gated behind their own trigger characters and therefore do not
				-- need a high offset to be reachable.
				--
				--   1000  snippets, lazydev, dbee   (want to win outright)
				--    950  lsp
				--    900  path
				--    850  calc, env, git, fuzzy-path
				--    700  yank
				--    500  buffer
				--    400  ripgrep
				--    300  spell
				--    200  thesaurus
				providers = {
					buffer = { score_offset = 500 },
					calc = {
						name = "calc",
						module = "blink.compat.source",
						score_offset = 850,
						transform_items = function(ctx, items)
							for _, item in ipairs(items) do
								item.kind_icon = "󰃬"
								item.kind_hl = "Error"
							end
							return items
						end,
					},
					dbee = {
						name = "cmp-dbee",
						module = "blink.compat.source",
						score_offset = 1000,
						transform_items = function(ctx, items)
							for _, item in ipairs(items) do
								item.kind_icon = "󰆼"
								item.kind_name = "DBee"
								item.kind_hl = "BlinkCmpKindDBee"
							end
							return items
						end,
					},
					env = {
						name = "Env",
						module = "blink-cmp-env",
						score_offset = 850,
					},
					["fuzzy-path"] = {
						name = "Fuzzy Path",
						module = "blink-cmp-fuzzy-path",
						score_offset = 850,
						opts = {
							filetypes = { "ruby", "eruby" },
							trigger_char = "/",
							max_results = 3,
							search_tool = "fd",
						},
					},
					git = {
						module = "blink-cmp-git",
						name = "Git",
						score_offset = 850,
						opts = {},
					},
					lazydev = {
						name = "LazyDev",
						module = "lazydev.integrations.blink",
						score_offset = 1000,
					},
					lsp = {
						score_offset = 950,
						transform_items = function(ctx, items)
							if not inside_wiki_link(ctx.bufnr, ctx.line, ctx.cursor[2]) then
								return items
							end
							return vim.tbl_filter(function(item)
								local client = item.client_id and vim.lsp.get_client_by_id(item.client_id)
								return client and client.name == "obsidian-ls"
							end, items)
						end,
					},
					task_metadata = {
						name = "Task metadata",
						module = "utils.obsidian.task_completion",
						score_offset = 2000,
					},
					path = { score_offset = 900 },
					ripgrep = {
						name = "Ripgrep",
						module = "blink-ripgrep",
						opts = {},
						score_offset = 400,
					},
					snippets = {
						score_offset = 1000,
						-- Ghost text previews the expanded snippet body rather than just the
						-- trigger. See lua/utils/snippet_preview.lua for the full rationale.
						transform_items = function(ctx, items)
							return require("utils.snippet_preview").transform_items(ctx, items)
						end,
					},
					spell = {
						name = "Spell",
						module = "blink-cmp-spell",
						enabled = function()
							return vim.wo.spell
						end,
						opts = {
							enable_in_context = function()
								local curpos = vim.api.nvim_win_get_cursor(0)
								local row, col = curpos[1] - 1, math.max(curpos[2] - 1, 0)
								local captures = vim.treesitter.get_captures(0, { row, col })
								local in_spell_capture = false
								for _, cap in ipairs(captures) do
									if cap.capture == "spell" then
										in_spell_capture = true
									elseif cap.capture == "nospell" then
										return false
									end
								end
								return in_spell_capture
							end,
						},
						score_offset = 300,
					},
					thesaurus = {
						name = "blink-cmp-words",
						module = "blink-cmp-words.thesaurus",
						enabled = function()
							return vim.wo.spell
						end,
						opts = {
							definition_pointers = { "!", "&", "^" },
							similarity_pointers = { "&", "^" },
							similarity_depth = 2,
						},
						score_offset = 200,
					},
					yank = {
						name = "yank",
						module = "blink-yanky",
						opts = {
							minLength = 5,
							onlyCurrentFiletype = true,
							trigger_characters = { '"' },
							kind_icon = "󰅍",
						},
						score_offset = 700,
					},
				},
			},
		},
		opts_extend = {
			"sources.default",
		},
	},
}
