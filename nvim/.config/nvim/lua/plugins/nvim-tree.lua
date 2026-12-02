require("nvim-tree").setup({
  view = {
    -- side = "right",
    width = 40,
    preserve_window_proportions = true,
  },
  renderer = {
    icons = { show = { git = true, folder = true, file = true } },
    highlight_git = "name",
  },
})

vim.keymap.set("n", "<leader>e", "<cmd>NvimTreeToggle<cr>", { desc = "Explorer: Toggle (right)" })
vim.keymap.set("n", "<leader>E", "<cmd>NvimTreeFindFileToggle<cr>", { desc = "Explorer: Find file toggle" })
