local Config = {}

-- ============================================================================
-- DS-PROPPLACER CONFIGURATION
-- ============================================================================

-- Core Selection: Choose which core framework to use
-- Options: 'vorp' or 'rsg'
Config.Core = 'vorp' -- Change to 'rsg' if you use RSG-Core

-- OPTION 1: Player Group Permissions
-- Players in these groups will have permission automatically.
-- Default groups are usually 'admin' and 'god' (works for both VORP and RSG).
Config.AdminGroups = {
    'admin',
    'god'
}

-- OPTION 2: Steam ID Whitelist
-- Add Steam identifiers here if you want to grant access to specific players regardless of their group.
-- Format: "steam:11000010xxxxxxxx"
Config.AllowedSteamIDs = {
     "steam:110000109b82671", -- Replace with your Steam ID
	 "steam:11000016103f181", -- Replace with your Steam ID
	 "steam:110000108b36028", -- Leanxp
}

-- OPTION 3: Character Identifier Whitelist
-- Add specific Character Identifiers here to grant access.
-- For VORP-Core: Use charIdentifier from characters table
-- For RSG-Core: Use citizenid from players table
Config.ServerOwnerCharIdentifier = "ABC12345" -- Replace with your Character Identifier/CitizenID

-- ============================================================================
-- Note: The script will check all three options. If a player matches ANY of them,
-- they will be allowed to place or remove props.
-- ============================================================================

return Config
