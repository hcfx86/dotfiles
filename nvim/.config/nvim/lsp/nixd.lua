-- Option completion is evaluated from the dotfiles path flake, so it works in
-- any Nix file; nixpkgs comes from NIX_PATH, which NixOS pins to the system's
-- flake input. Formatting is conform's job (nixfmt), not nixd's.
local flake = '(builtins.getFlake "path:' .. vim.env.HOME .. '/dotfiles")'
local host = string.format("%q", vim.fn.hostname())

return {
	cmd = { "nixd" },
	filetypes = { "nix" },
	root_markers = { "flake.nix", ".git" },
	settings = {
		nixd = {
			options = {
				nixos = { expr = flake .. ".nixosConfigurations." .. host .. ".options" },
				home_manager = {
					expr = flake
						.. ".nixosConfigurations."
						.. host
						.. ".options.home-manager.users.type.getSubOptions []",
				},
			},
		},
	},
}
