-- Option completion is evaluated from the dotfiles flake (~/dotfiles), so it
-- works in any Nix file; nixpkgs comes from NIX_PATH, which NixOS pins to the
-- system's flake input. Formatting is conform's job (nixfmt), not nixd's.
local flake = '(builtins.getFlake "' .. vim.env.HOME .. '/dotfiles")'

return {
	cmd = { "nixd" },
	filetypes = { "nix" },
	root_markers = { "flake.nix", ".git" },
	settings = {
		nixd = {
			options = {
				nixos = { expr = flake .. ".nixosConfigurations.workstation.options" },
				home_manager = {
					expr = flake .. ".nixosConfigurations.workstation.options.home-manager.users.type.getSubOptions []",
				},
			},
		},
	},
}
