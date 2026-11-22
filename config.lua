Config = {}

-- Interaction & timing
Config.Key               = 'J'
Config.InteractDistance  = 2.6
Config.ServerMaxDistance = 8.0
Config.SpawnNpcDistance  = 60.0
Config.Account           = 'cash' -- 'cash' | 'bank'
Config.AxeItem           = 'axe'
Config.AxeBreakChance    = 4      -- % chance per felled tree that the axe breaks (0 = never)
Config.ChopDurationMs    = 6500   -- ms progress bar per tree
Config.UseSkillCheck     = true   -- optional w_lib skillCheck for bonus timber log
Config.TreeCooldownSec   = 75     -- seconds before the same tree spot can be chopped again
Config.MaxBatch          = 25
Config.ProcessMsPerLog   = 2200

Config.AxeModel          = 'p_axe02x'
Config.ChopAnimDict      = 'amb_work@world_human_tree_chop_new@working@pre_swing@male_a@trans'
Config.ChopAnimClip      = 'pre_swing_trans_after_swing'
Config.SawAnimDict       = 'amb_work@prop_human_wood_chop@pre_chop@male_a@trans'
Config.SawAnimClip       = 'prechop_trans_postchop_07_08_a'

Config.Blip = {
    enabled = true,
    sprite  = 1904459580,
    scale   = 0.2,
}

-- Towns where wild tree chopping is blocked
Config.RestrictedTowns = {
    'Annesburg', 'Armadillo', 'Blackwater', 'Lagras', 'Rhodes',
    'StDenis', 'Strawberry', 'Tumbleweed', 'Valentine', 'Vanhorn',
}

-- 4 Sawmills & Logging Yards across RDR2
Config.Sawmills = {
    {
        id     = 'appleseed',
        label  = 'loc_appleseed',
        coords = vec4(-1395.34, -223.84, 100.86, 120.0),
        model  = 'u_m_m_bht_mineforeman',
    },
    {
        id     = 'strawberry',
        label  = 'loc_strawberry',
        coords = vec4(-1808.22, -596.15, 154.95, 215.0),
        model  = 'a_m_m_btchillbilly_01',
    },
    {
        id     = 'rhodes',
        label  = 'loc_rhodes',
        coords = vec4(1053.37, -1125.14, 67.89, 85.0),
        model  = 'u_m_m_bht_mineforeman',
    },
    {
        id     = 'annesburg',
        label  = 'loc_annesburg',
        coords = vec4(2870.63, 1468.58, 68.03, 160.0),
        model  = 'a_m_m_btchillbilly_01',
    },
}

-- Logging camp supply shop
Config.Shop = {
    enabled = true,
    items = {
        { item = 'axe', price = 20.00, count = 1 },
    },
}

-- Tree chopping yield (all items exist in w_inventory)
Config.ChopYield = {
    logsMin    = 1,
    logsMax    = 2,
    woodMin    = 1,
    woodMax    = 3,
    barkChance = 45, -- % chance to also gather bark
    sapChance  = 30, -- % chance to also gather tree sap
}

-- Sawmill timber processing recipes
Config.Recipes = {
    {
        id          = 'planks',
        input       = 'wood_log',
        inputAmount = 1,
        output      = 'wood_plank',
        outputAmount= 3,
    },
    {
        id          = 'firewood',
        input       = 'wood_log',
        inputAmount = 1,
        output      = 'wood',
        outputAmount= 4,
    },
}

-- Timber, planks, firewood, bark, and sap prices at sawmills
Config.SellPrices = {
    wood       = 1.25,
    bark       = 1.75,
    wood_sap   = 3.00,
    wood_log   = 4.50,
    wood_plank = 2.75,
}

