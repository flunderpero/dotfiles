return {
	cmd = { "vscode-css-language-server", "--stdio" },
	filetypes = { "css", "scss", "less" },
	init_options = { provideFormatter = true },
	root_markers = { ".git" },
	single_file_support = true,
	settings = {
		css = {
			-- We might want to disable this when working with TailwindCSS.
			validate = true,
		},
		scss = { validate = true },
		less = { validate = true },
	},
}
