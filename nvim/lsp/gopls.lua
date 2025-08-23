return {
    cmd = { "gopls" },
    filetypes = { "go", "gomod", "gowork", "gotmpl" },
    root_markers = { "go.work", "go.sum", ".git" },
    settings = {
        gopls = {
            analyses = {
                composites = false,
            },
        },
    },
}