-- Wild RDR2 tree models that can be chopped in forests
Config.Trees = {
    -- Birch, Poplar & Willow
    'p_tree_birch_03', 'p_tree_birch_03b', 'p_tree_birch_03_lg', 'p_tree_birch_03_md',
    'p_tree_birch_03_md_a', 'p_tree_birch_04', 'p_tree_birch_04_lg', 'p_tree_birch_multistem',
    'p_tree_birch_tall_sap', 'p_tree_poplar_01', 'p_tree_poplar_02', 'p_tree_riv_poplar_01',
    'p_tree_riv_poplar_02', 'p_tree_willow_01', 'p_tree_willow_02', 'rdr2_tree_riverbirch',
    -- Cedar & Douglas Fir
    'p_tree_cedar_03b_snow', 'p_tree_cedar_03b_snow_deep', 'p_tree_cedar_decor_01',
    'p_tree_cedar_decor_02', 'p_tree_cedar_s_deep_02_c',
    'p_tree_douglasfir_01', 'p_tree_douglasfir_02', 'p_tree_douglasfir_03',
    'p_tree_douglasfir_04', 'p_tree_douglasfir_05', 'p_tree_douglasfir_snow_01',
    'p_tree_douglasfir_snow_02', 'p_tree_douglasfir_snow_03', 'p_tree_douglasfir_snow_04',
    'p_tree_douglasfir_snow_05',
    -- Lodgepole, Longleaf, Ponderosa & White Pine
    'p_tree_lodgepole_01', 'p_tree_lodgepole_02', 'p_tree_lodgepole_02_bv',
    'p_tree_lodgepole_03', 'p_tree_lodgepole_04', 'p_tree_lodgepole_05',
    'p_tree_lodgepole_06', 'p_tree_lodgepole_07', 'p_tree_lodgepole_07a',
    'p_tree_lodgepole_snow_01', 'p_tree_lodgepole_snow_02', 'p_tree_lodgepole_snow_03',
    'p_tree_lodgepole_snow_04', 'p_tree_longleafpine_01', 'p_tree_longleafpine_02',
    'p_tree_longleafpine_03', 'p_tree_longleafpine_04', 'p_tree_pine_ponderosa_01',
    'p_tree_pine_ponderosa_02', 'p_tree_pine_ponderosa_03', 'p_tree_pine_ponderosa_04',
    'p_tree_pine_ponderosa_05', 'p_tree_pine_ponderosa_06', 'p_tree_pine_ponderosa_07',
    'p_tree_whitepine_01', 'p_tree_whitepine_02', 'p_tree_whitepine_03',
    'p_tree_whitepine_04', 'p_tree_whitepine_05', 'p_tree_whitepine_06',
    'p_tree_whitepine_07', 'p_tree_whitepine_08', 'p_tree_whitepine_09',
    'p_tree_whitepine_10', 'rdr2_tree_utahjuniper',
    -- Dead & Burnt Trees
    'p_tree_engoak_dead', 'p_tree_fallen_pine_01', 'p_tree_fallen_pine_02',
    'p_tree_pine_burnt_01', 'p_tree_pine_burnt_02', 'p_tree_pine_dead_01',
    'p_tree_pine_dead_02', 'p_tree_maple_03_dead', 'p_tree_mesquite_01',
    'p_tree_w_r_cedar_dead', 'p_tree_w_r_cedar_dead_01', 'p_tree_w_r_cedar_dead_02',
    -- Maples
    'p_tree_maple_02', 'p_tree_maple_03', 'p_tree_maple_03_lg', 'p_tree_maple_03_md',
    'p_tree_maple_03_os', 'p_tree_maple_04_md', 'p_tree_maple_05_lg', 'p_tree_maple_bent_01',
    'p_tree_maple_bent_02', 'p_tree_maple_bent_03', 'p_tree_maple_s_01', 'p_tree_maple_s_02',
    'p_tree_maple_s_03', 'p_tree_maple_s_04', 'p_tree_riv_maple_01', 'p_tree_riv_maple_04',
    -- Oaks & Cottonwood
    'p_tree_angel_oak', 'p_tree_blue_oak_01', 'p_tree_cottonwood_01', 'p_tree_cottonwood_02',
    'p_tree_cottonwood_03', 'p_tree_cottonwood_04', 'p_tree_engoak_01', 'p_tree_engoak_01_lg',
    'p_tree_engoak_02', 'p_tree_engoak_moss_01', 'p_tree_engoak_nbx_01', 'p_tree_liveoak_01',
    'p_tree_liveoak_moss_01', 'p_tree_oak_01', 'p_tree_oak_braith_03', 'p_tree_poor_joe_oak',
    'p_tree_white_oak_01', 'p_tree_white_oak_02',
    -- Redwood, Swamp Cypress & Misc
    'p_tree_redwood_05', 'p_tree_redwood_05_lg', 'p_tree_redwood_05_md', 'p_tree_redwood_05_sm',
    'p_tree_baldcypress_01a', 'p_tree_baldcypress_02', 'p_tree_baldcypress_03',
    'p_tree_baldcypress_04a', 'p_tree_baldcypress_05', 'p_tree_baldcypress_06a',
    'p_tree_baldcypress_07', 'p_tree_hickory_01', 'p_tree_hickory_02',
    'p_tree_magnolia_01', 'p_tree_magnolia_02', 'p_tree_magnolia_03', 'p_tree_magnolia_04',
    'rdr2_tree_beech', 'rdr2_tree_sycamore', 'rdr2_tree_gimlet',
}
